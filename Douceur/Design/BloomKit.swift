import SwiftUI

// Общие детали «Гибрида»: шрифт заголовков, шапка листов, чёрный переключатель,
// точки оценки, строка «название — значение справа».

extension Font {
    /// Playfair Display — только для заголовков экранов и листов, независимо от размера.
    static func display(size: CGFloat, weight: Font.Weight = .medium) -> Font {
        let ui = AppFont.uiFont(family: AppFont.titleFamily, size: size, weight: weight)
        guard ui.familyName == AppFont.titleFamily else { return .system(size: size, weight: weight, design: .serif) }
        return Font(ui)
    }
}

/// Шапка листа, как у «Оттенка»: заголовок Playfair слева, чёрная капсула «Готово» справа.
struct BloomSheetHeader: View {
    var title: String
    var doneTitle = L("Готово")
    var doneDisabled = false
    /// Крестик «Закрыть» слева от кнопки (QA run 10: из листа выходили только свайпом).
    var onCancel: (() -> Void)? = nil
    var onDone: () -> Void

    var body: some View {
        HStack(alignment: .center) {
            Text(title)
                .font(.display(size: 28))
                .foregroundStyle(Color.bloomInk)
                .lineLimit(1)
                .minimumScaleFactor(0.55)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 12)
            if let onCancel {
                Button(action: onCancel) {
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Color.bloomInk)
                        .frame(width: 40, height: 40)
                        .background(Color.bloomCanvas, in: Circle())
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L("Закрыть"))
            }
            Button(action: onDone) {
                Text(doneTitle)
                    .font(.app(size: 15, weight: .semibold))
                    .lineLimit(1)
                    .fixedSize()
                    .foregroundStyle(Color.bloomOnInk)
                    .padding(.horizontal, 18)
                    .frame(height: 40)
                    .background(Color.bloomInk.opacity(doneDisabled ? 0.45 : 1), in: Capsule())
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .disabled(doneDisabled)
        }
        .padding(.top, 20)
    }
}

/// Чёрный переключатель (никакого фиолетового).
struct InkToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button {
            withAnimation(.snappy(duration: 0.2)) { configuration.isOn.toggle() }
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        } label: {
            ZStack(alignment: configuration.isOn ? .trailing : .leading) {
                Capsule()
                    .fill(configuration.isOn ? Color.bloomInk : Color(light: 0xE3E2E8, dark: DarkTheme.pick(0x3A393F, 0x3B3648)))
                    .frame(width: 50, height: 30)
                Circle()
                    .fill(Color.bloomCard)
                    .frame(width: 24, height: 24)
                    .padding(3)
            }
            .frame(width: 50, height: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) { configuration.label }
        }
    }
}

/// Строка белой карточки: название слева, значение справа (Manrope 15, приглушённое) и шеврон.
struct BloomValueRow: View {
    var title: String
    var value: String
    var subtitle: String? = nil
    var chevron = true
    var chevronRotated = false

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                    .lineLimit(1).minimumScaleFactor(0.85)
                if let subtitle {
                    Text(subtitle).font(.app(size: 13)).foregroundStyle(Color.bloomMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 8)
            Text(value).font(.app(size: 15)).foregroundStyle(Color.bloomMuted).lineLimit(1)
            if chevron {
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color.bloomChevron)
                    .rotationEffect(.degrees(chevronRotated ? 90 : 0))
                    .accessibilityHidden(true)
            }
        }
        .frame(minHeight: 54)
        .contentShape(Rectangle())
    }
}

// MARK: - Точки оценки

/// Пять точек 10 pt с шагом 8: заполненные #111, пустые #E5E5EA.
/// Нажатие по ряду ставит оценку; повтор по выбранной точке сбрасывает.
struct RatingDots: View {
    var value: Int
    var dot: CGFloat = 10
    var spacing: CGFloat = 8
    var title = L("Оценка")
    /// nil — только показ.
    var onChange: ((Int) -> Void)? = nil

    private var width: CGFloat { dot * 5 + spacing * 4 }

