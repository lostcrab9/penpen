import AVFoundation
import EchoCore
import Foundation

enum AudioCaptureError: Error, LocalizedError {
    case permissionDenied
    case audioSessionFailed(String)
    case invalidInputFormat
    case converterCreationFailed

    var errorDescription: String? {
        switch self {
        case .permissionDenied:
            return "未获得麦克风权限，请在系统「设置 -> 喷喷 -> 麦克风」中开启。"
        case .audioSessionFailed(let reason):
            return "无法启动录音会话：\(reason)"
        case .invalidInputFormat:
            return "无法读取当前麦克风输入格式。"
        case .converterCreationFailed:
            return "无法初始化 16kHz PCM 音频转换器。"
        }
    }
}

enum AudioCapture {
    static func ensureMicrophonePermission() async -> Bool {
        if #available(iOS 17.0, *) {
            switch AVAudioApplication.shared.recordPermission {
            case .granted:
                return true
            case .undetermined:
                return await AVAudioApplication.requestRecordPermission()
            case .denied:
                return false
            @unknown default:
                return false
            }
        } else {
            return await withCheckedContinuation { continuation in
                AVAudioSession.sharedInstance().requestRecordPermission { granted in
                    continuation.resume(returning: granted)
                }
            }
        }
    }
}

/// Manages on-demand 16kHz mono PCM microphone capture.
/// Audio session is ONLY activated during active recording and deactivated immediately on stop,
/// so no orange microphone indicator appears while standing by in Picture-in-Picture mode.
final class WarmAudioEngine: @unchecked Sendable {
    @MainActor private var sessionActive = false
    @MainActor private var engine: AVAudioEngine?
    @MainActor private var hasTapInstalled = false
    @MainActor private var observers: [NSObjectProtocol] = []
    @MainActor private var onCaptureInterruption: (@MainActor () -> Void)?

    private let stateLock = NSLock()
    private var isCapturing = false
    private var conversionFailed = false
    private var targetFormat: AVAudioFormat?
    private var converter: AVAudioConverter?
    private var chunkBuffer = Data()
    private var chunkContinuation: AsyncStream<Data>.Continuation?
    private var onLevel: (@Sendable (Float, Float) -> Void)?
    private let chunkTargetBytes = AudioFormat.bytesPerSecond / 10 // 100ms = 3200 bytes

    @MainActor
    init() {}

    /// Configures `.playAndRecord` WITHOUT activating the session, so PiP standby holds zero mic.
    @MainActor
    func preparePiPStandby() throws {
        removeObservers()
        teardownRecordingEngineOnly()
        if sessionActive {
            try? AVAudioSession.sharedInstance().setActive(false, options: [.notifyOthersOnDeactivation])
            sessionActive = false
        }
        let audioSession = AVAudioSession.sharedInstance()
        do {
            try audioSession.setCategory(
                .playAndRecord,
                mode: .measurement,
                options: [.defaultToSpeaker, .allowBluetoothHFP, .mixWithOthers]
            )
            try audioSession.setPreferredSampleRate(Double(AudioFormat.sampleRate))
            try audioSession.setPreferredIOBufferDuration(0.02)
        } catch {
            throw AudioCaptureError.audioSessionFailed(error.localizedDescription)
        }
    }

