import Foundation

public enum SharedConstants {
    public static let appName = "喷喷"
    public static let keyboardDisplayName = "喷喷"
    public static let appBundleID = "com.majunjie.penpen"
    public static let keyboardBundleID = "com.majunjie.penpen.keyboard"
    public static let appGroupID = "group.com.majunjie.penpen"
    public static let urlScheme = "penpen"

    public static let stateChangedNotification = "com.majunjie.penpen.stateChanged"
    public static let commandPostedNotification = "com.majunjie.penpen.commandPosted"
    public static let pendingInsertionNotification = "com.majunjie.penpen.pendingInsertion"

    public static func recordURL(mode: OutputMode = .polish) -> URL {
        let modeQuery = mode == .translateToEnglish ? "en" : "zh"
        return URL(string: "\(urlScheme)://record?mode=\(modeQuery)")!
    }

    public static var settingsURL: URL {
        URL(string: "\(urlScheme)://settings")!
    }
}

public enum SharedVoicePhase: String, Codable, Equatable, Sendable {
    case idle
    case recording
    case finalizing
    case polishing
    case ready
    case error
}

public struct SharedVoiceState: Codable, Equatable, Sendable {
    public var sessionID: String
    public var phase: SharedVoicePhase
    public var mode: OutputMode
    public var liveText: String
    public var statusMessage: String
    public var errorMessage: String?
    public var audioLevel: Double
    public var warmSessionActive: Bool
    public var warmSessionRemainingSeconds: Int
    public var updatedAt: Date

    public init(
        sessionID: String = "",
        phase: SharedVoicePhase = .idle,
        mode: OutputMode = .polish,
        liveText: String = "",
        statusMessage: String = "点击开始说话",
        errorMessage: String? = nil,
        audioLevel: Double = 0,
        warmSessionActive: Bool = false,
        warmSessionRemainingSeconds: Int = 0,
        updatedAt: Date = Date()
    ) {
        self.sessionID = sessionID
        self.phase = phase
        self.mode = mode
        self.liveText = liveText
        self.statusMessage = statusMessage
        self.errorMessage = errorMessage
        self.audioLevel = audioLevel
        self.warmSessionActive = warmSessionActive
        self.warmSessionRemainingSeconds = warmSessionRemainingSeconds
        self.updatedAt = updatedAt
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        sessionID = try c.decodeIfPresent(String.self, forKey: .sessionID) ?? ""
        phase = try c.decodeIfPresent(SharedVoicePhase.self, forKey: .phase) ?? .idle
        mode = try c.decodeIfPresent(OutputMode.self, forKey: .mode) ?? .polish
        liveText = try c.decodeIfPresent(String.self, forKey: .liveText) ?? ""
        statusMessage = try c.decodeIfPresent(String.self, forKey: .statusMessage) ?? "点击开始说话"
        errorMessage = try c.decodeIfPresent(String.self, forKey: .errorMessage)
        audioLevel = try c.decodeIfPresent(Double.self, forKey: .audioLevel) ?? 0
        warmSessionActive = try c.decodeIfPresent(Bool.self, forKey: .warmSessionActive) ?? false
        warmSessionRemainingSeconds = try c.decodeIfPresent(Int.self, forKey: .warmSessionRemainingSeconds) ?? 0
        updatedAt = try c.decodeIfPresent(Date.self, forKey: .updatedAt) ?? .distantPast
    }

    /// Guard against stale states if the host app was terminated while recording.
    public func isActive(now: Date = Date(), maxStalenessSeconds: TimeInterval = 45) -> Bool {
        switch phase {
        case .recording, .finalizing, .polishing:
            return now.timeIntervalSince(updatedAt) <= maxStalenessSeconds
        case .idle, .ready, .error:
            return false
        }
    }

    /// True only if the host app explicitly reports an active warm audio session with a fresh heartbeat.
    public func isWarmSessionOnline(now: Date = Date(), maxHeartbeatAge: TimeInterval = 4.5) -> Bool {
        warmSessionActive && now.timeIntervalSince(updatedAt) <= maxHeartbeatAge
    }
}

