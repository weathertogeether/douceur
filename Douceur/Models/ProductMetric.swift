import Foundation
import SwiftData

@Model
final class ProductMetric {
    var key: String = ""
    var value: Int = 0
    /// Новая шкала 0–100 % (дизайн r9). nil — старая оценка 1–5 в `value`.
    var percent: Int?
    var product: Product?

    init(key: String, value: Int, product: Product? = nil) {
        self.key = key
        self.value = value
        self.product = product
    }
}

struct MetricDefinition: Identifiable, Hashable {
    let key: String
    let title: String
    let lowerIsBetter: Bool

    var id: String { key }
}

enum MetricCatalog {
    private static let hydration = MetricDefinition(key: "hydration", title: "Увлажнение", lowerIsBetter: false)
    private static let nourishment = MetricDefinition(key: "nourishment", title: "Питание", lowerIsBetter: false)
    private static let comfort = MetricDefinition(key: "comfort", title: "Комфорт", lowerIsBetter: false)
    private static let cleansing = MetricDefinition(key: "cleansing", title: "Очищение", lowerIsBetter: false)
    private static let tightness = MetricDefinition(key: "tightness", title: "Стянутость", lowerIsBetter: true)
    private static let density = MetricDefinition(key: "density", title: "Плотность", lowerIsBetter: false)
    private static let coverage = MetricDefinition(key: "coverage", title: "Покрытие", lowerIsBetter: false)
    private static let longevity = MetricDefinition(key: "longevity", title: "Стойкость", lowerIsBetter: false)
    private static let pigmentation = MetricDefinition(key: "pigmentation", title: "Пигментация", lowerIsBetter: false)
    private static let blending = MetricDefinition(key: "blending", title: "Растушёвка", lowerIsBetter: false)
    private static let volume = MetricDefinition(key: "volume", title: "Объём", lowerIsBetter: false)
    private static let length = MetricDefinition(key: "length", title: "Удлинение", lowerIsBetter: false)
    private static let softness = MetricDefinition(key: "softness", title: "Мягкость волос", lowerIsBetter: false)
    private static let whiteCast = MetricDefinition(key: "whiteCast", title: "Белые следы", lowerIsBetter: true)
    private static let protection = MetricDefinition(key: "protection", title: "Защита", lowerIsBetter: false)
    private static let sillage = MetricDefinition(key: "sillage", title: "Шлейф", lowerIsBetter: false)
    // Оба «меньше — лучше», как «Стянутость»: звёздочки при 0–10 %.
    private static let irritation = MetricDefinition(key: "irritation", title: "Раздражение", lowerIsBetter: true)
    private static let oiliness = MetricDefinition(key: "oiliness", title: "Жирный блеск", lowerIsBetter: true)

    // Кисти (30.12): набор основательницы.
    private static let bristle = MetricDefinition(key: "bristle", title: "Качество ворса", lowerIsBetter: false)
    private static let packing = MetricDefinition(key: "packing", title: "Плотность набива", lowerIsBetter: false)
    private static let shedding = MetricDefinition(key: "shedding", title: "Осыпаемость", lowerIsBetter: true)

    static let all: [MetricDefinition] = [
        hydration, nourishment, comfort, cleansing, tightness, density, coverage,
        longevity, pigmentation, blending, volume, length, softness, whiteCast,
        protection, sillage, irritation, oiliness,
        bristle, packing, shedding
    ]

    static func definitions(for category: ProductCategory?) -> [MetricDefinition] {
        // Без типа — общий набор, чтобы было что оценить (BUG-16).
        guard let category else { return [comfort, longevity] }
        switch category {
        case .cleanser, .bodyCleanser:
            return [cleansing, hydration, tightness, irritation]
        case .shampoo, .scalpCare:
            return [cleansing, softness, comfort]
        case .conditioner, .hairMask, .leaveInCare, .hairOil, .hairCare:
            return [nourishment, softness, comfort]
        case .spf, .bodySPF:
            return [protection, comfort, whiteCast, oiliness, irritation]
        // «Плотность» дублировала «Покрытие» — оставили одно.
        case .foundation, .concealer, .colorCorrector, .bodyMakeup:
            return [coverage, longevity, comfort, oiliness]
        case .primer:
            return [longevity, comfort, oiliness]
        case .powder, .blush, .bronzer, .highlighter, .eyeshadow, .eyeshadowPalette, .browMakeup,
             .bodyHighlighter, .bodyGlitter, .hairGlitter, .creamEyeshadow, .browShadow:
            return [pigmentation, blending, longevity]
        case .mascara:
            return [volume, length, longevity]
        case .eyeliner, .settingSpray, .browGel, .lipLiner, .eyePencil, .browMascara:
            return [pigmentation, longevity]
        case .eyeshadowBase:
            return [longevity, comfort]
        case .faceBrushes, .eyeBrushes, .lipBrushes, .browBrushes:
            return [bristle, blending, comfort, packing, shedding]
        case .lipstick, .lipGloss, .lipTint, .lipOil:
            return [pigmentation, longevity, comfort]
        case .fragrance:
            return [longevity, sillage]
        case .hairColor, .hairTint:
            return [coverage, longevity, comfort]
        case .decorative, .other:
            return [comfort, longevity]
        default:
            return [hydration, nourishment, comfort, tightness, irritation, oiliness]
        }
    }

    static func definition(for key: String) -> MetricDefinition? {
        all.first { $0.key == key }
    }
}
