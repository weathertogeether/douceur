import SwiftUI
import UIKit

/// Маленькие приятные моменты: мягкая тактильная отдача и редкие праздники.
/// Без «серий», счётчиков дней и штрафов: радость только за то, что человек уже сделал.
/// Тактильные отклики. Следуют системной настройке iOS («Звуки и тактильные сигналы»):
/// если вибрация выключена в системе, генераторы молчат сами. Тихо и редко: не на прокрутку и не на каждое касание.
enum Haptics {
    /// «Использовала сегодня», мягкие подтверждения.
    static func soft() { UIImpactFeedbackGenerator(style: .soft).impactOccurred() }
    /// Переключатели, значки, сегменты, вкладки, чипы, отметки ползунка.
    static func selection() { UISelectionFeedbackGenerator().selectionChanged() }
    /// «Закончилось», «Купила снова», «Выбросила».
    static func success() { UINotificationFeedbackGenerator().notificationOccurred(.success) }
    /// Перед удалением и другими необратимыми шагами.
    static func warning() { UINotificationFeedbackGenerator().notificationOccurred(.warning) }
    /// Двойной лёгкий отклик — для звёздочек в оценках (будущие ползунки показателей).
    static func celebrate() {
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.prepare()
        generator.impactOccurred(intensity: 0.7)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.09) { generator.impactOccurred(intensity: 1) }
    }
}

struct Celebration: Equatable {
    let id = UUID()
    /// Каким Спун показывается в плашке.
    var emotion: SpoonEmotion = .wow
    let title: String
    let subtitle: String
}

@MainActor
final class CelebrationCenter: ObservableObject {
    static let shared = CelebrationCenter()
    @Published var current: Celebration?
    private static let milestones: Set<Int> = [1, 5, 10, 25, 50, 100, 250]

    /// Праздник при росте полки на круглых числах.
    func shelfGrew(to count: Int) {
        guard Self.milestones.contains(count) else { return }
        let title = count == 1 ? L("Первая карточка") : L("\(count) \(productWord(count)) на полке")
        let lines = count == 1
            ? [L("Полка начата. Остальное можно заполнить позже.")]
            : [L("Ваша коллекция растёт."), L("Красивая полка получается."), L("Так держать, без спешки.")]
        let subtitle = lines.randomElement() ?? ""
        show(Celebration(title: title, subtitle: subtitle))
    }

    /// Баночка ушла в архив — мягкая радость за использованное.
    func archived(total: Int) {
        let subtitle = total == 1 ? L("Это первая баночка в архиве.") : L("Использовано: \(total). Можно подумать, что взять дальше.")
        // Отклик уже был в момент «Закончилось» — второй через 5 секунд не нужен.
        show(Celebration(emotion: .joy, title: L("Дошло до конца"), subtitle: subtitle),
             haptic: false)
    }

    func show(_ celebration: Celebration, haptic: Bool = true) {
        if haptic { Haptics.success() }
        withAnimation(.spring(response: 0.5, dampingFraction: 0.78)) { current = celebration }
        let id = celebration.id
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(3))
            if current?.id == id {
                withAnimation(.easeInOut(duration: 0.35)) { current = nil }
            }
        }
    }

    private func productWord(_ n: Int) -> String {
        let last = n % 10, lastTwo = n % 100
        if lastTwo >= 11 && lastTwo <= 14 { return L("средств") }
        switch last {
        case 1: return L("средство")
        case 2, 3, 4: return L("средства")
        default: return L("средств")
        }
    }
}

struct CelebrationOverlay: View {
    @ObservedObject var center: CelebrationCenter

    var body: some View {
        VStack {
            Spacer()
            if let item = center.current {
                HStack(spacing: 14) {
                    // Радостный Спун вместо прежних лепестков (30.12).
                    MoodOrb(mood: .day, size: 58, emotion: item.emotion, prop: SpoonProp.none)
                        .frame(width: 72, height: 64)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(item.title)
                            .font(.app(size: 16, weight: .bold))
                            .foregroundStyle(Color.bloomInk)
                        Text(item.subtitle)
                            .font(.app(size: 13))
                            .foregroundStyle(Color.bloomMuted)
                    }
                    Spacer(minLength: 0)
                }
                .padding(14)
                .background {
                    LinearGradient(colors: [Color(light: 0xE9E0FF, dark: 0x3A3158), Color(light: 0xDDF1F1, dark: 0x22403F)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                }
                .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(Color.bloomCardLine, lineWidth: 1))
                .bloomCardShadow()
                .padding(.horizontal, 20)
                .padding(.bottom, 104)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .onTapGesture { withAnimation { center.current = nil } }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isStaticText)
            }
        }
        .allowsHitTesting(center.current != nil)
    }
}
