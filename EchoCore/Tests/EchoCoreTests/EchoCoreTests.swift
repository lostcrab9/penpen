import Foundation
import Testing
@testable import EchoCore

@Suite("EchoCore Unit Tests")
struct EchoCoreTests {
    @Test("Default LLM config targets DeepSeek with thinking disabled")
    func defaultLLMConfigIsDeepSeek() {
        let config = EchoConfig()
        #expect(config.asr.model == "qwen3-asr-flash-realtime")
        #expect(config.llm.baseUrl == "https://api.deepseek.com/v1")
        #expect(config.llm.model == "deepseek-chat")
        #expect(config.llm.apiKeyEnv == "DEEPSEEK_API_KEY")
        #expect(config.llm.disableThinking == true)
        #expect(config.llm.reasoningEffort == "none")

        let body = OpenAICompatiblePolisher.buildRequestBody(
            config: config.llm,
            vocab: Vocab(),
            rawTranscript: "测试一下口喷代码",
            activeApp: "微信"
        )
        #expect(body["model"] as? String == "deepseek-chat")
        #expect(body["reasoning_effort"] as? String == "none")
        let thinking = body["thinking"] as? [String: String]
        #expect(thinking?["type"] == "disabled")
    }

    @Test("Config redacts API keys before writing to disk")
    func configRedactsSecrets() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let file = dir.appendingPathComponent("config.json")

        var cfg = EchoConfig()
        cfg.asr.apiKey = "sk-dashscope-secret"
        cfg.llm.apiKey = "sk-deepseek-secret"
        try ConfigLoader.save(cfg.redactedForDisk(), to: file, persistKeychainSecrets: false)