public struct PendingInsertion: Codable, Equatable, Sendable {
    public var id: String
    public var text: String
    public var rawText: String
    public var mode: OutputMode
    public var createdAt: Date
    public var consumed: Bool

    public init(
        id: String = UUID().uuidString,
        text: String,
        rawText: String = "",
        mode: OutputMode = .polish,
        createdAt: Date = Date(),
        consumed: Bool = false
    ) {
        self.id = id
        self.text = text
        self.rawText = rawText
        self.mode = mode
        self.createdAt = createdAt
        self.consumed = consumed
    }
}

public enum KeyboardHeightSpec {
    public static let minPortraitHeight: Double = 200
    public static let maxPortraitHeight: Double = 360

    public static func defaultPortraitHeight(screenShortSide: Double, isPad: Bool) -> Double {
        if isPad { return 264 }
        if screenShortSide >= 420 { return 268 }
        if screenShortSide <= 375 { return 250 }
        return 258
    }

    public static func clamp(_ height: Double) -> Double {
        min(max(height.rounded(), minPortraitHeight), maxPortraitHeight)
    }
}

public struct KeyboardPreferences: Codable, Equatable, Sendable {
    /// Custom portrait keyboard height in points; nil means device default.
    public var portraitHeight: Double?

    public init(portraitHeight: Double? = nil) {
        self.portraitHeight = portraitHeight
    }
}

public enum KeyboardCommandAction: String, Codable, Equatable, Sendable {
    case startRecording
    case stopRecording
    case cancelRecording
    case endWarmSession
}

public struct KeyboardCommand: Codable, Equatable, Sendable {
    public var id: String
    public var action: KeyboardCommandAction
    public var mode: OutputMode?
    public var createdAt: Date

    public init(
        id: String = UUID().uuidString,
        action: KeyboardCommandAction,
        mode: OutputMode? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.action = action
        self.mode = mode
        self.createdAt = createdAt
    }
}

/// File-backed App Group IPC bridge between PenPen main app and PenPen keyboard extension.
/// Atomic JSON files + Darwin notifications avoid UserDefaults cross-process caching lag.
public final class SharedBridge: @unchecked Sendable {
    public let baseDirectory: URL?

