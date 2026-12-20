import SwiftUI
import UIKit

/// Expressive Neo-Brutalist design system for 喷喷 (PenPen), inspired by Figma Config / Riso poster energy:
/// crisp ink borders, solid zero-blur hard offset shadows with tactile press-down physics,
/// high-contrast punchy color blocks, and bold display typography.
enum PenPenTheme {
    // MARK: - Base Surfaces

    /// Bright poster chalk-cream in light mode; deep graphic charcoal in dark mode.
    static let canvas = Color(lightHex: 0xFAF8F0, darkHex: 0x16161B)
    /// Recessed input/track surface.
    static let surface = Color(lightHex: 0xEFECE1, darkHex: 0x22222A)
    /// Crisp elevated card surface.
    static let surfaceElevated = Color(lightHex: 0xFFFFFF, darkHex: 0x24242D)

    // MARK: - Ink, Borders & Hard Shadows

    static let textPrimary = Color(lightHex: 0x141414, darkHex: 0xF5F3EC)
    static let textSecondary = Color(lightHex: 0x4A4843, darkHex: 0xB5B1A6)
    static let textTertiary = Color(lightHex: 0x737069, darkHex: 0x827F77)

    /// Crisp Neo-Brutalist stroke color.
    static let ink = Color(lightHex: 0x141414, darkHex: 0xECE9DF)
    /// Solid hard-offset shadow color.
    static let hardShadow = Color(lightHex: 0x141414, darkHex: 0x050507)
    /// Always-dark ink for text placed onto bright Neo-Brutalist color blocks (lime, yellow, lilac, sky).
    static let inkOnBright = Color(hex: 0x141414)
    /// Subtle hairline inside cards (still crisper than soft editorial grey).
    static let divider = Color(
        light: UIColor(red: 20 / 255, green: 20 / 255, blue: 20 / 255, alpha: 0.16),
        dark: UIColor(red: 236 / 255, green: 233 / 255, blue: 223 / 255, alpha: 0.18)
    )

    // MARK: - Figma-Inspired Punchy Color Blocks

    /// Signature PenPen Blazing Orange-Red (matches woodblock shouting-mouth AppIcon).
    static let primary = Color(lightHex: 0xFF4D1C, darkHex: 0xFF5A2C)
    static let onPrimary = Color(hex: 0xFFFFFF)
    static let primarySoft = Color(lightHex: 0xFFE3D8, darkHex: 0x4A2217)

    /// Electric Acid Lime — ready, standby online, connection verified.
    static let lime = Color(lightHex: 0xC8FA50, darkHex: 0xB8F03E)
    static let limeSoft = Color(lightHex: 0xEBFCC2, darkHex: 0x263514)
    static let limeInk = Color(lightHex: 0x1E4609, darkHex: 0xC8FA50)

    /// Figma Butter Yellow — active mode highlights, accents, notices.
    static let yellow = Color(lightHex: 0xFFE14D, darkHex: 0xF5D53B)
    static let yellowSoft = Color(lightHex: 0xFFF4BD, darkHex: 0x3A3214)

    /// Electric Lilac — LLM polish & English translation accent.
    static let lilac = Color(lightHex: 0xC2A8FF, darkHex: 0xB496FF)
    static let lilacSoft = Color(lightHex: 0xEFE7FF, darkHex: 0x2C2342)

    /// Bright Sky — system & utility accents.
    static let sky = Color(lightHex: 0x7CCBFF, darkHex: 0x66BEFA)
    static let skySoft = Color(lightHex: 0xDEF2FF, darkHex: 0x192E3D)

    /// Punchy Coral-Red — errors and destructive states.
    static let danger = Color(lightHex: 0xE62E2D, darkHex: 0xFF5C5C)
    static let dangerSoft = Color(lightHex: 0xFFD9D9, darkHex: 0x451A1C)

    // MARK: - Spacing & Radii

    enum Spacing {
        static let xxs: CGFloat = 4
        static let xs: CGFloat = 8
        static let sm: CGFloat = 12
        static let md: CGFloat = 16
        static let lg: CGFloat = 20
        static let xl: CGFloat = 24
        static let xxl: CGFloat = 32
    }

