import Foundation
import SwiftData
import UIKit

/// Демо-данные для скриншотов и макетов. Включаются только флагом запуска `-demo-data`.
@MainActor
enum DemoData {
    static var isEnabled: Bool { ProcessInfo.processInfo.arguments.contains("-demo-data") }

    static func seed(context: ModelContext) {
        guard isEnabled, (try? context.fetchCount(FetchDescriptor<Product>())) == 0 else { return }

        // Старая структура «Путешествий» (свой раздел) — сразу проходит ту же миграцию, что и у пользователей:
        // средства получают отметку «Беру в поездки», раздел исчезает.
        // `-demo-no-travel` — без отметок «Беру в поездки» (проверить пустое состояние на полке).
        let noTravel = ProcessInfo.processInfo.arguments.contains("-demo-no-travel")
        // `-demo-subcategory` — одна своя категория «Кушоны» в макияже лица (проверить лимит бесплатной версии).
        if ProcessInfo.processInfo.arguments.contains("-demo-subcategory") {
            let cushions = CustomCategory(title: "Кушоны", sectionKey: ShelfSection(group: .makeup, area: .face).id)
            cushions.symbol = "drop"
            context.insert(cushions)
        }
        let travel = CustomSection(title: "Путешествия", symbol: "suitcase")
        let kit = CustomCategory(title: "Дорожный набор", sectionKey: travel.id)
        let minis = CustomCategory(title: "Миниатюры", sectionKey: travel.id)
        if !noTravel {
            [travel].forEach(context.insert)
            [kit, minis].forEach(context.insert)
        }
        let day: (Int) -> Date = { Calendar.current.date(byAdding: .day, value: $0, to: .now) ?? .now }
        var byName: [String: Product] = [:]

        func add(_ name: String, _ brand: String, _ category: ProductCategory, state: ProductState = .open,
                 favorite: Bool = false, gift: Bool = false, review: Bool = false, custom: CustomCategory? = nil,
                 metrics: [String: Int] = [:], place: String = "", daysAgo: Int = 30,
                 rating: Int = 0, expiresIn: Int? = nil, shade: String = "", shadeHex: String = "") {
            let product = Product(name: name, brand: brand)
            product.category = category
            product.hasCategory = true
            product.changeState(to: state)
            product.isFavorite = favorite
            product.isBrandGift = gift
            product.needsReview = review
            product.storageLocation = place
            product.customCategoryID = custom?.id ?? ""
            product.rating = rating
            product.shade = shade
            product.shadeHex = shadeHex
            if let expiresIn { product.expiryDate = Calendar.current.date(byAdding: .day, value: expiresIn, to: .now) }
            product.createdAt = Calendar.current.date(byAdding: .day, value: -daysAgo, to: .now) ?? .now
            context.insert(product)
            byName[name] = product
            for (key, value) in metrics {
                context.insert(ProductMetric(key: key, value: value, product: product))
            }
        }

        add("Noni Energy Ampoule", "celimax", .serum, state: .testing, favorite: true, gift: true, review: true,
            metrics: ["hydration": 4, "nourishment": 3, "comfort": 5], place: "Ванная · верхняя полка", daysAgo: 2, rating: 5, expiresIn: 150)
        // Дизайн r9: показатели в процентах — увлажнение и «стянутость» в зоне звёздочек.
        if let noni = byName["Noni Energy Ampoule"] {
            for metric in noni.metricRatings ?? [] {
                metric.percent = ["hydration": 94, "nourishment": 70, "comfort": 85][metric.key]
            }
            let tight = ProductMetric(key: "tightness", value: 1, product: noni)
            tight.percent = 5
            context.insert(tight)
        }
        // `-demo-other` — средство в «Другом» макияжа лица (как после удаления своей категории): виден чип «Другое».
        if ProcessInfo.processInfo.arguments.contains("-demo-other") {
            add("Cushion Glow", "AXIS-Y", .other, daysAgo: 5)
            if let p = byName["Cushion Glow"] { p.otherSectionKey = ShelfSection(group: .makeup, area: .face).id }
        }
        add("Noni Toner", "celimax", .toner, state: .permanentCare, favorite: true, metrics: ["hydration": 4, "comfort": 4], daysAgo: 40)
        add("Advanced Snail 96", "COSRX", .serum, metrics: ["hydration": 5, "nourishment": 4, "comfort": 4], daysAgo: 60, rating: 5, expiresIn: 12)
        add("Hydrating Serum", "CeraVe", .serum, metrics: ["hydration": 4, "nourishment": 3, "comfort": 4], daysAgo: 50, rating: 4, expiresIn: 24)
        add("Barrier Cream", "Aesop", .cream, state: .closed, daysAgo: 20, rating: 4, expiresIn: 300)
        add("Mini Cleanser", "CeraVe", .cleanser, state: .archived, daysAgo: 200, rating: 4)
        add("Rose Toner", "Aesop", .toner, state: .archived, daysAgo: 240, rating: 3)
        add("Gentle Cleanser", "CeraVe", .cleanser, favorite: true, daysAgo: 90)
        add("Sun Fluid SPF 50", "Beauty of Joseon", .spf, daysAgo: 15)
        add("Soft Pinch Blush", "rhode", .blush, favorite: true, daysAgo: 45, shade: "Lovely", shadeHex: "#E79AB0")
        add("Lip Peptide", "rhode", .lipGloss, daysAgo: 70, shade: "Raspberry Jelly", shadeHex: "#8E2B52")
        add("Skin Tint", "Rare Beauty", .foundation, state: .testing,
            metrics: ["density": 2, "coverage": 3, "longevity": 4, "comfort": 5], daysAgo: 6, rating: 4, expiresIn: 200,
            shade: "02 Nude Beige", shadeHex: "#D6AE8B")
        add("Matte Lipstick", "Dior", .lipstick, metrics: ["pigmentation": 5, "longevity": 4, "comfort": 3],
            daysAgo: 25, rating: 5, shade: "999", shadeHex: "#C62B3B")
        add("Shampoo Repair", "Dior", .shampoo, daysAgo: 100, expiresIn: 5)
        add("Мини-крем для рук", "Aesop", .bodyCream, custom: kit, daysAgo: 3)
        add("Дорожный тонер", "celimax", .toner, custom: kit, daysAgo: 4)
        add("Мини-сыворотка", "COSRX", .serum, custom: minis, daysAgo: 5)
        add("Pore Essence", "COSRX", .serum, daysAgo: 12)
        add("Brow Gel", "rhode", .browGel, daysAgo: 9)
        add("Soft Glam Palette", "Anastasia Beverly Hills", .eyeshadowPalette, daysAgo: 33, shade: "Soft Glam", shadeHex: "#B07A64")
        // Жизненный цикл, «Сколько осталось», объём, цена, фото — чтобы всё было видно на снимках.
        if let p = byName["Noni Energy Ampoule"] {
            p.remainingPercent = 65; p.volumeValue = 30; p.volumeUnit = "мл"
            p.price = 1290; p.currencyCode = "RUB"; p.shop = "Золотое яблоко"
            p.photoData = demoBottle(body: (0.93, 0.55, 0.16), cap: (0.20, 0.16, 0.12))
            p.purchaseDate = day(-20)
            // r16: значки кружками на фото карточки.
            p.isFavorite = true; p.isTravel = true
        }
        if let p = byName["Noni Toner"] {
            p.volumeValue = 150; p.remainingPercent = 30
            p.photoData = demoBottle(body: (0.30, 0.62, 0.42), cap: (0.95, 0.95, 0.93))
            p.packCount = 3
            p.packHistory = [PackRecord(number: 1, start: day(-260), end: day(-170)),
                             PackRecord(number: 2, start: day(-168), end: day(-70))]
            p.renewedAt = day(-68)
        }
        if let p = byName["Advanced Snail 96"] { p.remainingPercent = 40; p.volumeValue = 100 }
        if let p = byName["Hydrating Serum"] { p.remainingPercent = 15 }
        if let p = byName["Skin Tint"] {
            p.remainingPercent = 70; p.volumeValue = 30
            p.price = 3490; p.currencyCode = "RUB"; p.shop = "Летуаль"
            // r16: третье фото — для снимков ореола с разными фото.
            p.photoData = demoBottle(body: (0.88, 0.66, 0.70), cap: (0.62, 0.40, 0.46))
        }
        if let p = byName["Lip Peptide"] { p.volumeValue = 10; p.volumeUnit = "г" }
        // Статистика: покупки этого месяца, одна — в другой валюте (показывается отдельно, без пересчёта).
        let monthStart = Calendar.current.dateInterval(of: .month, for: .now)?.start ?? .now
        func inMonth(_ n: Int) -> Date { min(Calendar.current.date(byAdding: .day, value: n, to: monthStart) ?? .now, .now) }
        if let p = byName["Skin Tint"] { p.purchaseDate = inMonth(3) }
        if let p = byName["Shampoo Repair"] { p.price = 2190; p.currencyCode = "RUB"; p.purchaseDate = inMonth(5) }
        if let p = byName["Brow Gel"] { p.price = 1800; p.currencyCode = "RUB"; p.purchaseDate = inMonth(8) }
        if let p = byName["Pore Essence"] { p.price = 85; p.currencyCode = "SGD"; p.purchaseDate = inMonth(1) }
        // «Rose Toner» — любимое в архиве: в «Любимом» блок «Нет на полке · Купить снова?»
        if let p = byName["Rose Toner"] {
            p.isFavorite = true; p.finishedAt = day(-12)
            p.packHistory = [PackRecord(number: 1, start: day(-240), end: day(-50))]
        }
        if let p = byName["Mini Cleanser"] { p.finishedAt = day(-120) }
        // «Обновить»: закончились недавно.
        add("Lip Sleeping Mask", "Laneige", .lipGloss, favorite: true, daysAgo: 150, rating: 5,
            shade: "Berry", shadeHex: "#B0405E")
        if let p = byName["Lip Sleeping Mask"] {
            p.volumeValue = 20; p.volumeUnit = "г"
            p.price = 2390; p.currencyCode = "RUB"
            p.openingDate = day(-110)
            p.markFinished(at: day(-4))
        }
        add("Cicaplast Baume B5", "La Roche-Posay", .cream, daysAgo: 120, rating: 4)
        if let p = byName["Cicaplast Baume B5"] {
            p.openingDate = day(-95)
            p.markFinished(at: day(-22))
        }
        for p in byName.values where p.photoData != nil { p.refreshPhotoPalette() }

        // Любимые бренды для скриншотов (бренды из справочника создаёт AppBootstrap; если нет — создаём).
        let favoriteNames = ["celimax", "rhode", "Aesop"]
        let brands = (try? context.fetch(FetchDescriptor<Brand>())) ?? []
        for name in favoriteNames {
            let key = Brand.key(for: name)
            if let brand = brands.first(where: { $0.key == key }) {
                brand.isFavorite = true
            } else {
                let brand = Brand(name: name, isCustom: true)
                brand.isFavorite = true
                context.insert(brand)
            }
        }
        // Дизайн r9: `-demo-expired` — одно средство на полке уже просрочено (грустный Спун).
        if ProcessInfo.processInfo.arguments.contains("-demo-expired"), let serum = byName["Hydrating Serum"] {
            serum.expiryDate = day(-3)
        }
        // Календарь (макет): отметки «Использовала», заметки и дедлайн поставки в текущем месяце.
        let today = Calendar.current.startOfDay(for: .now)
        let usage: [(String, [Int])] = [
            ("Noni Energy Ampoule", [0, -1, -2, -3, -5, -6, -7, -9, -10, -12, -13]),
            ("Skin Tint", [0, -2, -4, -7, -11]),
            ("Soft Pinch Blush", [-2, -7, -11]),
            ("Sun Fluid SPF 50", [0, -1, -3, -6, -10]),
        ]
        for (name, offsets) in usage {
            if let p = byName[name] {
                p.usageLog = offsets.compactMap { Calendar.current.date(byAdding: .day, value: $0, to: today) }
                p.lastUsedAt = p.usageLog.max()
            }
        }
        context.insert(DayNote(day: today, text: "Новая сыворотка щиплет чуть-чуть, нанесла поверх тонера — норм"))
        context.insert(DayNote(day: day(-3).dayKey, text: "Кожа после пилинга сухая, крем погуще на ночь"))
        context.insert(DayNote(day: day(12).dayKey, text: "Купить новый SPF к отпуску"))
        let shipment = BrandShipment(brandName: "celimax")
        shipment.hasObligation = true
        shipment.deadline = day(12)
        context.insert(shipment)
        // `-demo-marks` — разные значки и статусы у первых плиток (для снимков сетки и списка).
        if ProcessInfo.processInfo.arguments.contains("-demo-marks") {
            if let p = byName["Shampoo Repair"] { p.isFavorite = true; p.isTravel = true }
            if let p = byName["Advanced Snail 96"] { p.isBrandGift = true; p.needsReview = true }
            if let p = byName["Hydrating Serum"] { p.changeState(to: .closed); p.openingDate = nil; p.remainingPercent = 100; p.isFavorite = true }
        }
        try? context.save()
        AppBootstrap.migrateTravelSection(context: context)
    }

