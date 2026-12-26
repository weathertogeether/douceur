import Foundation
import Observation

/// План Pro. Идентификаторы товаров заведены в App Store Connect (группа подписок «Douceur Pro»).
enum ProPlan: String, CaseIterable, Hashable {
    case month, year, lifetime

    var productID: String {
        switch self {
        case .month: "com.douceur.app.pro.monthly"
        case .year: "com.douceur.app.pro.yearly"
        case .lifetime: "com.douceur.app.pro.lifetime"
        }
    }

    init?(productID: String) {
        guard let plan = ProPlan.allCases.first(where: { $0.productID == productID }) else { return nil }
        self = plan
    }

    var isSubscription: Bool { self != .lifetime }

    /// Чем «старше» план, тем он важнее при выборе действующего: навсегда > год > месяц.
    var rank: Int {
        switch self {
        case .month: 1
        case .year: 2
        case .lifetime: 3
        }
    }
}

/// Доступ к Pro. Единственное место, где это решается.
///
/// Правило: `-free` всегда даёт бесплатную версию. Иначе Pro есть, если куплен (проверенная покупка)
/// или включён тестовый режим. Тестовый режим бывает только в тестовых сборках (отладка, симулятор,
/// TestFlight) и там включён по умолчанию; в App Store его нет совсем.
enum ProAccess {
    static var isPro: Bool {
        let state = ProAccessState.shared
        return decide(forcedFree: forcedFree, entitled: state.plan != nil,
                      testBuild: state.isTestBuild, testerOn: state.testerOn)
    }

    /// Только для проверки: `-free` включает бесплатную версию (лимиты, замки).
    static var forcedFree: Bool { ProcessInfo.processInfo.arguments.contains("-free") }

    /// Чистое правило, без StoreKit и настроек: проверяется модульными тестами.
    static func decide(forcedFree: Bool, entitled: Bool, testBuild: Bool, testerOn: Bool) -> Bool {
        if forcedFree { return false }
        return entitled || (testBuild && testerOn)
    }
}

/// Какая это сборка: тестовая (отладка, симулятор, TestFlight) или из App Store.
enum ProEnvironment {
    /// Чистое правило. В TestFlight и песочнице чек называется `sandboxReceipt`, в App Store `receipt`.
    static func isTestBuild(debug: Bool, simulator: Bool, receiptName: String?) -> Bool {
        debug || simulator || receiptName == "sandboxReceipt"
    }

    static var isDebug: Bool {
        #if DEBUG
        true
        #else
        false
        #endif
    }

    static var isSimulator: Bool {
        #if targetEnvironment(simulator)
        true
        #else
        false
        #endif
    }

    /// Быстрая оценка при запуске, без сети. Для сборок с устройства её потом уточняет `ProStore`
    /// по `AppTransaction.environment`.
    static var launchGuess: Bool {
        isTestBuild(debug: isDebug, simulator: isSimulator,
                    receiptName: Bundle.main.appStoreReceiptURL?.lastPathComponent)
    }
}

/// Одна запись о покупке: то, что нужно из проверенной транзакции StoreKit.
struct ProEntitlementRecord: Equatable {
    var productID: String
    var expiration: Date?
    var revocation: Date?
    var isUpgraded = false
}

enum ProEntitlement {
    /// Действующий план из проверенных покупок: без отозванных, заменённых и истёкших.
    static func best(_ records: [ProEntitlementRecord], now: Date) -> (plan: ProPlan, expiration: Date?)? {
        records
            .compactMap { record -> (plan: ProPlan, expiration: Date?)? in
                guard let plan = ProPlan(productID: record.productID),
                      record.revocation == nil, !record.isUpgraded else { return nil }
                if let expiration = record.expiration, expiration <= now { return nil }
                return (plan, plan.isSubscription ? record.expiration : nil)
            }
            .max { $0.plan.rank < $1.plan.rank }
    }
}

/// Расчёты для экрана цен: «в месяц» для годового плана и скидка относительно месячного.
enum ProPricing {
    static func monthlyEquivalent(yearly: Decimal) -> Decimal { yearly / 12 }

    /// Скидка года относительно двенадцати месяцев, в процентах. nil, если сравнивать нечего
    /// или год не дешевле.
    static func discountPercent(monthly: Decimal, yearly: Decimal) -> Int? {
        let full = monthly * 12
        guard monthly > 0, yearly > 0, yearly < full else { return nil }
        let share = NSDecimalNumber(decimal: (full - yearly) / full * 100).doubleValue
        let percent = Int(share.rounded())
        return percent > 0 ? percent : nil
    }
}

/// Текущее состояние доступа. Хранится в UserDefaults, чтобы `ProAccess.isPro` читался сразу при запуске,
/// и наблюдается экранами: после покупки всё, что читает `ProAccess.isPro` в `body`, обновляется само.
/// Меняется только с главного потока (из `ProStore` и из Профиля).
@Observable
final class ProAccessState: @unchecked Sendable {
    static let shared = ProAccessState()

    static let planKey = "pro-entitlement-plan"
    static let expiryKey = "pro-entitlement-expiry"
    static let testerKey = "pro-tester-mode"

    /// Купленный план по последней проверке StoreKit; nil, если Pro не куплен.
    private(set) var plan: ProPlan?
    /// До какого дня действует подписка; у «Навсегда» даты нет.
    private(set) var expiry: Date?
    /// Тестовая сборка: только в ней есть тестовый режим.
    private(set) var isTestBuild: Bool
    /// Переключатель «Тестовый режим Pro» в Профиле.
    private(set) var testerOn: Bool

    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard, isTestBuild: Bool = ProEnvironment.launchGuess,
         arguments: [String] = ProcessInfo.processInfo.arguments) {
        self.defaults = defaults
        self.isTestBuild = isTestBuild
        plan = defaults.string(forKey: Self.planKey).flatMap(ProPlan.init(rawValue:))
        expiry = defaults.object(forKey: Self.expiryKey) as? Date
        // UI-тесты всегда идут с Pro (кроме `-free`), что бы ни было выбрано в симуляторе руками.
        let stored = defaults.object(forKey: Self.testerKey) as? Bool ?? true
        testerOn = arguments.contains("-ui-testing") ? true : stored
    }

    func setEntitlement(plan: ProPlan?, expiry: Date?) {
        guard plan != self.plan || expiry != self.expiry else { return }
        self.plan = plan
        self.expiry = expiry
        if let plan { defaults.set(plan.rawValue, forKey: Self.planKey) } else { defaults.removeObject(forKey: Self.planKey) }
        if let expiry { defaults.set(expiry, forKey: Self.expiryKey) } else { defaults.removeObject(forKey: Self.expiryKey) }
    }

    func setTester(_ on: Bool) {
        guard on != testerOn else { return }
        testerOn = on
        defaults.set(on, forKey: Self.testerKey)
    }

    func setTestBuild(_ value: Bool) {
        guard value != isTestBuild else { return }
        isTestBuild = value
    }
}
