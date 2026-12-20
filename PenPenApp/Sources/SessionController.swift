import AVFoundation
import EchoCore
import Foundation
import SwiftUI
import UIKit

private final class AtomicAudioLevels: @unchecked Sendable {
    private let lock = NSLock()
    private var display: Double = 0
    private var voice: Double = 0

    func update(display: Double, voice: Double) {
        lock.withLock {
            self.display = display
            self.voice = voice
        }
    }

    func read() -> (Double, Double) {
        lock.withLock { (display, voice) }
    }
}

@MainActor
final class SessionController: ObservableObject {
    static let shared = SessionController()

    enum Phase: Equatable {
        case idle
        case recording
        case processing(String)
    }

    enum StandbyIssue: Equatable {
        case micPermissionDenied
        case standbyUnavailable
    }

    @Published var config: EchoConfig
    @Published var selectedMode: OutputMode = .polish
    @Published var phase: Phase = .idle
    @Published var liveText: String = ""
    @Published var lastOutputText: String = ""
    @Published var lastRawText: String = ""
    @Published var statusBanner: String = "准备就绪"
    @Published var errorMessage: String?
    @Published var waveform: WaveformSnapshot = .idle
    @Published var recordingElapsedSeconds: Double = 0
    @Published var historyEntries: [HistoryEntry] = []
    @Published var vocabText: String = ""
    @Published var activeTab: Int = 0
    @Published var launchedFromKeyboard: Bool = false
    @Published var isWarmSessionActive: Bool = false
    @Published var isPiPStandbyActive: Bool = false
    @Published var isArmingStandby: Bool = false
    @Published var standbyIssue: StandbyIssue?

    private let historyStore: HistoryStore
    private let sharedBridge: SharedBridge
    private let warmEngine = WarmAudioEngine()
    private let pipStandby = PiPStandbyManager()
    private let liveActivity = LiveActivityManager()
    private var commandNotifier: DarwinNotifier?
    private var lastHandledCommandID: String?

    private var pipeline: RecordingPipeline?
    private var feedTask: Task<Void, Never>?
    private var meterTask: Task<Void, Never>?
    private var warmHeartbeatTask: Task<Void, Never>?
    private var recordingStartedAt: Date?
    private var currentSessionID: String = ""
    private var meter = WaveformMeter()

    private let audioLevels = AtomicAudioLevels()

    private var lastBridgePhase: SharedVoicePhase = .idle
    private var lastBridgeStatus: String = "点击开始说话"
    private var lastBridgeLiveText: String = ""
    private var lastBridgeError: String?

    private var currentModeLabel: String {
        selectedMode == .translateToEnglish ? "EN" : "中文"
    }

