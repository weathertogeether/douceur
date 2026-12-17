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
        case (.makeup, .face): "Макияж лица"
        case (.makeup, .eyes): "Макияж глаз"
        case (.makeup, .lips): "Макияж губ"
        case (.makeup, .brows): "Брови"
        case (.makeup, .extra): "Макияж тела и волос"
        default: "Другое"
        }
    }

    /// Короткое название зоны внутри раздела: «Лицо», «Глаза», «Губы»…
    var shortTitle: String { area.title }

    var systemImage: String {
        switch (group, area) {
        case (.care, .face): "face.smiling"
        case (.care, .body): "hands.and.sparkles"
        case (.care, .hair): "comb"
        case (.makeup, .face): "paintbrush.pointed"
        case (.makeup, .eyes): "eye"
        case (.makeup, .lips): "mouth"
        case (.makeup, .brows): "eyebrow"
        case (.makeup, .extra): "sparkles"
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
        case .face: Color(hex: 0xFFE3D6)
        case .eyes: Color(hex: 0xECE6FF)
        case .lips: Color(hex: 0xFFE0E8)
        case .brows: Color(hex: 0xF3E6D3)
        case .extra: Color(hex: 0xE4F2EA)
        case .body: Color(hex: 0xE4F2EA)
        case .hair: Color(hex: 0xFFEBD9)
        case nil: Color(hex: 0xEFEEF2)
        }
    }

    static func background(group: BeautyGroup, area: BeautyArea) -> Color {
        // У ухода лицо — розоватое, чтобы не путать с персиковым «Лицом» косметички.
        if group == .care, area == .face { return Color(hex: 0xFFE4EE) }
        return background(area)
    }

    static let ink = Color(hex: 0x2A2530)
}

extension ProductCategory {
    /// Можно ли выбрать тип в списках. `.decorative` остаётся только ради старых данных.
    var isPickable: Bool { self != .decorative }

    /// Порядок в сетке выбора: сначала самые частые.
    var sortIndex: Int {
        let order: [ProductCategory] = [
            .serum, .cream, .spf, .toner, .mask, .cleanser, .faceScrub, .eyeCream, .faceOil,
            .shampoo, .conditioner, .hairMask, .leaveInCare, .hairOil, .scalpCare, .hairCare,
            .bodyCream, .bodyCleanser, .bodyScrub, .bodyOil, .bodySPF, .bodyCare,
            .primer, .foundation, .concealer, .colorCorrector, .powder, .blush, .bronzer, .highlighter, .settingSpray,
            .eyeshadowPalette, .eyeshadow, .mascara, .eyeliner,
            .lipstick, .lipGloss, .lipTint, .lipLiner,
            .browMakeup, .browGel,
            .bodyMakeup, .bodyHighlighter, .bodyGlitter, .hairColor, .hairTint, .hairGlitter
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
