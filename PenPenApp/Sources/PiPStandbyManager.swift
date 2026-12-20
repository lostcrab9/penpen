import AVFoundation
import AVKit
import CoreMedia
import UIKit

private final class PiPDisplayView: UIView {
    override class var layerClass: AnyClass { AVSampleBufferDisplayLayer.self }
    var displayLayer: AVSampleBufferDisplayLayer { layer as! AVSampleBufferDisplayLayer }
}

/// Keeps the host app alive in the background with an invisible Picture-in-Picture window.
///
/// This is the same public-API combination used by iOS third-party keyboards (Doubao / WeChat /
/// Typeless / VoiceKey): a 4680x1 fully transparent sample buffer makes the PiP window effectively
/// zero-height, while the active PiP session grants the host app the ability to start microphone
/// capture from the background when the keyboard extension posts a command.
///
/// Standby itself does NOT activate the audio session and does NOT run AVAudioEngine, so no orange
/// microphone indicator appears until the user actually starts dictating.
@MainActor
final class PiPStandbyManager: NSObject {
    enum StandbyError: Error, LocalizedError {
        case unsupported
        case noWindow
        case sampleBufferFailed
        case startTimeout
        case failed(String)

        var errorDescription: String? {
            switch self {
            case .unsupported:
                return "当前设备不支持画中画"
            case .noWindow:
                return "找不到可用窗口"
            case .sampleBufferFailed:
                return "无法生成画中画保活帧"
            case .startTimeout:
                return "画中画待命启动超时"
            case .failed(let reason):
                return "画中画待命启动失败：\(reason)"
            }
        }
    }

    private(set) var isStandbyActive = false
    var onStandbyEnded: (() -> Void)?

    private var pipController: AVPictureInPictureController?
    private var displayView: PiPDisplayView?
    private var timebase: CMTimebase?
    private var startContinuation: CheckedContinuation<Void, Error>?
    private var startTask: Task<Void, Never>?

    private static let frameWidth = 4680
    private static let frameHeight = 1

