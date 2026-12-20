import EchoCore
import UIKit

// MARK: - Neo-Brutalist Keyboard Palette (1:1 Match with Main App)

private enum KBBrutalTheme {
    static let canvas = UIColor.dynamic(light: 0xFAF8F0, dark: 0x16161B)
    static let surface = UIColor.dynamic(light: 0xEFECE1, dark: 0x22222A)
    static let surfaceElevated = UIColor.dynamic(light: 0xFFFFFF, dark: 0x24242D)

    static let textPrimary = UIColor.dynamic(light: 0x141414, dark: 0xF5F3EC)
    static let textSecondary = UIColor.dynamic(light: 0x4A4843, dark: 0xB5B1A6)
    static let ink = UIColor.dynamic(light: 0x141414, dark: 0xECE9DF)
    static let hardShadow = UIColor.dynamic(light: 0x141414, dark: 0x050507)
    static let inkOnBright = UIColor(rgb: 0x141414)

    static let primary = UIColor.dynamic(light: 0xFF4D1C, dark: 0xFF5A2C)
    static let onPrimary = UIColor.white
    static let lime = UIColor.dynamic(light: 0xC8FA50, dark: 0xB8F03E)
    static let yellow = UIColor.dynamic(light: 0xFFE14D, dark: 0xF5D53B)
    static let yellowSoft = UIColor.dynamic(light: 0xFFF4BD, dark: 0x3A3214)
    static let lilac = UIColor.dynamic(light: 0xC2A8FF, dark: 0xB496FF)
    static let skySoft = UIColor.dynamic(light: 0xDEF2FF, dark: 0x192E3D)
    static let danger = UIColor.dynamic(light: 0xE62E2D, dark: 0xFF5C5C)
}

private extension UIColor {
    convenience init(rgb: UInt32, alpha: CGFloat = 1.0) {
        self.init(
            red: CGFloat((rgb >> 16) & 0xFF) / 255.0,
            green: CGFloat((rgb >> 8) & 0xFF) / 255.0,
            blue: CGFloat(rgb & 0xFF) / 255.0,
            alpha: alpha
        )
    }

    static func dynamic(light: UInt32, dark: UInt32) -> UIColor {
        UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(rgb: dark) : UIColor(rgb: light)
        }
    }
}

// MARK: - Lightweight Neo-Brutalist UIKit Button (Zero Blur Hard Shadow + Press Physics)

private final class BrutalKeyboardButton: UIButton {
    var brutalFillColor: UIColor = KBBrutalTheme.surfaceElevated {
        didSet { updateLayerColors() }
    }
    var brutalCornerRadius: CGFloat = 10 {
        didSet {
            layer.cornerRadius = brutalCornerRadius
            setNeedsLayout()
        }
    }
    var brutalBorderWidth: CGFloat = 1.6 {
        didSet { layer.borderWidth = brutalBorderWidth }
    }
    var brutalShadowOffset: CGFloat = 2.5 {
        didSet { applyShadowState(pressed: isHighlighted) }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        commonInit()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func commonInit() {
        layer.masksToBounds = false
        layer.cornerRadius = brutalCornerRadius
        layer.cornerCurve = .continuous
        layer.borderWidth = brutalBorderWidth
        layer.shadowRadius = 0
        layer.shadowOpacity = 1.0
        updateLayerColors()
        applyShadowState(pressed: false)

        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (self: Self, _) in
            self.updateLayerColors()
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        layer.shadowPath = UIBezierPath(
            roundedRect: bounds,
            cornerRadius: brutalCornerRadius
        ).cgPath
    }

    override var isHighlighted: Bool {
        didSet {
            guard oldValue != isHighlighted else { return }
            UIView.animate(withDuration: 0.07, delay: 0, options: [.allowUserInteraction, .curveEaseOut]) {
                self.applyShadowState(pressed: self.isHighlighted)
            }
        }
    }

    func updateLayerColors() {
        backgroundColor = brutalFillColor
        layer.borderColor = KBBrutalTheme.ink.resolvedColor(with: traitCollection).cgColor
        layer.shadowColor = KBBrutalTheme.hardShadow.resolvedColor(with: traitCollection).cgColor
    }

    private func applyShadowState(pressed: Bool) {
        if brutalShadowOffset <= 0 {
            layer.shadowOffset = .zero
            layer.shadowOpacity = 0
            transform = .identity
            alpha = pressed ? 0.45 : 1.0
            return
        }
        alpha = 1.0
        layer.shadowOpacity = 1.0
        if pressed {
            let shift = max(0, brutalShadowOffset - 0.5)
            transform = CGAffineTransform(translationX: shift, y: shift)
            layer.shadowOffset = CGSize(width: 0.5, height: 0.5)
        } else {
            transform = .identity
            layer.shadowOffset = CGSize(width: brutalShadowOffset, height: brutalShadowOffset)
        }
    }
}

// MARK: - Lightweight Neo-Brutalist Container View

private final class BrutalContainerView: UIView {
    var brutalFillColor: UIColor = KBBrutalTheme.surfaceElevated {
        didSet { updateLayerColors() }
    }
    var brutalCornerRadius: CGFloat = 11 {
        didSet {
            layer.cornerRadius = brutalCornerRadius
            setNeedsLayout()
        }
    }
    var brutalBorderWidth: CGFloat = 1.6 {
        didSet { layer.borderWidth = brutalBorderWidth }
    }
    var brutalShadowOffset: CGFloat = 2.5 {
        didSet { layer.shadowOffset = CGSize(width: brutalShadowOffset, height: brutalShadowOffset) }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        layer.masksToBounds = false
        layer.cornerRadius = brutalCornerRadius
        layer.cornerCurve = .continuous
        layer.borderWidth = brutalBorderWidth
        layer.shadowRadius = 0
        layer.shadowOpacity = 1.0
        layer.shadowOffset = CGSize(width: brutalShadowOffset, height: brutalShadowOffset)
        updateLayerColors()

        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (self: Self, _) in
            self.updateLayerColors()
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        layer.shadowPath = UIBezierPath(
            roundedRect: bounds,
            cornerRadius: brutalCornerRadius
        ).cgPath
    }

