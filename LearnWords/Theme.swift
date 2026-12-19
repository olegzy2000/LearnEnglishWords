import SwiftUI
import UIKit

/// Дизайн-система приложения: тёмно-зелёная палитра в стиле Quizlet.
/// Цвета автоматически адаптируются к светлой и тёмной теме.
enum Theme {
    /// Основной тёмно-зелёный: кнопки, активные элементы, tab bar.
    static let primary = dynamic(light: 0x0F4C35, dark: 0x2E9E6B)
    /// Самый тёмный оттенок: градиенты, выбранные чипы.
    static let primaryDark = dynamic(light: 0x0A3626, dark: 0x1F6E4B)
    /// Средний оттенок: подписи стадий, второй акцент.
    static let primaryMid = dynamic(light: 0x1E7A54, dark: 0x4FB98A)
    /// Мягкая зелёная заливка: чипы, плашки, бейджи.
    static let softFill = dynamic(light: 0xDCEFE4, dark: 0x173026)
    /// Фон экранов.
    static let background = dynamic(light: 0xF3F8F5, dark: 0x0E1512)
    /// Фон карточек.
    static let card = dynamic(light: 0xFFFFFF, dark: 0x16211C)
    /// Тонкая обводка карточек.
    static let border = dynamic(light: 0xDDE9E1, dark: 0x24332B)
    /// Семантика: верно / предупреждение / ошибка.
    static let success = dynamic(light: 0x2F9E63, dark: 0x45C486)
    static let warning = dynamic(light: 0xD98A00, dark: 0xF0A93B)
    static let danger = dynamic(light: 0xC0453A, dark: 0xE56A5E)
    /// Звёздочка избранного.
    static let star = Color(red: 0.96, green: 0.72, blue: 0.1)

    /// Градиент для «геройских» карточек (сводка, иконка).
    static let heroGradient = LinearGradient(
        colors: [primaryMid, primaryDark],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    /// Цвет, который сам переключается между светлым и тёмным вариантом.
    static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light)
        })
    }
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255.0,
            green: CGFloat((hex >> 8) & 0xFF) / 255.0,
            blue: CGFloat(hex & 0xFF) / 255.0,
            alpha: 1
        )
    }
}

// MARK: - Кнопки

/// Основная кнопка: скруглённая, тёмно-зелёная, во всю ширину.
struct PrimaryButtonStyle: ButtonStyle {
    var color: Color = Theme.primary
    var textColor: Color = .white

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.headline, design: .rounded).weight(.bold))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .padding(.horizontal, 16)
            .background(configuration.isPressed ? color.opacity(0.85) : color)
            .foregroundStyle(textColor)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// Второстепенная кнопка: мягкая заливка, цветной текст.
struct SoftButtonStyle: ButtonStyle {
    var color: Color = Theme.primary
    var fill: Color = Theme.softFill

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.headline, design: .rounded).weight(.bold))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .padding(.horizontal, 16)
            .background(configuration.isPressed ? fill.opacity(0.6) : fill)
            .foregroundStyle(color)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

// MARK: - Карточки и фон

extension View {
    /// Белая карточка с обводкой и мягкой тенью.
    func cardStyle(padding: CGFloat = 16, radius: CGFloat = 20) -> some View {
        self
            .padding(padding)
            .background(Theme.card)
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .stroke(Theme.border, lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.06), radius: 10, x: 0, y: 4)
    }

    /// Фон экрана.
    func screenBackground() -> some View {
        self.background(Theme.background.ignoresSafeArea())
    }

    /// Стилизованный фон для Form/List: наш цвет вместо системного серого.
    func brandFormBackground() -> some View {
        self
            .scrollContentBackground(.hidden)
            .background(Theme.background.ignoresSafeArea())
    }
}

// MARK: - Общие элементы

/// Чип-фильтр (тематика, режим).
struct ChipLabel: View {
    let title: String
    var isOn: Bool

    var body: some View {
        Text(title)
            .font(.system(.subheadline, design: .rounded).weight(.semibold))
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(isOn ? Theme.primaryDark : Theme.softFill)
            .foregroundStyle(isOn ? Color.white : Theme.primary)
            .clipShape(Capsule())
    }
}

/// Полоса прогресса в фирменных цветах.
struct BrandProgressBar: View {
    let value: Double
    var height: CGFloat = 8

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.softFill)
                Capsule()
                    .fill(Theme.primary)
                    .frame(width: max(0, min(1, value)) * geo.size.width)
            }
        }
        .frame(height: height)
        .animation(.easeInOut(duration: 0.25), value: value)
    }
}

/// Круглая иконка на мягкой подложке (для пустых состояний и заголовков).
struct IconBadge: View {
    let systemName: String
    var color: Color = Theme.primary
    var size: CGFloat = 44

    var body: some View {
        ZStack {
            Circle()
                .fill(color.opacity(0.15))
                .frame(width: size, height: size)
            Image(systemName: systemName)
                .font(.system(size: size * 0.42, weight: .semibold))
                .foregroundStyle(color)
        }
    }
}
