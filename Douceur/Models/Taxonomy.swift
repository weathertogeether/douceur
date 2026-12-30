import SwiftUI

struct ShelfSection: Identifiable, Hashable {
    let group: BeautyGroup
    let area: BeautyArea

    var id: String { "\(group.rawValue)-\(area.rawValue)" }

    var title: String {
        switch (group, area) {
        case (.care, .face): "Уход для лица"
        case (.care, .body): "Уход для тела"
        case (.care, .hair): "Уход для волос"
        case (.care, .lips): "Уход за губами"
        case (.care, .brows): "Брови и ресницы"
        case (.makeup, .face): "Макияж лица"
        case (.makeup, .eyes): "Макияж глаз"
        case (.makeup, .lips): "Макияж губ"
        case (.makeup, .brows): "Брови"
        case (.makeup, .body): "Макияж тела"
        case (.makeup, .hair): "Цвет и блеск волос"
        default: "Другое"
        }
    }

    /// Подпись зоны в строке типа: «Сыворотка · брови и ресницы», «Масло · уход за губами», «Помада · губы».
    var inlineTitle: String {
        guard group == .care else { return area.inlineTitle }
        switch area {
        case .lips: return "уход за губами"
        case .brows: return "брови и ресницы"
        default: return area.inlineTitle
        }
    }

    /// Короткое название зоны внутри раздела: «Лицо», «Глаза», «Губы»…
    /// 1.2 (19): в уходе зона бровей — «Брови и ресницы» (как внутри раздела).
    var shortTitle: String { group == .care && area == .brows ? "Брови и ресницы" : area.title }

    var systemImage: String {
        switch (group, area) {
        case (.care, .face): "face.smiling"
        case (.care, .body): "hands.and.sparkles"
        case (.care, .hair): "comb"
        case (.care, .lips): "mouth"
        case (.care, .brows): "eye"
        case (.makeup, .face): "paintbrush.pointed"
        case (.makeup, .eyes): "eye"
        case (.makeup, .lips): "mouth"
        case (.makeup, .brows): "eyebrow"
        case (.makeup, .body): "sparkles"
        case (.makeup, .hair): "paintbrush"
        default: "square.grid.2x2"
        }
    }

    /// Типы, которые можно выбрать или отфильтровать. «Декоративная» (`.decorative`) — не тип средства:
    /// в выборе её нет, старые карточки с ней видны в «Все» и подписаны «Макияж».
    var categories: [ProductCategory] {
        ProductCategory.allCases.filter { $0.isPickable && $0.group == group && $0.area == area }
            .sorted { $0.sortIndex < $1.sortIndex }
    }
}

enum TaxonomyCatalog {
    static let sections: [ShelfSection] =
        BeautyGroup.care.areas.map { ShelfSection(group: .care, area: $0) }
        + BeautyGroup.makeup.areas.map { ShelfSection(group: .makeup, area: $0) }

    static func section(id: String) -> ShelfSection? { sections.first { $0.id == id } }
}

/// Цвет плиток зоны: одна зона — один фон, без случайных цветов по плиткам.
enum ZoneTint {
    static func background(_ area: BeautyArea?) -> Color {
        switch area {
        case .face: Color(hex: 0xECE6FD)
        case .eyes: Color(hex: 0xECE6FD)
        case .lips: Color(hex: 0xECE6FD)
        case .brows: Color(hex: 0xFBF5DF)
        case .extra: Color(hex: 0xDCF5EA)
        case .body: Color(hex: 0xDCF5EA)
        case .hair: Color(hex: 0xFBF5DF)
        case nil: Color(hex: 0xEFEEF2)
        }
    }

    static func background(group: BeautyGroup, area: BeautyArea) -> Color {
        // У ухода лицо — аква, у косметички — лаванда.
        if group == .care, area == .face { return Color(hex: 0xDDF1F1) }
        return background(area)
    }

    static let ink = Color(hex: 0x2A2530)
}

extension ProductCategory {
    /// Можно ли выбрать тип в списках. Убранные типы остаются только ради старых данных
    /// и при запуске переезжают в замену (`replacement`).
    var isPickable: Bool { self != .decorative && replacement == nil }

    /// Куда переезжают убранные в 1.2 (17) типы (решение основательницы 19.12). Средства не теряются.
    var replacement: ProductCategory? {
        switch self {
        case .eyeshadowPalette: .eyeshadow           // «Палетка теней» = тени → «Сухие тени»
        case .bodyCare: .bodyCream                   // «Уход для тела» → «Крем и лосьон»
        case .bodySPF: .bodyCream                    // SPF для тела — тоже крем и лосьон
        case .hairTint: .hairColor                   // «Оттеночное средство» → «Краска для волос»
        case .hairCare, .hairOil: .leaveInCare       // общий уход и масло для волос — несмываемый уход
        case .faceOil: .cream                        // масло для лица — последний шаг, как крем
        case .faceScrub: .faceActives                // скраб и пилинг — активы (кислоты, энзимы)
        default: nil
        }
    }

