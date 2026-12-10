import SwiftUI
import SwiftData

struct ProductMetricsView: View {
    @Bindable var product: Product
    @Environment(\.modelContext) private var modelContext

    private var definitions: [MetricDefinition] {
        MetricCatalog.definitions(for: product.hasCategory ? product.category : nil)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text("Общая оценка")
                    .font(.app(size: 14, weight: .semibold))
                Spacer()
                StarRatingView(rating: $product.rating)
            }

            if !definitions.isEmpty {
                Text("Показатели · шкала 1–5")
                    .font(.app(size: 13, weight: .semibold))
                    .foregroundStyle(Color.appSecondary)
                ForEach(definitions) { definition in
                    HStack(spacing: 12) {
                        Text(definition.title)
                            .font(.app(size: 14, weight: .medium))
                            .frame(maxWidth: .infinity, alignment: .leading)
                        MetricDots(
                            value: product.metricValue(for: definition.key),
                            lowerIsBetter: definition.lowerIsBetter,
                            title: definition.title
                        ) { value in
                            product.setMetric(definition.key, value: value, context: modelContext)
                        }
                        Text(product.metricValue(for: definition.key) == 0 ? "—" : "\(product.metricValue(for: definition.key))")
                            .font(.app(size: 12, weight: .semibold))
                            .foregroundStyle(Color.appSecondary)
                            .frame(width: 18)
                    }
                    if definition.lowerIsBetter {
                        Text("Для этого показателя меньше — лучше")
                            .font(.app(size: 11))
                            .foregroundStyle(Color.appSecondary)
                            .padding(.top, -12)
                    }
                }
                Text("Оценки сохраняются автоматически")
                    .font(.app(size: 11))
                    .foregroundStyle(Color.appSecondary)
            }
        }
    }
}

private struct MetricDots: View {
    let value: Int
    let lowerIsBetter: Bool
    let title: String
    let action: (Int) -> Void

    var body: some View {
        HStack(spacing: 6) {
            ForEach(1...5, id: \.self) { score in
                Button {
                    action(value == score ? 0 : score)
                } label: {
                    Circle()
                        .fill(score <= value ? (lowerIsBetter ? Color.appOrchid : Color.appViolet) : Color.appFaint)
                        .frame(width: 12, height: 12)
                        .frame(width: 25, height: 30)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(title): \(score)")
                .accessibilityValue(value == score ? "Выбрано" : "")
            }
        }
    }
}

struct StarRatingView: View {
    @Binding var rating: Int

    var body: some View {
        HStack(spacing: 4) {
            ForEach(1...5, id: \.self) { star in
                Button {
                    rating = rating == star ? 0 : star
                } label: {
                    Image(systemName: star <= rating ? "star.fill" : "star")
                        .foregroundStyle(Color.appWarmPink)
                        .frame(width: 25, height: 30)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Общая оценка: \(star)")
            }
        }
    }
}
