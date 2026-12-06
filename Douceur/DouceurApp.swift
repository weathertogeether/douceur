import SwiftUI
import SwiftData

@main
struct DouceurApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(for: [Product.self, BrandShipment.self])
    }
}
