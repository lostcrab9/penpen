import EchoCore
import SwiftUI
import UIKit

// MARK: - 1. ASR Settings Subpage (Bottom Save & Real Connection Test)

struct ASRSettingsView: View {
    @EnvironmentObject private var controller: SessionController

    @State private var draftAPIKey = ""
    @State private var draftEndpoint = ""
    @State private var revealKey = false
    @State private var isTesting = false
    @State private var savedFlash = false
    @State private var testResult: ConnectionTestResult?

    private let defaultEndpoint = ASRConfig().endpoint

    private var hasUnsavedChanges: Bool {
        draftAPIKey != controller.config.asr.apiKey ||
            draftEndpoint != controller.config.asr.endpoint
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PenPenTheme.Spacing.lg) {
                PenPenSectionCard(
                    title: "阿里云百炼实时语音识别",
                    footer: "API Key 仅安全保存在本机 iOS Keychain 中，不写入明文配置文件，也无法被键盘扩展读取。"
                ) {
                    VStack(alignment: .leading, spacing: 0) {
                        // API Key Field
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("API Key（系统 Keychain）")
                                    .font(PenPenTheme.sectionTitle())
                                    .foregroundStyle(PenPenTheme.textPrimary)
                                Spacer()
                                if !draftAPIKey.isEmpty {
                                    Button(revealKey ? "隐藏" : "显示") {
                                        revealKey.toggle()
                                    }
                                    .font(.system(size: 12, weight: .heavy))
                                    .foregroundStyle(PenPenTheme.textPrimary)

                                    Button("清除") {
                                        draftAPIKey = ""
                                        testResult = nil
                                    }
                                    .font(.system(size: 12, weight: .heavy))
                                    .foregroundStyle(PenPenTheme.danger)
                                    .padding(.leading, 8)
                                }
                            }

                            Group {
                                if revealKey {
                                    TextField("sk-...", text: $draftAPIKey)
                                } else {
                                    SecureField("sk-...", text: $draftAPIKey)
                                }
                            }
                            .font(.system(size: 14.5, weight: .semibold, design: .monospaced))
                            .foregroundStyle(PenPenTheme.textPrimary)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .padding(.horizontal, 12)
                            .frame(height: 44)
                            .background(PenPenTheme.surface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .strokeBorder(PenPenTheme.ink, lineWidth: 1.4)
                            )
                        }
                        .padding(14)

                        PenPenDivider()
                            .padding(.leading, 14)

                        // Endpoint Field
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("WebSocket 端点地址")
                                    .font(PenPenTheme.sectionTitle())
                                    .foregroundStyle(PenPenTheme.textPrimary)
                                Spacer()
                                if draftEndpoint != defaultEndpoint {
                                    Button("恢复默认") {
                                        draftEndpoint = defaultEndpoint
                                        testResult = nil
                                    }
                                    .font(.system(size: 12, weight: .heavy))
                                    .foregroundStyle(PenPenTheme.primary)
                                }
                            }

                            TextField(defaultEndpoint, text: $draftEndpoint)
                                .font(.system(size: 13, weight: .semibold, design: .monospaced))
                                .foregroundStyle(PenPenTheme.textPrimary)
                                .keyboardType(.URL)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .padding(.horizontal, 12)
                                .frame(height: 44)
                                .background(PenPenTheme.surface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .strokeBorder(PenPenTheme.ink, lineWidth: 1.4)
                                )
                        }
                        .padding(14)
                    }
                }

                // Bottom Action Area: Chunky Neo-Brutalist Save + Test Connection
                VStack(spacing: 12) {
                    Button {
                        commitDraft()
                    } label: {
                        HStack(spacing: 7) {
                            Image(systemName: savedFlash && !hasUnsavedChanges ? "checkmark" : "square.and.arrow.down")
                                .font(.system(size: 15, weight: .black))
                            Text(savedFlash && !hasUnsavedChanges ? "已保存到 Keychain" : "保存配置")
                        }
                    }
                    .buttonStyle(
                        PenPenBrutalButtonStyle(
                            fill: (savedFlash && !hasUnsavedChanges) ? PenPenTheme.lime : PenPenTheme.primary,
                            foreground: (savedFlash && !hasUnsavedChanges) ? PenPenTheme.inkOnBright : PenPenTheme.onPrimary
                        )
                    )

                    Button {
                        Task { await saveAndTestASR() }
                    } label: {
                        HStack(spacing: 8) {
                            if isTesting {
                                ProgressView()
                                    .tint(PenPenTheme.inkOnBright)
                                    .scaleEffect(0.85)
                                Text("正在握手测试实时识别通道…")
                            } else {
                                Image(systemName: "bolt.horizontal.circle.fill")
                                    .font(.system(size: 16, weight: .bold))
                                Text(hasUnsavedChanges ? "保存并测试连接" : "测试连接")
                            }
                        }
                    }
                    .buttonStyle(
                        PenPenBrutalButtonStyle(
                            fill: PenPenTheme.yellow,
                            foreground: PenPenTheme.inkOnBright,
                            height: 48
                        )
                    )
                    .disabled(isTesting)

                    if let result = testResult {
                        ConnectionFeedbackBanner(result: result)
                            .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                }
                .animation(.easeInOut(duration: 0.2), value: testResult)
                .padding(.top, 2)
            }
            .padding(.horizontal, PenPenTheme.Spacing.lg)
            .padding(.top, PenPenTheme.Spacing.md)
            .padding(.bottom, PenPenTheme.Spacing.xxl)
        }
        .background(PenPenTheme.canvas.ignoresSafeArea())
        .navigationTitle("实时语音识别")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .onAppear {
            draftAPIKey = controller.config.asr.apiKey
            draftEndpoint = controller.config.asr.endpoint
        }
        .onChange(of: draftAPIKey) { _, _ in savedFlash = false }
        .onChange(of: draftEndpoint) { _, _ in savedFlash = false }
    }

    private func commitDraft() {
        controller.config.asr.apiKey = draftAPIKey.trimmingCharacters(in: .whitespacesAndNewlines)
        controller.config.asr.endpoint = draftEndpoint.trimmingCharacters(in: .whitespacesAndNewlines)
        draftAPIKey = controller.config.asr.apiKey
        draftEndpoint = controller.config.asr.endpoint
        controller.saveConfig()
        withAnimation(.easeInOut(duration: 0.2)) {
            savedFlash = true
        }
    }

    private func saveAndTestASR() async {
        commitDraft()
        isTesting = true
        testResult = nil
        let result = await ConnectionTester.testASR(config: controller.config.asr)
        isTesting = false
        withAnimation(.easeInOut(duration: 0.2)) {
            testResult = result
        }
    }
}

