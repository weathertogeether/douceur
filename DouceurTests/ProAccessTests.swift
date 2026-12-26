import XCTest
@testable import Douceur

/// Правило доступа к Pro и выбор действующего плана: чистые функции, без StoreKit.
final class ProAccessTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private var later: Date { now.addingTimeInterval(86_400) }
    private var earlier: Date { now.addingTimeInterval(-86_400) }

    // MARK: isPro

    func testFreeArgumentAlwaysForcesFree() {
        for entitled in [false, true] {
            for testBuild in [false, true] {
                for testerOn in [false, true] {
                    XCTAssertFalse(ProAccess.decide(forcedFree: true, entitled: entitled,
                                                    testBuild: testBuild, testerOn: testerOn))
                }
            }
        }
    }

    func testEntitlementGivesProEverywhere() {
        XCTAssertTrue(ProAccess.decide(forcedFree: false, entitled: true, testBuild: false, testerOn: false))
        XCTAssertTrue(ProAccess.decide(forcedFree: false, entitled: true, testBuild: true, testerOn: false))
    }

    func testTesterModeWorksOnlyInTestBuilds() {
        XCTAssertTrue(ProAccess.decide(forcedFree: false, entitled: false, testBuild: true, testerOn: true))
        XCTAssertFalse(ProAccess.decide(forcedFree: false, entitled: false, testBuild: true, testerOn: false))
        // App Store: переключатель мог остаться включённым в настройках, но Pro он не даёт.
        XCTAssertFalse(ProAccess.decide(forcedFree: false, entitled: false, testBuild: false, testerOn: true))
        XCTAssertFalse(ProAccess.decide(forcedFree: false, entitled: false, testBuild: false, testerOn: false))
    }

    // MARK: Тестовая сборка

    func testProductionReceiptIsNeverTestBuild() {
        XCTAssertFalse(ProEnvironment.isTestBuild(debug: false, simulator: false, receiptName: "receipt"))
        XCTAssertFalse(ProEnvironment.isTestBuild(debug: false, simulator: false, receiptName: nil))
    }

    func testDebugSimulatorAndTestFlightAreTestBuilds() {
        XCTAssertTrue(ProEnvironment.isTestBuild(debug: true, simulator: false, receiptName: "receipt"))
        XCTAssertTrue(ProEnvironment.isTestBuild(debug: false, simulator: true, receiptName: nil))
        XCTAssertTrue(ProEnvironment.isTestBuild(debug: false, simulator: false, receiptName: "sandboxReceipt"))
    }

    // MARK: Действующий план

    func testNoPurchasesMeansNoPlan() {
        XCTAssertNil(ProEntitlement.best([], now: now))
        XCTAssertNil(ProEntitlement.best([ProEntitlementRecord(productID: "com.other.app.pro")], now: now))
    }

    func testActiveSubscriptionGivesPlanWithExpiry() {
        let best = ProEntitlement.best([ProEntitlementRecord(productID: ProPlan.year.productID, expiration: later)], now: now)
        XCTAssertEqual(best?.plan, .year)
        XCTAssertEqual(best?.expiration, later)
    }

    func testExpiredRevokedAndUpgradedDoNotCount() {
        let records = [
            ProEntitlementRecord(productID: ProPlan.month.productID, expiration: earlier),
            ProEntitlementRecord(productID: ProPlan.year.productID, expiration: later, revocation: earlier),
            ProEntitlementRecord(productID: ProPlan.month.productID, expiration: later, isUpgraded: true),
            ProEntitlementRecord(productID: ProPlan.lifetime.productID, revocation: earlier),
        ]
        XCTAssertNil(ProEntitlement.best(records, now: now))
    }

    func testLifetimeWinsOverSubscriptionAndHasNoExpiry() {
        let records = [
            ProEntitlementRecord(productID: ProPlan.month.productID, expiration: later),
            ProEntitlementRecord(productID: ProPlan.lifetime.productID),
            ProEntitlementRecord(productID: ProPlan.year.productID, expiration: later),
        ]
        let best = ProEntitlement.best(records, now: now)
        XCTAssertEqual(best?.plan, .lifetime)
        XCTAssertNil(best?.expiration)
    }

    func testYearWinsOverMonth() {
        let records = [
            ProEntitlementRecord(productID: ProPlan.month.productID, expiration: later),
            ProEntitlementRecord(productID: ProPlan.year.productID, expiration: later),
        ]
        XCTAssertEqual(ProEntitlement.best(records, now: now)?.plan, .year)
    }

    func testProductIDs() {
        XCTAssertEqual(ProPlan.month.productID, "com.douceur.app.pro.monthly")
        XCTAssertEqual(ProPlan.year.productID, "com.douceur.app.pro.yearly")
        XCTAssertEqual(ProPlan.lifetime.productID, "com.douceur.app.pro.lifetime")
        XCTAssertEqual(ProPlan(productID: "com.douceur.app.pro.yearly"), .year)
        XCTAssertNil(ProPlan(productID: "com.douceur.app.pro"))
    }

    // MARK: Цены

    func testDiscountFromDesignedPrices() {
        XCTAssertEqual(ProPricing.discountPercent(monthly: 199, yearly: 1490), 38)
        XCTAssertEqual(NSDecimalNumber(decimal: ProPricing.monthlyEquivalent(yearly: 1490)).doubleValue, 124.17, accuracy: 0.01)
    }

    func testNoDiscountWhenYearIsNotCheaper() {
        XCTAssertNil(ProPricing.discountPercent(monthly: 100, yearly: 1200))
        XCTAssertNil(ProPricing.discountPercent(monthly: 100, yearly: 1500))
        XCTAssertNil(ProPricing.discountPercent(monthly: 0, yearly: 1490))
    }

    // MARK: Сохранённое состояние

    func testStateCachesEntitlementAndTesterSwitch() throws {
        let suite = "pro-access-tests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let fresh = ProAccessState(defaults: defaults, isTestBuild: true, arguments: [])
        XCTAssertNil(fresh.plan)
        XCTAssertTrue(fresh.testerOn, "В тестовой сборке режим включён по умолчанию")

        fresh.setEntitlement(plan: .year, expiry: later)
        fresh.setTester(false)

        let reloaded = ProAccessState(defaults: defaults, isTestBuild: true, arguments: [])
        XCTAssertEqual(reloaded.plan, .year)
        XCTAssertEqual(reloaded.expiry, later)
        XCTAssertFalse(reloaded.testerOn)
        // UI-тесты идут с Pro, что бы ни было выбрано руками.
        XCTAssertTrue(ProAccessState(defaults: defaults, isTestBuild: true, arguments: ["-ui-testing"]).testerOn)

        reloaded.setEntitlement(plan: nil, expiry: nil)
        XCTAssertNil(ProAccessState(defaults: defaults, isTestBuild: true, arguments: []).plan)
    }
}
