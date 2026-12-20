import EchoCore
import SwiftUI

private enum HistoryFilter: String, CaseIterable, Identifiable {
    case all = "全部"
    case polish = "中文润色"
    case english = "英文直译"
    case attention = "待重试"

    var id: String { rawValue }

    var activeFill: Color {
        switch self {
        case .all: return PenPenTheme.primary
        case .polish: return PenPenTheme.yellow
        case .english: return PenPenTheme.lilac
        case .attention: return PenPenTheme.danger
        }
    }

    var activeText: Color {
        switch self {
        case .all, .attention: return PenPenTheme.onPrimary
        case .polish, .english: return PenPenTheme.inkOnBright
        }
    }
}

struct HistoryView: View {
    @EnvironmentObject private var controller: SessionController
    private let timeFormatter = HistoryMenuTime()

    @State private var selectedFilter: HistoryFilter = .all
    @State private var isSearchActive = false
    @State private var searchText = ""
    @State private var expandedIDs: Set<String> = []
    @State private var toastMessage: String?

    private var filteredEntries: [HistoryEntry] {
        controller.historyEntries.filter { entry in
            switch selectedFilter {
            case .all:
                break
            case .polish:
                if entry.effectiveOutputMode == .translateToEnglish { return false }
            case .english:
                if entry.effectiveOutputMode != .translateToEnglish { return false }
            case .attention:
                if entry.status != .asrFailed && entry.status != .polishFailed && entry.asrWarning == nil {
                    return false
                }
            }

            let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            if !query.isEmpty {
                let hitPreferred = entry.preferredText.localizedCaseInsensitiveContains(query)
                let hitRaw = entry.rawText.localizedCaseInsensitiveContains(query)
                if !hitPreferred && !hitRaw { return false }
            }
            return true
        }
    }