    /// Activates `.playAndRecord` session and starts AVAudioEngine capture on demand.
    @MainActor
    func beginCapture(
        onLevel: @escaping @Sendable (Float, Float) -> Void,
        onInterruption: @escaping @MainActor () -> Void
    ) throws -> AsyncStream<Data> {
        let audioSession = AVAudioSession.sharedInstance()
        if !sessionActive {
            do {
                NSLog("[PenPen][Audio] beginCapture: configuring + activating session")
                try audioSession.setCategory(
                    .playAndRecord,
                    mode: .measurement,
                    options: [.defaultToSpeaker, .allowBluetoothHFP, .mixWithOthers]
                )
                try audioSession.setPreferredSampleRate(Double(AudioFormat.sampleRate))
                try audioSession.setPreferredIOBufferDuration(0.02)
                try audioSession.setActive(true, options: [])
                sessionActive = true
            } catch {
                NSLog("[PenPen][Audio] session activate FAILED: %@", String(describing: error))
                throw AudioCaptureError.audioSessionFailed(error.localizedDescription)
            }
        }

        self.onCaptureInterruption = onInterruption
        teardownRecordingEngineOnly()

        let engine = AVAudioEngine()
        let input = engine.inputNode
        let inputFormat = input.outputFormat(forBus: 0)
        guard inputFormat.sampleRate.isFinite, inputFormat.sampleRate > 0, inputFormat.channelCount > 0 else {
            throw AudioCaptureError.invalidInputFormat
        }

        guard let target = AVAudioFormat(
            commonFormat: .pcmFormatInt16,
            sampleRate: Double(AudioFormat.sampleRate),
            channels: AVAudioChannelCount(AudioFormat.channels),
            interleaved: true
        ), let converter = AVAudioConverter(from: inputFormat, to: target) else {
            throw AudioCaptureError.converterCreationFailed
        }

        let (stream, continuation) = AsyncStream<Data>.makeStream()
        self.engine = engine
        stateLock.withLock {
            self.targetFormat = target
            self.converter = converter
            self.conversionFailed = false
            self.chunkBuffer.removeAll(keepingCapacity: true)
            self.chunkContinuation = continuation
            self.onLevel = onLevel
            self.isCapturing = true
        }

        input.installTap(onBus: 0, bufferSize: 1024, format: inputFormat) { @Sendable [weak self] buffer, _ in
            self?.process(buffer)
        }
        hasTapInstalled = true

        installSessionObservers(for: engine)

        do {
            engine.prepare()
            try engine.start()
            NSLog("[PenPen][Audio] engine.start OK")
            return stream
        } catch {
            NSLog("[PenPen][Audio] engine.start FAILED: %@", String(describing: error))
            stateLock.withLock {
                isCapturing = false
                chunkBuffer.removeAll()
                chunkContinuation?.finish()
                chunkContinuation = nil
                self.onLevel = nil
                self.converter = nil
                self.targetFormat = nil
            }
            teardownRecordingEngineOnly()
            try? audioSession.setActive(false, options: [.notifyOthersOnDeactivation])
            sessionActive = false
            throw AudioCaptureError.audioSessionFailed(error.localizedDescription)
        }
    }

    /// Stops AVAudioEngine immediately and releases the microphone audio session.
    @MainActor
    @discardableResult
    func endCapture(drainTail: Bool) -> Bool {
        let wasRunning = engine?.isRunning ?? false
        let complete = stateLock.withLock {
            isCapturing = false
            if drainTail {
                drainConverterLocked()
                if !chunkBuffer.isEmpty {
                    chunkContinuation?.yield(chunkBuffer)
                }
            }
            chunkBuffer.removeAll(keepingCapacity: true)
            chunkContinuation?.finish()
            chunkContinuation = nil
            onLevel = nil
            converter = nil
            targetFormat = nil
            return !conversionFailed
        }
        onCaptureInterruption = nil
        teardownRecordingEngineOnly()
        removeObservers()
        if sessionActive {
            try? AVAudioSession.sharedInstance().setActive(false, options: [.notifyOthersOnDeactivation])
            sessionActive = false
        }
        return wasRunning && complete
    }

    @MainActor
    func shutdown() {
        _ = endCapture(drainTail: false)
    }

    @MainActor
    private func teardownRecordingEngineOnly() {
        if let engine {
            if hasTapInstalled {
                engine.inputNode.removeTap(onBus: 0)
                hasTapInstalled = false
            }
            engine.stop()
            engine.reset()
        }
        engine = nil
    }

    @MainActor
    private func removeObservers() {
        for obs in observers {
            NotificationCenter.default.removeObserver(obs)
        }
        observers.removeAll()
    }

