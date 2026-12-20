import EchoCore
import SwiftUI
import UIKit

struct RecordView: View {
    @EnvironmentObject private var controller: SessionController

    @State private var showRawTranscript = false
    @State private var toastMessage: String?
    @State private var pulseActive = false

    private var displayedText: String {
        controller.liveText.isEmpty ? controller.lastOutputText : controller.liveText
    }

    private var isProcessing: Bool {
        if case .processing = controller.phase { return true }
        return false
    }

    private var hasASRKey: Bool {
        !controller.config.asr.resolvedAPIKey().isEmpty
    }

    var body: some View {
        ZStack(alignment: .top) {
            VStack(spacing: 0) {
                headerBar
                PenPenDivider(bold: true)

                VStack(spacing: PenPenTheme.Spacing.sm) {
                    if let issue = controller.standbyIssue {
                        standbyIssueBanner(issue)
                            .transition(.move(edge: .top).combined(with: .opacity))
                    }

                    PenPenSegmentedControl(
                        options: [
                            (value: OutputMode.polish, label: "中文润色"),
                            (value: OutputMode.translateToEnglish, label: "英文直译")
                        ],
                        selection: $controller.selectedMode,
                        activeFill: controller.selectedMode == .translateToEnglish
                            ? PenPenTheme.lilac
                            : PenPenTheme.yellow,
                        isDisabled: controller.phase != .idle
                    )

                    transcriptBoard

                    voiceStudioDock
                }
                .animation(.spring(response: 0.28, dampingFraction: 0.85), value: controller.standbyIssue)
                .padding(.horizontal, PenPenTheme.Spacing.lg)
                .padding(.top, PenPenTheme.Spacing.sm)
                .padding(.bottom, PenPenTheme.Spacing.sm)
            }
            .background(PenPenTheme.canvas.ignoresSafeArea())

            if let toastMessage {
                PenPenToastPill(icon: "checkmark", message: toastMessage)
                    .padding(.top, 58)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .zIndex(10)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .onChange(of: controller.phase) { _, newPhase in
            if newPhase == .recording {
                showRawTranscript = false
                withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) {
                    pulseActive = true
                }
            } else {
                withAnimation(.easeOut(duration: 0.18)) {
                    pulseActive = false
                }
            }
        }
    }

    // MARK: - Bold Expressive Header

    private var headerBar: some View {
        PenPenPageHeader {
            HStack(spacing: 9) {
                Text("喷喷")
                    .font(PenPenTheme.displayTitle(28))
                    .foregroundStyle(PenPenTheme.textPrimary)

                headerStamp
                    .rotationEffect(.degrees(-2.5))
            }
        } trailing: {
            EmptyView()
        }
    }

    @ViewBuilder
    private var headerStamp: some View {
        switch controller.phase {
        case .recording:
            PenPenStampBadge(text: "ON AIR", fill: PenPenTheme.primary, textColor: PenPenTheme.onPrimary)
        case .processing:
            PenPenStampBadge(text: "AI...", fill: PenPenTheme.lilac, textColor: PenPenTheme.inkOnBright)
        case .idle:
            PenPenStampBadge(
                text: controller.isWarmSessionActive ? "READY" : "VOICE",
                fill: controller.isWarmSessionActive ? PenPenTheme.lime : PenPenTheme.yellow,
                textColor: PenPenTheme.inkOnBright
            )
        }
    }

    // MARK: - Anomaly-Only Standby Notice (Hidden When Healthy)

    private func standbyIssueBanner(_ issue: SessionController.StandbyIssue) -> some View {
        HStack(spacing: 10) {
            Image(systemName: issue == .micPermissionDenied ? "mic.slash.fill" : "exclamationmark.triangle.fill")
                .font(.system(size: 13.5, weight: .black))
                .foregroundStyle(PenPenTheme.inkOnBright)

            Text(
                issue == .micPermissionDenied
                    ? "需要麦克风权限才能开喷"
                    : "原地开喷通道暂不可用"
            )
            .font(.system(size: 12.5, weight: .bold))
            .foregroundStyle(PenPenTheme.inkOnBright)
            .lineLimit(1)

            Spacer(minLength: 8)

            Button {
                switch issue {
                case .micPermissionDenied:
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                case .standbyUnavailable:
                    controller.activateWarmSessionStandby()
                }
            } label: {
                HStack(spacing: 4) {
                    if controller.isArmingStandby {
                        ProgressView()
                            .tint(PenPenTheme.textPrimary)
                            .scaleEffect(0.7)
                    } else {
                        Text(issue == .micPermissionDenied ? "去开启" : "重试")
                            .font(.system(size: 12, weight: .heavy))
                            .foregroundStyle(PenPenTheme.textPrimary)
                    }
                }
                .padding(.horizontal, 11)
                .frame(height: 26)
                .brutalSurface(fill: PenPenTheme.surfaceElevated, radius: 7, borderWidth: 1.4, shadowOffset: 1.5)
            }
            .buttonStyle(PenPenSpringPressStyle(pressOffset: 1.2))
            .disabled(controller.phase != .idle || controller.isArmingStandby)
        }
        .padding(.horizontal, 12)
        .frame(height: 44)
        .brutalSurface(
            fill: PenPenTheme.yellow,
            radius: PenPenTheme.Radius.md,
            borderWidth: PenPenTheme.Stroke.regular,
            shadowOffset: 2.5
        )
        .padding(.trailing, 2.5)
        .padding(.bottom, 2.5)
    }

    // MARK: - Neo-Brutalist Transcript Board

    private var transcriptBoard: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Bold Status Header Strip inside Board
            HStack(spacing: 8) {
                Circle()
                    .fill(statusDotColor)
                    .frame(width: 9, height: 9)
                    .overlay(Circle().strokeBorder(PenPenTheme.ink, lineWidth: 1.2))

                Text(controller.statusBanner)
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundStyle(PenPenTheme.textPrimary)
                    .lineLimit(1)

                Spacer(minLength: 8)

                if controller.phase == .recording {
                    PenPenStampBadge(
                        text: formatElapsed(controller.recordingElapsedSeconds),
                        fill: PenPenTheme.primary,
                        textColor: PenPenTheme.onPrimary
                    )
                } else if !displayedText.isEmpty {
                    PenPenStampBadge(
                        text: "\(displayedText.count) 字",
                        fill: PenPenTheme.yellow,
                        textColor: PenPenTheme.inkOnBright
                    )
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .background(
                controller.phase == .recording
                    ? PenPenTheme.yellowSoft
                    : PenPenTheme.surface.opacity(0.65)
            )

            PenPenDivider(bold: true)

            if let error = controller.errorMessage {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 14))
                        .foregroundStyle(PenPenTheme.danger)
                        .padding(.top, 1)
                    Text(error)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(PenPenTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 4)
                    if error.contains("Key") || error.contains("设置") {
                        Button("去设置") {
                            controller.activeTab = 3
                        }
                        .font(.system(size: 12, weight: .heavy))
                        .foregroundStyle(PenPenTheme.onPrimary)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(PenPenTheme.primary, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .strokeBorder(PenPenTheme.ink, lineWidth: 1.2)
                        )
                    }
                }
                .padding(11)
                .background(PenPenTheme.dangerSoft, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(PenPenTheme.ink, lineWidth: 1.4)
                )
                .padding(.horizontal, 14)
                .padding(.top, 12)
            }