// MARK: - 2. LLM Polish Settings Subpage (Presets + Bottom Save & Connection Test)

private enum LLMProviderPreset: String, CaseIterable, Identifiable {
    case deepseek = "DeepSeek"
    case dashscope = "百炼 Qwen"
    case openai = "OpenAI"
    case custom = "自定义"

    var id: String { rawValue }

    var baseURL: String? {
        switch self {
        case .deepseek: return "https://api.deepseek.com/v1"
        case .dashscope: return "https://dashscope.aliyuncs.com/compatible-mode/v1"
        case .openai: return "https://api.openai.com/v1"
        case .custom: return nil
        }
    }

    var defaultModel: String? {
        switch self {
        case .deepseek: return "deepseek-chat"
        case .dashscope: return "qwen-plus"
        case .openai: return "gpt-4o-mini"
        case .custom: return nil
        }
    }

    static func infer(from baseURL: String) -> LLMProviderPreset {
        let lower = baseURL.lowercased()
        if lower.contains("deepseek.com") { return .deepseek }
        if lower.contains("dashscope") { return .dashscope }
        if lower.contains("openai.com") { return .openai }
        return .custom
    }
}

struct LLMSettingsView: View {
    @EnvironmentObject private var controller: SessionController

    @State private var draftEnabled = true
    @State private var draftAPIKey = ""
    @State private var draftBaseURL = ""
    @State private var draftModel = ""
    @State private var draftDisableThinking = true
    @State private var selectedPreset: LLMProviderPreset = .deepseek
    @State private var revealKey = false
    @State private var isTesting = false
    @State private var savedFlash = false
    @State private var testResult: ConnectionTestResult?

