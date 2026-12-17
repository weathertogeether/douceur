import SwiftUI
import SwiftData

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Product.createdAt) private var debugProducts: [Product]
    /// Только для проверки в симуляторе: -screen card|section|expiry|add
    private let debugScreen: String? = {
        let a = ProcessInfo.processInfo.arguments
        guard let i = a.firstIndex(of: "-screen"), i + 1 < a.count else { return nil }
        return a[i + 1]
    }()
    @StateObject private var celebrations = CelebrationCenter.shared
    @State private var selectedTab: BloomTab = {
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-tab-shelf") { return .shelf }
        if args.contains("-tab-brands") { return .brands }
        if args.contains("-tab-favorites") { return .favorites }
        return .home
    }()
    @State private var showsAdd = false
    @State private var showsOnboarding: Bool = {
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-show-onboarding") { return true }
        if args.contains("-ui-testing") { return false }
        return !UserDefaults.standard.bool(forKey: "onboarding-seen")
    }()

    var body: some View {
        TabView(selection: $selectedTab) {
            AttentionView(openShelf: { selectedTab = .shelf })
                .tag(BloomTab.home)
                .toolbar(.hidden, for: .tabBar)
            ShelfView()
                .tag(BloomTab.shelf)
                .toolbar(.hidden, for: .tabBar)
            BrandsDirectoryView()
                .tag(BloomTab.brands)
                .toolbar(.hidden, for: .tabBar)
            FavoritesView()
                .tag(BloomTab.favorites)
                .toolbar(.hidden, for: .tabBar)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            BloomTabBar(selection: $selectedTab, onAdd: { showsAdd = true })
                .padding(.bottom, 4)
        }
        .sheet(isPresented: $showsAdd) {
            NavigationStack { AddProductView() }
        }
        .onAppear {
            DemoData.seed(context: modelContext)
            if ProcessInfo.processInfo.arguments.contains("-demo-celebration") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { CelebrationCenter.shared.shelfGrew(to: 10) }
            }
        }
        .overlay { CelebrationOverlay(center: celebrations) }
        .overlay { debugOverlay }
        .fullScreenCover(isPresented: $showsOnboarding) {
            OnboardingView { showsOnboarding = false }
        }
        .tint(Color.bloomInk)
    }
}

extension ContentView {
    @ViewBuilder var debugOverlay: some View {
        switch debugScreen {
        case "card":
            if let p = debugProducts.first(where: { $0.state == .testing }) ?? debugProducts.first {
                NavigationStack { ProductDetailView(product: p) }
            }
        case "section":
            let s = TaxonomyCatalog.sections[0]
            NavigationStack { ShelfSectionView(title: s.title, sectionKey: s.id, builtIn: s) }
        case "expiry":
            NavigationStack { ExpiringProductsView() }
        case "add":
            NavigationStack { AddProductView() }
        case "mascots":
            MascotGallery()
        case "m1":
            ZStack { Color.white; FlowerShape().fill(Color.pink).frame(width: 80, height: 80) }
        case "m2":
            ZStack { Color.white; TravelOrb(size: 140) }
        default:
            EmptyView()
        }
    }
}

#Preview {
    ContentView()
        .modelContainer(
            for: [Product.self, BrandShipment.self, DayNote.self, Brand.self, CustomBadge.self, ProductMetric.self],
            inMemory: true
        )
}