    func start() async throws {
        NSLog("[PenPen][PiP] start requested supported=%d", AVPictureInPictureController.isPictureInPictureSupported() ? 1 : 0)
        guard AVPictureInPictureController.isPictureInPictureSupported() else {
            throw StandbyError.unsupported
        }
        if isStandbyActive, pipController?.isPictureInPictureActive == true {
            return
        }

        cleanup()

        guard let window = Self.activeWindow() else {
            throw StandbyError.noWindow
        }

        let view = PiPDisplayView(frame: CGRect(x: 0, y: 0, width: 2, height: 2))
        view.backgroundColor = .clear
        view.isUserInteractionEnabled = false
        view.alpha = 0.01
        window.addSubview(view)
        displayView = view

        let layer = view.displayLayer
        layer.videoGravity = .resizeAspect
        layer.backgroundColor = UIColor.clear.cgColor

        var tb: CMTimebase?
        let tbStatus = CMTimebaseCreateWithSourceClock(
            allocator: kCFAllocatorDefault,
            sourceClock: CMClockGetHostTimeClock(),
            timebaseOut: &tb
        )
        if tbStatus == noErr, let tb {
            CMTimebaseSetTime(tb, time: .zero)
            CMTimebaseSetRate(tb, rate: 1.0)
            layer.controlTimebase = tb
            timebase = tb
            NSLog("[PenPen][PiP] timebase installed")
        } else {
            NSLog("[PenPen][PiP] timebase create failed status=%d", tbStatus)
        }

        guard let frame = Self.makeTransparentSampleBuffer(timebase: timebase) else {
            cleanup()
            throw StandbyError.sampleBufferFailed
        }
        layer.enqueue(frame)
        NSLog("[PenPen][PiP] first frame enqueued layerStatus=%d timebase=%@", layer.status.rawValue, String(describing: layer.timebase))

        // Give AVSampleBufferDisplayLayer a moment to consume the first frame before starting PiP.
        try? await Task.sleep(for: .milliseconds(120))

        let source = AVPictureInPictureController.ContentSource(
            sampleBufferDisplayLayer: layer,
            playbackDelegate: self
        )
        let controller = AVPictureInPictureController(contentSource: source)
        controller.delegate = self
        controller.canStartPictureInPictureAutomaticallyFromInline = true
        controller.requiresLinearPlayback = true
        Self.hideSystemControlsIfSupported(on: controller)
        pipController = controller
        NSLog("[PenPen][PiP] controller created possible=%d", controller.isPictureInPicturePossible ? 1 : 0)

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            startContinuation = continuation
            startTask?.cancel()
            startTask = Task { @MainActor [weak self, weak controller] in
                guard let self, let controller else { return }
                var elapsedMs = 0
                // AVKit may not be ready on the very first call; retry on a short ladder.
                let delays = [0, 350, 600, 900, 1200, 1600]
                for delay in delays {
                    if delay > 0 {
                        try? await Task.sleep(for: .milliseconds(delay))
                        elapsedMs += delay
                    }
                    guard !Task.isCancelled, self.startContinuation != nil, !self.isStandbyActive else { return }
                    let layerStatus = self.displayView?.displayLayer.status.rawValue ?? -1
                    NSLog("[PenPen][PiP] attempt t=%dms possible=%d active=%d layerStatus=%d",
                          elapsedMs,
                          controller.isPictureInPicturePossible ? 1 : 0,
                          controller.isPictureInPictureActive ? 1 : 0,
                          layerStatus)
                    controller.startPictureInPicture()
                }
                // Final grace period for the asynchronous start callbacks.
                try? await Task.sleep(for: .milliseconds(1800))
                guard !Task.isCancelled, let pending = self.startContinuation else { return }
                NSLog("[PenPen][PiP] start timeout")
                self.startContinuation = nil
                pending.resume(throwing: StandbyError.startTimeout)
            }
        }
        NSLog("[PenPen][PiP] start completed active=%d", isStandbyActive ? 1 : 0)
    }

    func stop() {
        startTask?.cancel()
        startTask = nil
        if let pending = startContinuation {
            startContinuation = nil
            pending.resume(throwing: StandbyError.failed("已取消"))
        }
        if let controller = pipController, controller.isPictureInPictureActive {
            controller.stopPictureInPicture()
        } else {
            finishStop()
        }
    }

    // MARK: - Helpers

    private func handleDidStart() {
        NSLog("[PenPen][PiP] didStart")
        startTask?.cancel()
        startTask = nil
        isStandbyActive = true
        if let controller = pipController {
            Self.hideSystemControlsIfSupported(on: controller)
        }
        if let pending = startContinuation {
            startContinuation = nil
            pending.resume()
        }
        if let layer = displayView?.displayLayer, let frame = Self.makeTransparentSampleBuffer(timebase: timebase) {
            layer.enqueue(frame)
        }
    }

    private func handleStartFailure(_ error: Error) {
        let ns = error as NSError
        NSLog("[PenPen][PiP] failedToStart domain=%@ code=%d desc=%@ reason=%@",
              ns.domain, ns.code, ns.localizedDescription, ns.localizedFailureReason ?? "none")
        startTask?.cancel()
        startTask = nil
        if let pending = startContinuation {
            startContinuation = nil
            pending.resume(throwing: StandbyError.failed(error.localizedDescription))
        }
        finishStop()
    }

    private func finishStop() {
        NSLog("[PenPen][PiP] finishStop (wasActive=%d)", isStandbyActive ? 1 : 0)
        isStandbyActive = false
        pipController?.delegate = nil
        pipController = nil
        displayView?.removeFromSuperview()
        displayView = nil
        timebase = nil
        onStandbyEnded?()
    }

    private func cleanup() {
        startTask?.cancel()
        startTask = nil
        if let pending = startContinuation {
            startContinuation = nil
            pending.resume(throwing: StandbyError.failed("已重置"))
        }
        pipController?.delegate = nil
        if let controller = pipController, controller.isPictureInPictureActive {
            controller.stopPictureInPicture()
        }
        pipController = nil
        displayView?.removeFromSuperview()
        displayView = nil
        timebase = nil
        isStandbyActive = false
    }

    private static func hideSystemControlsIfSupported(on controller: AVPictureInPictureController) {
        // Hide iOS 26/27 Liquid Glass playback circles (close / play-pause / restore) that otherwise
        // protrude visibly above and below the 1px transparent standby strip.
        let selector = NSSelectorFromString("setControlsStyle:")
        guard controller.responds(to: selector) else {
            NSLog("[PenPen][PiP] setControlsStyle: not supported")
            return
        }
        controller.setValue(2, forKey: "controlsStyle")
        NSLog("[PenPen][PiP] applied controlsStyle=2")
    }

    private static func activeWindow() -> UIWindow? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        for scene in scenes {
            if let key = scene.windows.first(where: { $0.isKeyWindow }) {
                return key
            }
        }
        return scenes.flatMap(\.windows).first(where: { !$0.isHidden })
    }

    private static func makeTransparentSampleBuffer(timebase: CMTimebase?) -> CMSampleBuffer? {
        let width = frameWidth
        let height = frameHeight
        let attrs: [String: Any] = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: width,
            kCVPixelBufferHeightKey as String: height,
            kCVPixelBufferIOSurfacePropertiesKey as String: [:]
        ]
        var pixelBuffer: CVPixelBuffer?
        let status = CVPixelBufferCreate(
            kCFAllocatorDefault,
            width,
            height,
            kCVPixelFormatType_32BGRA,
            attrs as CFDictionary,
            &pixelBuffer
        )
        guard status == kCVReturnSuccess, let pixelBuffer else { return nil }

        CVPixelBufferLockBaseAddress(pixelBuffer, [])
        if let base = CVPixelBufferGetBaseAddress(pixelBuffer) {
            let bytesPerRow = CVPixelBufferGetBytesPerRow(pixelBuffer)
            memset(base, 0, bytesPerRow * height)
        }
        CVPixelBufferUnlockBaseAddress(pixelBuffer, [])

        var formatDescription: CMVideoFormatDescription?
        let fdStatus = CMVideoFormatDescriptionCreateForImageBuffer(
            allocator: kCFAllocatorDefault,
            imageBuffer: pixelBuffer,
            formatDescriptionOut: &formatDescription
        )
        guard fdStatus == noErr, let formatDescription else { return nil }

        let pts: CMTime
        if let timebase {
            pts = CMTimebaseGetTime(timebase)
        } else {
            pts = .zero
        }
        var timing = CMSampleTimingInfo(
            duration: CMTime(value: 1, timescale: 30),
            presentationTimeStamp: pts,
            decodeTimeStamp: .invalid
        )
        var sampleBuffer: CMSampleBuffer?
        let sbStatus = CMSampleBufferCreateReadyWithImageBuffer(
            allocator: kCFAllocatorDefault,
            imageBuffer: pixelBuffer,
            formatDescription: formatDescription,
            sampleTiming: &timing,
            sampleBufferOut: &sampleBuffer
        )
        guard sbStatus == noErr, let sampleBuffer else { return nil }
        return sampleBuffer
    }
}