    @MainActor
    private func installSessionObservers(for engine: AVAudioEngine) {
        removeObservers()
        let nc = NotificationCenter.default
        let audioSession = AVAudioSession.sharedInstance()

        let interruptObs = nc.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: audioSession,
            queue: nil
        ) { [weak self] notification in
            guard let rawType = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                  let type = AVAudioSession.InterruptionType(rawValue: rawType) else { return }
            if type == .began {
                DispatchQueue.main.async { [weak self] in
                    guard let self, self.stateLock.withLock({ self.isCapturing }) else { return }
                    self.onCaptureInterruption?()
                }
            }
        }
        observers.append(interruptObs)

        let configObs = nc.addObserver(
            forName: .AVAudioEngineConfigurationChange,
            object: engine,
            queue: nil
        ) { [weak self] _ in
            DispatchQueue.main.async { [weak self] in
                guard let self, self.stateLock.withLock({ self.isCapturing }), let eng = self.engine, !eng.isRunning else { return }
                self.onCaptureInterruption?()
            }
        }
        observers.append(configObs)
    }

    private func process(_ input: AVAudioPCMBuffer) {
        guard input.frameLength > 0 else { return }
        let result: (Data, (@Sendable (Float, Float) -> Void)?)? = stateLock.withLock {
            guard isCapturing, !conversionFailed, let converter, let targetFormat else { return nil }
            guard input.format == converter.inputFormat else {
                conversionFailedLocked()
                return nil
            }
            let ratio = targetFormat.sampleRate / input.format.sampleRate
            let capacity = AVAudioFrameCount(ceil(Double(input.frameLength) * ratio)) + 64
            guard let output = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: capacity) else {
                conversionFailedLocked()
                return nil
            }

            var consumed = false
            var error: NSError?
            let status = converter.convert(to: output, error: &error) { _, status in
                guard !consumed else {
                    status.pointee = .noDataNow
                    return nil
                }
                consumed = true
                status.pointee = .haveData
                return input
            }
            guard status != .error, error == nil else {
                conversionFailedLocked()
                return nil
            }
            guard let pcm = appendLocked(output) else { return nil }
            return (pcm, onLevel)
        }

        if let (pcm, levelCallback) = result {
            let metrics = AudioFormat.shortWindowMetrics(pcm16Data: pcm)
            levelCallback?(metrics.peakMeterLevel, metrics.maxWindowRMSLevel)
        }
    }

    private func conversionFailedLocked() {
        conversionFailed = true
        guard isCapturing else { return }
        DispatchQueue.main.async { [weak self] in
            self?.onCaptureInterruption?()
        }
    }

    private func drainConverterLocked() {
        guard let converter, let targetFormat, !conversionFailed else { return }
        guard let output = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: 1600) else {
            conversionFailed = true
            return
        }
        while true {
            output.frameLength = 0
            var error: NSError?
            let status = converter.convert(to: output, error: &error) { _, status in
                status.pointee = .endOfStream
                return nil
            }
            guard status != .error, error == nil else {
                conversionFailed = true
                return
            }
            if output.frameLength == 0 || conversionFailed { return }
            _ = appendLocked(output)
            if status == .endOfStream { return }
        }
    }

    private func appendLocked(_ buffer: AVAudioPCMBuffer) -> Data? {
        guard buffer.frameLength > 0 else { return nil }
        guard let samples = buffer.int16ChannelData?[0] else {
            conversionFailedLocked()
            return nil
        }
        let pcm = Data(bytes: samples, count: Int(buffer.frameLength) * AudioFormat.bytesPerSample)
        chunkBuffer.append(pcm)
        while chunkBuffer.count >= chunkTargetBytes {
            let chunk = Data(chunkBuffer.prefix(chunkTargetBytes))
            chunkBuffer.removeFirst(chunkTargetBytes)
            chunkContinuation?.yield(chunk)
        }
        return pcm
    }
}