    private let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        return e
    }()

    private let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }()

    public init(appGroupID: String = SharedConstants.appGroupID) {
        if let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID) {
            self.baseDirectory = container.appendingPathComponent("bridge", isDirectory: true)
        } else {
            self.baseDirectory = nil
        }
    }

    public init(directory: URL) {
        self.baseDirectory = directory
    }

    public var isAvailable: Bool {
        baseDirectory != nil
    }

    private var stateFile: URL? { baseDirectory?.appendingPathComponent("state.json") }
    private var pendingFile: URL? { baseDirectory?.appendingPathComponent("pending_insertion.json") }
    private var commandFile: URL? { baseDirectory?.appendingPathComponent("command.json") }
    private var keyboardPrefsFile: URL? { baseDirectory?.appendingPathComponent("keyboard_prefs.json") }

    // MARK: - Keyboard Preferences (Main App -> Keyboard)

    public func writeKeyboardPreferences(_ prefs: KeyboardPreferences, notify: Bool = true) {
        guard let url = keyboardPrefsFile else { return }
        writeAtomically(prefs, to: url)
        if notify {
            DarwinNotifier.post(SharedConstants.stateChangedNotification)
        }
    }

    public func readKeyboardPreferences() -> KeyboardPreferences {
        guard let url = keyboardPrefsFile, let decoded: KeyboardPreferences = read(from: url) else {
            return KeyboardPreferences()
        }
        return decoded
    }

    // MARK: - State (Main App -> Keyboard)

    public func writeState(_ state: SharedVoiceState, notify: Bool = true) {
        guard let url = stateFile else { return }
        writeAtomically(state, to: url)
        if notify {
            DarwinNotifier.post(SharedConstants.stateChangedNotification)
        }
    }

    public func readState() -> SharedVoiceState {
        guard let url = stateFile, let decoded: SharedVoiceState = read(from: url) else {
            return SharedVoiceState()
        }
        return decoded
    }

    // MARK: - Pending Insertion (Main App -> Keyboard)

    public func writePendingInsertion(_ item: PendingInsertion, notify: Bool = true) {
        guard let url = pendingFile else { return }
        writeAtomically(item, to: url)
        if notify {
            DarwinNotifier.post(SharedConstants.pendingInsertionNotification)
        }
    }

    public func readPendingInsertion() -> PendingInsertion? {
        guard let url = pendingFile else { return nil }
        return read(from: url)
    }

    /// Reads an unconsumed pending insertion and marks it consumed so it is inserted at most once automatically.
    public func consumePendingInsertion(maxAgeSeconds: TimeInterval = 300) -> PendingInsertion? {
        guard var item = readPendingInsertion(), !item.consumed else { return nil }
        guard Date().timeIntervalSince(item.createdAt) <= maxAgeSeconds else {
            item.consumed = true
            writePendingInsertion(item, notify: false)
            return nil
        }
        item.consumed = true
        writePendingInsertion(item, notify: false)
        return item
    }

    // MARK: - Command (Keyboard -> Main App)

    public func postCommand(_ action: KeyboardCommandAction, mode: OutputMode? = nil) {
        guard let url = commandFile else { return }
        let cmd = KeyboardCommand(action: action, mode: mode)
        writeAtomically(cmd, to: url)
        DarwinNotifier.post(SharedConstants.commandPostedNotification)
    }

    public func readCommand() -> KeyboardCommand? {
        guard let url = commandFile else { return nil }
        return read(from: url)
    }

    public func clearCommand() {
        guard let url = commandFile else { return }
        try? FileManager.default.removeItem(at: url)
    }

    // MARK: - Atomic JSON Helpers

    private func writeAtomically<T: Encodable>(_ value: T, to url: URL) {
        guard let dir = baseDirectory else { return }
        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let data = try encoder.encode(value)
            try data.write(to: url, options: .atomic)
        } catch {
            // Best-effort IPC; never crash extension or app.
        }
    }

    private func read<T: Decodable>(from url: URL) -> T? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? decoder.decode(T.self, from: data)
    }
}

/// Lightweight Darwin notification helper for cross-process wakeups between app and keyboard extension.
public final class DarwinNotifier: @unchecked Sendable {
    private let name: String
    private let handler: @Sendable () -> Void
    private var registered = false

    public init(name: String, handler: @escaping @Sendable () -> Void) {
        self.name = name
        self.handler = handler
        register()
    }

    deinit {
        unregister()
    }

    private func register() {
        guard !registered else { return }
        registered = true
        let center = CFNotificationCenterGetDarwinNotifyCenter()
        let observer = UnsafeMutableRawPointer(Unmanaged.passUnretained(self).toOpaque())
        CFNotificationCenterAddObserver(
            center,
            observer,
            { _, observer, _, _, _ in
                guard let observer else { return }
                let instance = Unmanaged<DarwinNotifier>.fromOpaque(observer).takeUnretainedValue()
                instance.handler()
            },
            name as CFString,
            nil,
            .deliverImmediately
        )
    }

    public func unregister() {
        guard registered else { return }
        registered = false
        let center = CFNotificationCenterGetDarwinNotifyCenter()
        let observer = UnsafeMutableRawPointer(Unmanaged.passUnretained(self).toOpaque())
        CFNotificationCenterRemoveObserver(center, observer, CFNotificationName(name as CFString), nil)
    }

    public static func post(_ name: String) {
        let center = CFNotificationCenterGetDarwinNotifyCenter()
        CFNotificationCenterPostNotification(center, CFNotificationName(name as CFString), nil, nil, true)
    }
}