extension PiPStandbyManager: AVPictureInPictureControllerDelegate {
    nonisolated func pictureInPictureControllerDidStartPictureInPicture(_ pictureInPictureController: AVPictureInPictureController) {
        Task { @MainActor [weak self] in
            self?.handleDidStart()
        }
    }

    nonisolated func pictureInPictureController(
        _ pictureInPictureController: AVPictureInPictureController,
        failedToStartPictureInPictureWithError error: any Error
    ) {
        Task { @MainActor [weak self] in
            self?.handleStartFailure(error)
        }
    }

    nonisolated func pictureInPictureControllerDidStopPictureInPicture(_ pictureInPictureController: AVPictureInPictureController) {
        Task { @MainActor [weak self] in
            guard let self else { return }
            NSLog("[PenPen][PiP] didStop delegate")
            if let pending = self.startContinuation {
                self.startContinuation = nil
                pending.resume(throwing: StandbyError.failed("画中画已停止"))
            }
            self.finishStop()
        }
    }

    nonisolated func pictureInPictureController(
        _ pictureInPictureController: AVPictureInPictureController,
        restoreUserInterfaceForPictureInPictureStopWithCompletionHandler completionHandler: @escaping (Bool) -> Void
    ) {
        completionHandler(true)
    }
}

extension PiPStandbyManager: AVPictureInPictureSampleBufferPlaybackDelegate {
    nonisolated func pictureInPictureController(
        _ pictureInPictureController: AVPictureInPictureController,
        setPlaying playing: Bool
    ) {
        Task { @MainActor [weak self] in
            guard let self, let layer = self.displayView?.displayLayer,
                  let frame = Self.makeTransparentSampleBuffer(timebase: self.timebase) else { return }
            layer.enqueue(frame)
        }
    }

    nonisolated func pictureInPictureControllerTimeRangeForPlayback(
        _ pictureInPictureController: AVPictureInPictureController
    ) -> CMTimeRange {
        CMTimeRange(start: .zero, duration: .positiveInfinity)
    }

    nonisolated func pictureInPictureControllerIsPlaybackPaused(
        _ pictureInPictureController: AVPictureInPictureController
    ) -> Bool {
        false
    }

    nonisolated func pictureInPictureController(
        _ pictureInPictureController: AVPictureInPictureController,
        didTransitionToRenderSize newRenderSize: CMVideoDimensions
    ) {}

    nonisolated func pictureInPictureController(
        _ pictureInPictureController: AVPictureInPictureController,
        skipByInterval skipInterval: CMTime,
        completion completionHandler: @escaping () -> Void
    ) {
        completionHandler()
    }
}
