import EchoCore
import SwiftUI

/// Neo-Brutalist Settings Hub inspired by Figma Config:
/// vivid color-sticker row badges, crisp ink borders & hard shadows, instant auto-save toggles,
/// and dedicated subpages for API setup with bottom Save & Connection Test actions.
struct SettingsView: View {
    @EnvironmentObject private var controller: SessionController
    @State private var debugRoute: String?
    @State private var showKeyboardHeightSheet = false

    var body: some View {
        VStack(spacing: 0) {
            PenPenPageHeader {
                HStack(spacing: 9) {
                    Text("设置")
                        .font(PenPenTheme.displayTitle(28))
                        .foregroundStyle(PenPenTheme.textPrimary)

                    PenPenStampBadge(
                        text: "CONFIG",
                        fill: PenPenTheme.yellow,
                        textColor: PenPenTheme.inkOnBright
                    )
                    .rotationEffect(.degrees(-2))
                }
            } trailing: {
                EmptyView()
            }

            PenPenDivider(bold: true)

            ScrollView {
                VStack(alignment: .leading, spacing: PenPenTheme.Spacing.lg) {
                    // Group 1: Voice & AI Model Services
                    PenPenSectionCard(title: "语音与模型服务") {
                        VStack(spacing: 0) {
                            NavigationLink {
                                ASRSettingsView()
                            } label: {
                                settingsNavRow(
                                    icon: "waveform.badge.mic",
                                    badgeFill: PenPenTheme.primary,
                                    badgeIconColor: PenPenTheme.onPrimary,
                                    title: "语音识别（百炼 ASR）",
                                    statusBadge: asrStatusBadge
                                )
                            }
                            .buttonStyle(.plain)

                            PenPenDivider()
                                .padding(.leading, 56)

                            NavigationLink {
                                LLMSettingsView()
                            } label: {
                                settingsNavRow(
                                    icon: "sparkles",
                                    badgeFill: PenPenTheme.lilac,
                                    badgeIconColor: PenPenTheme.inkOnBright,
                                    title: "AI 文本润色（LLM）",
                                    statusBadge: llmStatusBadge
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    // Group 2: Keyboard Setup & Height
                    PenPenSectionCard(title: "喷喷语音键盘") {
                        VStack(spacing: 0) {
                            NavigationLink {
                                QuickSetupGuideView()
                            } label: {
                                settingsNavRow(
                                    icon: "keyboard",
                                    badgeFill: PenPenTheme.yellow,
                                    badgeIconColor: PenPenTheme.inkOnBright,
                                    title: "键盘启用引导",
                                    statusBadge: ("3 步开启", PenPenTheme.surface, PenPenTheme.textPrimary)
                                )
                            }
                            .buttonStyle(.plain)

                            PenPenDivider()
                                .padding(.leading, 56)

                            Button {
                                showKeyboardHeightSheet = true
                            } label: {
                                settingsNavRow(
                                    icon: "arrow.up.and.down",
                                    badgeFill: PenPenTheme.lime,
                                    badgeIconColor: PenPenTheme.inkOnBright,
                                    title: "键盘高度调节",
                                    statusBadge: keyboardHeightStatusBadge
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    // Group 3: Dictation Preferences (instant auto-save)
                    PenPenSectionCard(
                        title: "录音与输出偏好",
                        footer: "以上开关即时生效并自动保存，无需手动点击保存。"
                    ) {
                        VStack(spacing: 0) {
                            settingsToggleRow(
                                icon: "doc.on.clipboard",
                                badgeFill: PenPenTheme.lime,
                                badgeIconColor: PenPenTheme.inkOnBright,
                                title: "录音完成后自动复制",
                                isOn: Binding(
                                    get: { controller.config.autoCopyToClipboard },
                                    set: {
                                        controller.config.autoCopyToClipboard = $0
                                        controller.saveConfig()
                                    }
                                )
                            )

                            PenPenDivider()
                                .padding(.leading, 56)

                            settingsToggleRow(
                                icon: "arrow.uturn.backward.circle",
                                badgeFill: PenPenTheme.yellow,
                                badgeIconColor: PenPenTheme.inkOnBright,
                                title: "润色失败时回退原文",
                                isOn: Binding(
                                    get: { controller.config.fallbackToRawOnPolishError },
                                    set: {
                                        controller.config.fallbackToRawOnPolishError = $0
                                        controller.saveConfig()
                                    }
                                )
                            )

                            PenPenDivider()
                                .padding(.leading, 56)

                            settingsToggleRow(
                                icon: "hand.tap",
                                badgeFill: PenPenTheme.primary,
                                badgeIconColor: PenPenTheme.onPrimary,
                                title: "触觉反馈",
                                isOn: Binding(
                                    get: { controller.config.interactionSounds },
                                    set: {
                                        controller.config.interactionSounds = $0
                                        controller.saveConfig()
                                    }
                                )
                            )
                        }
                    }

                    // Group 4: About & Privacy
                    PenPenSectionCard(title: "关于与隐私") {
                        NavigationLink {
                            AboutPenPenView()
                        } label: {
                            settingsNavRow(
                                icon: "hand.raised.fill",
                                badgeFill: PenPenTheme.sky,
                                badgeIconColor: PenPenTheme.inkOnBright,
                                title: "关于喷喷、隐私与开源许可",
                                statusBadge: nil
                            )
                        }
                        .buttonStyle(.plain)
                    }

                    // Bold Colophon Stamp Footer
                    VStack(spacing: 6) {
                        PenPenStampBadge(text: "喷喷 v0.1 · LOCAL FIRST", fill: PenPenTheme.surface, textColor: PenPenTheme.textPrimary)
                        Text("API Key 仅存本机 Keychain · 键盘零联网 · 零追踪")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(PenPenTheme.textSecondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 10)
                    .padding(.bottom, 54)
                }
                .padding(.horizontal, PenPenTheme.Spacing.lg)
                .padding(.top, PenPenTheme.Spacing.md)
            }
        }
        .background(PenPenTheme.canvas.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .fullScreenCover(isPresented: $showKeyboardHeightSheet) {
            KeyboardHeightSettingsView()
                .environmentObject(controller)
        }
        #if DEBUG
        .navigationDestination(item: $debugRoute) { route in
            switch route {
            case "asr": ASRSettingsView()
            case "llm": LLMSettingsView()
            case "guide": QuickSetupGuideView()
            case "about": AboutPenPenView()
            default: EmptyView()
            }
        }
        .onAppear {
            let args = ProcessInfo.processInfo.arguments
            if debugRoute == nil, let idx = args.firstIndex(of: "-uiSettingsRoute"), idx + 1 < args.count {
                debugRoute = args[idx + 1]
            }
        }
        #endif
    }

    // MARK: - Row Primitives

    private func settingsNavRow(
        icon: String,
        badgeFill: Color,
        badgeIconColor: Color,
        title: String,
        statusBadge: (text: String, fill: Color, textColor: Color)?
    ) -> some View {
        HStack(spacing: 12) {
            PenPenSettingsIconBadge(systemName: icon, fill: badgeFill, iconColor: badgeIconColor)

            Text(title)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(PenPenTheme.textPrimary)
                .lineLimit(1)

            Spacer(minLength: 6)

            if let badge = statusBadge {
                PenPenStampBadge(text: badge.text, fill: badge.fill, textColor: badge.textColor)
            }

            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .black))
                .foregroundStyle(PenPenTheme.textPrimary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 13)
        .contentShape(Rectangle())
    }

    private func settingsToggleRow(
        icon: String,
        badgeFill: Color,
        badgeIconColor: Color,
        title: String,
        isOn: Binding<Bool>
    ) -> some View {
        HStack(spacing: 12) {
            PenPenSettingsIconBadge(systemName: icon, fill: badgeFill, iconColor: badgeIconColor)

            Toggle(title, isOn: isOn)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(PenPenTheme.textPrimary)
                .tint(PenPenTheme.primary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
    }

    // MARK: - Status Badges

    private var asrStatusBadge: (text: String, fill: Color, textColor: Color) {
        if controller.config.asr.resolvedAPIKey().isEmpty {
            return ("待填 Key", PenPenTheme.yellow, PenPenTheme.inkOnBright)
        }
        return ("已就绪", PenPenTheme.lime, PenPenTheme.inkOnBright)
    }

    private var keyboardHeightStatusBadge: (text: String, fill: Color, textColor: Color) {
        if let custom = controller.config.keyboardPortraitHeight {
            return ("\(Int(KeyboardHeightSpec.clamp(custom))) pt", PenPenTheme.yellow, PenPenTheme.inkOnBright)
        }
        return ("默认", PenPenTheme.surface, PenPenTheme.textPrimary)
    }

    private var llmStatusBadge: (text: String, fill: Color, textColor: Color) {
        guard controller.config.llm.enabled else {
            return ("已关闭", PenPenTheme.surface, PenPenTheme.textSecondary)
        }
        guard !controller.config.llm.resolvedAPIKey().isEmpty else {
            return ("待填 Key", PenPenTheme.yellow, PenPenTheme.inkOnBright)
        }
        let base = controller.config.llm.baseUrl.lowercased()
        let label: String
        if base.contains("deepseek.com") {
            label = "DeepSeek"
        } else if base.contains("dashscope") {
            label = "百炼 Qwen"
        } else if base.contains("openai.com") {
            label = "OpenAI"
        } else {
            let model = controller.config.llm.model.trimmingCharacters(in: .whitespacesAndNewlines)
            label = model.isEmpty ? "已就绪" : model
        }
        return (label, PenPenTheme.lime, PenPenTheme.inkOnBright)
    }
}
