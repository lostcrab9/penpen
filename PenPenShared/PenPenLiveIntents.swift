import AppIntents
import EchoCore
import Foundation

/// Shared LiveActivityIntent used by the Dynamic Island / Lock Screen stop button.
/// Posts a cross-process command via SharedBridge so the recording host app stops cleanly.
@available(iOS 17.0, *)
public struct StopPenPenRecordingIntent: LiveActivityIntent {
    public static let title: LocalizedStringResource = "停止喷喷录音"
    public static let description = IntentDescription("停止当前喷喷语音输入并完成润色上屏。")
    public static let openAppWhenRun: Bool = false

    public init() {}

    public func perform() async throws -> some IntentResult {
        SharedBridge().postCommand(.stopRecording)
        return .result()
    }
}

/// Shared LiveActivityIntent to cancel the current recording without saving output.
@available(iOS 17.0, *)
public struct CancelPenPenRecordingIntent: LiveActivityIntent {
    public static let title: LocalizedStringResource = "取消喷喷录音"
    public static let description = IntentDescription("取消当前喷喷语音输入。")
    public static let openAppWhenRun: Bool = false

    public init() {}

    public func perform() async throws -> some IntentResult {
        SharedBridge().postCommand(.cancelRecording)
        return .result()
    }
}
