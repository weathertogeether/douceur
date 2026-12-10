import SwiftUI
import SwiftData

struct ContentView: View {
    var body: some View {
        TabView {
            AttentionView()
                .tabItem { Label("Сегодня", systemImage: "sun.max") }
            ShelfView()
                .tabItem { Label("Полка", systemImage: "square.grid.2x2") }
            ShipmentsView()
                .tabItem { Label("Бренды", systemImage: "shippingbox") }
        }
        .tint(Color.appViolet)
        .toolbarBackground(.regularMaterial, for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
    }
}

#Preview {
    ContentView()
        .modelContainer(for: [Product.self, BrandShipment.self, DayNote.self], inMemory: true)
}