    func updateLayerColors() {
        backgroundColor = brutalFillColor
        layer.borderColor = KBBrutalTheme.ink.resolvedColor(with: traitCollection).cgColor
        layer.shadowColor = KBBrutalTheme.hardShadow.resolvedColor(with: traitCollection).cgColor
    }
}

// MARK: - Main Voice Keyboard View

final class VoiceKeyboardView: UIView {
    enum Action {
        case primaryTap
        case cancelTap
        case toggleMode
        case openSettings
        case dismissKeyboard
        case undoLastInsertion
        case insertQuickSymbol(String)
        case insertNewline
        case backspaceTap
        case returnTap
    }

    var onAction: ((Action) -> Void)?

    // Top status bar
    private let statusBar = BrutalContainerView()
    private let statusDot = UIView()
    private let statusLabel = UILabel()
    private let topRightStack = UIStackView()
    private let settingsButton = BrutalKeyboardButton(type: .custom)
    private let dismissButton = BrutalKeyboardButton(type: .custom)

    // Middle voice control area
    private let centerRow = UIStackView()
    private let cancelButton = BrutalKeyboardButton(type: .custom)
    private let primaryButton = BrutalKeyboardButton(type: .custom)

    // Bottom utility row: [Globe (iPad), EN, @, 发送/换行, 撤回, 删除]
    private let bottomRow = UIStackView()
    let globeButton: UIButton = BrutalKeyboardButton(type: .custom)
    private let modeButton = BrutalKeyboardButton(type: .custom)
    private let symbolMenuButton = BrutalKeyboardButton(type: .custom)
    private let returnButton = BrutalKeyboardButton(type: .custom)
    private let undoButton = BrutalKeyboardButton(type: .custom)
    private let backspaceButton = BrutalKeyboardButton(type: .custom)

    // Secondary floating symbol menu triggered by `@`: @  ，  。  .  换行
    private let symbolPopup = BrutalContainerView()
    private let symbolPopupStack = UIStackView()
    private var isSymbolMenuVisible = false

    // Responsive constraints (portrait vs landscape)
    private var statusBarHeightConstraint: NSLayoutConstraint?
    private var centerRowTopGapConstraint: NSLayoutConstraint?
    private var centerRowBottomGapConstraint: NSLayoutConstraint?
    private var bottomRowHeightConstraint: NSLayoutConstraint?
    private var cancelWidthConstraint: NSLayoutConstraint?

    private var backspaceTask: Task<Void, Never>?
    private var currentMode: OutputMode = .polish
    private var isActionReturnKey = false
    private var lastPrimaryStyleTier: Int = -1
    private var lastPrimaryTitle: String = ""
    private var lastPrimarySymbol: String = "mic.fill"
    private var lastPrimaryFill: UIColor = KBBrutalTheme.primary
    private var lastPrimaryForeground: UIColor = KBBrutalTheme.onPrimary

    private let quickSymbolItems: [(title: String, value: String, isWide: Bool)] = [
        ("@", "@", false),
        ("，", "，", false),
        ("。", "。", false),
        (".", ".", false),
        ("换行", "\n", true)
    ]

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (self: Self, _) in
            self.refreshDynamicBorders()
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func willMove(toWindow newWindow: UIWindow?) {
        super.willMove(toWindow: newWindow)
        if newWindow == nil {
            backspaceTask?.cancel()
            backspaceTask = nil
            setSymbolMenuVisible(false, animated: false)
        }
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        super.touchesBegan(touches, with: event)
        if isSymbolMenuVisible, let point = touches.first?.location(in: self) {
            if !symbolPopup.frame.contains(point) && !symbolMenuButton.convert(symbolMenuButton.bounds, to: self).contains(point) {
                setSymbolMenuVisible(false, animated: true)
            }
        }
    }