    private var hasUnsavedChanges: Bool {
        draftEnabled != controller.config.llm.enabled ||
            draftAPIKey != controller.config.llm.apiKey ||
            draftBaseURL != controller.config.llm.baseUrl ||
            draftModel != controller.config.llm.model ||
            draftDisableThinking != controller.config.llm.disableThinking
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PenPenTheme.Spacing.lg) {
                PenPenSectionCard(
                    footer: "开启后自动去口癖、理顺改口并补全标点；英文直译模式也依赖此接口。采用自备 Key（BYOK）直连，不经任何中转。"
                ) {
                    Toggle("启用 LLM 文本润色", isOn: $draftEnabled)
                        .font(.system(size: 15.5, weight: .heavy))
                        .foregroundStyle(PenPenTheme.textPrimary)
                        .tint(PenPenTheme.primary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .onChange(of: draftEnabled) { _, newValue in
                            controller.config.llm.enabled = newValue
                            controller.saveConfig()
                        }
                }

                PenPenSectionCard(title: "服务商预设模板") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(LLMProviderPreset.allCases) { preset in
                                let isSelected = selectedPreset == preset
                                Button {
                                    applyPreset(preset)
                                } label: {
                                    Text(preset.rawValue)
                                        .font(.system(size: 13, weight: .heavy))
                                        .padding(.horizontal, 13)
                                        .frame(height: 34)
                                        .foregroundStyle(isSelected ? PenPenTheme.inkOnBright : PenPenTheme.textPrimary)
                                        .brutalSurface(
                                            fill: isSelected ? PenPenTheme.lilac : PenPenTheme.surface,
                                            radius: 9,
                                            borderWidth: 1.5,
                                            shadowOffset: isSelected ? 2 : 0
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(12)
                    }
                }

                PenPenSectionCard(title: "模型接口配置") {
                    VStack(alignment: .leading, spacing: 0) {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("API Key（系统 Keychain）")
                                    .font(PenPenTheme.sectionTitle())
                                    .foregroundStyle(PenPenTheme.textPrimary)
                                Spacer()
                                if !draftAPIKey.isEmpty {
                                    Button(revealKey ? "隐藏" : "显示") {
                                        revealKey.toggle()
                                    }
                                    .font(.system(size: 12, weight: .heavy))
                                    .foregroundStyle(PenPenTheme.textPrimary)

                                    Button("清除") {
                                        draftAPIKey = ""
                                        testResult = nil
                                    }
                                    .font(.system(size: 12, weight: .heavy))
                                    .foregroundStyle(PenPenTheme.danger)
                                    .padding(.leading, 8)
                                }
                            }

                            Group {
                                if revealKey {
                                    TextField("sk-...", text: $draftAPIKey)
                                } else {
                                    SecureField("sk-...", text: $draftAPIKey)
                                }
                            }
                            .font(.system(size: 14.5, weight: .semibold, design: .monospaced))
                            .foregroundStyle(PenPenTheme.textPrimary)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .padding(.horizontal, 12)
                            .frame(height: 44)
                            .background(PenPenTheme.surface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .strokeBorder(PenPenTheme.ink, lineWidth: 1.4)
                            )
                        }
                        .padding(14)

                        PenPenDivider()
                            .padding(.leading, 14)

                        VStack(alignment: .leading, spacing: 8) {
                            Text("API Base URL")
                                .font(PenPenTheme.sectionTitle())
                                .foregroundStyle(PenPenTheme.textPrimary)

                            TextField("https://api.deepseek.com/v1", text: $draftBaseURL)
                                .font(.system(size: 13.5, weight: .semibold, design: .monospaced))
                                .foregroundStyle(PenPenTheme.textPrimary)
                                .keyboardType(.URL)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .padding(.horizontal, 12)
                                .frame(height: 44)
                                .background(PenPenTheme.surface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .strokeBorder(PenPenTheme.ink, lineWidth: 1.4)
                                )
                        }
                        .padding(14)

                        PenPenDivider()
                            .padding(.leading, 14)

                        VStack(alignment: .leading, spacing: 8) {
                            Text("模型名称")
                                .font(PenPenTheme.sectionTitle())
                                .foregroundStyle(PenPenTheme.textPrimary)

                            TextField("deepseek-chat", text: $draftModel)
                                .font(.system(size: 14, weight: .semibold, design: .monospaced))
                                .foregroundStyle(PenPenTheme.textPrimary)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .padding(.horizontal, 12)
                                .frame(height: 44)
                                .background(PenPenTheme.surface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .strokeBorder(PenPenTheme.ink, lineWidth: 1.4)
                                )
                        }
                        .padding(14)

                        PenPenDivider()
                            .padding(.leading, 14)

                        Toggle("关闭思考模式（提速，推荐）", isOn: $draftDisableThinking)
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(PenPenTheme.textPrimary)
                            .tint(PenPenTheme.primary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 12)
                    }
                }

                // Bottom Action Area: Chunky Neo-Brutalist Save + Test Connection
                VStack(spacing: 12) {
                    Button {
                        commitDraft()
                    } label: {
                        HStack(spacing: 7) {
                            Image(systemName: savedFlash && !hasUnsavedChanges ? "checkmark" : "square.and.arrow.down")
                                .font(.system(size: 15, weight: .black))
                            Text(savedFlash && !hasUnsavedChanges ? "已保存到 Keychain" : "保存配置")
                        }
                    }
                    .buttonStyle(
                        PenPenBrutalButtonStyle(
                            fill: (savedFlash && !hasUnsavedChanges) ? PenPenTheme.lime : PenPenTheme.primary,
                            foreground: (savedFlash && !hasUnsavedChanges) ? PenPenTheme.inkOnBright : PenPenTheme.onPrimary
                        )
                    )

                    Button {
                        Task { await saveAndTestLLM() }
                    } label: {
                        HStack(spacing: 8) {
                            if isTesting {
                                ProgressView()
                                    .tint(PenPenTheme.inkOnBright)
                                    .scaleEffect(0.85)
                                Text("正在发送探测请求…")
                            } else {
                                Image(systemName: "bolt.horizontal.circle.fill")
                                    .font(.system(size: 16, weight: .bold))
                                Text(hasUnsavedChanges ? "保存并测试连接" : "测试连接")
                            }
                        }
                    }
                    .buttonStyle(
                        PenPenBrutalButtonStyle(
                            fill: PenPenTheme.yellow,
                            foreground: PenPenTheme.inkOnBright,
                            height: 48
                        )
                    )
                    .disabled(isTesting)

                    if let result = testResult {
                        ConnectionFeedbackBanner(result: result)
                            .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                }
                .animation(.easeInOut(duration: 0.2), value: testResult)
                .padding(.top, 2)
            }
            .padding(.horizontal, PenPenTheme.Spacing.lg)
            .padding(.top, PenPenTheme.Spacing.md)
            .padding(.bottom, PenPenTheme.Spacing.xxl)
        }
        .background(PenPenTheme.canvas.ignoresSafeArea())
        .navigationTitle("AI 文本润色")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .onAppear {
            draftEnabled = controller.config.llm.enabled
            draftAPIKey = controller.config.llm.apiKey
            draftBaseURL = controller.config.llm.baseUrl
            draftModel = controller.config.llm.model
            draftDisableThinking = controller.config.llm.disableThinking
            selectedPreset = LLMProviderPreset.infer(from: draftBaseURL)
        }
        .onChange(of: draftAPIKey) { _, _ in savedFlash = false }
        .onChange(of: draftBaseURL) { _, newValue in
            savedFlash = false
            selectedPreset = LLMProviderPreset.infer(from: newValue)
        }
        .onChange(of: draftModel) { _, _ in savedFlash = false }
        .onChange(of: draftDisableThinking) { _, _ in savedFlash = false }
    }

    private func applyPreset(_ preset: LLMProviderPreset) {
        selectedPreset = preset
        if let url = preset.baseURL {
            draftBaseURL = url
        }
        if let model = preset.defaultModel {
            draftModel = model
        }
        if preset != .custom {
            draftDisableThinking = true
        }
        testResult = nil
        savedFlash = false
    }

    private func commitDraft() {
        controller.config.llm.enabled = draftEnabled
        controller.config.llm.apiKey = draftAPIKey.trimmingCharacters(in: .whitespacesAndNewlines)
        controller.config.llm.baseUrl = draftBaseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        controller.config.llm.model = draftModel.trimmingCharacters(in: .whitespacesAndNewlines)
        controller.config.llm.disableThinking = draftDisableThinking
        controller.config.llm.reasoningEffort = draftDisableThinking ? "none" : ""

        draftAPIKey = controller.config.llm.apiKey
        draftBaseURL = controller.config.llm.baseUrl
        draftModel = controller.config.llm.model
        controller.saveConfig()

        withAnimation(.easeInOut(duration: 0.2)) {
            savedFlash = true
        }
    }

    private func saveAndTestLLM() async {
        commitDraft()
        isTesting = true
        testResult = nil
        let result = await ConnectionTester.testLLM(config: controller.config.llm)
        isTesting = false
        withAnimation(.easeInOut(duration: 0.2)) {
            testResult = result
        }
    }
}

