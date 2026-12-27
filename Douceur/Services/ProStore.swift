import Foundation
import Observation
import StoreKit

/// Товар StoreKit. В приложении уже есть своя модель `Product` (средство на полке).
typealias StoreProduct = StoreKit.Product

/// Покупки Pro через StoreKit 2: товары, покупка, восстановление, слежение за транзакциями.
/// Право на Pro берётся только из проверенных транзакций `StoreKit.Transaction.currentEntitlements`
/// и кладётся в `ProAccessState`, откуда его читает `ProAccess.isPro`.
@MainActor
@Observable
final class ProStore {
    static let shared = ProStore()

    enum LoadState { case idle, loading, loaded, unavailable }
    enum PurchaseOutcome { case success, cancelled, pending, failed }
    enum RestoreOutcome { case restored, nothingFound, cancelled, failed }

    private(set) var loadState: LoadState = .idle
    private(set) var products: [ProPlan: StoreProduct] = [:]
    /// План, покупка которого идёт прямо сейчас.
    private(set) var purchasing: ProPlan?
    private(set) var isRestoring = false
    /// У годового плана есть бесплатный пробный период, и он ещё доступен этому человеку.
    private(set) var yearlyTrialEligible = false

    @ObservationIgnored private var updates: Task<Void, Never>?
    @ObservationIgnored private var started = false
    @ObservationIgnored private let state = ProAccessState.shared

    /// В UI-тестах и на снимках магазин не трогаем: без сети и системных окон.
    private var isEnabled: Bool { !ProcessInfo.processInfo.arguments.contains("-ui-testing") }

    var isBusy: Bool { purchasing != nil || isRestoring }

    /// Запускается один раз при старте приложения: слушаем транзакции (покупки с другого устройства,
    /// продления, возвраты, «Попросить купить»), сверяем право на Pro и подгружаем товары.
    func start() {
        guard !started else { return }
        started = true
        guard isEnabled else {
            loadState = .unavailable
            return
        }
        updates = Task { [weak self] in
            for await result in StoreKit.Transaction.updates {
                await self?.handle(result)
            }
        }
        Task {
            await refreshEntitlements()
            await loadProducts()
            await refineEnvironment()
        }
    }

    private func handle(_ result: VerificationResult<StoreKit.Transaction>) async {
        // Непроверенные транзакции не завершаем и права по ним не даём.
        if case .verified(let transaction) = result { await transaction.finish() }
        await refreshEntitlements()
    }

    /// Сверка с StoreKit: что куплено и действует сейчас.
    func refreshEntitlements() async {
        guard isEnabled else { return }
        var records: [ProEntitlementRecord] = []
        for await result in StoreKit.Transaction.currentEntitlements {
            guard case .verified(let transaction) = result else { continue }
            records.append(ProEntitlementRecord(productID: transaction.productID,
                                                expiration: transaction.expirationDate,
                                                revocation: transaction.revocationDate,
                                                isUpgraded: transaction.isUpgraded))
        }
        let best = ProEntitlement.best(records, now: .now)
        state.setEntitlement(plan: best?.plan, expiry: best?.expiration)
    }

    func loadProducts() async {
        guard isEnabled else {
            loadState = .unavailable
            return
        }
        guard loadState != .loading else { return }
        if loadState == .loaded, products.count == ProPlan.allCases.count { return }
        if products.isEmpty { loadState = .loading }
        do {
            let loaded = try await StoreProduct.products(for: ProPlan.allCases.map(\.productID))
            var map: [ProPlan: StoreProduct] = [:]
            for product in loaded {
                if let plan = ProPlan(productID: product.id) { map[plan] = product }
            }
            products = map
            loadState = map.isEmpty ? .unavailable : .loaded
            await refreshTrialEligibility()
        } catch {
            if products.isEmpty { loadState = .unavailable }
        }
    }

    private func refreshTrialEligibility() async {
        guard let subscription = products[.year]?.subscription,
              subscription.introductoryOffer?.paymentMode == .freeTrial else {
            yearlyTrialEligible = false
            return
        }
        yearlyTrialEligible = await subscription.isEligibleForIntroOffer
    }

    func purchase(_ plan: ProPlan) async -> PurchaseOutcome {
        guard isEnabled, !isBusy, let product = products[plan] else { return .failed }
        purchasing = plan
        defer { purchasing = nil }
        do {
            switch try await product.purchase() {
            case .success(let verification):
                guard case .verified(let transaction) = verification else { return .failed }
                await transaction.finish()
                await refreshEntitlements()
                // Покупка проверена; если список прав ещё не успел обновиться, берём её саму.
                if state.plan == nil {
                    state.setEntitlement(plan: plan, expiry: plan.isSubscription ? transaction.expirationDate : nil)
                }
                await refreshTrialEligibility()
                // Напоминания — главное в Pro: сразу предлагаем их разрешить.
                ReminderPermissionPrompt.shared.offerIfNeeded()
                return .success
            case .userCancelled:
                return .cancelled
            case .pending:
                return .pending
            @unknown default:
                return .failed
            }
        } catch {
            return .failed
        }
    }

    func restore() async -> RestoreOutcome {
        guard isEnabled else { return .failed }
        guard !isBusy else { return .cancelled }
        isRestoring = true
        defer { isRestoring = false }
        do {
            try await AppStore.sync()
        } catch StoreKitError.userCancelled {
            return .cancelled
        } catch {
            await refreshEntitlements()
            if state.plan != nil { ReminderPermissionPrompt.shared.offerIfNeeded() }
            return state.plan != nil ? .restored : .failed
        }
        await refreshEntitlements()
        if state.plan != nil { ReminderPermissionPrompt.shared.offerIfNeeded() }
        return state.plan != nil ? .restored : .nothingFound
    }

    /// Уточняем, тестовая ли сборка, по окружению установки. Только для сборок с устройства:
    /// в отладке и симуляторе ответ и так известен, а запрос мог бы показать окно входа в Apple ID.
    private func refineEnvironment() async {
        guard !ProEnvironment.isDebug, !ProEnvironment.isSimulator else { return }
        guard let result = try? await AppTransaction.shared, case .verified(let app) = result else { return }
        state.setTestBuild(app.environment != .production)
    }
}