    /// Простое «фото» флакона для снимков: цветной флакон с крышкой на светлом фоне.
    static func demoBottle(body: (Double, Double, Double), cap: (Double, Double, Double)) -> Data? {
        let size = CGSize(width: 600, height: 600)
        let image = UIGraphicsImageRenderer(size: size).image { ctx in
            UIColor(red: 0.97, green: 0.96, blue: 0.95, alpha: 1).setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            let bodyColor = UIColor(red: body.0, green: body.1, blue: body.2, alpha: 1)
            bodyColor.setFill()
            UIBezierPath(roundedRect: CGRect(x: 190, y: 200, width: 220, height: 330), cornerRadius: 46).fill()
            UIColor(red: cap.0, green: cap.1, blue: cap.2, alpha: 1).setFill()
            UIBezierPath(roundedRect: CGRect(x: 245, y: 90, width: 110, height: 120), cornerRadius: 18).fill()
            UIColor.white.withAlphaComponent(0.85).setFill()
            UIBezierPath(roundedRect: CGRect(x: 225, y: 330, width: 150, height: 90), cornerRadius: 10).fill()
            UIColor.white.withAlphaComponent(0.35).setFill()
            UIBezierPath(roundedRect: CGRect(x: 210, y: 220, width: 24, height: 280), cornerRadius: 12).fill()
        }
        return image.jpegData(compressionQuality: 0.85)
    }
}