// MARK: - Shared Neo-Brutalist Connection Result Banner

private struct ConnectionFeedbackBanner: View {
    let result: ConnectionTestResult

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: result.success ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(result.success ? PenPenTheme.inkOnBright : PenPenTheme.onPrimary)
                .padding(.top, 1)

            Text(result.message)
                .font(.system(size: 13.5, weight: .bold))
                .foregroundStyle(result.success ? PenPenTheme.inkOnBright : PenPenTheme.onPrimary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)
        }
        .padding(13)
        .brutalSurface(
            fill: result.success ? PenPenTheme.lime : PenPenTheme.danger,
            radius: PenPenTheme.Radius.md,
            borderWidth: 1.8,
            shadowOffset: 3
        )
        .padding(.trailing, 3)
        .padding(.bottom, 3)
    }
}

// MARK: - 3. Keyboard Setup Guide Subpage

struct QuickSetupGuideView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PenPenTheme.Spacing.lg) {
                PenPenSectionCard(
                    title: "3 步开启「喷喷」纯语音键盘",
                    footer: "喷喷键盘采用纯 UIKit 实现且零联网，仅通过本机 App Group 接收主 App 润色后的文本并直接插入输入框。"
                ) {
                    VStack(spacing: 0) {
                        stepRow(
                            number: "01",
                            badgeFill: PenPenTheme.primary,
                            badgeText: PenPenTheme.onPrimary,
                            title: "添加喷喷键盘",
                            detail: "进入系统「设置 → 通用 → 键盘 → 键盘 → 添加新键盘」，选择「喷喷」。"
                        )
                        PenPenDivider().padding(.leading, 56)
                        stepRow(
                            number: "02",
                            badgeFill: PenPenTheme.yellow,
                            badgeText: PenPenTheme.inkOnBright,
                            title: "开启允许完全访问",
                            detail: "点开「喷喷」键盘并启用「允许完全访问」，用于与主 App 同步语音状态与自动上屏。"
                        )
                        PenPenDivider().padding(.leading, 56)
                        stepRow(
                            number: "03",
                            badgeFill: PenPenTheme.lime,
                            badgeText: PenPenTheme.inkOnBright,
                            title: "切到喷喷键盘，说完直接进输入框",
                            detail: "日常保持系统原生拼音/手写键盘；想口述时切到喷喷键盘，点大按钮原地开喷，说完自动润色上屏。若后台待机被系统暂停，点一次会自动唤醒。"
                        )
                    }
                }

