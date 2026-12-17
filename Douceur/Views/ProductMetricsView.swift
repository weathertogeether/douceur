import SwiftUI
import SwiftData

/// Показатели средства на карточке («Гибрид»): пять точек, значение справа.
/// Общая оценка — в плитке наверху карточки, здесь её не повторяем.
struct ProductMetricsView: View {
    @Bindable var product: Product
    @Environment(\.modelContext) private var modelContext

    private var definitions: [MetricDefinition] {
        MetricCatalog.definitions(for: product.hasCategory ? product.category : nil)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text("Оценка и показатели")
                    .font(.app(size: 17, weight: .semibold))
                    .foregroundStyle(Color.bloomInk)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                Text("шкала 1–5")
                    .font(.app(size: 13, weight: .medium))
                    .foregroundStyle(Color.bloomMuted)
            }
            Text("Нажмите на точки, чтобы оценить")
                .font(.app(size: 13))
                .foregroundStyle(Color.bloomMuted)
                .padding(.bottom, 4)

            if definitions.isEmpty {
                Text("Выберите тип средства — появятся показатели")
                    .font(.app(size: 15)).foregroundStyle(Color.bloomMuted)
                    .padding(.vertical, 12)
            }
            ForEach(Array(definitions.enumerated()), id: \.element.id) { index, definition in
                if index > 0 { Rectangle().fill(Color.bloomLine).frame(height: 1) }
                metricRow(title: definition.title,
                          note: definition.lowerIsBetter ? "меньше — лучше" : nil,
                          value: product.metricValue(for: definition.key)) { value in
                    product.setMetric(definition.key, value: value, context: modelContext)
                }
            }
        }
    }

    private func metricRow(title: String, note: String?, value: Int, set: @escaping (Int) -> Void) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.app(size: 15, weight: .semibold))
                    .foregroundStyle(Color.bloomInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                if let note {
                    Text(note).font(.app(size: 12)).foregroundStyle(Color.bloomMuted)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            RatingDots(value: value, title: title, onChange: set)
            Text(value == 0 ? "—" : "\(value)")
                .font(.app(size: 15, weight: .semibold))
                .foregroundStyle(value == 0 ? Color.bloomChevron : Color.bloomInk)
                .monospacedDigit()
                .frame(width: 22, alignment: .trailing)
        }
        .frame(minHeight: 50)
    }
}
