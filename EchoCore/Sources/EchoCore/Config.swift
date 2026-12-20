import Foundation

public enum OutputMode: String, Codable, Equatable, Sendable {
    case polish = "polish"
    case translateToEnglish = "translate_to_english"
}

public struct ASRConfig: Codable, Equatable, Sendable {
    public var provider: String
    public var endpoint: String
    public var model: String
    public var apiKey: String
    public var apiKeyEnv: String
    public var vadThreshold: Double
    public var vadSilenceMs: Int

    public init(
        provider: String = "dashscope-realtime",
        endpoint: String = "wss://dashscope.aliyuncs.com/api-ws/v1/realtime?model=qwen3-asr-flash-realtime",
        model: String = "qwen3-asr-flash-realtime",
        apiKey: String = "",
        apiKeyEnv: String = "DASHSCOPE_API_KEY",
        vadThreshold: Double = 0.2,
        vadSilenceMs: Int = 800
    ) {
        self.provider = provider
        self.endpoint = endpoint
        self.model = model
        self.apiKey = apiKey
        self.apiKeyEnv = apiKeyEnv
        self.vadThreshold = vadThreshold
        self.vadSilenceMs = vadSilenceMs
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = ASRConfig()
        provider = try c.decodeIfPresent(String.self, forKey: .provider) ?? defaults.provider
        endpoint = try c.decodeIfPresent(String.self, forKey: .endpoint) ?? defaults.endpoint
        model = try c.decodeIfPresent(String.self, forKey: .model) ?? defaults.model
        apiKey = try c.decodeIfPresent(String.self, forKey: .apiKey) ?? defaults.apiKey
        apiKeyEnv = try c.decodeIfPresent(String.self, forKey: .apiKeyEnv) ?? defaults.apiKeyEnv
        vadThreshold = try c.decodeIfPresent(Double.self, forKey: .vadThreshold) ?? defaults.vadThreshold
        vadSilenceMs = try c.decodeIfPresent(Int.self, forKey: .vadSilenceMs) ?? defaults.vadSilenceMs
    }

