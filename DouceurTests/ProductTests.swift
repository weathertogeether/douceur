import XCTest
import SwiftData
import SwiftUI
@testable import Douceur

final class ProductTests: XCTestCase {
    func testOpeningPeriodAndGeneralExpiryUseEarliestDate() {
        let calendar = Calendar.current
        let opening = Date(timeIntervalSince1970: 1_700_000_000)
        let sixMonths = calendar.date(byAdding: .month, value: 6, to: opening)
        let oneYear = calendar.date(byAdding: .year, value: 1, to: opening)
        let product = Product(name: "Сыворотка")
        product.openingDate = opening
        product.paoMonths = 6
        product.expiryDate = oneYear

        XCTAssertEqual(product.paoExpiryDate, sixMonths)
        XCTAssertEqual(product.effectiveExpiry, sixMonths)

        let oneMonth = calendar.date(byAdding: .month, value: 1, to: opening)
        product.expiryDate = oneMonth
        XCTAssertEqual(product.effectiveExpiry, oneMonth)
    }

    func testNewBadgeLastsSevenDays() {
        let product = Product(name: "Новое средство")
        XCTAssertTrue(product.isNew)
        XCTAssertEqual(
            product.newUntil.timeIntervalSince1970,
            Calendar.current.date(byAdding: .day, value: 7, to: product.createdAt)?.timeIntervalSince1970
        )

        product.createdAt = Calendar.current.date(byAdding: .day, value: -8, to: .now) ?? .distantPast
        XCTAssertFalse(product.isNew)
    }

    func testOpeningBadgeSynchronizesDateAndStatus() {
        let product = Product(name: "Крем")
        let opening = Date(timeIntervalSince1970: 1_700_000_000)
        product.setOpened(true, date: opening)
        XCTAssertTrue(product.isOpened)
        XCTAssertEqual(product.openingDate, opening)
        XCTAssertEqual(product.state, .open)

        product.state = .testing
        product.setOpened(true)
        XCTAssertEqual(product.state, .testing)

        product.setOpened(false)
        XCTAssertFalse(product.isOpened)
        XCTAssertNil(product.openingDate)
        XCTAssertEqual(product.state, .closed)
    }

    func testDuplicateHasIndependentValuesAndMetrics() {
        let product = Product(name: "Сыворотка", brand: "CeraVe")
        product.category = .serum
        product.hasCategory = true
        product.isFavorite = true
        product.customBadgeIDs = ["travel"]
        product.metricRatings = [ProductMetric(key: "hydration", value: 4)]

        let copy = product.duplicate()
        copy.isFavorite = false
        copy.customBadgeIDs.removeAll()
        copy.metricRatings?.first?.value = 1
        copy.reviewText = "Другой экземпляр"

        XCTAssertTrue(product.isFavorite)
        XCTAssertTrue(copy.hasCategory)
        XCTAssertEqual(product.customBadgeIDs, ["travel"])
        XCTAssertEqual(product.metricValue(for: "hydration"), 4)
        XCTAssertEqual(copy.metricValue(for: "hydration"), 1)
        XCTAssertTrue(product.reviewText.isEmpty)
    }

    func testMetricDirectoryDependsOnCategory() {
        let cleansing = MetricCatalog.definitions(for: .cleanser)
        XCTAssertTrue(cleansing.contains { $0.key == "cleansing" })
        XCTAssertTrue(cleansing.contains { $0.key == "tightness" && $0.lowerIsBetter })

        let foundation = MetricCatalog.definitions(for: .foundation)
        // «Плотность» убрали — дублировала «Покрытие».
        XCTAssertFalse(foundation.contains { $0.key == "density" })
        XCTAssertTrue(foundation.contains { $0.key == "coverage" })
        // Без типа — общий набор, чтобы было что оценить (BUG-16).
        XCTAssertEqual(MetricCatalog.definitions(for: nil).map(\.key).sorted(), ["comfort", "longevity"])
    }