    init() {
        let loadedConfig = (try? ConfigLoader.load()) ?? EchoConfig()
        self.config = loadedConfig
        self.historyStore = HistoryStore(
            limit: loadedConfig.historyLimit,
            keepRecordings: 0
        )
        self.sharedBridge = SharedBridge()

        try? EchoPaths.ensureDirectories()
        try? Vocab.ensureStarterFile(at: loadedConfig.resolvedVocabURL)
        self.historyStore.purgeAllRecordings()
        self.sharedBridge.writeKeyboardPreferences(
            KeyboardPreferences(portraitHeight: loadedConfig.keyboardPortraitHeight),
            notify: false
        )
        self.vocabText = (try? String(contentsOf: loadedConfig.resolvedVocabURL, encoding: .utf8)) ?? ""
        self.historyEntries = historyStore.recent()

        setupKeyboardCommandListener()
        pipStandby.onStandbyEnded = { [weak self] in
            self?.handlePiPStandbyEnded()
        }
        publishBridgeState(phase: .idle, status: "点击唤醒并开喷")

        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if let idx = args.firstIndex(of: "-uiTab"), idx + 1 < args.count, let tab = Int(args[idx + 1]) {
            self.activeTab = tab
        }
        if args.contains("-pipAutoTest") {
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(1.2))
                self?.activateWarmSessionStandby()
            }
        }
        if ProcessInfo.processInfo.arguments.contains("-pipAutoRecordTest") {
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(8.0))
                NSLog("[PenPen][Test] auto startRecording")
                self?.startRecording()
            }
        }
        #endif
    }

    private func setupKeyboardCommandListener() {
        commandNotifier = DarwinNotifier(name: SharedConstants.commandPostedNotification) { [weak self] in
            Task { @MainActor [weak self] in
                self?.handlePendingKeyboardCommand()
            }
        }
    }

    func handlePendingKeyboardCommand() {
        guard let cmd = sharedBridge.readCommand() else { return }
        guard cmd.id != lastHandledCommandID else { return }
        lastHandledCommandID = cmd.id
        sharedBridge.clearCommand()

        // Ignore stale commands older than 15s
        guard Date().timeIntervalSince(cmd.createdAt) < 15 else { return }
        switch cmd.action {
        case .startRecording:
            if phase == .idle {
                if let mode = cmd.mode {
                    selectedMode = mode
                }
                startRecording(fromKeyboard: true)
            }
        case .stopRecording:
            if phase == .recording {
                stopAndProcess()
            }
        case .cancelRecording:
            if phase == .recording {
                cancelRecording()
            }
        case .endWarmSession:
            if phase == .recording {
                cancelRecording(forceShutdownWarmSession: true)
            } else {
                stopWarmSession()
            }
        }
    }

    func handleIncomingURL(_ url: URL) {
        guard url.scheme?.lowercased() == SharedConstants.urlScheme else { return }
        let host = url.host?.lowercased() ?? ""
        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        let modeParam = components?.queryItems?.first(where: { $0.name == "mode" })?.value?.lowercased()
        if modeParam == "en" {
            selectedMode = .translateToEnglish
        } else if modeParam == "zh" {
            selectedMode = .polish
        }

        if host == "settings" {
            activeTab = 3
            return
        }

        activeTab = 0

        if host == "warmup" {
            activateWarmSessionStandby()
        } else if host == "record" {
            if phase == .idle {
                startRecording(fromKeyboard: true)
            }
        }
    }

    // MARK: - PiP Mic-Free Standby

    /// Automatically arms the mic-free PiP standby silently when the app comes to foreground.
    /// Surfaces `standbyIssue` ONLY when mic permission is denied or PiP genuinely fails to arm.
    func autoArmPiPStandbyIfPossible() {
        guard phase == .idle, !isPiPStandbyActive, !isWarmSessionActive, !isArmingStandby else { return }
        switch AVAudioApplication.shared.recordPermission {
        case .denied:
            standbyIssue = .micPermissionDenied
            return
        case .undetermined:
            // Do not prompt or show an error before the user's first tap.
            standbyIssue = nil
            return
        case .granted:
            break
        @unknown default:
            return
        }
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(400))
            guard let self, self.phase == .idle, !self.isPiPStandbyActive, !self.isWarmSessionActive, !self.isArmingStandby else { return }
            self.activateWarmSessionStandby()
        }
    }

    func activateWarmSessionStandby() {
        guard phase == .idle, !isArmingStandby else { return }
        isArmingStandby = true
        standbyIssue = nil
        errorMessage = nil
        Task {
            defer { self.isArmingStandby = false }
            let granted = await AudioCapture.ensureMicrophonePermission()
            guard granted else {
                standbyIssue = .micPermissionDenied
                publishBridgeState(phase: .error, status: "需要麦克风权限", error: AudioCaptureError.permissionDenied.localizedDescription)
                return
            }

            do {
                try warmEngine.preparePiPStandby()
                try await pipStandby.start()
                isPiPStandbyActive = true
                standbyIssue = nil
                enableStandbyTracking()
                publishBridgeState(phase: .idle, status: "无麦待机中 · 点下方直接开喷", notify: true)
            } catch {
                NSLog("[PenPen][PiP] standby failed: %@", error.localizedDescription)
                pipStandby.stop()
                isPiPStandbyActive = false
                warmEngine.shutdown()
                standbyIssue = .standbyUnavailable
                publishBridgeState(phase: .idle, status: "点下方唤醒并开喷", notify: true)
            }
        }
    }

    func stopWarmSession() {
        isPiPStandbyActive = false
        pipStandby.stop()
        warmHeartbeatTask?.cancel()
        warmHeartbeatTask = nil
        isWarmSessionActive = false
        warmEngine.shutdown()
        if phase == .idle {
            publishBridgeState(phase: .idle, status: "点下方唤醒并开喷", notify: true)
        }
    }

    private var isStandbyOnline: Bool {
        isPiPStandbyActive && pipStandby.isStandbyActive
    }

    private func handlePiPStandbyEnded() {
        guard isPiPStandbyActive else { return }
        isPiPStandbyActive = false
        if phase == .recording {
            cancelRecording(forceShutdownWarmSession: true)
            return
        }
        warmHeartbeatTask?.cancel()
        warmHeartbeatTask = nil
        isWarmSessionActive = false
        warmEngine.shutdown()
        if phase == .idle {
            publishBridgeState(phase: .idle, status: "点下方唤醒并开喷", notify: true)
        }
    }

    private func enableStandbyTracking() {
        isWarmSessionActive = true
        startWarmHeartbeatLoop()
    }

    private func startWarmHeartbeatLoop() {
        warmHeartbeatTask?.cancel()
        warmHeartbeatTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard let self, !Task.isCancelled else { break }
                guard self.isWarmSessionActive else { break }

                if !self.isStandbyOnline {
                    if self.phase == .idle {
                        self.stopWarmSession()
                    }
                    break
                }

                if self.phase == .idle {
                    // Refresh heartbeat timestamp silently so keyboard knows background app is alive
                    self.publishBridgeState(
                        phase: self.lastBridgePhase,
                        status: self.lastBridgeStatus,
                        liveText: self.lastBridgeLiveText,
                        error: self.lastBridgeError,
                        audioLevel: 0,
                        notify: false
                    )
                }
            }
        }
    }

    // MARK: - Recording Lifecycle

    func toggleRecording() {
        switch phase {
        case .idle:
            startRecording()
        case .recording:
            stopAndProcess()
        case .processing:
            break
        }
    }

    func startRecording(fromKeyboard: Bool = false) {
        guard phase == .idle else { return }
        launchedFromKeyboard = fromKeyboard
        Task {
            try? await startRecordingNow()
        }
    }

    private func startRecordingNow() async throws {
        guard phase == .idle else { return }
        errorMessage = nil

        if config.asr.resolvedAPIKey().isEmpty {
            let msg = "请先在「喷喷 → 设置」中配置阿里云百炼 API Key"
            errorMessage = msg
            activeTab = 3
            launchedFromKeyboard = false
            publishBridgeState(phase: .error, status: "未配置百炼 Key", error: msg)
            return
        }

        if selectedMode == .translateToEnglish, let err = config.llm.translationReadinessError() {
            errorMessage = err.localizedDescription
            launchedFromKeyboard = false
            publishBridgeState(phase: .error, status: "英文直译需配置 LLM", error: errorMessage)
            return
        }

        let granted = await AudioCapture.ensureMicrophonePermission()
        guard granted else {
            errorMessage = AudioCaptureError.permissionDenied.localizedDescription
            launchedFromKeyboard = false
            publishBridgeState(phase: .error, status: "需要麦克风权限", error: errorMessage)
            return
        }
        try await beginCapturePipeline()
    }

    private func beginCapturePipeline() async throws {
        guard phase == .idle else { return }

        currentSessionID = UUID().uuidString
        liveText = ""
        lastRawText = ""
        errorMessage = nil
        recordingStartedAt = Date()
        recordingElapsedSeconds = 0
        meter.reset()
        waveform = .idle
        audioLevels.update(display: 0, voice: 0)

        let mode = selectedMode
        let modeLabel = currentModeLabel
        let levels = audioLevels

        try? liveActivity.start(sessionID: currentSessionID, modeLabel: modeLabel, required: false)

        let newPipeline = RecordingPipeline(
            config: config,
            historyStore: historyStore,
            onLiveText: { [weak self] text in
                Task { @MainActor [weak self] in
                    guard let self, self.phase == .recording else { return }
                    self.liveText = text
                    self.publishBridgeState(
                        phase: .recording,
                        status: "正在听…（\(text.count) 字）",
                        liveText: text,
                        notify: true
                    )
                    self.liveActivity.update(
                        phase: .recording,
                        modeLabel: modeLabel,
                        statusText: "正在听…（\(text.count) 字）",
                        previewText: text,
                        throttled: true
                    )
                }
            }
        )

        do {
            try await newPipeline.start(activeApp: "喷喷 iOS", outputMode: mode)
            let audioStream = try warmEngine.beginCapture(
                onLevel: { display, voice in
                    levels.update(display: Double(display), voice: Double(voice))
                },
                onInterruption: { [weak self] in
                    self?.handleAudioInterruption()
                }
            )

            self.pipeline = newPipeline
            self.phase = .recording

            self.statusBanner = launchedFromKeyboard ? "正在录音…可切回原 App 边看边说" : "正在聆听，说完点击停止"
            triggerHaptic(.medium)

            publishBridgeState(phase: .recording, status: "正在听…", liveText: "", notify: true)

            feedTask = Task {
                for await chunk in audioStream {
                    guard !Task.isCancelled else { break }
                    await newPipeline.appendAudio(chunk)
                }
            }
            startMeterLoop()
        } catch {
            await newPipeline.cancel()
            liveActivity.dismissImmediately()
            cleanupCaptureState(forceShutdownWarmSession: !isPiPStandbyActive)
            launchedFromKeyboard = false
            errorMessage = error.localizedDescription
            statusBanner = "启动录音失败"
            publishBridgeState(phase: .error, status: "启动失败", error: error.localizedDescription, notify: true)
        }
    }

    func stopAndProcess(captureInterrupted: Bool = false) {
        guard phase == .recording, let activePipeline = pipeline else { return }
        let mode = selectedMode
        let modeLabel = currentModeLabel
        let keepPiP = isPiPStandbyActive && !captureInterrupted

        if captureInterrupted {
            pipStandby.stop()
            isPiPStandbyActive = false
        }

        // Keep process alive in background while finalizing ASR + DeepSeek polish after mic closes
        var bgTaskID: UIBackgroundTaskIdentifier = .invalid
        bgTaskID = UIApplication.shared.beginBackgroundTask(withName: "PenPenPolish") {
            if bgTaskID != .invalid {
                UIApplication.shared.endBackgroundTask(bgTaskID)
                bgTaskID = .invalid
            }
        }

        meterTask?.cancel()
        meterTask = nil
        let captureOK = warmEngine.endCapture(drainTail: true)
        if keepPiP {
            enableStandbyTracking()
        } else {
            stopWarmSessionTrackingOnly()
        }

        let pendingFeed = feedTask
        feedTask = nil

        phase = .processing("收尾识别中…")
        statusBanner = "收尾识别中…"
        waveform = .idle
        triggerHaptic(.light)
        publishBridgeState(phase: .finalizing, status: "收尾识别中…", liveText: liveText, notify: true)
        liveActivity.update(phase: .processing, modeLabel: modeLabel, statusText: "收尾整理中…", previewText: liveText)

        Task { [weak self] in
            defer {
                if bgTaskID != .invalid {
                    UIApplication.shared.endBackgroundTask(bgTaskID)
                    bgTaskID = .invalid
                }
            }
            await pendingFeed?.value
            guard let self else { return }
            do {
                let completion = try await activePipeline.finishAndPolish(
                    skipPolish: false,
                    outputMode: mode,
                    captureInterrupted: captureInterrupted || !captureOK,
                    onStage: { [weak self] stage in
                        Task { @MainActor [weak self] in
                            guard let self else { return }
                            let title = stage.statusTitle
                            self.phase = .processing(title)
                            self.statusBanner = title
                            let bridgePhase: SharedVoicePhase
                            switch stage {
                            case .finalizingASR, .rawSaved:
                                bridgePhase = .finalizing
                            case .polishing, .translating:
                                bridgePhase = .polishing
                            }
                            self.publishBridgeState(phase: bridgePhase, status: title, liveText: self.liveText, notify: true)
                            self.liveActivity.update(
                                phase: .processing,
                                modeLabel: modeLabel,
                                statusText: title,
                                previewText: self.liveText,
                                throttled: true
                            )
                        }
                    }
                )

                self.pipeline = nil
                self.phase = .idle
                self.historyEntries = self.historyStore.recent()

                guard let completion, !completion.textToOutput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                    self.statusBanner = "未检测到有效语音"
                    self.launchedFromKeyboard = false
                    self.publishBridgeState(phase: .idle, status: "未检测到语音", notify: true)
                    self.autoArmPiPStandbyIfPossible()
                    self.liveActivity.finish(
                        phase: .ready,
                        modeLabel: modeLabel,
                        statusText: "未检测到有效语音",
                        previewText: "",
                        dismissAfterSeconds: 2.0
                    )
                    return
                }

                self.lastRawText = completion.entry.rawText
                self.lastOutputText = completion.textToOutput
                self.liveText = completion.textToOutput

                let wasFromKeyboard = self.launchedFromKeyboard
                if wasFromKeyboard {
                    self.sharedBridge.writePendingInsertion(
                        PendingInsertion(
                            id: completion.entry.id,
                            text: completion.textToOutput,
                            rawText: completion.entry.rawText,
                            mode: mode
                        ),
                        notify: true
                    )
                    NSLog("[PenPen][App] wrote PendingInsertion id=%@ len=%d", completion.entry.id, completion.textToOutput.count)
                } else if self.config.autoCopyToClipboard {
                    UIPasteboard.general.string = completion.textToOutput
                }

                let doneHint: String
                if completion.usedRawFallback {
                    if wasFromKeyboard {
                        doneHint = "润色失败，已回退原文并上屏"
                    } else if self.config.autoCopyToClipboard {
                        doneHint = "润色失败，已回退原文并复制到剪贴板"
                    } else {
                        doneHint = "润色失败，已回退原文"
                    }
                } else if wasFromKeyboard {
                    doneHint = "已完成！已自动上屏"
                } else if self.config.autoCopyToClipboard {
                    doneHint = "已完成！已复制到剪贴板"
                } else {
                    doneHint = "已完成"
                }
                self.statusBanner = doneHint
                self.launchedFromKeyboard = false
                self.triggerNotificationHaptic(.success)
                self.autoArmPiPStandbyIfPossible()
                if wasFromKeyboard {
                    self.publishBridgeState(phase: .ready, status: "已上屏", liveText: completion.textToOutput, notify: true)
                } else {
                    self.publishBridgeState(
                        phase: .idle,
                        status: self.isStandbyOnline ? "无麦待机中 · 点下方直接开喷" : "点下方唤醒并开喷",
                        liveText: "",
                        notify: true
                    )
                }
                self.liveActivity.finish(
                    phase: .ready,
                    modeLabel: modeLabel,
                    statusText: wasFromKeyboard ? "已完成 · 已自动上屏" : "已完成",
                    previewText: completion.textToOutput,
                    dismissAfterSeconds: 4.0
                )
            } catch {
                self.pipeline = nil
                self.phase = .idle
                self.historyEntries = self.historyStore.recent()
                self.errorMessage = error.localizedDescription
                self.statusBanner = "处理失败（识别原文已保留在历史中）"
                self.launchedFromKeyboard = false
                self.triggerNotificationHaptic(.error)
                self.autoArmPiPStandbyIfPossible()
                self.publishBridgeState(phase: .error, status: "处理失败", error: error.localizedDescription, notify: true)
                self.liveActivity.finish(
                    phase: .error,
                    modeLabel: modeLabel,
                    statusText: "处理失败",
                    previewText: error.localizedDescription,
                    dismissAfterSeconds: 4.0
                )
            }
        }
    }

    func cancelRecording(forceShutdownWarmSession: Bool = false) {
        guard phase == .recording else { return }
        let activePipeline = pipeline
        liveActivity.dismissImmediately()
        cleanupCaptureState(forceShutdownWarmSession: forceShutdownWarmSession)
        launchedFromKeyboard = false
        statusBanner = "已取消录音"
        publishBridgeState(phase: .idle, status: "已取消", notify: true)
        triggerHaptic(.light)
        autoArmPiPStandbyIfPossible()
        Task {
            await activePipeline?.cancel()
        }
    }

    private func handleAudioInterruption() {
        guard phase == .recording else { return }
        stopAndProcess(captureInterrupted: true)
    }

    private func cleanupCaptureState(forceShutdownWarmSession: Bool) {
        meterTask?.cancel()
        meterTask = nil
        let keepPiP = !forceShutdownWarmSession && isPiPStandbyActive
        if !keepPiP {
            isPiPStandbyActive = false
            pipStandby.stop()
        }
        _ = warmEngine.endCapture(drainTail: false)
        if keepPiP {
            enableStandbyTracking()
        } else {
            stopWarmSessionTrackingOnly()
        }
        feedTask?.cancel()
        feedTask = nil
        pipeline = nil
        phase = .idle
        waveform = .idle
    }

    private func stopWarmSessionTrackingOnly() {
        warmHeartbeatTask?.cancel()
        warmHeartbeatTask = nil
        isWarmSessionActive = false
    }

    // MARK: - Meter Loop

    private func startMeterLoop() {
        meterTask?.cancel()
        meterTask = Task { [weak self] in
            var lastTick = ContinuousClock.now
            var lastBridgePush = ContinuousClock.now
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(50))
                guard let self, self.phase == .recording else { break }
                let now = ContinuousClock.now
                let dtComp = lastTick.duration(to: now).components
                let dt = Double(dtComp.seconds) + Double(dtComp.attoseconds) / 1e18
                lastTick = now

                let elapsed = Date().timeIntervalSince(self.recordingStartedAt ?? Date())
                self.recordingElapsedSeconds = elapsed

                let (display, voice) = self.audioLevels.read()
                self.waveform = self.meter.advance(
                    displayLevel: display,
                    pcmVoiceLevel: voice,
                    dt: dt,
                    elapsedSeconds: elapsed
                )

                // Periodically refresh heartbeat & audio level for keyboard extension (~5Hz)
                let pushComp = lastBridgePush.duration(to: now).components
                let pushDt = Double(pushComp.seconds) + Double(pushComp.attoseconds) / 1e18
                if pushDt >= 0.2 {
                    lastBridgePush = now
                    self.publishBridgeState(
                        phase: .recording,
                        status: self.liveText.isEmpty ? "正在听…" : "正在听…（\(self.liveText.count) 字）",
                        liveText: self.liveText,
                        audioLevel: display,
                        notify: false
                    )
                }
            }
        }
    }

    private func publishBridgeState(
        phase: SharedVoicePhase,
        status: String,
        liveText: String = "",
        error: String? = nil,
        audioLevel: Double = 0,
        notify: Bool = true
    ) {
        lastBridgePhase = phase
        lastBridgeStatus = status
        lastBridgeLiveText = liveText
        lastBridgeError = error

        let state = SharedVoiceState(
            sessionID: currentSessionID,
            phase: phase,
            mode: selectedMode,
            liveText: liveText,
            statusMessage: status,
            errorMessage: error,
            audioLevel: audioLevel,
            warmSessionActive: isWarmSessionActive && isStandbyOnline,
            warmSessionRemainingSeconds: 0,
            updatedAt: Date()
        )
        sharedBridge.writeState(state, notify: notify)
    }

    // MARK: - Config, Vocab & History Actions

    func saveConfig() {
        do {
            try ConfigLoader.save(config)
            historyStore.updateRetention(limit: config.historyLimit, keepRecordings: 0)
            sharedBridge.writeKeyboardPreferences(
                KeyboardPreferences(portraitHeight: config.keyboardPortraitHeight),
                notify: true
            )
            errorMessage = nil
        } catch {
            errorMessage = "保存配置失败：\(error.localizedDescription)"
        }
    }

    func updateKeyboardPortraitHeight(_ height: Double?) {
        if let height {
            config.keyboardPortraitHeight = KeyboardHeightSpec.clamp(height)
        } else {
            config.keyboardPortraitHeight = nil
        }
        saveConfig()
        triggerNotificationHaptic(.success)
    }

    func saveVocab() {
        do {
            try EchoPaths.ensureDirectories()
            try vocabText.write(to: config.resolvedVocabURL, atomically: true, encoding: .utf8)
            errorMessage = nil
        } catch {
            errorMessage = "保存词表失败：\(error.localizedDescription)"
        }
    }

    func copyText(_ text: String) {
        UIPasteboard.general.string = text
        triggerHaptic(.light)
    }

    func sendTextToKeyboard(_ entry: HistoryEntry) {
        sharedBridge.writePendingInsertion(
            PendingInsertion(
                id: UUID().uuidString,
                text: entry.preferredText,
                rawText: entry.rawText,
                mode: entry.effectiveOutputMode ?? .polish
            ),
            notify: true
        )
        triggerNotificationHaptic(.success)
    }

    func retryPolish(entry: HistoryEntry) {
        guard phase == .idle else { return }
        phase = .processing("重新整理中…")
        errorMessage = nil
        Task {
            do {
                let updated = try await RecordingPipeline.retryPolish(
                    entry: entry,
                    config: config,
                    historyStore: historyStore
                )
                self.phase = .idle
                self.historyEntries = self.historyStore.recent()
                self.lastOutputText = updated.preferredText
                if self.config.autoCopyToClipboard {
                    UIPasteboard.general.string = updated.preferredText
                }
                self.triggerNotificationHaptic(.success)
            } catch {
                self.phase = .idle
                self.historyEntries = self.historyStore.recent()
                self.errorMessage = error.localizedDescription
                self.triggerNotificationHaptic(.error)
            }
        }
    }

    func clearCurrentTranscript() {
        guard phase == .idle else { return }
        liveText = ""
        lastOutputText = ""
        lastRawText = ""
        errorMessage = nil
        statusBanner = "准备就绪"
    }

    private func triggerHaptic(_ style: UIImpactFeedbackGenerator.FeedbackStyle) {
        guard config.interactionSounds else { return }
        UIImpactFeedbackGenerator(style: style).impactOccurred()
    }

    private func triggerNotificationHaptic(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        guard config.interactionSounds else { return }
        UINotificationFeedbackGenerator().notificationOccurred(type)
    }
}
