import SwiftData
import SwiftUI
import WidgetKit

/// Передаёт виджету ближайшие сроки. Вызывается, когда приложение открыли и когда его сворачивают.
@MainActor
enum WidgetBridge {
    private static var last: WidgetSnapshot?

    static func snapshot(products: [Product], isPro: Bool, now: Date = .now) -> WidgetSnapshot {
        let items = products
            .filter { $0.state.isActive }
            .compactMap { product -> WidgetSnapshot.Item? in
                guard let expiry = product.effectiveExpiry else { return nil }
                return .init(uid: product.uid, name: product.displayName, brand: product.brand, expiry: expiry)
            }
            .sorted { $0.expiry < $1.expiry }
        // Просроченных может быть много: оставляем последние вышедшие и ближайшие будущие.
        let expired = items.filter { $0.days(now: now) < 0 }.suffix(3)
        let upcoming = items.filter { $0.days(now: now) >= 0 }.prefix(WidgetSnapshot.limit - expired.count)
        return WidgetSnapshot(updatedAt: now, isPro: isPro, items: Array(expired) + Array(upcoming))
    }

    /// Тему сменили в профиле: виджет перекрашивается сразу, не дожидаясь изменений на полке.
    static func themeChanged() {
        guard var snapshot = last ?? WidgetSnapshot.load() else { return }
        let appearance = AppAppearance.current
        snapshot.theme = appearance == .system ? nil : appearance.rawValue
        guard snapshot.save() else { return }
        last = snapshot
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetSnapshot.kind)
    }

    static func refresh(context: ModelContext) {
        let products = (try? context.fetch(FetchDescriptor<Product>())) ?? []
        var fresh = snapshot(products: products, isPro: ProAccess.isPro)
        let appearance = AppAppearance.current
        fresh.theme = appearance == .system ? nil : appearance.rawValue
        // Виджет перерисовываем, только когда данные правда изменились.
        if var old = last {
            old.updatedAt = fresh.updatedAt
            if old == fresh { return }
        }
        fresh.updatedAt = .now
        guard fresh.save() else { return }
        last = fresh
        saveSpun()
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetSnapshot.kind)
    }

    /// Спун для виджета – готовыми картинками: в виджете его рисовать нечем. Обычный и грустный (срок вышел).
    private static func saveSpun() {
        save(WidgetSnapshot.spunFileName, MoodOrb(mood: .day, size: 64, still: true, prop: SpoonProp.none))
        save(WidgetSnapshot.spunSadFileName, MoodOrb(mood: .day, size: 64, emotion: .sad, still: true, prop: SpoonProp.none))
    }

    private static func save(_ name: String, _ orb: MoodOrb) {
        guard let url = WidgetSnapshot.folder?.appendingPathComponent(name),
              !FileManager.default.fileExists(atPath: url.path) else { return }
        let renderer = ImageRenderer(content: orb)
        renderer.scale = 3
        if let data = renderer.uiImage?.pngData() { try? data.write(to: url, options: .atomic) }
    }
}