    enum Radius {
        static let xs: CGFloat = 6
        static let sm: CGFloat = 8
        static let md: CGFloat = 12
        static let lg: CGFloat = 16
    }

    enum Stroke {
        static let regular: CGFloat = 1.6
        static let bold: CGFloat = 2.2
    }

    // MARK: - Bold Expressive Typography

    static func displayTitle(_ size: CGFloat = 28) -> Font {
        .system(size: size, weight: .black, design: .rounded)
    }

    static func sectionTitle() -> Font {
        .system(size: 12.5, weight: .heavy, design: .default)
    }

    static func transcriptBody() -> Font {
        .system(size: 18, weight: .medium, design: .default)
    }

    static func excerpt() -> Font {
        .system(size: 13.5, weight: .medium, design: .default)
    }

    static func monoBadge(_ size: CGFloat = 11.5) -> Font {
        .system(size: size, weight: .bold, design: .monospaced)
    }

    // MARK: - System Appearance Configuration

    @MainActor
    static func configureSystemAppearance() {
        let tabAppearance = UITabBarAppearance()
        tabAppearance.configureWithOpaqueBackground()
        tabAppearance.backgroundColor = UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(hex: 0x16161B) : UIColor(hex: 0xFAF8F0)
        }
        tabAppearance.shadowColor = UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 236 / 255, green: 233 / 255, blue: 223 / 255, alpha: 0.25)
                : UIColor(hex: 0x141414)
        }
        UITabBar.appearance().standardAppearance = tabAppearance
        UITabBar.appearance().scrollEdgeAppearance = tabAppearance

        let navAppearance = UINavigationBarAppearance()
        navAppearance.configureWithOpaqueBackground()
        navAppearance.backgroundColor = UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(hex: 0x16161B) : UIColor(hex: 0xFAF8F0)
        }
        navAppearance.shadowColor = UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 236 / 255, green: 233 / 255, blue: 223 / 255, alpha: 0.25)
                : UIColor(hex: 0x141414)
        }
        navAppearance.titleTextAttributes = [
            .foregroundColor: UIColor { traits in
                traits.userInterfaceStyle == .dark ? UIColor(hex: 0xF5F3EC) : UIColor(hex: 0x141414)
            },
            .font: UIFont.systemFont(ofSize: 17, weight: .heavy)
        ]
        UINavigationBar.appearance().standardAppearance = navAppearance
        UINavigationBar.appearance().scrollEdgeAppearance = navAppearance
    }
}

// MARK: - Color Hex Extensions

extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: alpha
        )
    }

    init(lightHex: UInt32, darkHex: UInt32) {
        self.init(
            light: UIColor(hex: lightHex),
            dark: UIColor(hex: darkHex)
        )
    }

    init(light: UIColor, dark: UIColor) {
        self.init(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? dark : light
        })
    }
}

extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1.0) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255.0,
            green: CGFloat((hex >> 8) & 0xFF) / 255.0,
            blue: CGFloat(hex & 0xFF) / 255.0,
            alpha: alpha
        )
    }
}

// MARK: - Core Neo-Brutalist Modifiers & Primitives

struct BrutalSurfaceModifier: ViewModifier {
    var fill: Color = PenPenTheme.surfaceElevated
    var radius: CGFloat = PenPenTheme.Radius.md
    var borderWidth: CGFloat = PenPenTheme.Stroke.regular
    var shadowOffset: CGFloat = 3

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content
            .background {
                if shadowOffset > 0 {
                    shape
                        .fill(PenPenTheme.hardShadow)
                        .offset(x: shadowOffset, y: shadowOffset)
                }
                shape
                    .fill(fill)
            }
            .overlay(
                shape.strokeBorder(PenPenTheme.ink, lineWidth: borderWidth)
            )
    }
}

extension View {
    func brutalSurface(
        fill: Color = PenPenTheme.surfaceElevated,
        radius: CGFloat = PenPenTheme.Radius.md,
        borderWidth: CGFloat = PenPenTheme.Stroke.regular,
        shadowOffset: CGFloat = 3
    ) -> some View {
        modifier(
            BrutalSurfaceModifier(
                fill: fill,
                radius: radius,
                borderWidth: borderWidth,
                shadowOffset: shadowOffset
            )
        )
    }
}

struct PenPenDivider: View {
    var bold: Bool = false

