import SwiftUI
import SwiftData

/// Карточка продукта: состояние, отношение, оценка, сроки, отзыв.
struct ProductDetailView: View {
    @Bindable var product: Product
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Form {
            Section {
                HStack(spacing: 16) {
                    ProductPhotoView(photoData: product.photoData, size: 72)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(product.name.isEmpty ? "Без названия" : product.name)
                            .font(.headline)
                        if !product.brand.isEmpty {
                            Text(product.brand)
                                .foregroundStyle(.secondary)
                        }
                        Text("\(product.category.title) · \(product.source.title)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Section("Состояние") {
                Picker("Состояние", selection: $product.state) {
                    ForEach(ProductState.allCases) { Text($0.title).tag($0) }
                }
                Picker("Отношение", selection: $product.attitude) {
                    ForEach(Attitude.allCases) { Text($0.title).tag($0) }
                }
                HStack {
                    Text("Оценка")
                    Spacer()
                    StarRatingView(rating: $product.rating)
                }
                if product.state == .inUse {
                    Button("Использую сегодня") {
                        product.lastUsedAt = .now
                    }
                }
            }

            Section("Сроки") {
                if let purchaseDate = product.purchaseDate {
                    LabeledContent("Куплено / получено", value: purchaseDate.formatted(date: .abbreviated, time: .omitted))
                }
                if let openingDate = product.openingDate {
                    LabeledContent("Вскрыто", value: openingDate.formatted(date: .abbreviated, time: .omitted))
                }
                if let expiry = product.effectiveExpiry {
                    LabeledContent("Годно до", value: expiry.formatted(date: .abbreviated, time: .omitted))
                    if let days = product.daysUntilExpiry {
                        LabeledContent("Осталось", value: days < 0 ? "просрочено" : "\(days) дн.")
                    }
                }
            }

            Section("Отзыв") {
                TextEditor(text: $product.reviewText)
                    .frame(minHeight: 80)
                if !product.tags.isEmpty {
                    Text(product.tags.map { "#\($0)" }.joined(separator: " "))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Section {
                Button("Удалить продукт", role: .destructive) {
                    modelContext.delete(product)
                    dismiss()
                }
            }
        }
        .navigationTitle(product.name.isEmpty ? "Продукт" : product.name)
        .navigationBarTitleDisplayMode(.inline)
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
                        .foregroundStyle(.yellow)
                }
                .buttonStyle(.plain)
            }
        }
    }
}