    private func refreshDynamicBorders() {
        statusDot.layer.borderColor = KBBrutalTheme.ink.resolvedColor(with: traitCollection).cgColor
        statusBar.updateLayerColors()
        symbolPopup.updateLayerColors()
        [settingsButton, dismissButton, cancelButton, primaryButton, modeButton, symbolMenuButton, returnButton, undoButton, backspaceButton].forEach {
            $0.updateLayerColors()
        }
        (globeButton as? BrutalKeyboardButton)?.updateLayerColors()
    }

    private func setupUI() {
        backgroundColor = .clear
        isOpaque = false

        // MARK: Top Status Bar
        statusBar.brutalFillColor = KBBrutalTheme.surfaceElevated
        statusBar.brutalCornerRadius = 10
        statusBar.brutalBorderWidth = 1.6
        statusBar.brutalShadowOffset = 2.5
        statusBar.translatesAutoresizingMaskIntoConstraints = false

        statusDot.layer.cornerRadius = 4.5
        statusDot.layer.borderWidth = 1.2
        statusDot.layer.borderColor = KBBrutalTheme.ink.resolvedColor(with: traitCollection).cgColor
        statusDot.backgroundColor = KBBrutalTheme.lime
        statusDot.translatesAutoresizingMaskIntoConstraints = false

        statusLabel.font = .systemFont(ofSize: 13, weight: .bold)
        statusLabel.textColor = KBBrutalTheme.textPrimary
        statusLabel.lineBreakMode = .byTruncatingHead
        statusLabel.text = "喷喷已就绪"
        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        statusLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        statusLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)