    var body: some View {
        ZStack(alignment: .top) {
            VStack(spacing: 0) {
                if isSearchActive {
                    searchHeaderBar
                } else {
                    mainHeaderBar
                    filterPillsBar
                }

                PenPenDivider(bold: true)

                contentBody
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
    }

    // MARK: - Headers

    private var mainHeaderBar: some View {
        PenPenPageHeader {
            HStack(spacing: 9) {
                Text("历史")
                    .font(PenPenTheme.displayTitle(28))
                    .foregroundStyle(PenPenTheme.textPrimary)

                PenPenStampBadge(
                    text: "\(controller.historyEntries.count) 条",
                    fill: PenPenTheme.sky,
                    textColor: PenPenTheme.inkOnBright
                )
                .rotationEffect(.degrees(-2))
            }
        } trailing: {
            if !controller.historyEntries.isEmpty {
                PenPenHeaderIconButton(
                    systemName: "magnifyingglass",
                    fill: PenPenTheme.yellow,
                    iconColor: PenPenTheme.inkOnBright
                ) {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        isSearchActive = true
                    }
                }
                .accessibilityLabel("搜索历史记录")
            }
        }
    }

    private var searchHeaderBar: some View {
        HStack(spacing: 10) {
            PenPenSearchBar(placeholder: "搜索润色稿或原始转写", text: $searchText)

            Button("取消") {
                withAnimation(.easeInOut(duration: 0.18)) {
                    searchText = ""
                    isSearchActive = false
                }
            }
            .font(.system(size: 14.5, weight: .heavy))
            .foregroundStyle(PenPenTheme.textPrimary)
        }
        .padding(.horizontal, PenPenTheme.Spacing.lg)
        .padding(.vertical, 10)
    }

    private var filterPillsBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(HistoryFilter.allCases) { filter in
                    PenPenFilterPill(
                        title: filter.rawValue,
                        isActive: selectedFilter == filter,
                        activeFill: filter.activeFill,
                        activeText: filter.activeText
                    ) {
                        withAnimation(.spring(response: 0.24, dampingFraction: 0.8)) {
                            selectedFilter = filter
                        }
                    }
                }
            }
            .padding(.horizontal, PenPenTheme.Spacing.lg)
            .padding(.top, 2)
            .padding(.bottom, 12)
        }
    }

    // MARK: - Content & Empty States

    @ViewBuilder
    private var contentBody: some View {
        if controller.historyEntries.isEmpty {
            firstRunEmptyState
        } else if filteredEntries.isEmpty {
            emptyFilterState
        } else {
            ScrollView {
                LazyVStack(spacing: 14) {
                    ForEach(filteredEntries) { entry in
                        BrutalHistoryCard(
                            entry: entry,
                            timeText: timeFormatter.string(from: entry.createdAt),
                            isExpanded: expandedIDs.contains(entry.id),
                            onToggleExpand: {
                                withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                                    if expandedIDs.contains(entry.id) {
                                        expandedIDs.remove(entry.id)
                                    } else {
                                        expandedIDs.insert(entry.id)
                                    }
                                }
                            },
                            onCopy: {
                                controller.copyText(entry.preferredText)
                                showToast("已复制到剪贴板")
                            },
                            onSendToKeyboard: {
                                controller.sendTextToKeyboard(entry)
                                showToast("已发送到喷喷键盘")
                            },
                            onRetry: {
                                controller.retryPolish(entry: entry)
                                showToast("正在重新整理…")
                            }
                        )
                    }
                }
                .padding(.horizontal, PenPenTheme.Spacing.lg)
                .padding(.top, PenPenTheme.Spacing.md)
                .padding(.bottom, 40)
            }
        }
    }

    private var firstRunEmptyState: some View {
        VStack(spacing: 18) {
            Spacer()

            ZStack {
                Image(systemName: "waveform")
                    .font(.system(size: 32, weight: .black))
                    .foregroundStyle(PenPenTheme.inkOnBright)
                    .frame(width: 74, height: 74)
                    .brutalSurface(fill: PenPenTheme.yellow, radius: 18, borderWidth: 2, shadowOffset: 4)
                    .rotationEffect(.degrees(-4))
            }

            VStack(spacing: 8) {
                Text("还没有口述记录")
                    .font(PenPenTheme.displayTitle(22))
                    .foregroundStyle(PenPenTheme.textPrimary)

                Text("录过的每一段话都会在本地留存原文，\n随时能找回原文或重新润色。")
                    .font(PenPenTheme.excerpt())
                    .foregroundStyle(PenPenTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
            }
            .padding(.horizontal, 32)

            Button {
                controller.activeTab = 0
            } label: {
                Label("去喷第一段话", systemImage: "mic.fill")
            }
            .buttonStyle(PenPenBrutalButtonStyle(fill: PenPenTheme.primary, foreground: PenPenTheme.onPrimary, height: 48))
            .frame(maxWidth: 210)
            .padding(.top, 4)

            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    private var emptyFilterState: some View {
        VStack(spacing: 14) {
            Spacer()
            Image(systemName: isSearchActive ? "magnifyingglass" : "tray")
                .font(.system(size: 26, weight: .black))
                .foregroundStyle(PenPenTheme.inkOnBright)
                .frame(width: 58, height: 58)
                .brutalSurface(fill: PenPenTheme.lilac, radius: 14, borderWidth: 1.8, shadowOffset: 3)
                .rotationEffect(.degrees(3))

            Text(isSearchActive ? "没找到匹配的记录" : "这个分类下还没有内容")
                .font(.system(size: 16, weight: .heavy))
                .foregroundStyle(PenPenTheme.textPrimary)
            Spacer()
        }
        .frame(maxWidth: .infinity)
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
}

// MARK: - Neo-Brutalist History Card

private struct BrutalHistoryCard: View {
    let entry: HistoryEntry
    let timeText: String
    let isExpanded: Bool
    let onToggleExpand: () -> Void
    let onCopy: () -> Void
    let onSendToKeyboard: () -> Void
    let onRetry: () -> Void

    private var tagInfo: (label: String, fill: Color, text: Color) {
        if entry.status == .asrFailed {
            return ("识别失败", PenPenTheme.danger, PenPenTheme.onPrimary)
        }
        if entry.status == .polishFailed {
            return ("润色失败", PenPenTheme.danger, PenPenTheme.onPrimary)
        }
        if entry.effectiveOutputMode == .translateToEnglish {
            return ("EN", PenPenTheme.lilac, PenPenTheme.inkOnBright)
        }
        if !entry.hasPolishedText {
            return ("仅原文", PenPenTheme.yellow, PenPenTheme.inkOnBright)
        }
        return ("中文", PenPenTheme.lime, PenPenTheme.inkOnBright)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Top Meta Row
            HStack(spacing: 7) {
                PenPenStampBadge(text: tagInfo.label, fill: tagInfo.fill, textColor: tagInfo.text)

                Text(timeText)
                    .font(PenPenTheme.monoBadge(11.5))
                    .foregroundStyle(PenPenTheme.textSecondary)

                if entry.durationSeconds > 0 {
                    Text(String(format: "%.1fs", entry.durationSeconds))
                        .font(PenPenTheme.monoBadge(11.5))
                        .foregroundStyle(PenPenTheme.textTertiary)
                }

                Spacer(minLength: 6)

                if !entry.preferredText.isEmpty {
                    Button(action: onCopy) {
                        Image(systemName: "doc.on.doc")
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundStyle(PenPenTheme.textPrimary)
                            .frame(width: 28, height: 28)
                            .background(PenPenTheme.surface, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .strokeBorder(PenPenTheme.ink, lineWidth: 1.2)
                            )
                    }
                    .buttonStyle(PenPenSpringPressStyle(pressOffset: 1))
                    .accessibilityLabel("复制")
                }
            }

            // Body Text
            Text(entry.preferredText.isEmpty ? "(空文本)" : entry.preferredText)
                .font(.system(size: 15.5, weight: .medium))
                .foregroundStyle(PenPenTheme.textPrimary)
                .lineSpacing(4)
                .lineLimit(isExpanded ? nil : 3)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                .onTapGesture(perform: onToggleExpand)

            if let err = entry.errorMessage, !err.isEmpty {
                Text(err)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(PenPenTheme.danger)
                    .lineLimit(isExpanded ? nil : 2)
            }

            if isExpanded {
                if !entry.rawText.isEmpty && entry.rawText != entry.preferredText {
                    VStack(alignment: .leading, spacing: 5) {
                        PenPenStampBadge(text: "ASR 原文", fill: PenPenTheme.yellow)
                        Text(entry.rawText)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(PenPenTheme.textPrimary)
                            .lineSpacing(3.5)
                            .textSelection(.enabled)
                    }
                    .padding(11)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(PenPenTheme.surface, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .strokeBorder(PenPenTheme.ink, lineWidth: 1.3)
                    )
                }

                PenPenDivider()

                HStack(spacing: 8) {
                    if !entry.preferredText.isEmpty {
                        actionChip(title: "复制", icon: "doc.on.doc", fill: PenPenTheme.lime, text: PenPenTheme.inkOnBright, action: onCopy)
                        actionChip(title: "发键盘", icon: "keyboard", fill: PenPenTheme.sky, text: PenPenTheme.inkOnBright, action: onSendToKeyboard)
                    }

                    if entry.retryTitle != nil {
                        actionChip(title: "重试", icon: "sparkles", fill: PenPenTheme.lilac, text: PenPenTheme.inkOnBright, action: onRetry)
                    }

                    Spacer()
                }
            }
        }
        .padding(14)
        .brutalSurface(
            fill: PenPenTheme.surfaceElevated,
            radius: PenPenTheme.Radius.md,
            borderWidth: PenPenTheme.Stroke.regular,
            shadowOffset: 3
        )
        .padding(.trailing, 3)
        .padding(.bottom, 3)
    }

    private func actionChip(title: String, icon: String, fill: Color, text: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .black))
                Text(title)
                    .font(.system(size: 12, weight: .heavy))
            }
            .foregroundStyle(text)
            .padding(.horizontal, 10)
            .frame(height: 30)
            .brutalSurface(fill: fill, radius: 8, borderWidth: 1.4, shadowOffset: 1.6)
        }
        .buttonStyle(PenPenSpringPressStyle(pressOffset: 1))
    }
}