    /// Макияж глаз: тушь в конце перед кистями. Основательница уточняет последний пункт — меняется здесь.
    static let eyeMakeupOrder: [ProductCategory] = [
        .eyeshadowBase, .creamEyeshadow, .eyeshadow, .eyePencil, .eyeliner, .mascara, .eyeBrushes
    ]

    /// Порядок в сетке выбора — по этапам ухода и нанесения.
    var sortIndex: Int {
        let order: [ProductCategory] = [
            // Уход: лицо
            .cleanser, .toner, .serum, .faceActives, .cream, .eyeCream, .spf, .mask,
            // Уход: тело
            .bodyCleanser, .bodyScrub, .bodyOil, .bodyCream,
            // Уход: волосы
            .scalpCare, .shampoo, .hairMask, .conditioner, .leaveInCare,
            // Уход: губы; брови и ресницы
            .lipScrub, .lipBalm, .lipCareOil,
            .lashBrowSerum, .lashBrowOil,
            // Макияж: лицо
            .primer, .foundation, .concealer, .colorCorrector, .blush, .bronzer, .highlighter, .powder,
            .settingSpray, .faceBrushes,
        ] + Self.eyeMakeupOrder + [
            // Губы
            .lipLiner, .lipTint, .lipstick, .lipGloss, .lipOil, .lipBrushes,
            // Брови
            .browMakeup, .browMascara, .browShadow, .browGel, .browBrushes,
            // Тело и волосы
            .bodyMakeup, .bodyHighlighter, .bodyGlitter, .hairColor, .hairGlitter
        ]
        return order.firstIndex(of: self) ?? Int.max
    }

    /// У каждого типа макияжа свой значок; у ухода — по смыслу.
    var systemImage: String {
        switch self {
        case .cleanser, .bodyCleanser, .shampoo: "drop"
        case .toner: "humidity"
        case .serum, .hairOil, .faceOil, .bodyOil: "sparkles"
        case .cream, .bodyCream, .eyeCream, .bodyCare: "cube"
        case .spf, .bodySPF: "sun.max"
        case .mask, .hairMask: "moon"
        case .faceScrub, .bodyScrub: "circle.dotted"
        case .conditioner, .leaveInCare, .hairCare, .scalpCare: "comb"
        case .fragrance: "wind"
        // Косметичка: лицо
        case .primer: "square.3.layers.3d.bottom.filled"
        case .foundation: "drop.halffull"
        case .concealer: "paintbrush.pointed"
        case .colorCorrector: "circle.lefthalf.filled"
        case .powder: "circle.hexagongrid"
        case .blush: "heart.circle"
        case .bronzer: "sun.haze"
        case .highlighter: "sparkle"
        case .settingSpray: "cloud.drizzle"
        // Глаза
        case .eyeshadow: "eye"
        case .eyeshadowPalette: "paintpalette"
        case .mascara: "wand.and.stars"
        case .eyeliner: "pencil.line"
        // Губы
        case .lipstick: "mouth"
        case .lipGloss: "bubbles.and.sparkles"
        case .lipLiner: "pencil.tip"
        case .lipTint: "eyedropper.halffull"
        // Брови
        case .browMakeup: "pencil"
        case .browGel: "scribble"
        case .browMascara: "scribble.variable"
        case .browShadow: "smallcircle.filled.circle"
        // 1.2 (17)
        case .faceActives: "testtube.2"
        case .lipScrub: "circle.dotted"
        case .lipBalm: "heart"
        case .lipCareOil, .lashBrowOil: "drop.fill"
        case .lashBrowSerum: "eye"
        case .faceBrushes, .eyeBrushes, .lipBrushes, .browBrushes: "paintbrush.pointed.fill"
        case .eyeshadowBase: "circle.bottomhalf.filled"
        case .creamEyeshadow: "drop.circle"
        case .eyePencil: "pencil.tip"
        case .lipOil: "drop.triangle"
        // Тело и волосы
        case .bodyMakeup: "figure.arms.open"
        case .bodyHighlighter: "star.leadinghalf.filled"
        case .bodyGlitter: "star.circle"
        case .hairColor: "paintbrush"
        case .hairTint: "swatchpalette"
        case .hairGlitter: "wand.and.rays"
        case .decorative: "paintpalette"
        case .other: "square.grid.2x2"
        }
    }
}