    var body: some View {
        let dots = HStack(spacing: spacing) {
            ForEach(1...5, id: \.self) { score in
                Circle()
                    .fill(score <= value ? Color.bloomInk : Color.dotEmpty)
                    .frame(width: dot, height: dot)
            }
        }
        .frame(width: width, alignment: .leading)

        if let onChange {
            dots
                .frame(height: 44)
                .padding(.horizontal, 6)
                .contentShape(Rectangle())
                .onTapGesture { location in
                    let x = location.x - 6 + spacing / 2
                    let score = min(max(Int(x / (dot + spacing)) + 1, 1), 5)
                    onChange(score == value ? 0 : score)
                    UISelectionFeedbackGenerator().selectionChanged()
                }
                .padding(.horizontal, -6)
                .accessibilityElement()
                .accessibilityLabel(title)
                .accessibilityValue(value == 0 ? L("нет") : L("\(value) из 5"))
                .accessibilityAdjustableAction { direction in
                    switch direction {
                    case .increment: onChange(min(value + 1, 5))
                    case .decrement: onChange(max(value - 1, 0))
                    @unknown default: break
                    }
                }
        } else {
            dots
                .accessibilityElement()
                .accessibilityLabel(title)
                .accessibilityValue(value == 0 ? L("нет") : L("\(value) из 5"))
        }
    }
}

/// «4,0» и маленькие точки — одинаково в карточке, списках и «Любимом».
struct RatingInline: View {
    var rating: Double
    var textSize: CGFloat = 13
    var dot: CGFloat = 6
    var body: some View {
        HStack(spacing: 6) {
            Text(BloomFormat.rating(rating)).font(.app(size: textSize, weight: .semibold))
                .foregroundStyle(Color.bloomInk)
            // r9: тёплые звёзды вместо чёрных точек — как в карточке.
            RatingStars(value: Int(rating.rounded()), size: dot * 1.6, spacing: -2)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L("Оценка \(BloomFormat.rating(rating)) из 5"))
    }
}

extension BloomFormat {
    static func rating(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(1)).locale(AppLocale.current))
    }
}

/// Пустое состояние с персонажем: только там, где ещё ничего нет.
struct OrbEmptyState: View {
    var title: String
    var message: String? = nil
    var orbSize: CGFloat = 76
    var body: some View {
        VStack(spacing: 10) {
            TravelOrb(size: orbSize)
                .padding(.bottom, 6)
            Text(title).font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                .multilineTextAlignment(.center)
            if let message, !message.isEmpty {
                Text(message).font(.app(size: 15)).foregroundStyle(Color.bloomMuted)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
        .padding(.horizontal, 20)
        .accessibilityElement(children: .combine)
    }
}

/// Пустое состояние без персонажа: одна фраза.
struct QuietEmptyState: View {
    var title: String
    var message: String? = nil
    var body: some View {
        VStack(spacing: 6) {
            Text(title).font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
            if let message, !message.isEmpty {
                Text(message).font(.app(size: 15)).foregroundStyle(Color.bloomMuted)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 32)
        .padding(.horizontal, 20)
        .accessibilityElement(children: .combine)
    }
}

/// Единое определение «на полке»: всё, что не закончилось и не в архиве.
extension Product {
    var isOnShelf: Bool { state.isActive }
}

/// Нижний запас под меню и закреплённые кнопки.
enum BloomInsets {
    static let tabBar: CGFloat = 120
}

/// Белая плитка карточки средства («Сегодня», оценка). Днём просто белая с тонкой линией (27.12),
/// ночью прежняя очень лёгкая пастельная аура.
struct PastelAuraFill: View {
    var cornerRadius: CGFloat = 24
    /// Сдвиг цветов, чтобы соседние плитки не были одинаковыми (тёмная тема).
    var variant = 0
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        if scheme == .light || DarkTheme.graphite {
            shape.fill(Color.bloomCard)
                .overlay(shape.strokeBorder(Color.bloomCardLine, lineWidth: 1))
        } else {
            let a = variant % 2 == 0 ? Color(hex: 0xFFD9CC) : Color(hex: 0xE6DDFF)
            let b = variant % 2 == 0 ? Color(hex: 0xEADFFF) : Color(hex: 0xFFDDE9)
            ZStack {
                Color.bloomCard
                RadialGradient(colors: [a.opacity(0.55), a.opacity(0)], center: .topLeading, startRadius: 0, endRadius: 160)
                RadialGradient(colors: [b.opacity(0.5), b.opacity(0)], center: .bottomTrailing, startRadius: 0, endRadius: 170)
            }
            .clipShape(shape)
        }
    }
}

/// Подложка под часами и индикаторами: прокрученный текст не налезает на статус-бар (BUG-25).
struct StatusBarScrim: View {
    var body: some View {
        GeometryReader { geo in
            // Ревью r10 (10б): не стекло — оно размывало фото в серое пятно под статус-баром; просто фон экрана.
            Rectangle()
                .fill(Color.bloomCanvas)
                .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.7),
                                             .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom))
                .frame(height: geo.safeAreaInsets.top + 10)
                .ignoresSafeArea(edges: .top)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