    var body: some View {
        Rectangle()
            .fill(bold ? PenPenTheme.ink : PenPenTheme.divider)
            .frame(height: bold ? 1.5 : 1)
    }
}

/// Bold locked-baseline Neo-Brutalist header shared across all 4 tabs.
struct PenPenPageHeader<TitleContent: View, TrailingContent: View>: View {
    private let titleContent: TitleContent
    private let trailingContent: TrailingContent

    init(
        @ViewBuilder title: () -> TitleContent,
        @ViewBuilder trailing: () -> TrailingContent
    ) {
        self.titleContent = title()
        self.trailingContent = trailing()
    }

    var body: some View {
        HStack(spacing: PenPenTheme.Spacing.sm) {
            titleContent
            Spacer(minLength: 8)
            trailingContent
        }
        .frame(height: 46)
        .padding(.horizontal, PenPenTheme.Spacing.lg)
        .padding(.top, 8)
        .padding(.bottom, 8)
    }
}

/// Chunky square Neo-Brutalist icon button for top bar actions.
struct PenPenHeaderIconButton: View {
    let systemName: String
    var fill: Color = PenPenTheme.surfaceElevated
    var iconColor: Color = PenPenTheme.textPrimary
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(iconColor)
                .frame(width: 36, height: 36)
                .brutalSurface(fill: fill, radius: 9, borderWidth: 1.5, shadowOffset: 2)
        }
        .buttonStyle(PenPenSpringPressStyle(pressOffset: 1.5))
    }
}

/// Stamp badge used beside titles or status headers (Figma sticker style).
struct PenPenStampBadge: View {
    let text: String
    var fill: Color = PenPenTheme.yellow
    var textColor: Color = PenPenTheme.inkOnBright

    var body: some View {
        Text(text)
            .font(PenPenTheme.monoBadge(11))
            .foregroundStyle(textColor)
            .padding(.horizontal, 8)
            .padding(.vertical, 3.5)
            .background(fill, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .strokeBorder(PenPenTheme.ink, lineWidth: 1.3)
            )
    }
}

/// Bold Neo-Brutalist filter chip pill.
struct PenPenFilterPill: View {
    let title: String
    let isActive: Bool
    var activeFill: Color = PenPenTheme.primary
    var activeText: Color = PenPenTheme.onPrimary
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 13, weight: .bold))
                .padding(.horizontal, 13)
                .frame(height: 32)
                .foregroundStyle(isActive ? activeText : PenPenTheme.textPrimary)
                .brutalSurface(
                    fill: isActive ? activeFill : PenPenTheme.surfaceElevated,
                    radius: 9,
                    borderWidth: 1.5,
                    shadowOffset: isActive ? 2.5 : 0
                )
        }
        .buttonStyle(.plain)
    }
}

/// Neo-Brutalist bordered search bar.
struct PenPenSearchBar: View {
    let placeholder: String
    @Binding var text: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(PenPenTheme.textPrimary)
            TextField(placeholder, text: $text)
                .font(.system(size: 14.5, weight: .medium))
                .foregroundStyle(PenPenTheme.textPrimary)
                .autocorrectionDisabled()
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 15))
                        .foregroundStyle(PenPenTheme.textSecondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 40)
        .brutalSurface(fill: PenPenTheme.surfaceElevated, radius: 10, borderWidth: 1.6, shadowOffset: 2)
    }
}

/// Vivid Figma-style square sticker icon badge for Settings rows.
struct PenPenSettingsIconBadge: View {
    let systemName: String
    var fill: Color = PenPenTheme.yellow
    var iconColor: Color = PenPenTheme.inkOnBright

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: 13.5, weight: .bold))
            .foregroundStyle(iconColor)
            .frame(width: 30, height: 30)
            .brutalSurface(fill: fill, radius: 8, borderWidth: 1.4, shadowOffset: 1.8)
    }
}

/// Neo-Brutalist grouped card with bold section header & hard offset shadow.
struct PenPenSectionCard<Content: View>: View {
    let title: String?
    let footer: String?
    var fill: Color = PenPenTheme.surfaceElevated
    private let content: Content

