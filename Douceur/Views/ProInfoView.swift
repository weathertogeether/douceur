import SwiftUI

/// Честный экран Pro: что всегда бесплатно, что в Pro и что будет, если подписка закончится.
/// StoreKit пока не подключён — в тестовой версии всё доступно.
struct ProInfoView: View {
    /// r14: экран в стиле приложения (вариант A с плитками цен).
    var body: some View { ProPaywallA() }
}