    public func resolvedAPIKey(environment: [String: String] = ProcessInfo.processInfo.environment) -> String {
        let trimmed = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { return trimmed }
        return (environment[apiKeyEnv] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

public struct LLMConfig: Codable, Equatable, Sendable {
    public var enabled: Bool
    public var baseUrl: String
    public var model: String
    public var apiKey: String
    public var apiKeyEnv: String
    public var disableThinking: Bool
    public var reasoningEffort: String
    public var temperature: Double
    public var timeoutSeconds: Double
    public var minCharsToPolish: Int
    public var chunkPolishThresholdChars: Int
    public var chunkTargetChars: Int
    public var maxConcurrentChunks: Int

    public init(
        enabled: Bool = true,
        baseUrl: String = "https://api.deepseek.com/v1",
        model: String = "deepseek-chat",
        apiKey: String = "",
        apiKeyEnv: String = "DEEPSEEK_API_KEY",
        disableThinking: Bool = true,
        reasoningEffort: String? = nil,
        temperature: Double = 0.1,
        timeoutSeconds: Double = 120,
        minCharsToPolish: Int = 4,
        chunkPolishThresholdChars: Int = 1800,
        chunkTargetChars: Int = 850,
        maxConcurrentChunks: Int = 3
    ) {
        self.enabled = enabled
        self.baseUrl = baseUrl
        self.model = model
        self.apiKey = apiKey
        self.apiKeyEnv = apiKeyEnv
        self.disableThinking = disableThinking
        self.reasoningEffort = reasoningEffort ?? (disableThinking ? "none" : "")
        self.temperature = temperature
        self.timeoutSeconds = timeoutSeconds
        self.minCharsToPolish = minCharsToPolish
        self.chunkPolishThresholdChars = chunkPolishThresholdChars
        self.chunkTargetChars = chunkTargetChars
        self.maxConcurrentChunks = maxConcurrentChunks
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = LLMConfig()
        self.enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? defaults.enabled
        self.baseUrl = try c.decodeIfPresent(String.self, forKey: .baseUrl) ?? defaults.baseUrl
        self.model = try c.decodeIfPresent(String.self, forKey: .model) ?? defaults.model
        self.apiKey = try c.decodeIfPresent(String.self, forKey: .apiKey) ?? defaults.apiKey
        self.apiKeyEnv = try c.decodeIfPresent(String.self, forKey: .apiKeyEnv) ?? defaults.apiKeyEnv
        self.disableThinking = try c.decodeIfPresent(Bool.self, forKey: .disableThinking) ?? defaults.disableThinking
        if let explicitEffort = try c.decodeIfPresent(String.self, forKey: .reasoningEffort) {
            self.reasoningEffort = explicitEffort
        } else {
            self.reasoningEffort = self.disableThinking ? "none" : ""
        }
        self.temperature = try c.decodeIfPresent(Double.self, forKey: .temperature) ?? defaults.temperature
        self.timeoutSeconds = try c.decodeIfPresent(Double.self, forKey: .timeoutSeconds) ?? defaults.timeoutSeconds
        self.minCharsToPolish = try c.decodeIfPresent(Int.self, forKey: .minCharsToPolish) ?? defaults.minCharsToPolish
        self.chunkPolishThresholdChars = try c.decodeIfPresent(Int.self, forKey: .chunkPolishThresholdChars) ?? defaults.chunkPolishThresholdChars
        self.chunkTargetChars = try c.decodeIfPresent(Int.self, forKey: .chunkTargetChars) ?? defaults.chunkTargetChars
        self.maxConcurrentChunks = try c.decodeIfPresent(Int.self, forKey: .maxConcurrentChunks) ?? defaults.maxConcurrentChunks
    }

    public func resolvedAPIKey(environment: [String: String] = ProcessInfo.processInfo.environment) -> String {
        let trimmed = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { return trimmed }
        return (environment[apiKeyEnv] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

public struct EchoConfig: Codable, Equatable, Sendable {
    public var asr: ASRConfig
    public var llm: LLMConfig
    public var vocabPath: String
    public var historyLimit: Int
    public var keepAudioRecordings: Int
    public var fallbackToRawOnPolishError: Bool
    public var autoCopyToClipboard: Bool
    public var interactionSounds: Bool
    public var warmSessionEnabled: Bool
    public var warmSessionIdleMinutes: Int
    public var keyboardPortraitHeight: Double?

    private enum CodingKeys: String, CodingKey {
        case asr, llm, vocabPath, historyLimit, keepAudioRecordings
        case fallbackToRawOnPolishError, autoCopyToClipboard, interactionSounds
        case warmSessionEnabled, warmSessionIdleMinutes, keyboardPortraitHeight
    }

    public init(
        asr: ASRConfig = ASRConfig(),
        llm: LLMConfig = LLMConfig(),
        vocabPath: String = "",
        historyLimit: Int = 1000,
        keepAudioRecordings: Int = 0,
        fallbackToRawOnPolishError: Bool = true,
        autoCopyToClipboard: Bool = true,
        interactionSounds: Bool = true,
        warmSessionEnabled: Bool = false,
        warmSessionIdleMinutes: Int = 10,
        keyboardPortraitHeight: Double? = nil
    ) {
        self.asr = asr
        self.llm = llm
        self.vocabPath = vocabPath
        self.historyLimit = historyLimit
        self.keepAudioRecordings = keepAudioRecordings
        self.fallbackToRawOnPolishError = fallbackToRawOnPolishError
        self.autoCopyToClipboard = autoCopyToClipboard
        self.interactionSounds = interactionSounds
        self.warmSessionEnabled = warmSessionEnabled
        self.warmSessionIdleMinutes = warmSessionIdleMinutes
        self.keyboardPortraitHeight = keyboardPortraitHeight
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = EchoConfig()
        self.asr = try c.decodeIfPresent(ASRConfig.self, forKey: .asr) ?? defaults.asr
        self.llm = try c.decodeIfPresent(LLMConfig.self, forKey: .llm) ?? defaults.llm
        self.vocabPath = try c.decodeIfPresent(String.self, forKey: .vocabPath) ?? defaults.vocabPath
        self.historyLimit = try c.decodeIfPresent(Int.self, forKey: .historyLimit) ?? defaults.historyLimit
        self.keepAudioRecordings = try c.decodeIfPresent(Int.self, forKey: .keepAudioRecordings) ?? defaults.keepAudioRecordings
        self.fallbackToRawOnPolishError = try c.decodeIfPresent(Bool.self, forKey: .fallbackToRawOnPolishError) ?? defaults.fallbackToRawOnPolishError
        self.autoCopyToClipboard = try c.decodeIfPresent(Bool.self, forKey: .autoCopyToClipboard) ?? defaults.autoCopyToClipboard
        self.interactionSounds = try c.decodeIfPresent(Bool.self, forKey: .interactionSounds) ?? defaults.interactionSounds
        self.warmSessionEnabled = try c.decodeIfPresent(Bool.self, forKey: .warmSessionEnabled) ?? defaults.warmSessionEnabled
        self.warmSessionIdleMinutes = try c.decodeIfPresent(Int.self, forKey: .warmSessionIdleMinutes) ?? defaults.warmSessionIdleMinutes
        self.keyboardPortraitHeight = try c.decodeIfPresent(Double.self, forKey: .keyboardPortraitHeight)
    }

    public var resolvedVocabURL: URL {
        if vocabPath.isEmpty {
            return EchoPaths.defaultVocabFile
        }
        return EchoPaths.expandTilde(vocabPath)
    }

    /// Returns a copy with API keys stripped so disk JSON never holds plaintext secrets.
    public func redactedForDisk() -> EchoConfig {
        var copy = self
        copy.asr.apiKey = ""
        copy.llm.apiKey = ""
        return copy
    }
}

public enum EchoPaths {
    fileprivate static var configDirectoryOverride: String? {
        let path = (ProcessInfo.processInfo.environment["ECHO_CONFIG_DIR"] ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return path.isEmpty ? nil : path
    }

    public static var configDirectory: URL {
        if let override = configDirectoryOverride {
            return expandTilde(override)
        }
        let fm = FileManager.default
        if let appSupport = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first {
            return appSupport.appendingPathComponent("PenPen", isDirectory: true)
        }
        return URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
            .appendingPathComponent("PenPen", isDirectory: true)
    }

    public static var configFile: URL {
        configDirectory.appendingPathComponent("config.json", isDirectory: false)
    }

    public static var defaultVocabFile: URL {
        configDirectory.appendingPathComponent("vocab.txt", isDirectory: false)
    }

    public static var historyDirectory: URL {
        configDirectory.appendingPathComponent("history", isDirectory: true)
    }

    public static var historyFile: URL {
        historyDirectory.appendingPathComponent("entries.jsonl", isDirectory: false)
    }

    public static var recordingsDirectory: URL {
        configDirectory.appendingPathComponent("recordings", isDirectory: true)
    }

    public static func expandTilde(_ path: String) -> URL {
        let expanded = NSString(string: path).expandingTildeInPath
        return URL(fileURLWithPath: expanded)
    }

    public static func ensureDirectories() throws {
        let fm = FileManager.default
        for dir in [configDirectory, historyDirectory, recordingsDirectory] {
            try fm.createDirectory(at: dir, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        }
    }
}

public enum ConfigLoader {
    public static func readIfPresent(from url: URL = EchoPaths.configFile) throws -> EchoConfig? {
        do {
            return try JSONDecoder().decode(EchoConfig.self, from: Data(contentsOf: url))
        } catch CocoaError.fileReadNoSuchFile {
            return nil
        }
    }

    public static func load(from url: URL = EchoPaths.configFile, loadKeychainSecrets: Bool = true) throws -> EchoConfig {
        let fm = FileManager.default
        if url == EchoPaths.configFile {
            try EchoPaths.ensureDirectories()
        } else {
            try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        }
        var config: EchoConfig
        if let existing = try readIfPresent(from: url) {
            config = existing
        } else {
            config = EchoConfig()
            try save(config, to: url, persistKeychainSecrets: false)
        }
        if loadKeychainSecrets {
            if let asrKey = KeychainStore.read(account: .asrAPIKey), !asrKey.isEmpty {
                config.asr.apiKey = asrKey
            }
            if let llmKey = KeychainStore.read(account: .llmAPIKey), !llmKey.isEmpty {
                config.llm.apiKey = llmKey
            }
        }
        return config
    }

    public static func save(
        _ config: EchoConfig,
        to url: URL = EchoPaths.configFile,
        persistKeychainSecrets: Bool = true
    ) throws {
        let fm = FileManager.default
        let parent = url.deletingLastPathComponent()
        if !fm.fileExists(atPath: parent.path) {
            try fm.createDirectory(at: parent, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        }

        if persistKeychainSecrets {
            try KeychainStore.write(config.asr.apiKey, account: .asrAPIKey)
            try KeychainStore.write(config.llm.apiKey, account: .llmAPIKey)
        }

        let toPersist = persistKeychainSecrets ? config.redactedForDisk() : config
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        var data = try encoder.encode(toPersist)
        data.append(0x0A)
        try data.write(to: url, options: .atomic)
        try? fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }
}
