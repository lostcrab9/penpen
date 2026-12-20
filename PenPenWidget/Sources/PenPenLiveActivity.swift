import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

struct PenPenLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: PenPenActivityAttributes.self) { context in
            lockScreenView(context: context)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .activityBackgroundTint(Color.black.opacity(0.85))
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 6) {
                        Image(systemName: iconName(for: context.state.phase))
                            .foregroundStyle(accentColor(for: context.state.phase))
                        Text("喷喷 · \(context.state.modeLabel)")
                            .font(.caption.weight(.semibold))
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    if context.state.phase == .recording {
                        Text(timerInterval: context.state.startedAt...Date.distantFuture, countsDown: false)
                            .font(.caption.monospacedDigit().weight(.semibold))
                            .foregroundStyle(.orange)
                            .multilineTextAlignment(.trailing)
                    } else {
                        Text(shortBadge(for: context.state.phase))
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(accentColor(for: context.state.phase))
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(displayText(for: context.state))
                            .font(.footnote)
                            .foregroundStyle(.white.opacity(0.92))
                            .lineLimit(2)
                            .frame(maxWidth: .infinity, alignment: .leading)

                        if context.state.phase == .recording {
                            HStack(spacing: 10) {
                                Button(intent: StopPenPenRecordingIntent()) {
                                    Label("停止并润色", systemImage: "stop.fill")
                                        .font(.caption.weight(.semibold))
                                        .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(.red)

                                Button(intent: CancelPenPenRecordingIntent()) {
                                    Text("取消")
                                        .font(.caption.weight(.medium))
                                }
                                .buttonStyle(.bordered)
                                .tint(.gray)
                            }
                        }
                    }
                    .padding(.top, 4)
                }
            } compactLeading: {
                Image(systemName: iconName(for: context.state.phase))
                    .foregroundStyle(accentColor(for: context.state.phase))
            } compactTrailing: {
                if context.state.phase == .recording {
                    Text(timerInterval: context.state.startedAt...Date.distantFuture, countsDown: false)
                        .font(.caption2.monospacedDigit().weight(.semibold))
                        .foregroundStyle(.orange)
                        .frame(width: 42)
                } else {
                    Text(shortBadge(for: context.state.phase))
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(accentColor(for: context.state.phase))
                }
            } minimal: {
                Image(systemName: iconName(for: context.state.phase))
                    .foregroundStyle(accentColor(for: context.state.phase))
            }
        }
    }

    @ViewBuilder
    private func lockScreenView(context: ActivityViewContext<PenPenActivityAttributes>) -> some View {
        HStack(spacing: 12) {
            Image(systemName: iconName(for: context.state.phase))
                .font(.title2)
                .foregroundStyle(accentColor(for: context.state.phase))

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text("喷喷 · \(context.state.statusText)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                    if context.state.phase == .recording {
                        Text(timerInterval: context.state.startedAt...Date.distantFuture, countsDown: false)
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.orange)
                    }
                }
                if !context.state.previewText.isEmpty {
                    Text(context.state.previewText)
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.82))
                        .lineLimit(2)
                }
            }

            Spacer(minLength: 8)

            if context.state.phase == .recording {
                Button(intent: StopPenPenRecordingIntent()) {
                    Image(systemName: "stop.fill")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 36, height: 36)
                        .background(Color.red, in: Circle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func iconName(for phase: PenPenActivityAttributes.Phase) -> String {
        switch phase {
        case .recording: return "mic.fill"
        case .processing: return "sparkles"
        case .ready: return "checkmark.circle.fill"
        case .error: return "exclamationmark.triangle.fill"
        }
    }

    private func accentColor(for phase: PenPenActivityAttributes.Phase) -> Color {
        switch phase {
        case .recording: return .orange
        case .processing: return .cyan
        case .ready: return .green
        case .error: return .red
        }
    }

    private func shortBadge(for phase: PenPenActivityAttributes.Phase) -> String {
        switch phase {
        case .recording: return "录音"
        case .processing: return "整理"
        case .ready: return "完成"
        case .error: return "失败"
        }
    }

    private func displayText(for state: PenPenActivityAttributes.ContentState) -> String {
        if !state.previewText.isEmpty {
            return state.previewText
        }
        return state.statusText
    }
}