    init(
        title: String? = nil,
        footer: String? = nil,
        fill: Color = PenPenTheme.surfaceElevated,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.footer = footer
        self.fill = fill
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            if let title, !title.isEmpty {
                Text(title)
                    .font(PenPenTheme.sectionTitle())
                    .foregroundStyle(PenPenTheme.textPrimary)
                    .padding(.leading, 2)
            }

            content
                .brutalSurface(
                    fill: fill,
                    radius: PenPenTheme.Radius.md,
                    borderWidth: PenPenTheme.Stroke.regular,
                    shadowOffset: 3
                )
                .padding(.trailing, 3)
                .padding(.bottom, 3)

            if let footer, !footer.isEmpty {
                Text(footer)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(PenPenTheme.textSecondary)
                    .lineSpacing(3)
                    .padding(.horizontal, 2)
            }
        }
    }
}

/// Neo-Brutalist two-option toggle switcher with vivid Butter Yellow active block.
struct PenPenSegmentedControl<Option: Hashable>: View {
    let options: [(value: Option, label: String)]
    @Binding var selection: Option
    var activeFill: Color = PenPenTheme.yellow
    var isDisabled: Bool = false

    @Namespace private var pillNamespace

    var body: some View {
        HStack(spacing: 4) {
            ForEach(options, id: \.value) { option in
                let isSelected = selection == option.value
                Button {
                    guard !isDisabled else { return }
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                        selection = option.value
                    }
                } label: {
                    Text(option.label)
                        .font(.system(size: 13.5, weight: isSelected ? .heavy : .semibold))
                        .foregroundStyle(isSelected ? PenPenTheme.inkOnBright : PenPenTheme.textSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 34)
                        .background {
                            if isSelected {
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(activeFill)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .strokeBorder(PenPenTheme.ink, lineWidth: 1.5)
                                    )
                                    .matchedGeometryEffect(id: "brutalSegment", in: pillNamespace)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(isDisabled)
            }
        }
        .padding(4)
        .brutalSurface(fill: PenPenTheme.surfaceElevated, radius: 12, borderWidth: 1.6, shadowOffset: 2.5)
        .padding(.trailing, 2.5)
        .padding(.bottom, 2.5)
        .opacity(isDisabled ? 0.65 : 1.0)
    }
}

/// Tactile press-down physics for Neo-Brutalist buttons (depresses into hard shadow on tap!).
struct PenPenBrutalButtonStyle: ButtonStyle {
    var fill: Color = PenPenTheme.primary
    var foreground: Color = PenPenTheme.onPrimary
    var shadowOffset: CGFloat = 3.5
    var height: CGFloat = 50
    var radius: CGFloat = PenPenTheme.Radius.md

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        let currentOffset: CGFloat = configuration.isPressed ? 0.5 : shadowOffset
        let pressShift: CGFloat = configuration.isPressed ? (shadowOffset - 0.5) : 0

        configuration.label
            .font(.system(size: 15.5, weight: .heavy))
            .foregroundStyle(foreground)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background {
                shape
                    .fill(PenPenTheme.hardShadow)
                    .offset(x: currentOffset, y: currentOffset)
                shape
                    .fill(fill)
            }
            .overlay(shape.strokeBorder(PenPenTheme.ink, lineWidth: PenPenTheme.Stroke.bold))
            .offset(x: pressShift, y: pressShift)
            .padding(.trailing, shadowOffset)
            .padding(.bottom, shadowOffset)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

/// Subtle physical press shift for compact square/pill buttons.
struct PenPenSpringPressStyle: ButtonStyle {
    var pressOffset: CGFloat = 2

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .offset(
                x: configuration.isPressed ? pressOffset : 0,
                y: configuration.isPressed ? pressOffset : 0
            )
            .animation(.easeOut(duration: 0.08), value: configuration.isPressed)
    }
}

/// Neo-Brutalist floating toast sticker.
struct PenPenToastPill: View {
    let icon: String
    let message: String
    var fill: Color = PenPenTheme.lime

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: icon)
                .font(.system(size: 13.5, weight: .black))
                .foregroundStyle(PenPenTheme.inkOnBright)
            Text(message)
                .font(.system(size: 13.5, weight: .heavy))
                .foregroundStyle(PenPenTheme.inkOnBright)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .brutalSurface(fill: fill, radius: 12, borderWidth: 1.8, shadowOffset: 3)
    }
}
