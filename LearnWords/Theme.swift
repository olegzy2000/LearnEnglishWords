import SwiftUI
import UIKit

/// Дизайн-система приложения: тёмно-зелёная палитра в стиле Quizlet.
/// Интерфейс всегда тёмный: фон — тёмно-зелёный, основной текст — белый,
/// поверхности набраны разными оттенками зелёного.
enum Theme {
    // MARK: Фон и поверхности (оттенки тёмно-зелёного)

    /// Основной тёмно-зелёный фон экранов.
    static let background = Color(hex: 0x0B3126)
    /// Самый тёмный оттенок: tab bar, глубокие акценты.
    static let backgroundDeep = Color(hex: 0x07231B)
    /// Более светлый оттенок фона: шапки, градиенты.
    static let backgroundLight = Color(hex: 0x11463A)
    /// Фон карточек и строк списков.
    static let card = Color(hex: 0x123F31)
    /// Мягкая зелёная заливка: чипы, плашки, бейджи.
    static let softFill = Color(hex: 0x18493A)
    /// Тонкая обводка карточек и разделителей.
    static let border = Color(hex: 0x1F5A47)

    // MARK: Акценты

    /// Основной акцент: кнопки, активные элементы, прогресс.
    static let primary = Color(hex: 0x2E9E6B)
    /// Глубокий акцент: выбранные чипы, градиенты.
    static let primaryDark = Color(hex: 0x1B5E45)
    /// Светло-мятный акцент: подписи и иконки на тёмном фоне.
    static let primaryMid = Color(hex: 0x6FD3A3)

    // MARK: Текст

    /// Основной цвет текста — белый.
    static let textPrimary = Color.white
    /// Второстепенный текст.
    static let textSecondary = Color.white.opacity(0.72)
    /// Подсказки и третичный текст.
    static let textTertiary = Color.white.opacity(0.5)

    // MARK: Семантика

    /// Верно / предупреждение / ошибка.
    static let success = Color(hex: 0x4FC98A)
    static let warning = Color(hex: 0xF2B24C)
    static let danger = Color(hex: 0xE8705F)
    /// Звёздочка избранного.
    static let star = Color(hex: 0xF5B81A)

    /// Градиент для «геройских» карточек (сводка, иконка).
    static let heroGradient = LinearGradient(
        colors: [Color(hex: 0x1E7A55), Color(hex: 0x0F4C35)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}

extension Color {
    init(hex: UInt32) {
        self.init(uiColor: UIColor(hex: hex))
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
    var color: Color = .white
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
            .shadow(color: Color.black.opacity(0.25), radius: 10, x: 0, y: 4)
    }

    /// Фон экрана: тёмно-зелёный.
    func screenBackground() -> some View {
        self.background(Theme.background.ignoresSafeArea())
    }

    /// Стилизованный фон для Form/List: скрывает системный серый фон
    /// и подкладывает тёмно-зелёный экран. Фон самих строк задаётся
    /// построчно через `brandRowBackground()`: в grouped-формах iOS
    /// модификатор на самом Form к строкам не применяется.
    func brandFormBackground() -> some View {
        self
            .scrollContentBackground(.hidden)
            .background(Theme.background.ignoresSafeArea())
    }

    /// Строка формы-карточки: зелёный фон и фирменный разделитель.
    func brandRowBackground() -> some View {
        self
            .listRowBackground(Theme.card)
            .listRowSeparatorTint(Theme.border)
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
            .background(isOn ? Theme.primary : Theme.softFill)
            .foregroundStyle(Color.white)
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
    var color: Color = Theme.primaryMid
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
