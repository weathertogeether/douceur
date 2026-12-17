import SwiftUI
import SwiftData

struct RatingsView: View {
    let category: ProductCategory
    @Query private var products: [Product]
    @State private var selectedMetricKey = ""

    private var definitions: [MetricDefinition] {
        MetricCatalog.definitions(for: category)
    }

    private var selectedDefinition: MetricDefinition? {
        definitions.first { $0.key == selectedMetricKey } ?? definitions.first
    }

    private var ratedProducts: [Product] {
        guard let definition = selectedDefinition else { return [] }
        return products
            .filter { $0.category == category && $0.metricValue(for: definition.key) > 0 }
            .sorted {
                let lhs = $0.metricValue(for: definition.key)
                let rhs = $1.metricValue(for: definition.key)
                if lhs == rhs { return $0.displayName < $1.displayName }
                return definition.lowerIsBetter ? lhs < rhs : lhs > rhs
            }
    }

    var body: some View {
        ZStack {
            AppBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("\(category.title) · по вашим оценкам")
                        .font(.app(size: 13, weight: .medium))
                        .foregroundStyle(Color.appSecondary)

                    if !definitions.isEmpty {
                        Picker("Показатель", selection: metricSelection) {
                            ForEach(definitions) { definition in
                                Text(definition.title).tag(definition.key)
                            }
                        }
                        .pickerStyle(.menu)
                        .padding(14)
                        .background(Color.appLavender, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }

                    if ratedProducts.isEmpty {
                        ContentUnavailableView(
                            "Пока нет оценок",
                            systemImage: "chart.bar",
                            description: Text("Откройте карточку средства и выберите значения от 1 до 5")
                        )
                        .frame(minHeight: 350)
                    } else {
                        VStack(spacing: 16) {
                            ForEach(ratedProducts) { product in
                                NavigationLink(destination: ProductDetailView(product: product)) {
                                    ratingRow(product)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(16)
                        .appCard(radius: 22)
                    }

                    if selectedDefinition?.lowerIsBetter == true {
                        Label("Для этого показателя выше оказываются средства с меньшим баллом.", systemImage: "arrow.up.arrow.down")
                            .font(.app(size: 12))
                            .foregroundStyle(Color.appSecondary)
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.appLavender, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
        }
        .navigationTitle("Лучшие средства")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            if ratedProducts.count >= 1,
               let image = ShareCardView.render(
                    title: "Мои любимые: \(category.title.lowercased())",
                    subtitle: selectedDefinition?.title ?? "Лучшее на полке",
                    products: ratedProducts) {
                ToolbarItem(placement: .topBarTrailing) {
                    ShareLink(item: image, preview: SharePreview("Мои лучшие средства", image: image)) {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .accessibilityLabel("Поделиться")
                }
            }
        }
        .onAppear {
            if selectedMetricKey.isEmpty { selectedMetricKey = definitions.first?.key ?? "" }
        }
    }

    private var metricSelection: Binding<String> {
        Binding(
            get: { selectedDefinition?.key ?? "" },
            set: { selectedMetricKey = $0 }
        )
    }

    private func ratingRow(_ product: Product) -> some View {
        let score = selectedDefinition.map { product.metricValue(for: $0.key) } ?? 0
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(product.displayName)
                        .font(.app(size: 14, weight: .semibold))
                        .foregroundStyle(Color.appInk)
                    Text(product.brand.isEmpty ? product.category.title : product.brand)
                        .font(.app(size: 11))
                        .foregroundStyle(Color.appSecondary)
                }
                Spacer()
                Text("\(score)")
                    .font(.app(size: 15, weight: .bold))
                    .foregroundStyle(Color.appInk)
            }
            ProgressView(value: Double(score), total: 5)
                .tint(selectedDefinition?.lowerIsBetter == true ? Color.appOrchid : Color.appViolet)
        }
    }
}
