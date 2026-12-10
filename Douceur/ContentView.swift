import SwiftUI
import SwiftData

struct ContentView: View {
    @State private var selectedTab = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            AttentionView(openShelf: { selectedTab = 1 })
                .tag(0)
                .tabItem { Label("Главная", systemImage: "house") }
            ShelfView()
                .tag(1)
                .tabItem { Label("Полка", systemImage: "square.grid.2x2") }
            BrandsDirectoryView()
                .tag(2)
                .tabItem { Label("Бренды", systemImage: "rosette") }
            FavoritesView()
                .tag(3)
                .tabItem { Label("Любимое", systemImage: "heart") }
        }
        .tint(Color.appViolet)
        .toolbarBackground(.regularMaterial, for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
    }
}

#Preview {
    ContentView()
        .modelContainer(
            for: [Product.self, BrandShipment.self, DayNote.self, Brand.self, CustomBadge.self, ProductMetric.self],
            inMemory: true
        )
}
