import SwiftUI
import SwiftData

@main
struct DouceurApp: App {
    private let container: ModelContainer

    init() {
        // UI-тесты запускаются с чистым хранилищем при каждом запуске.
        let inMemory = ProcessInfo.processInfo.arguments.contains("-ui-testing")
        do {
            container = try ModelContainer(
                for: Product.self, BrandShipment.self, DayNote.self, Brand.self,
                     CustomBadge.self, ProductMetric.self,
                configurations: ModelConfiguration(isStoredInMemoryOnly: inMemory)
            )
        } catch {
            fatalError("Не удалось создать хранилище: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(container)
    }
}
