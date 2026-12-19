import SwiftUI
import UIKit

/// Дизайн-система приложения: светлая пастельная палитра по референсу img.png.
/// Интерфейс всегда светлый: тёплый светло-серый фон с переходом в белый,
/// почти чёрный текст, мягкий зелёный акцент и чёрные pill-кнопки.
enum Theme {
    // MARK: Фон и поверхности

    /// Основной светлый фон экранов (тёплый серый).
    static let background = Color(hex: 0xEFECEA)
    /// Верхняя точка фонового градиента (как на референсе).
    static let backgroundTop = Color(hex: 0xE6E2E0)
    /// Нижняя точка фонового градиента.
    static let backgroundBottom = Color(hex: 0xFBFAF9)
    /// Фон нижней панели (tab bar).
    static let backgroundDeep = Color(hex: 0xFFFFFF)
    /// Более светлый оттенок фона: шапки.
    static let backgroundLight = Color(hex: 0xF7F5F4)
    /// Фон карточек и строк списков.
    static let card = Color(hex: 0xFFFFFF)
    /// Мягкая зелёно-серая заливка: чипы, плашки, бейджи.
    static let softFill = Color(hex: 0xEDF1EC)
    /// Тонкая обводка карточек и разделителей.
    static let border = Color(hex: 0xE4E1DF)

    // MARK: Акценты

    /// Основной зелёный акцент (цвет «пушистого шара»): тумблеры, чипы, прогресс.
    static let primary = Color(hex: 0x62AB76)
    /// Глубокий зелёный акцент: градиенты, нажатые состояния.
    static let primaryDark = Color(hex: 0x3E7F55)
    /// Зелёный для текста и иконок на светлом фоне.
    static let primaryMid = Color(hex: 0x3E8E5F)
    /// Чёрная pill-кнопка CTA (как «Continue» на референсе).
    static let cta = Color(hex: 0x111111)

    // MARK: Текст

    /// Основной цвет текста — почти чёрный.
    static let textPrimary = Color(hex: 0x141414)
    /// Второстепенный текст.
    static let textSecondary = Color(hex: 0x141414).opacity(0.62)
    /// Подсказки и третичный текст.
    static let textTertiary = Color(hex: 0x141414).opacity(0.45)

    // MARK: Семантика

    /// Верно / предупреждение / ошибка.
    static let success = Color(hex: 0x2E9E63)
    static let warning = Color(hex: 0xC8861E)
    static let danger = Color(hex: 0xE2675A)
    /// Звёздочка избранного.
    static let star = Color(hex: 0xF2B01E)

    /// Градиент для «геройских» карточек (сводка, иконка).
    static let heroGradient = LinearGradient(
        colors: [Color(hex: 0x8CC79B), Color(hex: 0x4F9B6C)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    /// Градиентная шкала с референса: красный → оранжевый → жёлтый → светло-зелёный.
    static let sliderGradient = LinearGradient(
        colors: [Color(hex: 0xF2685C), Color(hex: 0xF59B4C), Color(hex: 0xF3CE63), Color(hex: 0xB9E3B2)],
        startPoint: .leading,
        endPoint: .trailing
    )

    /// Фон экрана: мягкий вертикальный градиент «серый сверху → белый снизу».
    static let screenGradient = LinearGradient(
        colors: [backgroundTop, background, backgroundBottom],
        startPoint: .top,
        endPoint: .bottom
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

/// Основная кнопка: чёрная капсула во всю ширину, белый текст (как «Continue» на референсе).
struct PrimaryButtonStyle: ButtonStyle {
    var color: Color = Theme.cta
    var textColor: Color = .white

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.headline, design: .rounded).weight(.bold))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
            .padding(.horizontal, 20)
            .background(configuration.isPressed ? color.opacity(0.82) : color)
            .foregroundStyle(textColor)
            .clipShape(Capsule())
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// Второстепенная кнопка: мягкая заливка, тёмный текст, капсула.
struct SoftButtonStyle: ButtonStyle {
    var color: Color = Theme.textPrimary
    var fill: Color = Theme.softFill

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.headline, design: .rounded).weight(.bold))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
            .padding(.horizontal, 20)
            .background(configuration.isPressed ? fill.opacity(0.6) : fill)
            .foregroundStyle(color)
            .clipShape(Capsule())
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
            .shadow(color: Color.black.opacity(0.07), radius: 14, x: 0, y: 6)
    }

    /// Фон экрана: мягкий градиент «серый сверху → белый снизу».
    func screenBackground() -> some View {
        self.background(Theme.screenGradient.ignoresSafeArea())
    }

    /// Стилизованный фон для Form/List: скрывает системный фон и подкладывает
    /// фирменный градиент. Фон самих строк задаётся построчно через
    /// `brandRowBackground()`: в grouped-формах iOS модификатор на самом Form
    /// к строкам не применяется.
    func brandFormBackground() -> some View {
        self
            .scrollContentBackground(.hidden)
            .background(Theme.screenGradient.ignoresSafeArea())
    }

    /// Строка формы-карточки: белый фон и фирменный разделитель.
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
            .background(isOn ? Theme.cta : Theme.softFill)
            .foregroundStyle(isOn ? Color.white : Theme.textPrimary)
            .clipShape(Capsule())
    }
}

/// Полоса прогресса: градиентная шкала с референса (красный → жёлтый → зелёный).
struct BrandProgressBar: View {
    let value: Double
    var height: CGFloat = 8

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.border)
                Capsule()
                    .fill(Theme.sliderGradient)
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