                Button {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                } label: {
                    Label("前往系统设置", systemImage: "gear")
                }
                .buttonStyle(PenPenBrutalButtonStyle(fill: PenPenTheme.primary, foreground: PenPenTheme.onPrimary))
                .padding(.top, 4)
            }
            .padding(.horizontal, PenPenTheme.Spacing.lg)
            .padding(.top, PenPenTheme.Spacing.md)
            .padding(.bottom, PenPenTheme.Spacing.xxl)
        }
        .background(PenPenTheme.canvas.ignoresSafeArea())
        .navigationTitle("键盘启用引导")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
    }

    private func stepRow(number: String, badgeFill: Color, badgeText: Color, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(number)
                .font(PenPenTheme.monoBadge(12))
                .foregroundStyle(badgeText)
                .frame(width: 30, height: 30)
                .brutalSurface(fill: badgeFill, radius: 8, borderWidth: 1.4, shadowOffset: 1.8)
                .padding(.top, 1)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 15, weight: .heavy))
                    .foregroundStyle(PenPenTheme.textPrimary)
                Text(detail)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(PenPenTheme.textSecondary)
                    .lineSpacing(3.5)
            }

            Spacer(minLength: 0)
        }
        .padding(14)
    }
}

// MARK: - 4. About & Privacy Subpage

struct AboutPenPenView: View {
    var body: some View {
        ScrollView {
            VStack(spacing: PenPenTheme.Spacing.lg) {
                PenPenSectionCard {
                    VStack(spacing: 12) {
                        Image("AppIconPreview")
                            .resizable()
                            .scaledToFill()
                            .frame(width: 82, height: 82)
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                            .brutalSurface(fill: PenPenTheme.surfaceElevated, radius: 18, borderWidth: 2, shadowOffset: 4)
                            .rotationEffect(.degrees(-2))

                        VStack(spacing: 6) {
                            Text("喷喷")
                                .font(PenPenTheme.displayTitle(26))
                                .foregroundStyle(PenPenTheme.textPrimary)

                            PenPenStampBadge(text: "v0.1.0 · VOICE FIRST", fill: PenPenTheme.yellow)
                        }

                        Text("保留 iOS 原生打字与手写手感，用极简纯语音通道完成实时转写、去口癖润色与英文直译。无账号、无遥测、所有密钥与文本记录仅留存在本机。")
                            .font(PenPenTheme.excerpt())
                            .foregroundStyle(PenPenTheme.textSecondary)
                            .multilineTextAlignment(.center)
                            .lineSpacing(4)
                            .padding(.horizontal, 8)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 20)
                    .padding(.horizontal, 14)
                }

                PenPenSectionCard(title: "隐私与安全边界") {
                    VStack(spacing: 0) {
                        privacyItem(
                            icon: "key.fill",
                            badgeFill: PenPenTheme.yellow,
                            title: "Keychain 独立加密存储",
                            detail: "百炼与 LLM API Key 仅存放在主 App 的 iOS Keychain 中，绝不写入明文配置或日志。"
                        )
                        PenPenDivider().padding(.leading, 56)
                        privacyItem(
                            icon: "wifi.slash",
                            badgeFill: PenPenTheme.lime,
                            title: "键盘扩展零联网",
                            detail: "喷喷自定义键盘不发起任何网络请求，只通过本机 App Group 同步状态与待插入文本。"
                        )
                        PenPenDivider().padding(.leading, 56)
                        privacyItem(
                            icon: "externaldrive.badge.checkmark",
                            badgeFill: PenPenTheme.lilac,
                            title: "原文先落盘、不留录音文件",
                            detail: "不保存原始音频以节省空间；识别原文会先本地落盘，弱网或润色失败时可随时重试。"
                        )
                    }
                }

                PenPenSectionCard(title: "开源架构致谢") {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("robbin/echo")
                                .font(.system(size: 15.5, weight: .heavy))
                                .foregroundStyle(PenPenTheme.textPrimary)
                            Spacer()
                            PenPenStampBadge(text: "MIT License", fill: PenPenTheme.lime)
                        }
                        Text("核心实时 ASR、长稿分段润色与双层个人词表管线基于 robbin/echo 开源架构适配至 iOS。")
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(PenPenTheme.textSecondary)
                            .lineSpacing(3)
                    }
                    .padding(14)
                }
            }
            .padding(.horizontal, PenPenTheme.Spacing.lg)
            .padding(.top, PenPenTheme.Spacing.md)
            .padding(.bottom, PenPenTheme.Spacing.xxl)
        }
        .background(PenPenTheme.canvas.ignoresSafeArea())
        .navigationTitle("关于喷喷")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
    }

    private func privacyItem(icon: String, badgeFill: Color, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            PenPenSettingsIconBadge(
                systemName: icon,
                fill: badgeFill,
                iconColor: PenPenTheme.inkOnBright
            )
            .padding(.top, 1)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 15, weight: .heavy))
                    .foregroundStyle(PenPenTheme.textPrimary)
                Text(detail)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(PenPenTheme.textSecondary)
                    .lineSpacing(3)
            }

            Spacer(minLength: 0)
        }
        .padding(14)
    }
}

