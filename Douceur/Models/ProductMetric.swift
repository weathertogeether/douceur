import Foundation
import SwiftData

@Model
final class ProductMetric {
    var key: String = ""
    var value: Int = 0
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
    private static let coverage = MetricDefinition(key: "coverage", title: "Перекрытие", lowerIsBetter: false)
    private static let longevity = MetricDefinition(key: "longevity", title: "Стойкость", lowerIsBetter: false)
    private static let pigmentation = MetricDefinition(key: "pigmentation", title: "Пигментация", lowerIsBetter: false)
    private static let blending = MetricDefinition(key: "blending", title: "Растушёвка", lowerIsBetter: false)
    private static let volume = MetricDefinition(key: "volume", title: "Объём", lowerIsBetter: false)
    private static let length = MetricDefinition(key: "length", title: "Удлинение", lowerIsBetter: false)
    private static let softness = MetricDefinition(key: "softness", title: "Мягкость волос", lowerIsBetter: false)
    private static let whiteCast = MetricDefinition(key: "whiteCast", title: "Белые следы", lowerIsBetter: true)
    private static let protection = MetricDefinition(key: "protection", title: "Защита", lowerIsBetter: false)
    private static let sillage = MetricDefinition(key: "sillage", title: "Шлейф", lowerIsBetter: false)

    static let all: [MetricDefinition] = [
        hydration, nourishment, comfort, cleansing, tightness, density, coverage,
        longevity, pigmentation, blending, volume, length, softness, whiteCast,
        protection, sillage
    ]

    static func definitions(for category: ProductCategory?) -> [MetricDefinition] {
        guard let category else { return [] }
        switch category {
        case .cleanser, .bodyCleanser:
            return [cleansing, hydration, tightness]
        case .shampoo, .scalpCare:
            return [cleansing, softness, comfort]
        case .conditioner, .hairMask, .leaveInCare, .hairOil, .hairCare:
            return [nourishment, softness, comfort]
        case .spf, .bodySPF:
            return [protection, comfort, whiteCast]
        case .primer, .foundation, .concealer, .bodyMakeup:
            return [density, coverage, longevity, comfort]
        case .powder, .blush, .bronzer, .highlighter, .eyeshadow, .browMakeup,
             .bodyHighlighter, .bodyGlitter, .hairGlitter:
            return [pigmentation, blending, longevity]
        case .mascara:
            return [volume, length, longevity]
        case .eyeliner, .settingSpray:
            return [pigmentation, longevity]
        case .lipstick, .lipGloss:
            return [pigmentation, longevity, comfort]
        case .fragrance:
            return [longevity, sillage]
        case .hairColor, .hairTint:
            return [coverage, longevity, comfort]
        case .decorative, .other:
            return [comfort, longevity]
        default:
            return [hydration, nourishment, comfort, tightness]
        }
    }

    static func definition(for key: String) -> MetricDefinition? {
        all.first { $0.key == key }
    }
}
