import Foundation

struct ShelfSection: Identifiable, Hashable {
    let group: BeautyGroup
    let area: BeautyArea

    var id: String { "\(group.rawValue)-\(area.rawValue)" }

    var title: String {
        switch (group, area) {
        case (.care, .face): "Уход для лица"
        case (.makeup, .face): "Макияж для лица"
        case (.care, .body): "Уход для тела"
        case (.makeup, .body): "Макияж для тела"
        case (.care, .hair): "Уход для волос"
        case (.makeup, .hair): "Макияж для волос"
        default: "Другое"
        }
    }

    var systemImage: String {
        switch (group, area) {
        case (.care, .face): "face.smiling"
        case (.makeup, .face): "paintpalette"
        case (.care, .body): "figure.stand"
        case (.makeup, .body): "sparkles"
        case (.care, .hair): "comb"
        case (.makeup, .hair): "scissors"
        default: "square.grid.2x2"
        }
    }

    var categories: [ProductCategory] {
        ProductCategory.allCases.filter { $0.group == group && $0.area == area }
    }
}

enum TaxonomyCatalog {
    static let sections: [ShelfSection] = [
        ShelfSection(group: .care, area: .face),
        ShelfSection(group: .makeup, area: .face),
        ShelfSection(group: .care, area: .body),
        ShelfSection(group: .makeup, area: .body),
        ShelfSection(group: .care, area: .hair),
        ShelfSection(group: .makeup, area: .hair)
    ]
}