// MARK: - 5. Interactive Keyboard Height Adjuster (1:1 PenPen Keyboard Preview)

struct KeyboardHeightSettingsView: View {
    @EnvironmentObject private var controller: SessionController
    @Environment(\.dismiss) private var dismiss

    @State private var draftHeight: Double = 258
    @State private var dragBaseHeight: Double?
    @State private var isDragging = false
    @State private var lastBoundaryHit: String?

    private var defaultHeight: Double {
        let screenBounds = UIScreen.main.bounds
        let shortSide = min(screenBounds.width, screenBounds.height)
        let isPad = UIDevice.current.userInterfaceIdiom == .pad
        return KeyboardHeightSpec.defaultPortraitHeight(screenShortSide: Double(shortSide), isPad: isPad)
    }

    private var minHeight: Double { KeyboardHeightSpec.minPortraitHeight }
    private var maxHeight: Double { KeyboardHeightSpec.maxPortraitHeight }

    private var isDefaultHeight: Bool {
        abs(draftHeight - defaultHeight) < 0.5
    }

    private var heightDeltaText: String {
        let rounded = Int(draftHeight.rounded())
        let def = Int(defaultHeight.rounded())
        if rounded <= Int(minHeight) {
            return "已达最低"
        }
        if rounded >= Int(maxHeight) {
            return "已达最高"
        }
        let delta = rounded - def
        if delta == 0 {
            return "机型默认"
        }
        return delta > 0 ? "+\(delta) pt" : "\(delta) pt"
    }

