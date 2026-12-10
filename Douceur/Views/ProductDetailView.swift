import SwiftUI
import SwiftData

struct ProductDetailView: View {
    @Bindable var product: Product
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var showsDeleteConfirmation = false
    @State private var showsDuplicateConfirmation = false

    var body: some View {
        ZStack {
            AppBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    hero
                    title
                    statusMenu
                    locationCard
                    commentCard
                    datesCard
                    metricsCard
                    customBadgesLink
                    actions
                    deleteButton
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 28)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .navigationTitle(product.displayName)
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: product.openingDate) { _, date in
            if date != nil {
                if product.state != .testing && product.state != .permanentCare {
                    product.state = .open
                }
            } else if product.state.impliesOpened {
                product.state = .closed
            }
        }
        .alert("Копия создана", isPresented: $showsDuplicateConfirmation) {
            Button("Готово") {}
        } message: {
            Text("Теперь это отдельная карточка: сроки, значки и оценки можно менять независимо.")
        }
        .alert("Удалить средство?", isPresented: $showsDeleteConfirmation) {
            Button("Удалить", role: .destructive) {
                modelContext.delete(product)
                dismiss()
            }
            Button("Отмена", role: .cancel) {}
        }
    }

    private var hero: some View {
        ZStack(alignment: .topTrailing) {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color.appPaper, Color.appBlush.opacity(0.6), Color.appLavender.opacity(0.65)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(height: 240)
            ProductPhotoView(photoData: product.photoData, size: 190, cornerRadius: 24)
                .frame(maxWidth: .infinity)
                .frame(height: 240)
            ProductBadgesStack(product: product)
                .padding(14)
        }
    }

    private var title: some View {
        VStack(alignment: .leading, spacing: 7) {
            if !product.brand.isEmpty {
                Text(product.brand.uppercased())
                    .font(.app(size: 11, weight: .semibold))
                    .tracking(0.8)
                    .foregroundStyle(Color.appViolet)
            }
            Text(product.displayName)
                .font(.app(size: 27, weight: .bold))
                .foregroundStyle(Color.appInk)
            Text(product.hasCategory ? product.category.title : "Категория не выбрана")
                .font(.app(size: 12, weight: .medium))
                .foregroundStyle(Color.appSecondary)
        }
    }

    private var statusMenu: some View {
        Menu {
            ForEach(ProductState.selectableCases) { status in
                Button {
                    product.changeState(to: status)
                } label: {
                    Label(status.title, systemImage: status.systemImage)
                }
            }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: product.state.systemImage)
                Text(product.state.title)
                Image(systemName: "chevron.down")
                    .font(.system(size: 10, weight: .semibold))
            }
            .font(.app(size: 12, weight: .semibold))
            .foregroundStyle(Color.appViolet)
            .padding(.horizontal, 13)
            .frame(height: 34)
            .background(Color.appLavender, in: Capsule())
        }
        .accessibilityLabel("Статус")
        .accessibilityValue(product.state.title)
    }

    private var locationCard: some View {
        HStack(spacing: 12) {
            Image(systemName: "mappin")
                .foregroundStyle(Color.appViolet)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 5) {
                Text("Где лежит")
                    .font(.app(size: 11, weight: .medium))
                    .foregroundStyle(Color.appSecondary)
                TextField("Например, ванная · верхняя полка", text: $product.storageLocation)
                    .font(.app(size: 14, weight: .semibold))
                    .accessibilityLabel("Где лежит")
            }
        }
        .padding(16)
        .appCard(radius: 20)
    }

    private var commentCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Мой комментарий")
                .font(.app(size: 12, weight: .medium))
                .foregroundStyle(Color.appSecondary)
            TextField("Добавить комментарий", text: $product.reviewText, axis: .vertical)
                .lineLimit(3...8)
                .font(.app(size: 14))
                .accessibilityLabel("Мой комментарий")
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .appCard(radius: 20)
    }

    private var datesCard: some View {
        VStack(alignment: .leading, spacing: 13) {
            Text("Сроки")
                .font(.app(size: 15, weight: .semibold))
            OptionalDatePicker(title: "Дата вскрытия", date: $product.openingDate)
            OptionalDatePicker(title: "Срок годности", date: $product.expiryDate)
            Stepper(
                "После вскрытия: \(product.paoMonths > 0 ? "\(product.paoMonths) мес." : "не указано")",
                value: $product.paoMonths,
                in: 0...60
            )
            if let paoDate = product.paoExpiryDate {
                LabeledContent("Годно после вскрытия до", value: paoDate.formatted(date: .abbreviated, time: .omitted))
            }
            if let effectiveExpiry = product.effectiveExpiry {
                LabeledContent("Ближайший срок", value: effectiveExpiry.formatted(date: .abbreviated, time: .omitted))
                    .font(.app(size: 14, weight: .semibold))
                if let days = product.daysUntilExpiry {
                    Text(days < 0 ? "Срок уже прошёл" : days == 0 ? "Срок истекает сегодня" : "Осталось \(days) дн.")
                        .font(.app(size: 12, weight: .medium))
                        .foregroundStyle(days <= 30 ? Color.appOrchid : Color.appSecondary)
                }
            }
            OptionalDatePicker(title: "Дата покупки / получения", date: $product.purchaseDate)
        }
        .font(.app(size: 14))
        .padding(16)
        .appCard(radius: 20)
    }

    @ViewBuilder
    private var metricsCard: some View {
        if product.category != .other {
            VStack(alignment: .leading) {
                ProductMetricsView(product: product)
            }
            .padding(16)
            .appCard(radius: 20)
        }
    }

    private var customBadgesLink: some View {
        NavigationLink(destination: CustomBadgesView(product: product)) {
            HStack {
                Label("Свои значки", systemImage: "tag")
                Spacer()
                Text("\(product.customBadgeIDs.count)")
                    .foregroundStyle(Color.appSecondary)
                Text("PRO")
                    .font(.app(size: 10, weight: .bold))
                    .foregroundStyle(Color.appViolet)
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(Color.appSecondary)
            }
            .font(.app(size: 14, weight: .semibold))
            .padding(16)
            .background(Color.appPaper, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var actions: some View {
        HStack(spacing: 10) {
            Button {
                let copy = product.duplicate()
                modelContext.insert(copy)
                for rating in copy.metricRatings ?? [] {
                    modelContext.insert(rating)
                }
                try? modelContext.save()
                showsDuplicateConfirmation = true
            } label: {
                Label("Дублировать", systemImage: "doc.on.doc")
            }
            .buttonStyle(AppPrimaryButtonStyle())

            Button {
                product.isDisliked.toggle()
            } label: {
                Label(
                    product.isDisliked ? "Не понравилось · да" : "Не понравилось",
                    systemImage: product.isDisliked ? "hand.thumbsdown.fill" : "hand.thumbsdown"
                )
            }
            .buttonStyle(AppSecondaryButtonStyle())
            .accessibilityLabel("Не понравилось")
            .accessibilityValue(product.isDisliked ? "Да" : "Нет")
        }
    }

    private var deleteButton: some View {
        Button("Удалить средство", role: .destructive) {
            showsDeleteConfirmation = true
        }
        .font(.app(size: 13, weight: .medium))
        .frame(maxWidth: .infinity)
        .padding(.top, 8)
    }
}
