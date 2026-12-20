import ActivityKit
import Foundation

public struct PenPenActivityAttributes: ActivityAttributes {
    public enum Phase: String, Codable, Hashable, Sendable {
        case recording
        case processing
        case ready
        case error
    }

    public struct ContentState: Codable, Hashable, Sendable {
        public var phase: Phase
        public var modeLabel: String
        public var statusText: String
        public var previewText: String
        public var startedAt: Date

        public init(
            phase: Phase,
            modeLabel: String = "中文",
            statusText: String = "正在听…",
            previewText: String = "",
            startedAt: Date = Date()
        ) {
            self.phase = phase
            self.modeLabel = modeLabel
            self.statusText = statusText
            self.previewText = previewText
            self.startedAt = startedAt
        }
    }

    public var sessionID: String

    public init(sessionID: String) {
        self.sessionID = sessionID
    }
}
