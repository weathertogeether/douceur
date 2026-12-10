import SwiftUI
import SwiftData

struct FavoritesView: View {
    @Query(sort: \Product.createdAt, order: .reverse) private var products: [Product]

    private var favorites: [Product] {
        products.filter(\.isFavorite)
    }

    var body: some View {
        NavigationStack {
            ProductListView(title: "Любимое", products: favorites)
        }
    }
}