    private var heightDeltaBadgeFill: Color {
        let rounded = Int(draftHeight.rounded())
        if rounded <= Int(minHeight) || rounded >= Int(maxHeight) {
            return PenPenTheme.yellow
        }
        return isDefaultHeight ? PenPenTheme.surface : PenPenTheme.lime
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            PenPenTheme.canvas
                .ignoresSafeArea()

            VStack(spacing: 0) {
                // Top Control & Live Metric Area
                VStack(spacing: 14) {
                    VStack(spacing: 6) {
                        Text("键盘高度调节")
                            .font(PenPenTheme.displayTitle(24))
                            .foregroundStyle(PenPenTheme.textPrimary)

                        Text("上下拖动下方手柄，按钮高度会实时跟随变化")
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(PenPenTheme.textSecondary)
                    }
                    .padding(.top, 18)

                    // Live Height Readout Card
                    VStack(spacing: 10) {
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Text("\(Int(draftHeight.rounded()))")
                                .font(.system(size: 40, weight: .black, design: .monospaced))
                                .foregroundStyle(PenPenTheme.textPrimary)
                                .contentTransition(.numericText())

                            Text("pt")
                                .font(.system(size: 16, weight: .black, design: .monospaced))
                                .foregroundStyle(PenPenTheme.textSecondary)

                            Spacer()

                            PenPenStampBadge(
                                text: heightDeltaText,
                                fill: heightDeltaBadgeFill,
                                textColor: PenPenTheme.inkOnBright
                            )
                        }

                        // Visual Range Indicator
                        GeometryReader { geo in
                            let progress = CGFloat((draftHeight - minHeight) / max(1, maxHeight - minHeight))
                            let defaultProgress = CGFloat((defaultHeight - minHeight) / max(1, maxHeight - minHeight))
                            ZStack(alignment: .leading) {
                                Capsule()
                                    .fill(PenPenTheme.surface)
                                    .frame(height: 8)
                                    .overlay(Capsule().strokeBorder(PenPenTheme.ink, lineWidth: 1.2))

                                Capsule()
                                    .fill(isDragging ? PenPenTheme.primary : PenPenTheme.lime)
                                    .frame(width: max(8, geo.size.width * progress), height: 8)
                                    .overlay(Capsule().strokeBorder(PenPenTheme.ink, lineWidth: 1.2))

                                // Default marker tick
                                Rectangle()
                                    .fill(PenPenTheme.ink)
                                    .frame(width: 2, height: 14)
                                    .offset(x: max(0, geo.size.width * defaultProgress - 1))
                            }
                        }
                        .frame(height: 14)

                        HStack {
                            Text("最低 \(Int(minHeight)) pt")
                                .font(PenPenTheme.monoBadge(11))
                                .foregroundStyle(PenPenTheme.textSecondary)
                            Spacer()
                            Text("最高 \(Int(maxHeight)) pt")
                                .font(PenPenTheme.monoBadge(11))
                                .foregroundStyle(PenPenTheme.textSecondary)
                        }
                    }
                    .padding(16)
                    .brutalSurface(
                        fill: PenPenTheme.surfaceElevated,
                        radius: PenPenTheme.Radius.lg,
                        borderWidth: PenPenTheme.Stroke.regular,
                        shadowOffset: 3.5
                    )
                    .padding(.horizontal, PenPenTheme.Spacing.lg)

                    // Three Primary Controls: Reset / Cancel / Confirm
                    HStack(spacing: 14) {
                        heightActionButton(
                            title: "重置",
                            icon: "arrow.counterclockwise",
                            fill: PenPenTheme.surfaceElevated,
                            foreground: PenPenTheme.textPrimary
                        ) {
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.82)) {
                                draftHeight = defaultHeight
                            }
                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        }

                        heightActionButton(
                            title: "取消",
                            icon: "xmark",
                            fill: PenPenTheme.surface,
                            foreground: PenPenTheme.textPrimary
                        ) {
                            dismiss()
                        }

                        heightActionButton(
                            title: "确定",
                            icon: "checkmark",
                            fill: PenPenTheme.primary,
                            foreground: PenPenTheme.onPrimary
                        ) {
                            let valueToSave: Double? = isDefaultHeight ? nil : draftHeight
                            controller.updateKeyboardPortraitHeight(valueToSave)
                            dismiss()
                        }
                    }
                    .padding(.horizontal, PenPenTheme.Spacing.lg)
                }

                Spacer(minLength: 8)

                // Draggable Top Handle directly above the live keyboard preview
                dragHandleBar
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0, coordinateSpace: .global)
                            .onChanged { value in
                                if dragBaseHeight == nil {
                                    dragBaseHeight = draftHeight
                                    isDragging = true
                                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                }
                                let raw = (dragBaseHeight ?? draftHeight) - Double(value.translation.height)
                                let clamped = KeyboardHeightSpec.clamp(raw)
                                if clamped != draftHeight {
                                    if clamped == minHeight && lastBoundaryHit != "min" {
                                        lastBoundaryHit = "min"
                                        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                                    } else if clamped == maxHeight && lastBoundaryHit != "max" {
                                        lastBoundaryHit = "max"
                                        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                                    } else if clamped > minHeight && clamped < maxHeight {
                                        if abs(clamped - defaultHeight) < 0.5 && lastBoundaryHit != "default" {
                                            lastBoundaryHit = "default"
                                            UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                                        } else if abs(clamped - defaultHeight) >= 2 {
                                            lastBoundaryHit = nil
                                        }
                                    }
                                    draftHeight = clamped
                                }
                            }
                            .onEnded { _ in
                                dragBaseHeight = nil
                                isDragging = false
                                lastBoundaryHit = nil
                            }
                    )

                // 1:1 Native-Height PenPen Keyboard Live Preview + Simulated System Globe Bar
                VStack(spacing: 0) {
                    PenPenKeyboardLivePreview(height: CGFloat(draftHeight))

                    // Simulated iOS system bottom bar (globe & dictation strip below third-party keyboards on Face ID iPhones)
                    if UIDevice.current.userInterfaceIdiom == .phone {
                        HStack {
                            Image(systemName: "globe")
                                .font(.system(size: 21, weight: .regular))
                                .foregroundStyle(PenPenTheme.textSecondary.opacity(0.6))
                                .padding(.leading, 26)
                            Spacer()
                            Image(systemName: "mic")
                                .font(.system(size: 20, weight: .regular))
                                .foregroundStyle(PenPenTheme.textSecondary.opacity(0.6))
                                .padding(.trailing, 26)
                        }
                        .frame(height: 44)
                        .padding(.bottom, bottomSafeAreaInset)
                    } else {
                        Color.clear.frame(height: bottomSafeAreaInset)
                    }
                }
                .background(
                    Color(uiColor: .systemGray5)
                        .overlay(
                            Rectangle()
                                .fill(PenPenTheme.ink.opacity(0.12))
                                .frame(height: 1),
                            alignment: .top
                        )
                )
            }
            .ignoresSafeArea(edges: .bottom)
        }
        .onAppear {
            if let saved = controller.config.keyboardPortraitHeight {
                draftHeight = KeyboardHeightSpec.clamp(saved)
            } else {
                draftHeight = defaultHeight
            }
        }
    }

    private var dragHandleBar: some View {
        let barColor = isDragging ? PenPenTheme.inkOnBright : PenPenTheme.textPrimary
        return VStack(spacing: 4) {
            VStack(spacing: 3.5) {
                Capsule()
                    .fill(barColor)
                    .frame(width: 28, height: 2.6)
                Capsule()
                    .fill(barColor)
                    .frame(width: 28, height: 2.6)
                Capsule()
                    .fill(barColor)
                    .frame(width: 28, height: 2.6)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 8)
            .brutalSurface(
                fill: isDragging ? PenPenTheme.yellow : PenPenTheme.surfaceElevated,
                radius: 12,
                borderWidth: 1.8,
                shadowOffset: isDragging ? 1.5 : 2.5
            )
            .scaleEffect(isDragging ? 1.04 : 1.0)
            .animation(.spring(response: 0.2, dampingFraction: 0.78), value: isDragging)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 46)
        .padding(.bottom, 6)
    }

    private func heightActionButton(
        title: String,
        icon: String,
        fill: Color,
        foreground: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .black))
                Text(title)
                    .font(.system(size: 13, weight: .heavy))
            }
            .foregroundStyle(foreground)
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .brutalSurface(fill: fill, radius: 13, borderWidth: 1.8, shadowOffset: 2.8)
        }
        .buttonStyle(PenPenSpringPressStyle(pressOffset: 1.8))
    }

    private var bottomSafeAreaInset: CGFloat {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let inset = scenes.first?.windows.first(where: \.isKeyWindow)?.safeAreaInsets.bottom ?? 0
        return max(inset, 12)
    }
}

