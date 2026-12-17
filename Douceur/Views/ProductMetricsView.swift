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
                Text("Оценка")
                    .font(.app(size: 14, weight: .semibold))
                    .lineLimit(1)
                    .layoutPriority(1)
                Spacer(minLength: 8)
                Text(product.rating > 0 ? "\(product.rating) из 5" : "не оценено")
                    .font(.app(size: 12, weight: .medium))
                    .foregroundStyle(Color.appSecondary)
                    .layoutPriority(1)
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
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .layoutPriority(1)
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
                            .font(.app(size: 13))
                            .foregroundStyle(Color.appSecondary)
                            .padding(.top, -12)
                    }
                }
                Text("Оценки сохраняются автоматически")
                    .font(.app(size: 13))
                    .foregroundStyle(Color.appSecondary)
            }
        }
    }
}

struct MetricDots: View {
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
                        .fill(score <= value ? (lowerIsBetter ? Color.appOrchid : Color.appViolet) : Color(red: 0.93, green: 0.91, blue: 0.97))
                        .overlay(Circle().stroke(score <= value ? Color.clear : Color(red: 0.49, green: 0.46, blue: 0.60), lineWidth: 1.5))
                        .frame(width: 18, height: 18)
                        .frame(width: 32, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(title): \(score)")
                .accessibilityValue(value == score ? "Выбрано" : "")
                .accessibilityHint("\(score) из 5")
            }
        }
        .sensoryFeedback(.selection, trigger: value)
    }
}

struct StarRatingView: View {
    @Binding var rating: Int

    var body: some View {
        MetricDots(value: rating, lowerIsBetter: false, title: "Общая оценка") { rating = $0 }
    }
}