        configureTopIconButton(settingsButton, systemImage: "gearshape.fill", accessibilityLabel: "设置")
        settingsButton.addTarget(self, action: #selector(handleOpenSettings), for: .touchUpInside)

        configureTopIconButton(dismissButton, systemImage: "chevron.down", accessibilityLabel: "收起键盘")
        dismissButton.addTarget(self, action: #selector(handleDismissKeyboard), for: .touchUpInside)

        topRightStack.axis = .horizontal
        topRightStack.spacing = 4
        topRightStack.alignment = .center
        topRightStack.translatesAutoresizingMaskIntoConstraints = false
        topRightStack.setContentCompressionResistancePriority(.required, for: .horizontal)
        topRightStack.setContentHuggingPriority(.required, for: .horizontal)
        topRightStack.addArrangedSubview(settingsButton)
        topRightStack.addArrangedSubview(dismissButton)

        statusBar.addSubview(statusDot)
        statusBar.addSubview(statusLabel)
        statusBar.addSubview(topRightStack)

        // MARK: Middle Voice Control Row
        cancelButton.brutalCornerRadius = 18
        cancelButton.brutalBorderWidth = 2.2
        cancelButton.brutalShadowOffset = 3.5
        cancelButton.translatesAutoresizingMaskIntoConstraints = false
        cancelButton.isHidden = true
        cancelButton.addTarget(self, action: #selector(handleCancelTap), for: .touchUpInside)
        configureCancelButton(tier: 2)

        primaryButton.brutalCornerRadius = 18
        primaryButton.brutalBorderWidth = 2.2
        primaryButton.brutalShadowOffset = 3.5
        primaryButton.translatesAutoresizingMaskIntoConstraints = false
        primaryButton.addTarget(self, action: #selector(handlePrimaryTap), for: .touchUpInside)

        centerRow.axis = .horizontal
        centerRow.spacing = 12
        centerRow.alignment = .fill
        centerRow.distribution = .fill
        centerRow.translatesAutoresizingMaskIntoConstraints = false
        centerRow.addArrangedSubview(cancelButton)
        centerRow.addArrangedSubview(primaryButton)

        // MARK: Bottom Row: EN, @, 发送/换行, 撤回, 删除
        if let brutalGlobe = globeButton as? BrutalKeyboardButton {
            configureKeyButton(brutalGlobe, title: nil, systemImage: "globe")
        }
        configureKeyButton(modeButton, title: "EN", systemImage: nil)
        modeButton.titleLabel?.font = .monospacedSystemFont(ofSize: 15, weight: .black)
        modeButton.addTarget(self, action: #selector(handleToggleMode), for: .touchUpInside)

        configureKeyButton(symbolMenuButton, title: "@", systemImage: nil)
        symbolMenuButton.titleLabel?.font = .systemFont(ofSize: 18, weight: .heavy)
        symbolMenuButton.addTarget(self, action: #selector(handleToggleSymbolMenu), for: .touchUpInside)

        configureKeyButton(returnButton, title: "换行", systemImage: nil)
        returnButton.titleLabel?.font = .systemFont(ofSize: 16.5, weight: .heavy)
        returnButton.addTarget(self, action: #selector(handleReturnTap), for: .touchUpInside)

        configureKeyButton(undoButton, title: nil, systemImage: "arrow.uturn.backward")
        undoButton.isEnabled = false
        undoButton.alpha = 0.45
        undoButton.addTarget(self, action: #selector(handleUndoTap), for: .touchUpInside)

        configureKeyButton(backspaceButton, title: nil, systemImage: "delete.left.fill", fill: KBBrutalTheme.surface)
        backspaceButton.addTarget(self, action: #selector(handleBackspaceDown), for: .touchDown)
        backspaceButton.addTarget(self, action: #selector(handleBackspaceUp), for: [.touchUpInside, .touchUpOutside, .touchCancel])

        bottomRow.axis = .horizontal
        bottomRow.spacing = 8
        bottomRow.alignment = .fill
        bottomRow.distribution = .fill
        bottomRow.translatesAutoresizingMaskIntoConstraints = false

        [globeButton, modeButton, symbolMenuButton, returnButton, undoButton, backspaceButton].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            bottomRow.addArrangedSubview($0)
        }

        returnButton.setContentHuggingPriority(.defaultLow, for: .horizontal)
        returnButton.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        // MARK: Secondary Floating Symbol Popup Menu (@ ， 。 . 换行)
        symbolPopup.brutalFillColor = KBBrutalTheme.yellow
        symbolPopup.brutalCornerRadius = 12
        symbolPopup.brutalBorderWidth = 1.8
        symbolPopup.brutalShadowOffset = 3
        symbolPopup.translatesAutoresizingMaskIntoConstraints = false
        symbolPopup.isHidden = true
        symbolPopup.alpha = 0

        symbolPopupStack.axis = .horizontal
        symbolPopupStack.spacing = 5
        symbolPopupStack.alignment = .fill
        symbolPopupStack.distribution = .fill
        symbolPopupStack.translatesAutoresizingMaskIntoConstraints = false

        for (index, item) in quickSymbolItems.enumerated() {
            let btn = BrutalKeyboardButton(type: .custom)
            btn.tag = index
            btn.brutalCornerRadius = 8
            btn.brutalBorderWidth = 1.3
            btn.brutalShadowOffset = 1.5
            btn.brutalFillColor = item.isWide ? KBBrutalTheme.lime : KBBrutalTheme.surfaceElevated
            btn.setTitle(item.title, for: .normal)
            btn.setTitleColor(item.isWide ? KBBrutalTheme.inkOnBright : KBBrutalTheme.textPrimary, for: .normal)
            btn.titleLabel?.font = .systemFont(ofSize: item.isWide ? 14.5 : 17.5, weight: .heavy)
            btn.translatesAutoresizingMaskIntoConstraints = false
            btn.addTarget(self, action: #selector(handleQuickSymbolTap(_:)), for: .touchUpInside)
            btn.widthAnchor.constraint(equalToConstant: item.isWide ? 64 : 42).isActive = true
            symbolPopupStack.addArrangedSubview(btn)
        }

        symbolPopup.addSubview(symbolPopupStack)

        addSubview(statusBar)
        addSubview(centerRow)
        addSubview(bottomRow)
        addSubview(symbolPopup)

        let statusBarHeight = statusBar.heightAnchor.constraint(equalToConstant: 44)
        // Account for hard shadow offsets (statusBar 2.5pt, centerRow 3.5pt) so top and bottom visual gaps match equally.
        let centerRowTopGap = centerRow.topAnchor.constraint(equalTo: statusBar.bottomAnchor, constant: 13)
        let centerRowBottomGap = centerRow.bottomAnchor.constraint(equalTo: bottomRow.topAnchor, constant: -14)
        let bottomRowHeight = bottomRow.heightAnchor.constraint(equalToConstant: 44)
        let cancelWidth = cancelButton.widthAnchor.constraint(equalToConstant: 108)

        self.statusBarHeightConstraint = statusBarHeight
        self.centerRowTopGapConstraint = centerRowTopGap
        self.centerRowBottomGapConstraint = centerRowBottomGap
        self.bottomRowHeightConstraint = bottomRowHeight
        self.cancelWidthConstraint = cancelWidth

        NSLayoutConstraint.activate([
            // Status bar
            statusBar.topAnchor.constraint(equalTo: topAnchor, constant: 6),
            statusBar.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            statusBar.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12.5),
            statusBarHeight,

            statusDot.leadingAnchor.constraint(equalTo: statusBar.leadingAnchor, constant: 12),
            statusDot.centerYAnchor.constraint(equalTo: statusBar.centerYAnchor),
            statusDot.widthAnchor.constraint(equalToConstant: 9),
            statusDot.heightAnchor.constraint(equalToConstant: 9),

            topRightStack.trailingAnchor.constraint(equalTo: statusBar.trailingAnchor, constant: -6),
            topRightStack.centerYAnchor.constraint(equalTo: statusBar.centerYAnchor),

            settingsButton.widthAnchor.constraint(equalToConstant: 32),
            settingsButton.heightAnchor.constraint(equalToConstant: 32),
            dismissButton.widthAnchor.constraint(equalToConstant: 32),
            dismissButton.heightAnchor.constraint(equalToConstant: 32),

            statusLabel.leadingAnchor.constraint(equalTo: statusDot.trailingAnchor, constant: 9),
            statusLabel.trailingAnchor.constraint(lessThanOrEqualTo: topRightStack.leadingAnchor, constant: -8),
            statusLabel.centerYAnchor.constraint(equalTo: statusBar.centerYAnchor),

            // Middle voice action row (fills space evenly between status bar and bottom utility row)
            centerRow.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            centerRow.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -13.5),
            centerRowTopGap,
            centerRowBottomGap,
            cancelWidth,

            // Bottom utility row
            bottomRow.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            bottomRow.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12.5),
            bottomRowHeight,
            bottomRow.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8),

            globeButton.widthAnchor.constraint(equalToConstant: 44),
            modeButton.widthAnchor.constraint(equalToConstant: 50),
            symbolMenuButton.widthAnchor.constraint(equalToConstant: 50),
            undoButton.widthAnchor.constraint(equalToConstant: 50),
            backspaceButton.widthAnchor.constraint(equalToConstant: 50),

            // Floating `@` secondary menu directly above the bottom row
            symbolPopup.leadingAnchor.constraint(equalTo: bottomRow.leadingAnchor),
            symbolPopup.bottomAnchor.constraint(equalTo: bottomRow.topAnchor, constant: -10),
            symbolPopup.heightAnchor.constraint(equalToConstant: 46),

            symbolPopupStack.leadingAnchor.constraint(equalTo: symbolPopup.leadingAnchor, constant: 6),
            symbolPopupStack.trailingAnchor.constraint(equalTo: symbolPopup.trailingAnchor, constant: -6),
            symbolPopupStack.topAnchor.constraint(equalTo: symbolPopup.topAnchor, constant: 5),
            symbolPopupStack.bottomAnchor.constraint(equalTo: symbolPopup.bottomAnchor, constant: -5)
        ])

        render(
            state: SharedVoiceState(),
            mode: .polish,
            hasFullAccess: true,
            canUndo: false,
            isStartingInPlace: false
        )
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let isCompact = bounds.height > 0 && bounds.height < 205
        let isLowPortrait = bounds.height >= 205 && bounds.height < 228
        let targetBottomHeight: CGFloat = isCompact ? 38 : (isLowPortrait ? 42 : 44)
        let targetStatusHeight: CGFloat = targetBottomHeight
        let targetCenterTopGap: CGFloat = isCompact ? 9 : (isLowPortrait ? 10 : 13)
        let targetCenterBottomGap: CGFloat = isCompact ? -10 : (isLowPortrait ? -11 : -14)
        let targetCancelWidth: CGFloat = isCompact ? 92 : 108

        if statusBarHeightConstraint?.constant != targetStatusHeight {
            statusBarHeightConstraint?.constant = targetStatusHeight
        }
        if centerRowTopGapConstraint?.constant != targetCenterTopGap {
            centerRowTopGapConstraint?.constant = targetCenterTopGap
        }
        if centerRowBottomGapConstraint?.constant != targetCenterBottomGap {
            centerRowBottomGapConstraint?.constant = targetCenterBottomGap
        }
        if bottomRowHeightConstraint?.constant != targetBottomHeight {
            bottomRowHeightConstraint?.constant = targetBottomHeight
        }
        if cancelWidthConstraint?.constant != targetCancelWidth {
            cancelWidthConstraint?.constant = targetCancelWidth
        }

        let styleTier = isCompact ? 0 : (isLowPortrait ? 1 : 2)
        if styleTier != lastPrimaryStyleTier {
            lastPrimaryStyleTier = styleTier
            configureCancelButton(tier: styleTier)
            if !lastPrimaryTitle.isEmpty {
                setPrimaryButton(
                    title: lastPrimaryTitle,
                    symbol: lastPrimarySymbol,
                    fillColor: lastPrimaryFill,
                    foregroundColor: lastPrimaryForeground
                )
            }
        }
    }

    private func configureTopIconButton(_ button: BrutalKeyboardButton, systemImage: String, accessibilityLabel: String) {
        button.brutalFillColor = .clear
        button.brutalCornerRadius = 0
        button.brutalBorderWidth = 0
        button.brutalShadowOffset = 0
        let config = UIImage.SymbolConfiguration(pointSize: 16, weight: .semibold)
        button.setImage(UIImage(systemName: systemImage, withConfiguration: config), for: .normal)
        button.tintColor = KBBrutalTheme.textPrimary
        button.accessibilityLabel = accessibilityLabel
        button.translatesAutoresizingMaskIntoConstraints = false
    }

    private func configureKeyButton(
        _ button: BrutalKeyboardButton,
        title: String?,
        systemImage: String?,
        fill: UIColor = KBBrutalTheme.surfaceElevated
    ) {
        button.brutalFillColor = fill
        button.brutalCornerRadius = 10
        button.brutalBorderWidth = 1.6
        button.brutalShadowOffset = 2.2
        button.setTitleColor(KBBrutalTheme.textPrimary, for: .normal)
        button.tintColor = KBBrutalTheme.textPrimary
        button.titleLabel?.font = .systemFont(ofSize: 17, weight: .bold)

        if let title {
            button.setTitle(title, for: .normal)
        }
        if let systemImage {
            let pointSize: CGFloat = systemImage.hasPrefix("delete") ? 17.5 : 16.5
            let config = UIImage.SymbolConfiguration(pointSize: pointSize, weight: .bold)
            button.setImage(UIImage(systemName: systemImage, withConfiguration: config), for: .normal)
        }
    }

    private func configureCancelButton(tier: Int) {
        let iconSize: CGFloat = tier == 0 ? 20 : (tier == 1 ? 23 : 26)
        let fontSize: CGFloat = tier == 0 ? 13 : (tier == 1 ? 13.5 : 14.5)
        let padding: CGFloat = tier == 0 ? 3 : (tier == 1 ? 4 : 6)

        cancelButton.brutalFillColor = KBBrutalTheme.yellow
        var config = UIButton.Configuration.plain()
        config.background.backgroundColor = .clear
        config.baseForegroundColor = KBBrutalTheme.inkOnBright
        config.imagePlacement = .top
        config.imagePadding = padding
        config.contentInsets = NSDirectionalEdgeInsets(top: 6, leading: 8, bottom: 6, trailing: 8)
        config.image = UIImage(
            systemName: "xmark",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: iconSize, weight: .black)
        )
        config.title = "取消"
        config.titleAlignment = .center
        config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var out = incoming
            out.font = .systemFont(ofSize: fontSize, weight: .heavy)
            return out
        }
        cancelButton.configuration = config
    }

    private func setPrimaryButton(
        title: String,
        symbol: String,
        fillColor: UIColor,
        foregroundColor: UIColor = KBBrutalTheme.onPrimary
    ) {
        lastPrimaryTitle = title
        lastPrimarySymbol = symbol
        lastPrimaryFill = fillColor
        lastPrimaryForeground = foregroundColor

        let tier: Int
        if bounds.height > 0 && bounds.height < 205 {
            tier = 0
        } else if bounds.height >= 205 && bounds.height < 228 {
            tier = 1
        } else {
            tier = 2
        }
        let iconSize: CGFloat = tier == 0 ? 22 : (tier == 1 ? 25 : 30)
        let fontSize: CGFloat = tier == 0 ? 13.5 : (tier == 1 ? 14.5 : 15.5)
        let padding: CGFloat = tier == 0 ? 4 : (tier == 1 ? 4 : 6)

        primaryButton.brutalFillColor = fillColor
        var config = UIButton.Configuration.plain()
        config.background.backgroundColor = .clear
        config.baseForegroundColor = foregroundColor
        config.imagePlacement = .top
        config.imagePadding = padding
        config.contentInsets = NSDirectionalEdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12)
        config.image = UIImage(
            systemName: symbol,
            withConfiguration: UIImage.SymbolConfiguration(pointSize: iconSize, weight: .black)
        )
        config.title = title
        config.titleAlignment = .center
        config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var out = incoming
            out.font = .systemFont(ofSize: fontSize, weight: .heavy)
            return out
        }
        primaryButton.configuration = config
    }

    func setShowsGlobeKey(_ shows: Bool) {
        globeButton.isHidden = !shows
    }

    func updateReturnKeyTitle(_ returnKeyType: UIReturnKeyType?) {
        let title: String
        switch returnKeyType ?? .default {
        case .send:
            title = "发送"
            isActionReturnKey = true
        case .search:
            title = "搜索"
            isActionReturnKey = true
        case .done:
            title = "完成"
            isActionReturnKey = true
        case .go:
            title = "前往"
            isActionReturnKey = true
        case .next:
            title = "下一项"
            isActionReturnKey = true
        default:
            title = "换行"
            isActionReturnKey = false
        }
        returnButton.setTitle(title, for: .normal)
        updateReturnButtonAppearance()
    }

    private func updateReturnButtonAppearance() {
        if isActionReturnKey {
            returnButton.brutalFillColor = KBBrutalTheme.lime
            returnButton.setTitleColor(KBBrutalTheme.inkOnBright, for: .normal)
        } else {
            returnButton.brutalFillColor = KBBrutalTheme.surfaceElevated
            returnButton.setTitleColor(KBBrutalTheme.textPrimary, for: .normal)
        }
    }

    func dismissSymbolMenu() {
        setSymbolMenuVisible(false, animated: true)
    }

    private func setSymbolMenuVisible(_ visible: Bool, animated: Bool) {
        guard isSymbolMenuVisible != visible else { return }
        isSymbolMenuVisible = visible
        updateSymbolButtonAppearance()

        if visible {
            symbolPopup.isHidden = false
            symbolPopup.transform = CGAffineTransform(translationX: 0, y: 6)
            if animated {
                UIView.animate(withDuration: 0.16, delay: 0, options: [.curveEaseOut]) {
                    self.symbolPopup.alpha = 1
                    self.symbolPopup.transform = .identity
                }
            } else {
                symbolPopup.alpha = 1
                symbolPopup.transform = .identity
            }
        } else {
            if animated {
                UIView.animate(withDuration: 0.12, delay: 0, options: [.curveEaseIn]) {
                    self.symbolPopup.alpha = 0
                    self.symbolPopup.transform = CGAffineTransform(translationX: 0, y: 4)
                } completion: { _ in
                    if !self.isSymbolMenuVisible {
                        self.symbolPopup.isHidden = true
                    }
                }
            } else {
                symbolPopup.alpha = 0
                symbolPopup.isHidden = true
            }
        }
    }

    private func updateSymbolButtonAppearance() {
        if isSymbolMenuVisible {
            symbolMenuButton.brutalFillColor = KBBrutalTheme.yellow
            symbolMenuButton.setTitleColor(KBBrutalTheme.inkOnBright, for: .normal)
        } else {
            symbolMenuButton.brutalFillColor = KBBrutalTheme.surfaceElevated
            symbolMenuButton.setTitleColor(KBBrutalTheme.textPrimary, for: .normal)
        }
    }

    private func updateModeButtonAppearance() {
        if currentMode == .translateToEnglish {
            modeButton.brutalFillColor = KBBrutalTheme.lilac
            modeButton.setTitleColor(KBBrutalTheme.inkOnBright, for: .normal)
        } else {
            modeButton.brutalFillColor = KBBrutalTheme.surfaceElevated
            modeButton.setTitleColor(KBBrutalTheme.textPrimary, for: .normal)
        }
    }

    func render(
        state: SharedVoiceState,
        mode: OutputMode,
        hasFullAccess: Bool,
        canUndo: Bool,
        isStartingInPlace: Bool
    ) {
        currentMode = mode
        updateModeButtonAppearance()
        updateReturnButtonAppearance()

        undoButton.isEnabled = canUndo
        undoButton.alpha = canUndo ? 1.0 : 0.42
        undoButton.brutalFillColor = canUndo ? KBBrutalTheme.skySoft : KBBrutalTheme.surfaceElevated

        if !hasFullAccess {
            statusBar.brutalFillColor = KBBrutalTheme.yellowSoft
            statusDot.backgroundColor = KBBrutalTheme.primary
            statusLabel.text = "请在系统设置开启「允许完全访问」"
            statusLabel.textColor = KBBrutalTheme.textPrimary
            setPrimaryButton(
                title: "需要开启完全访问",
                symbol: "lock.open.fill",
                fillColor: KBBrutalTheme.yellow,
                foregroundColor: KBBrutalTheme.inkOnBright
            )
            cancelButton.isHidden = true
            primaryButton.isEnabled = true
            return
        }

        if isStartingInPlace {
            statusBar.brutalFillColor = KBBrutalTheme.lime
            statusDot.backgroundColor = KBBrutalTheme.inkOnBright
            statusLabel.textColor = KBBrutalTheme.inkOnBright
            statusLabel.text = "正在开麦…"
            setPrimaryButton(
                title: "正在开麦…",
                symbol: "waveform",
                fillColor: KBBrutalTheme.lime,
                foregroundColor: KBBrutalTheme.inkOnBright
            )
            cancelButton.isHidden = true
            primaryButton.isEnabled = false
            return
        }

        let active = state.isActive()
        let effectivePhase: SharedVoicePhase = active ? state.phase : (state.phase == .error ? .error : .idle)
        switch effectivePhase {
        case .idle, .ready:
            let warmOnline = hasFullAccess && state.isWarmSessionOnline()
            statusBar.brutalFillColor = KBBrutalTheme.surfaceElevated
            statusDot.backgroundColor = warmOnline ? KBBrutalTheme.lime : KBBrutalTheme.surface
            statusLabel.textColor = KBBrutalTheme.textPrimary
            if state.phase == .ready && !state.liveText.isEmpty {
                statusLabel.text = "已上屏"
                statusDot.backgroundColor = KBBrutalTheme.lime
            } else if warmOnline {
                statusLabel.text = mode == .translateToEnglish ? "喷喷就绪 · 英文直译" : "喷喷已就绪"
            } else {
                statusLabel.text = "待机已断开 · 点下方恢复"
                statusLabel.textColor = KBBrutalTheme.textSecondary
            }
            let title: String
            if warmOnline {
                title = mode == .translateToEnglish ? "原地开喷 → EN" : "原地开喷"
            } else {
                title = mode == .translateToEnglish ? "恢复并译英文" : "恢复并开喷"
            }
            setPrimaryButton(
                title: title,
                symbol: "mic.fill",
                fillColor: KBBrutalTheme.primary,
                foregroundColor: KBBrutalTheme.onPrimary
            )
            cancelButton.isHidden = true
            primaryButton.isEnabled = true

        case .recording:
            statusBar.brutalFillColor = KBBrutalTheme.yellowSoft
            statusDot.backgroundColor = KBBrutalTheme.primary
            statusLabel.textColor = KBBrutalTheme.textPrimary
            statusLabel.text = state.liveText.isEmpty ? "正在录音…" : state.liveText
            setPrimaryButton(
                title: "结束并上屏",
                symbol: "stop.fill",
                fillColor: KBBrutalTheme.primary,
                foregroundColor: KBBrutalTheme.onPrimary
            )
            cancelButton.isHidden = false
            primaryButton.isEnabled = true

        case .finalizing, .polishing:
            statusBar.brutalFillColor = KBBrutalTheme.surfaceElevated
            statusDot.backgroundColor = KBBrutalTheme.lilac
            statusLabel.textColor = KBBrutalTheme.textPrimary
            statusLabel.text = state.statusMessage.isEmpty ? "正在整理…" : state.statusMessage
            setPrimaryButton(
                title: "正在整理…",
                symbol: "sparkles",
                fillColor: KBBrutalTheme.lilac,
                foregroundColor: KBBrutalTheme.inkOnBright
            )
            cancelButton.isHidden = true
            primaryButton.isEnabled = false

        case .error:
            let warmOnline = hasFullAccess && state.isWarmSessionOnline()
            statusBar.brutalFillColor = KBBrutalTheme.surfaceElevated
            statusDot.backgroundColor = KBBrutalTheme.danger
            statusLabel.textColor = KBBrutalTheme.danger
            statusLabel.text = state.errorMessage ?? "处理失败，可点下方重试"
            setPrimaryButton(
                title: warmOnline ? "原地重试开喷" : "恢复并开喷",
                symbol: "mic.fill",
                fillColor: KBBrutalTheme.primary,
                foregroundColor: KBBrutalTheme.onPrimary
            )
            cancelButton.isHidden = true
            primaryButton.isEnabled = true
        }
    }

    // MARK: - Actions

    @objc private func handlePrimaryTap() {
        setSymbolMenuVisible(false, animated: true)
        onAction?(.primaryTap)
    }

    @objc private func handleCancelTap() {
        setSymbolMenuVisible(false, animated: true)
        onAction?(.cancelTap)
    }

    @objc private func handleToggleMode() {
        setSymbolMenuVisible(false, animated: true)
        onAction?(.toggleMode)
    }

    @objc private func handleOpenSettings() {
        setSymbolMenuVisible(false, animated: true)
        onAction?(.openSettings)
    }

    @objc private func handleDismissKeyboard() {
        setSymbolMenuVisible(false, animated: false)
        onAction?(.dismissKeyboard)
    }

    @objc private func handleToggleSymbolMenu() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        setSymbolMenuVisible(!isSymbolMenuVisible, animated: true)
    }

    @objc private func handleQuickSymbolTap(_ sender: UIButton) {
        guard sender.tag >= 0 && sender.tag < quickSymbolItems.count else { return }
        let value = quickSymbolItems[sender.tag].value
        setSymbolMenuVisible(false, animated: true)
        if value == "\n" {
            onAction?(.insertNewline)
        } else {
            onAction?(.insertQuickSymbol(value))
        }
    }

    @objc private func handleUndoTap() {
        setSymbolMenuVisible(false, animated: true)
        onAction?(.undoLastInsertion)
    }

    @objc private func handleReturnTap() {
        setSymbolMenuVisible(false, animated: true)
        onAction?(.returnTap)
    }

    @objc private func handleBackspaceDown() {
        setSymbolMenuVisible(false, animated: true)
        onAction?(.backspaceTap)
        backspaceTask?.cancel()
        backspaceTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(350))
            while !Task.isCancelled {
                self?.onAction?(.backspaceTap)
                try? await Task.sleep(for: .milliseconds(80))
            }
        }
    }

    @objc private func handleBackspaceUp() {
        backspaceTask?.cancel()
        backspaceTask = nil
    }
}
