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
    let symbol: String
    var artName: String? = nil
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
        let title = count == 1 ? "Первая карточка" : "\(count) \(productWord(count)) на полке"
        let lines = count == 1
            ? ["Полка начата. Остальное можно заполнить позже."]
            : ["Ваша коллекция растёт.", "Красивая полка получается.", "Так держать, без спешки."]
        let subtitle = lines.randomElement() ?? ""
        show(Celebration(symbol: "sparkles", artName: "celebration", title: title, subtitle: subtitle))
    }

    /// Баночка ушла в архив — мягкая радость за использованное.
    func archived(total: Int) {
        let subtitle = total == 1 ? "Это первая баночка в архиве." : "Использовано: \(total). Можно подумать, что взять дальше."
        // Отклик уже был в момент «Закончилось» — второй через 5 секунд не нужен.
        show(Celebration(symbol: "checkmark.seal.fill", artName: "finished", title: "Дошло до конца", subtitle: subtitle),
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
        if lastTwo >= 11 && lastTwo <= 14 { return "средств" }
        switch last {
        case 1: return "средство"
        case 2, 3, 4: return "средства"
        default: return "средств"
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
                    if let art = item.artName, art == "finished" {
                        ArtImage(name: art).scaledToFit().frame(width: 56, height: 56)
                    } else {
                        Image(systemName: item.symbol)
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundStyle(Color.bloomInk)
                            .symbolEffect(.bounce, value: item.id)
                            .accessibilityHidden(true)
                            .frame(width: 44, height: 44)
                            .background(Color.bloomPlate, in: Circle())
                    }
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
                .background(Color.bloomCard)
                .overlay(alignment: .topTrailing) {
                    if item.artName == "celebration" {
                        ArtImage(name: "celebration").scaledToFill().frame(width: 150, height: 90).clipped()
                            .allowsHitTesting(false).accessibilityHidden(true)
                    }
                }
                // Конфетти не выходит за карточку (R18-7).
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