/// 1:1 SwiftUI replica of PenPen's own `VoiceKeyboardView` for live height preview.
private struct PenPenKeyboardLivePreview: View {
    let height: CGFloat

    private var isLowPortrait: Bool {
        height < 228
    }

    private var barHeight: CGFloat { isLowPortrait ? 42 : 44 }
    private var topGap: CGFloat { isLowPortrait ? 10 : 13 }
    private var bottomGap: CGFloat { isLowPortrait ? 11 : 14 }
    private var primaryIconSize: CGFloat { isLowPortrait ? 25 : 30 }
    private var primaryFontSize: CGFloat { isLowPortrait ? 14.5 : 15.5 }

    var body: some View {
        VStack(spacing: 0) {
            // Top Status Bar (matches bottom row height, borderless right icons)
            HStack(spacing: 9) {
                Circle()
                    .fill(PenPenTheme.lime)
                    .frame(width: 9, height: 9)
                    .overlay(Circle().strokeBorder(PenPenTheme.ink, lineWidth: 1.2))

                Text("喷喷已就绪")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(PenPenTheme.textPrimary)
                    .lineLimit(1)

                Spacer(minLength: 8)

                HStack(spacing: 4) {
                    previewTopIcon("gearshape.fill")
                    previewTopIcon("chevron.down")
                }
            }
            .padding(.leading, 12)
            .padding(.trailing, 6)
            .frame(height: barHeight)
            .brutalSurface(
                fill: PenPenTheme.surfaceElevated,
                radius: 10,
                borderWidth: 1.6,
                shadowOffset: 2.5
            )
            .padding(.top, 6)
            .padding(.leading, 10)
            .padding(.trailing, 12.5)

            Spacer().frame(height: topGap)

            // Middle Voice Action Row (stretches dynamically with keyboard height)
            VStack(spacing: isLowPortrait ? 4 : 6) {
                Image(systemName: "mic.fill")
                    .font(.system(size: primaryIconSize, weight: .black))
                Text("原地开喷")
                    .font(.system(size: primaryFontSize, weight: .heavy))
            }
            .foregroundStyle(PenPenTheme.onPrimary)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .brutalSurface(fill: PenPenTheme.primary, radius: 18, borderWidth: 2.2, shadowOffset: 3.5)
            .padding(.leading, 10)
            .padding(.trailing, 13.5)

            Spacer().frame(height: bottomGap)

            // Bottom Utility Row: EN, @, 换行, 撤回, 删除
            HStack(spacing: 8) {
                previewBottomKey(title: "EN", icon: nil, width: 50, isMono: true)
                previewBottomKey(title: "@", icon: nil, width: 50, fontSize: 18)
                previewBottomKey(title: "换行", icon: nil, width: nil, fontSize: 16.5)
                previewBottomKey(title: nil, icon: "arrow.uturn.backward", width: 50, dimmed: true)
                previewBottomKey(title: nil, icon: "delete.left.fill", width: 50, fill: PenPenTheme.surface)
            }
            .frame(height: barHeight)
            .padding(.leading, 10)
            .padding(.trailing, 12.5)
            .padding(.bottom, 8)
        }
        .frame(height: height)
        .allowsHitTesting(false)
    }

    private func previewTopIcon(_ systemName: String) -> some View {
        Image(systemName: systemName)
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(PenPenTheme.textPrimary)
            .frame(width: 32, height: 32)
    }

    private func previewBottomKey(
        title: String?,
        icon: String?,
        width: CGFloat?,
        fontSize: CGFloat = 15,
        isMono: Bool = false,
        dimmed: Bool = false,
        fill: Color = PenPenTheme.surfaceElevated
    ) -> some View {
        Group {
            if let title {
                Text(title)
                    .font(isMono ? .system(size: fontSize, weight: .black, design: .monospaced) : .system(size: fontSize, weight: .heavy))
            } else if let icon {
                Image(systemName: icon)
                    .font(.system(size: 17, weight: .bold))
            }
        }
        .foregroundStyle(PenPenTheme.textPrimary)
        .frame(maxWidth: width == nil ? .infinity : width, maxHeight: .infinity)
        .brutalSurface(fill: fill, radius: 10, borderWidth: 1.6, shadowOffset: 2.2)
        .opacity(dimmed ? 0.45 : 1.0)
    }
}
