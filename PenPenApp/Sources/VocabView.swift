import EchoCore
import SwiftUI

private enum VocabEditorMode: String, Hashable {
    case structured
    case rawText
}

struct VocabView: View {
    @EnvironmentObject private var controller: SessionController

    @State private var editorMode: VocabEditorMode = .structured
    @State private var savedSnapshot: String = ""
    @State private var showAddSheet = false
    @State private var toastMessage: String?
    @FocusState private var rawEditorFocused: Bool

    private var parsed: Vocab {
        Vocab.parse(controller.vocabText)
    }

    private var hasUnsavedRawChanges: Bool {
        controller.vocabText != savedSnapshot
    }

    private let stickerPalette: [Color] = [
        PenPenTheme.yellowSoft,
        PenPenTheme.limeSoft,
        PenPenTheme.lilacSoft,
        PenPenTheme.skySoft,
        PenPenTheme.primarySoft
    ]

    var body: some View {
        ZStack(alignment: .top) {
            VStack(spacing: 0) {
                headerBar
                PenPenDivider(bold: true)

                VStack(spacing: PenPenTheme.Spacing.md) {
                    PenPenSegmentedControl(
                        options: [
                            (value: VocabEditorMode.structured, label: "词条贴纸"),
                            (value: VocabEditorMode.rawText, label: "纯文本 vocab.txt")
                        ],
                        selection: $editorMode,
                        activeFill: editorMode == .rawText ? PenPenTheme.lilac : PenPenTheme.yellow
                    )
                    .padding(.horizontal, PenPenTheme.Spacing.lg)
                    .padding(.top, PenPenTheme.Spacing.sm)

                    if editorMode == .structured {
                        structuredBody
                    } else {
                        rawTextBody
                    }
                }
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
        .onAppear {
            savedSnapshot = controller.vocabText
        }
        .sheet(isPresented: $showAddSheet) {
            AddVocabEntrySheet { newLine in
                appendVocabLine(newLine)
            }
            .presentationDetents([.medium])
            .presentationDragIndicator(.visible)
        }
    }

    // MARK: - Header

    private var headerBar: some View {
        PenPenPageHeader {
            HStack(spacing: 9) {
                Text("词表")
                    .font(PenPenTheme.displayTitle(28))
                    .foregroundStyle(PenPenTheme.textPrimary)

                PenPenStampBadge(
                    text: "\(parsed.terms.count) 词 · \(parsed.mappings.count) 映射",
                    fill: PenPenTheme.lilac,
                    textColor: PenPenTheme.inkOnBright
                )
                .rotationEffect(.degrees(-1.8))
            }
        } trailing: {
            PenPenHeaderIconButton(
                systemName: "plus",
                fill: PenPenTheme.yellow,
                iconColor: PenPenTheme.inkOnBright
            ) {
                showAddSheet = true
            }
            .accessibilityLabel("添加词条")
        }
    }

    // MARK: - Structured Sticker View

    private var structuredBody: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PenPenTheme.Spacing.lg) {
                PenPenSectionCard(
                    title: "常用专词 · 注入百炼 ASR 与润色模型",
                    footer: "人名、产品名、技术黑话丢进这里，识别准确率直接拉满。"
                ) {
                    if parsed.terms.isEmpty {
                        HStack {
                            Text("暂未添加专词")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(PenPenTheme.textTertiary)
                            Spacer()
                        }
                        .padding(14)
                    } else {
                        VocabFlowLayout(spacing: 9) {
                            ForEach(Array(parsed.terms.enumerated()), id: \.element) { idx, term in
                                let bg = stickerPalette[idx % stickerPalette.count]
                                HStack(spacing: 6) {
                                    Text(term)
                                        .font(.system(size: 13.5, weight: .bold))
                                        .foregroundStyle(PenPenTheme.textPrimary)
                                    Button {
                                        removeTermOrMapping(matchingLine: term)
                                    } label: {
                                        Image(systemName: "xmark")
                                            .font(.system(size: 9.5, weight: .black))
                                            .foregroundStyle(PenPenTheme.textSecondary)
                                    }
                                    .buttonStyle(.plain)
                                }
                                .padding(.horizontal, 11)
                                .padding(.vertical, 7)
                                .brutalSurface(fill: bg, radius: 9, borderWidth: 1.4, shadowOffset: 2)
                            }
                        }
                        .padding(14)
                    }
                }

                PenPenSectionCard(
                    title: "同音错词纠偏 · 错词 → 正确词",
                    footer: "比如总把「喷喷」听成「盆盆」，配一条「盆盆 → 喷喷」自动秒纠。"
                ) {
                    if parsed.mappings.isEmpty {
                        HStack {
                            Text("暂未配置纠错映射")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(PenPenTheme.textTertiary)
                            Spacer()
                        }
                        .padding(14)
                    } else {
                        VStack(spacing: 0) {
                            ForEach(Array(parsed.mappings.enumerated()), id: \.offset) { index, mapping in
                                HStack(spacing: 10) {
                                    Text(mapping.wrong)
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundStyle(PenPenTheme.textSecondary)
                                        .strikethrough(true, color: PenPenTheme.textSecondary)

                                    Image(systemName: "arrow.right")
                                        .font(.system(size: 12, weight: .black))
                                        .foregroundStyle(PenPenTheme.textPrimary)

                                    Text(mapping.right)
                                        .font(.system(size: 14.5, weight: .heavy))
                                        .foregroundStyle(PenPenTheme.primary)

                                    Spacer()

                                    Button {
                                        removeMapping(mapping)
                                    } label: {
                                        Image(systemName: "trash")
                                            .font(.system(size: 13, weight: .bold))
                                            .foregroundStyle(PenPenTheme.textSecondary)
                                            .frame(width: 28, height: 28)
                                    }
                                    .buttonStyle(.plain)
                                }
                                .padding(.horizontal, 14)
                                .padding(.vertical, 12)

                                if index < parsed.mappings.count - 1 {
                                    PenPenDivider()
                                        .padding(.leading, 14)
                                }
                            }
                        }
                    }
                }

                Button {
                    showAddSheet = true
                } label: {
                    Label("添加专词或纠错映射", systemImage: "plus")
                }
                .buttonStyle(PenPenBrutalButtonStyle(fill: PenPenTheme.primary, foreground: PenPenTheme.onPrimary))
            }
            .padding(.horizontal, PenPenTheme.Spacing.lg)
            .padding(.bottom, 44)
        }
    }

    // MARK: - Raw Text Editor (Bottom Save Button)

    private var rawTextBody: some View {
        VStack(spacing: PenPenTheme.Spacing.sm) {
            TextEditor(text: $controller.vocabText)
                .font(.system(size: 14.5, weight: .medium, design: .monospaced))
                .foregroundStyle(PenPenTheme.textPrimary)
                .scrollContentBackground(.hidden)
                .focused($rawEditorFocused)
                .padding(12)
                .brutalSurface(
                    fill: PenPenTheme.surfaceElevated,
                    radius: PenPenTheme.Radius.md,
                    borderWidth: PenPenTheme.Stroke.regular,
                    shadowOffset: 3
                )
                .padding(.trailing, 3)
                .padding(.bottom, 3)
                .toolbar {
                    ToolbarItemGroup(placement: .keyboard) {
                        Spacer()
                        Button("完成") {
                            rawEditorFocused = false
                        }
                        .foregroundStyle(PenPenTheme.primary)
                        .fontWeight(.heavy)
                    }
                }

            Text("每行一个专词；使用 `错词 -> 正确词` 配置同音纠错；`#` 开头为注释。词表同时注入百炼实时 ASR 与润色提示词。")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(PenPenTheme.textSecondary)
                .lineSpacing(3)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 2)

            Button {
                rawEditorFocused = false
                controller.saveVocab()
                savedSnapshot = controller.vocabText
                showToast("词表已保存")
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: hasUnsavedRawChanges ? "square.and.arrow.down" : "checkmark")
                        .font(.system(size: 14, weight: .black))
                    Text(hasUnsavedRawChanges ? "保存词表" : "已保存最新词表")
                }
            }
            .buttonStyle(
                PenPenBrutalButtonStyle(
                    fill: hasUnsavedRawChanges ? PenPenTheme.primary : PenPenTheme.lime,
                    foreground: hasUnsavedRawChanges ? PenPenTheme.onPrimary : PenPenTheme.inkOnBright
                )
            )
            .disabled(!hasUnsavedRawChanges)
        }
        .padding(.horizontal, PenPenTheme.Spacing.lg)
        .padding(.bottom, PenPenTheme.Spacing.md)
    }

    // MARK: - Vocab Mutations

    private func appendVocabLine(_ line: String) {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if controller.vocabText.isEmpty {
            controller.vocabText = trimmed
        } else if controller.vocabText.hasSuffix("\n") {
            controller.vocabText += trimmed
        } else {
            controller.vocabText += "\n" + trimmed
        }
        controller.saveVocab()
        savedSnapshot = controller.vocabText
        showToast("已添加并保存")
    }

    private func removeTermOrMapping(matchingLine term: String) {
        let lines = controller.vocabText.components(separatedBy: .newlines)
        let filtered = lines.filter { raw in
            let clean = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            return clean.caseInsensitiveCompare(term) != .orderedSame
        }
        controller.vocabText = filtered.joined(separator: "\n")
        controller.saveVocab()
        savedSnapshot = controller.vocabText
        showToast("已移除「\(term)」")
    }

    private func removeMapping(_ mapping: VocabMapping) {
        let lines = controller.vocabText.components(separatedBy: .newlines)
        let filtered = lines.filter { raw in
            let clean = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            for sep in ["->", "=>", "→"] {
                if let range = clean.range(of: sep) {
                    let left = String(clean[..<range.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
                    let right = String(clean[range.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
                    if left.caseInsensitiveCompare(mapping.wrong) == .orderedSame &&
                        right.caseInsensitiveCompare(mapping.right) == .orderedSame {
                        return false
                    }
                }
            }
            return true
        }
        controller.vocabText = filtered.joined(separator: "\n")
        controller.saveVocab()
        savedSnapshot = controller.vocabText
        showToast("已移除纠错映射")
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

// MARK: - Add Vocab Half-Sheet

private enum AddEntryKind: Hashable {
    case term
    case mapping
}

private struct AddVocabEntrySheet: View {
    @Environment(\.dismiss) private var dismiss
    let onAdd: (String) -> Void

    @State private var kind: AddEntryKind = .term
    @State private var termInput = ""
    @State private var wrongInput = ""
    @State private var rightInput = ""

    private var canSubmit: Bool {
        switch kind {
        case .term:
            return !termInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .mapping:
            return !wrongInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
                !rightInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: PenPenTheme.Spacing.lg) {
            HStack {
                Text("添加到词表")
                    .font(PenPenTheme.displayTitle(22))
                    .foregroundStyle(PenPenTheme.textPrimary)
                Spacer()
                Button("取消") { dismiss() }
                    .font(.system(size: 14.5, weight: .bold))
                    .foregroundStyle(PenPenTheme.textSecondary)
            }

            PenPenSegmentedControl(
                options: [
                    (value: AddEntryKind.term, label: "常用专词"),
                    (value: AddEntryKind.mapping, label: "错词纠偏")
                ],
                selection: $kind,
                activeFill: kind == .mapping ? PenPenTheme.lilac : PenPenTheme.yellow
            )

            if kind == .term {
                VStack(alignment: .leading, spacing: 7) {
                    Text("专词名称")
                        .font(PenPenTheme.sectionTitle())
                        .foregroundStyle(PenPenTheme.textPrimary)
                    TextField("例如：Figma、SwiftPM、喷喷", text: $termInput)
                        .font(.system(size: 15.5, weight: .semibold))
                        .padding(.horizontal, 12)
                        .frame(height: 46)
                        .brutalSurface(fill: PenPenTheme.surfaceElevated, radius: 10, borderWidth: 1.6, shadowOffset: 2)
                }
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    VStack(alignment: .leading, spacing: 7) {
                        Text("容易听错的词")
                            .font(PenPenTheme.sectionTitle())
                            .foregroundStyle(PenPenTheme.textPrimary)
                        TextField("例如：鸭毛", text: $wrongInput)
                            .font(.system(size: 15.5, weight: .semibold))
                            .padding(.horizontal, 12)
                            .frame(height: 46)
                            .brutalSurface(fill: PenPenTheme.surfaceElevated, radius: 10, borderWidth: 1.6, shadowOffset: 2)
                    }

                    VStack(alignment: .leading, spacing: 7) {
                        Text("自动修正为")
                            .font(PenPenTheme.sectionTitle())
                            .foregroundStyle(PenPenTheme.textPrimary)
                        TextField("例如：YAML", text: $rightInput)
                            .font(.system(size: 15.5, weight: .semibold))
                            .padding(.horizontal, 12)
                            .frame(height: 46)
                            .brutalSurface(fill: PenPenTheme.surfaceElevated, radius: 10, borderWidth: 1.6, shadowOffset: 2)
                    }
                }
            }

            Spacer(minLength: 8)

            Button {
                let line: String
                switch kind {
                case .term:
                    line = termInput.trimmingCharacters(in: .whitespacesAndNewlines)
                case .mapping:
                    line = "\(wrongInput.trimmingCharacters(in: .whitespacesAndNewlines)) -> \(rightInput.trimmingCharacters(in: .whitespacesAndNewlines))"
                }
                onAdd(line)
                dismiss()
            } label: {
                Text("添加到词表")
            }
            .buttonStyle(PenPenBrutalButtonStyle(fill: PenPenTheme.primary, foreground: PenPenTheme.onPrimary))
            .disabled(!canSubmit)
            .opacity(canSubmit ? 1.0 : 0.45)
        }
        .padding(PenPenTheme.Spacing.lg)
        .background(PenPenTheme.canvas.ignoresSafeArea())
    }
}

// MARK: - Native SwiftUI Wrapping Chip Flow Layout

private struct VocabFlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var currentX: CGFloat = 0
        var currentY: CGFloat = 0
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if currentX + size.width > maxWidth && currentX > 0 {
                currentX = 0
                currentY += rowHeight + spacing
                rowHeight = 0
            }
            currentX += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }

        return CGSize(width: proposal.width ?? currentX, height: currentY + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var currentX = bounds.minX
        var currentY = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if currentX + size.width > bounds.maxX && currentX > bounds.minX {
                currentX = bounds.minX
                currentY += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(
                at: CGPoint(x: currentX, y: currentY),
                proposal: ProposedViewSize(size)
            )
            currentX += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