    @MainActor
    func testLegacyProductMigrationPreservesData() throws {
        let container = try ModelContainer(
            for: Product.self, BrandShipment.self, DayNote.self, Brand.self, CustomBadge.self, ProductMetric.self, CustomSection.self, CustomCategory.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let product = Product(name: "Старый крем", brand: "Nivea")
        product.migrationVersion = 0
        product.state = .purchased
        product.attitude = .favorite
        product.source = .brandPR
        context.insert(product)
        try context.save()

        AppBootstrap.prepare(context: context)

        XCTAssertEqual(product.state, .closed)
        XCTAssertTrue(product.hasCategory)
        XCTAssertTrue(product.isFavorite)
        XCTAssertTrue(product.isBrandGift)
        XCTAssertEqual(product.brandKey, Brand.key(for: "Nivea"))
        XCTAssertEqual(product.migrationVersion, 1)
        let brands = try context.fetch(FetchDescriptor<Brand>())
        XCTAssertTrue(brands.contains { $0.key == Brand.key(for: "Nivea") })
    }

    @MainActor
    func testCustomCategoryMembershipAndDeletion() throws {
        let container = try ModelContainer(
            for: Product.self, BrandShipment.self, DayNote.self, Brand.self, CustomBadge.self, ProductMetric.self, CustomSection.self, CustomCategory.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let section = CustomSection(title: "Путешествия")
        let category = CustomCategory(title: "Дорожный набор", sectionKey: section.id)
        let product = Product(name: "Мини-крем")
        product.customCategoryID = category.id
        context.insert(section); context.insert(category); context.insert(product)
        try context.save()

        XCTAssertTrue(CustomTaxonomy.product(product, belongsTo: section.id, builtIn: nil, categories: [category]))
        XCTAssertFalse(CustomTaxonomy.product(product, belongsTo: "care-face", builtIn: TaxonomyCatalog.sections[0], categories: [category]))

        CustomTaxonomy.delete(section: section, categories: [category], products: [product], context: context)
        XCTAssertEqual(product.customCategoryID, "")
        XCTAssertEqual(try context.fetch(FetchDescriptor<Product>()).count, 1)
        XCTAssertEqual(try context.fetch(FetchDescriptor<CustomCategory>()).count, 0)
    }

    @MainActor
    func testBrandCatalogPruningKeepsCustomAndUsedBrands() throws {
        let container = try ModelContainer(
            for: Product.self, BrandShipment.self, DayNote.self, Brand.self, CustomBadge.self, ProductMetric.self,
            CustomSection.self, CustomCategory.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        context.insert(Brand(name: "Zzz Obsolete Reference", isCustom: false))
        context.insert(Brand(name: "Zzz Used Reference", isCustom: false))
        context.insert(Brand(name: "Zzz My Own Brand", isCustom: true))
        context.insert(Product(name: "Cream", brand: "Zzz Used Reference"))
        try context.save()

        AppBootstrap.prepare(context: context)

        let names = Set(try context.fetch(FetchDescriptor<Brand>()).map(\.name))
        XCTAssertFalse(names.contains("Zzz Obsolete Reference"), "неиспользуемый справочный бренд должен исчезнуть")
        XCTAssertTrue(names.contains("Zzz Used Reference"), "бренд с карточкой должен остаться")
        XCTAssertTrue(names.contains("Zzz My Own Brand"), "свой бренд должен остаться")
        XCTAssertTrue(names.contains("CeraVe"), "справочник должен загрузиться")
        XCTAssertFalse(names.contains("ADIDAS"), "бренды не из косметики убраны")
    }

    @MainActor
    func testShareCardRenders() throws {
        let a = Product(name: "Advanced Snail 96", brand: "COSRX"); a.category = .serum
        let b = Product(name: "Hydrating Serum", brand: "CeraVe"); b.category = .serum
        let c = Product(name: "Noni Energy Ampoule", brand: "celimax"); c.category = .serum
        let view = ShareCardView(title: "Мои любимые: сыворотка", subtitle: "Увлажнение", products: [a, b, c])
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        let image = try XCTUnwrap(renderer.uiImage)
        XCTAssertGreaterThan(image.size.height, image.size.width)
        if let data = image.pngData() {
            try? data.write(to: URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("20-share-card.png"))
        }
    }
}