            // Main Transcript Canvas
            ScrollView {
                if displayedText.isEmpty {
                    emptyBoardState
                } else {
                    VStack(alignment: .leading, spacing: 14) {
                        Text(displayedText)
                            .font(PenPenTheme.transcriptBody())
                            .foregroundStyle(PenPenTheme.textPrimary)
                            .lineSpacing(6)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .textSelection(.enabled)

                        if showRawTranscript && !controller.lastRawText.isEmpty {
                            VStack(alignment: .leading, spacing: 6) {
                                PenPenStampBadge(text: "ASR 原文", fill: PenPenTheme.lilac)
                                Text(controller.lastRawText)
                                    .font(.system(size: 13.5, weight: .medium))
                                    .foregroundStyle(PenPenTheme.textPrimary)
                                    .lineSpacing(4)
                                    .textSelection(.enabled)
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(PenPenTheme.surface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .strokeBorder(PenPenTheme.ink, lineWidth: 1.4)
                            )
                            .transition(.opacity.combined(with: .move(edge: .top)))
                        }
                    }
                    .padding(16)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            // Bottom Action Bar when Finished
            if !controller.lastOutputText.isEmpty && controller.phase == .idle {
                PenPenDivider(bold: true)

                HStack(spacing: 10) {
                    Button {
                        copyCurrentOutput()
                    } label: {
                        Label("复制结果", systemImage: "doc.on.doc")
                            .font(.system(size: 12.5, weight: .heavy))
                            .foregroundStyle(PenPenTheme.inkOnBright)
                            .padding(.horizontal, 11)
                            .frame(height: 30)
                            .brutalSurface(fill: PenPenTheme.lime, radius: 8, borderWidth: 1.4, shadowOffset: 1.8)
                    }
                    .buttonStyle(PenPenSpringPressStyle(pressOffset: 1.2))

                    if !controller.lastRawText.isEmpty && controller.lastRawText != controller.lastOutputText {
                        Button {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                showRawTranscript.toggle()
                            }
                        } label: {
                            Label(
                                showRawTranscript ? "收起原文" : "对比原文",
                                systemImage: showRawTranscript ? "chevron.up" : "text.alignleft"
                            )
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundStyle(PenPenTheme.textPrimary)
                            .padding(.horizontal, 11)
                            .frame(height: 30)
                            .brutalSurface(fill: PenPenTheme.surfaceElevated, radius: 8, borderWidth: 1.4, shadowOffset: 1.8)
                        }
                        .buttonStyle(PenPenSpringPressStyle(pressOffset: 1.2))
                    }

                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            showRawTranscript = false
                            controller.clearCurrentTranscript()
                        }
                    } label: {
                        Label("清空", systemImage: "eraser")
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundStyle(PenPenTheme.textPrimary)
                            .padding(.horizontal, 11)
                            .frame(height: 30)
                            .brutalSurface(fill: PenPenTheme.surfaceElevated, radius: 8, borderWidth: 1.4, shadowOffset: 1.8)
                    }
                    .buttonStyle(PenPenSpringPressStyle(pressOffset: 1.2))

                    Spacer()
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: PenPenTheme.Radius.lg, style: .continuous))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .brutalSurface(
            fill: PenPenTheme.surfaceElevated,
            radius: PenPenTheme.Radius.lg,
            borderWidth: PenPenTheme.Stroke.bold,
            shadowOffset: 4
        )
        .padding(.trailing, 4)
        .padding(.bottom, 4)
    }

    private var emptyBoardState: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("张嘴就喷，\n剩下的交给我。")
                .font(PenPenTheme.displayTitle(24))
                .foregroundStyle(PenPenTheme.textPrimary)
                .lineSpacing(3)

            Text("在任意 App 切到「喷喷」键盘即可原地开麦，口癖与改口自动清理，说完直接进输入框。")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(PenPenTheme.textSecondary)
                .lineSpacing(4.5)

            if !hasASRKey {
                Button {
                    controller.activeTab = 3
                } label: {
                    HStack(spacing: 9) {
                        Image(systemName: "key.fill")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(PenPenTheme.inkOnBright)
                        Text("先去设置填入百炼 ASR Key")
                            .font(.system(size: 13, weight: .heavy))
                            .foregroundStyle(PenPenTheme.inkOnBright)
                        Spacer()
                        Image(systemName: "arrow.right")
                            .font(.system(size: 12, weight: .black))
                            .foregroundStyle(PenPenTheme.inkOnBright)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 11)
                    .brutalSurface(fill: PenPenTheme.yellow, radius: 10, borderWidth: 1.6, shadowOffset: 2.5)
                    .padding(.trailing, 2.5)
                    .padding(.bottom, 2.5)
                }
                .buttonStyle(PenPenSpringPressStyle(pressOffset: 1.5))
                .padding(.top, 4)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Chunky Tactile Voice Studio Dock

    private var voiceStudioDock: some View {
        VStack(spacing: 10) {
            // 15-bar chunky Neo-Brutalist graphic equalizer
            VStack(spacing: 6) {
                HStack(alignment: .center, spacing: 4) {
                    ForEach(Array(controller.waveform.bars.enumerated()), id: \.offset) { idx, bar in
                        let isRec = controller.phase == .recording
                        let height: CGFloat = isRec ? max(8, CGFloat(bar) * 40) : 7
                        let barFill: Color = {
                            guard isRec else { return PenPenTheme.surface }
                            if idx % 3 == 1 { return PenPenTheme.yellow }
                            return PenPenTheme.primary
                        }()
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(barFill)
                            .overlay(
                                RoundedRectangle(cornerRadius: 3, style: .continuous)
                                    .strokeBorder(PenPenTheme.ink, lineWidth: isRec ? 1.3 : 1.0)
                            )
                            .frame(width: 7, height: height)
                            .animation(.linear(duration: 0.06), value: bar)
                    }
                }
                .frame(height: 44)

                if controller.phase == .recording && controller.waveform.noAudioWarning {
                    PenPenStampBadge(text: "没检测到声音 · 请检查麦克风", fill: PenPenTheme.yellow)
                }
            }

            // Balanced 3-slot shutter control bar so center button stays rock-steady
            HStack(spacing: 24) {
                Group {
                    if controller.phase == .recording {
                        Button {
                            controller.cancelRecording()
                        } label: {
                            VStack(spacing: 5) {
                                Image(systemName: "xmark")
                                    .font(.system(size: 17, weight: .black))
                                    .foregroundStyle(PenPenTheme.textPrimary)
                                    .frame(width: 48, height: 48)
                                    .brutalSurface(
                                        fill: PenPenTheme.surfaceElevated,
                                        radius: 14,
                                        borderWidth: 1.8,
                                        shadowOffset: 3
                                    )
                                Text("取消")
                                    .font(.system(size: 11.5, weight: .bold))
                                    .foregroundStyle(PenPenTheme.textSecondary)
                            }
                        }
                        .buttonStyle(PenPenSpringPressStyle(pressOffset: 2))
                        .transition(.scale(scale: 0.85).combined(with: .opacity))
                    } else {
                        Color.clear.frame(width: 56, height: 68)
                    }
                }
                .frame(width: 56)

                // Hero Neo-Brutalist Blazing Orange Mic Shutter Button
                Button {
                    controller.toggleRecording()
                } label: {
                    ZStack {
                        if controller.phase == .recording {
                            Circle()
                                .strokeBorder(PenPenTheme.ink, style: StrokeStyle(lineWidth: 2, dash: [6, 5]))
                                .frame(width: 98, height: 98)
                                .scaleEffect(pulseActive ? 1.07 : 0.96)
                        }

                        // Hard solid offset shadow
                        Circle()
                            .fill(PenPenTheme.hardShadow)
                            .frame(width: 80, height: 80)
                            .offset(x: 4.5, y: 4.5)

                        Circle()
                            .fill(mainButtonFill)
                            .frame(width: 80, height: 80)
                            .overlay(Circle().strokeBorder(PenPenTheme.ink, lineWidth: 2.4))

                        if isProcessing {
                            ProgressView()
                                .tint(PenPenTheme.inkOnBright)
                                .scaleEffect(1.2)
                        } else if controller.phase == .recording {
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(PenPenTheme.onPrimary)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .strokeBorder(PenPenTheme.ink, lineWidth: 1.5)
                                )
                                .frame(width: 26, height: 26)
                        } else {
                            Image(systemName: "mic.fill")
                                .font(.system(size: 31, weight: .black))
                                .foregroundStyle(PenPenTheme.onPrimary)
                        }
                    }
                }
                .buttonStyle(PenPenSpringPressStyle(pressOffset: 3.5))
                .disabled(isProcessing)
                .accessibilityLabel(controller.phase == .recording ? "停止录音" : "开始说话")

                Color.clear
                    .frame(width: 56, height: 68)
            }
            .animation(.spring(response: 0.28, dampingFraction: 0.8), value: controller.phase == .recording)

            Text(bottomHintText)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(PenPenTheme.textSecondary)
        }
    }

    // MARK: - Helpers

    private var statusDotColor: Color {
        switch controller.phase {
        case .idle:
            return controller.errorMessage == nil ? PenPenTheme.lime : PenPenTheme.danger
        case .recording:
            return PenPenTheme.primary
        case .processing:
            return PenPenTheme.lilac
        }
    }

    private var mainButtonFill: Color {
        if isProcessing {
            return PenPenTheme.lilac
        }
        return PenPenTheme.primary
    }

    private var bottomHintText: String {
        switch controller.phase {
        case .idle:
            return "点一下，直接开喷"
        case .recording:
            return "再点一下停止并润色"
        case .processing(let stage):
            return stage
        }
    }

    private func copyCurrentOutput() {
        controller.copyText(controller.lastOutputText)
        showToast("已复制到剪贴板")
    }

    private func showToast(_ message: String) {
        withAnimation(.spring(response: 0.26, dampingFraction: 0.82)) {
            toastMessage = message
        }
        Task {
            try? await Task.sleep(for: .seconds(1.5))
            withAnimation(.easeOut(duration: 0.2)) {
                if toastMessage == message {
                    toastMessage = nil
                }
            }
        }
    }

    private func formatElapsed(_ seconds: Double) -> String {
        let total = max(0, Int(seconds))
        return String(format: "%02d:%02d", total / 60, total % 60)
    }
}
