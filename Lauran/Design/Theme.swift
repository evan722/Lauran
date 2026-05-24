import SwiftUI

enum LauranTheme {
    static let background = Color(red: 248 / 255, green: 250 / 255, blue: 252 / 255)
    static let cardBackground = Color.white
    static let text = Color(red: 15 / 255, green: 23 / 255, blue: 42 / 255)
    static let textSecondary = Color(red: 71 / 255, green: 85 / 255, blue: 105 / 255)
    static let primary = Color(red: 37 / 255, green: 99 / 255, blue: 235 / 255)
    static let primaryPressed = Color(red: 29 / 255, green: 78 / 255, blue: 216 / 255)
    static let border = Color(red: 203 / 255, green: 213 / 255, blue: 225 / 255)
    static let success = Color(red: 22 / 255, green: 163 / 255, blue: 74 / 255)
    static let warning = Color(red: 217 / 255, green: 119 / 255, blue: 6 / 255)
    static let error = Color(red: 220 / 255, green: 38 / 255, blue: 38 / 255)

    static let cornerRadius: CGFloat = 16
    static let cardPadding: CGFloat = 20
    static let sectionSpacing: CGFloat = 24
    static let itemSpacing: CGFloat = 16
    static let minTouchTarget: CGFloat = 44

    static let bodyFont = Font.system(size: 18, weight: .regular)
    static let bodyBoldFont = Font.system(size: 18, weight: .semibold)
    static let headingFont = Font.system(size: 24, weight: .bold)
    static let subheadingFont = Font.system(size: 20, weight: .semibold)
    static let captionFont = Font.system(size: 16, weight: .regular)
    static let buttonFont = Font.system(size: 18, weight: .semibold)
}

struct LauranCard<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .padding(LauranTheme.cardPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(LauranTheme.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: LauranTheme.cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: LauranTheme.cornerRadius, style: .continuous)
                    .stroke(LauranTheme.border, lineWidth: 1)
            )
    }
}

struct LauranPrimaryButton: View {
    let title: String
    let accessibilityHint: String?
    let isEnabled: Bool
    let action: () -> Void

    init(
        _ title: String,
        accessibilityHint: String? = nil,
        isEnabled: Bool = true,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.accessibilityHint = accessibilityHint
        self.isEnabled = isEnabled
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(LauranTheme.buttonFont)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(minHeight: LauranTheme.minTouchTarget)
                .background(isEnabled ? LauranTheme.primary : LauranTheme.border)
                .clipShape(RoundedRectangle(cornerRadius: LauranTheme.cornerRadius, style: .continuous))
        }
        .disabled(!isEnabled)
        .accessibilityLabel(title)
        .accessibilityHint(accessibilityHint ?? "")
        .accessibilityAddTraits(.isButton)
    }
}

struct LauranSecondaryButton: View {
    let title: String
    let accessibilityHint: String?
    let isEnabled: Bool
    let action: () -> Void

    init(
        _ title: String,
        accessibilityHint: String? = nil,
        isEnabled: Bool = true,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.accessibilityHint = accessibilityHint
        self.isEnabled = isEnabled
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(LauranTheme.buttonFont)
                .foregroundStyle(LauranTheme.text)
                .frame(maxWidth: .infinity)
                .frame(minHeight: LauranTheme.minTouchTarget)
                .background(LauranTheme.cardBackground)
                .clipShape(RoundedRectangle(cornerRadius: LauranTheme.cornerRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: LauranTheme.cornerRadius, style: .continuous)
                        .stroke(LauranTheme.border, lineWidth: 2)
                )
        }
        .disabled(!isEnabled)
        .accessibilityLabel(title)
        .accessibilityHint(accessibilityHint ?? "")
        .accessibilityAddTraits(.isButton)
    }
}

struct LauranSectionHeading: View {
    let title: String

    var body: some View {
        Text(title)
            .font(LauranTheme.subheadingFont)
            .foregroundStyle(LauranTheme.text)
            .accessibilityAddTraits(.isHeader)
    }
}

struct LauranStatusBadge: View {
    let text: String
    let style: Style

    enum Style {
        case neutral, active, success, warning, error

        var foreground: Color {
            switch self {
            case .neutral: LauranTheme.textSecondary
            case .active: LauranTheme.primary
            case .success: LauranTheme.success
            case .warning: LauranTheme.warning
            case .error: LauranTheme.error
            }
        }

        var background: Color {
            foreground.opacity(0.12)
        }
    }

    var body: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(style.foreground)
                .frame(width: 10, height: 10)
                .accessibilityHidden(true)
            Text(text)
                .font(LauranTheme.bodyBoldFont)
                .foregroundStyle(style.foreground)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(style.background)
        .clipShape(Capsule())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Status: \(text)")
    }
}

struct LauranScreenBackground: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(LauranTheme.background.ignoresSafeArea())
    }
}

extension View {
    func lauranScreenBackground() -> some View {
        modifier(LauranScreenBackground())
    }
}
