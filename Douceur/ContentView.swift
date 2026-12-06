import SwiftUI
import SwiftData

struct ContentView: View {
    var body: some View {
        TabView {
            AttentionView()
                .tabItem { Label("Внимание", systemImage: "exclamationmark.circle") }
            ShelfView()
                .tabItem { Label("Полка", systemImage: "cabinet") }
            ShipmentsView()
                .tabItem { Label("Бренды", systemImage: "shippingbox") }
        }
    }
}

#Preview {
    ContentView()
        .modelContainer(for: [Product.self, BrandShipment.self], inMemory: true)
}