        let rawJSON = try String(contentsOf: file, encoding: .utf8)
        #expect(!rawJSON.contains("sk-dashscope-secret"))
        #expect(!rawJSON.contains("sk-deepseek-secret"))
    }

    @Test("Vocab parses terms and mappings for ASR and LLM")
    func vocabParsing() {
        let vocab = Vocab.parse("""
        # comment
        喷喷
        Vibe Coding
        歪比巴卜 -> Vibe Coding
        断链 => 断链
        """)
        #expect(vocab.terms == ["喷喷", "Vibe Coding", "断链"])
        #expect(vocab.mappings.count == 2)
        #expect(vocab.asrCorpusText().contains("Vibe Coding"))
        #expect(vocab.llmPromptSection().contains("歪比巴卜 -> Vibe Coding"))
    }

    @Test("WAV writer produces valid 16kHz mono PCM readable back")
    func wavRoundTrip() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appendingPathComponent("sample.wav")

        let pcm = Data((0..<3200).map { UInt8($0 & 0xFF) })
        let writer = try WAVWriter(url: url)
        writer.append(pcm)
        try writer.close()

        let readBack = try AudioFormat.readPCM16(from: url)
        #expect(readBack == pcm)
    }

    @Test("Realtime ASR accumulator stitches VAD segments and partial text")
    func transcriptAccumulator() {
        var acc = TranscriptAccumulator()
        acc.apply(.partialText(text: "你好", stash: "世界"))
        #expect(acc.liveText == "你好世界")
        acc.apply(.completed(transcript: "你好世界。"))
        acc.apply(.partialText(text: "开始口喷代码", stash: ""))
        #expect(acc.liveText == "你好世界。开始口喷代码")
        acc.flushPartialAsSegment()
        #expect(acc.completedSegments == ["你好世界。", "开始口喷代码"])
    }

    @Test("SharedBridge round-trips state, commands, and one-shot pending insertions")
    func sharedBridgeIPC() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let bridge = SharedBridge(directory: dir)

        let state = SharedVoiceState(
            sessionID: "s1",
            phase: .recording,
            mode: .polish,
            liveText: "正在测试喷喷",
            statusMessage: "正在聆听…",
            audioLevel: 0.65
        )
        bridge.writeState(state, notify: false)
        let loadedState = bridge.readState()
        #expect(loadedState.phase == .recording)
        #expect(loadedState.liveText == "正在测试喷喷")
        #expect(loadedState.isActive())

        bridge.writePendingInsertion(PendingInsertion(text: "整理后的文本", rawText: "原文"), notify: false)
        let first = bridge.consumePendingInsertion()
        #expect(first?.text == "整理后的文本")
        let second = bridge.consumePendingInsertion()
        #expect(second == nil)
        // Re-reading still returns the latest item for manual "粘贴上次"
        #expect(bridge.readPendingInsertion()?.text == "整理后的文本")

        bridge.postCommand(.startRecording, mode: .translateToEnglish)
        let startCmd = bridge.readCommand()
        #expect(startCmd?.action == .startRecording)
        #expect(startCmd?.mode == .translateToEnglish)
        bridge.clearCommand()
        #expect(bridge.readCommand() == nil)

        let warmState = SharedVoiceState(
            phase: .idle,
            warmSessionActive: true,
            warmSessionRemainingSeconds: 600,
            updatedAt: Date()
        )
        #expect(warmState.isWarmSessionOnline())
        let staleWarmState = SharedVoiceState(
            phase: .idle,
            warmSessionActive: true,
            warmSessionRemainingSeconds: 600,
            updatedAt: Date().addingTimeInterval(-10)
        )
        #expect(!staleWarmState.isWarmSessionOnline())
    }

    @Test("HistoryStore commits and persists entries")
    func historyStoreRoundTrip() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let store = HistoryStore(
            fileURL: dir.appendingPathComponent("entries.jsonl"),
            recordingsDir: dir.appendingPathComponent("recordings", isDirectory: true)
        )

        let entry = HistoryEntry(rawText: "呃那个测试一下", polishedText: "测试一下", status: .completed)
        try store.upsert(entry)
        #expect(store.recent().first?.preferredText == "测试一下")
    }

    @Test("HistoryStore purgeAllRecordings removes legacy WAVs while preserving text history")
    func historyStorePurgesLegacyRecordings() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let recordingsDir = dir.appendingPathComponent("recordings", isDirectory: true)
        let pendingDir = recordingsDir.appendingPathComponent("pending", isDirectory: true)
        try FileManager.default.createDirectory(at: pendingDir, withIntermediateDirectories: true)

        let oldWav = recordingsDir.appendingPathComponent("old.wav")
        let pendingWav = pendingDir.appendingPathComponent("pending.wav")
        try Data("fake-wav".utf8).write(to: oldWav)
        try Data("fake-pending".utf8).write(to: pendingWav)

        let store = HistoryStore(
            fileURL: dir.appendingPathComponent("entries.jsonl"),
            recordingsDir: recordingsDir,
            keepRecordings: 0
        )
        let entry = HistoryEntry(rawText: "原始文本", polishedText: "润色文本", audioPath: oldWav.path, status: .completed)
        try store.upsert(entry)

        store.purgeAllRecordings()

        #expect(!FileManager.default.fileExists(atPath: oldWav.path))
        #expect(!FileManager.default.fileExists(atPath: pendingDir.path))
        #expect(store.recent().first?.rawText == "原始文本")
        #expect(store.recent().first?.preferredText == "润色文本")
    }

    @Test("KeyboardHeightSpec clamps range and SharedBridge persists keyboard preferences")
    func keyboardHeightPreferencesRoundTrip() throws {
        #expect(KeyboardHeightSpec.clamp(120) == KeyboardHeightSpec.minPortraitHeight)
        #expect(KeyboardHeightSpec.clamp(500) == KeyboardHeightSpec.maxPortraitHeight)
        #expect(KeyboardHeightSpec.clamp(284.4) == 284)

        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let bridge = SharedBridge(directory: dir)

        #expect(bridge.readKeyboardPreferences().portraitHeight == nil)
        bridge.writeKeyboardPreferences(KeyboardPreferences(portraitHeight: 302), notify: false)
        #expect(bridge.readKeyboardPreferences().portraitHeight == 302)
        bridge.writeKeyboardPreferences(KeyboardPreferences(portraitHeight: nil), notify: false)
        #expect(bridge.readKeyboardPreferences().portraitHeight == nil)
    }
}
