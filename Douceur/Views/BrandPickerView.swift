import SwiftUI
import SwiftData

/// Выбор бренда на тех же деталях, что и вкладка «Бренды»: поля 20, белая карточка 24,
/// строки 56 с кружком-буквой 32. Любимые — только чипами сверху.
struct BrandPickerView: View {
    @Binding var selectedBrand: String
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Brand.name) private var brands: [Brand]
    @State private var searchText = ""
    @State private var showsAddBrand = false
    @State private var newBrandName = ""

    private var filteredBrands: [Brand] {
        let query = Brand.key(for: searchText)
        if query.isEmpty { return brands.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending } }
        return BrandSearch.ranked(brands, query: searchText).map(\.brand)
    }

    private var favoriteBrands: [Brand] {
        brands.filter(\.isFavorite).sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private var groups: [(String, [Brand])] {
        Dictionary(grouping: filteredBrands.prefix(200)) { brand -> String in
            guard let first = brand.name.first, first.isLetter else { return "#" }
            return String(first).uppercased()
        }
        .map { ($0.key, $0.value) }
        .sorted { $0.0.localizedCompare($1.0) == .orderedAscending }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                BloomSheetHeader(title: L("Бренд")) { dismiss() }

                searchField

                if searchText.isEmpty, !favoriteBrands.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        sectionHeader(L("Любимые"))
                        ScrollView(.horizontal) {
                            HStack(spacing: 8) {
                                ForEach(favoriteBrands) { brand in
                                    BloomChip(title: brand.name, isOn: Brand.key(for: selectedBrand) == brand.key) {
                                        select(brand.name)
                                    }
                                }
                            }
                            .padding(.horizontal, 20)
                        }
                        .scrollIndicators(.hidden)
                        .padding(.horizontal, -20)
                    }
                }

                VStack(spacing: 0) {
                    Button { select("") } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "minus").accessibilityHidden(true)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(Color.bloomInk)
                                .frame(width: 32, height: 32)
                                .background(Color.bloomCanvas, in: Circle())
                            Text(L("Без бренда")).font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                            Spacer()
                            if selectedBrand.isEmpty { checkmark }
                        }
                        .frame(minHeight: 56)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    divider
                    addOwnRow
                }
                .padding(.horizontal, 16)
                .bloomSurface(RoundedRectangle(cornerRadius: 24, style: .continuous))

                if filteredBrands.isEmpty {
                    QuietEmptyState(title: L("Не найдено"), message: L("Добавьте его как свой бренд"))
                } else {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(groups, id: \.0) { letter, items in
                            sectionHeader(letter)
                                .padding(.top, 14).padding(.bottom, 4)
                            ForEach(items) { brand in
                                Button { select(brand.name) } label: { row(brand) }
                                    .buttonStyle(.plain)
                                divider
                            }
                        }
                        if filteredBrands.count > 200 {
                            Text(L("Уточните запрос, чтобы сократить список"))
                                .font(.app(size: 13)).foregroundStyle(Color.bloomMuted)
                                .padding(.vertical, 14)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 4)
                    .bloomSurface(RoundedRectangle(cornerRadius: 24, style: .continuous))
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 40)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Color.bloomCanvas.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showsAddBrand) {
            AddBrandView(initialName: newBrandName) { brand in
                select(brand.name)
            }
        }
    }

    private var searchField: some View {
        HStack(spacing: 12) {
            Image(systemName: "magnifyingglass").accessibilityHidden(true)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(Color.bloomMuted)
            TextField("", text: $searchText, prompt: Text(L("Найти бренд")).foregroundStyle(Color.bloomMuted))
                .submitLabel(.search)
                .font(.app(size: 16))
                .foregroundStyle(Color.bloomInk)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
        }
        .padding(.horizontal, 18)
        .frame(height: 50)
        .bloomSurface(Capsule())
    }

    private func sectionHeader(_ text: String) -> some View {
        Text(text)
            .font(.app(size: 15, weight: .semibold))
            .foregroundStyle(Color.bloomInk)
            .accessibilityAddTraits(.isHeader)
    }

    private var divider: some View { Rectangle().fill(Color.bloomLine).frame(height: 1) }

    private var checkmark: some View {
        Image(systemName: "checkmark").accessibilityLabel(L("Выбрано")).font(.system(size: 14, weight: .bold)).foregroundStyle(Color.bloomInk)
    }

    private func row(_ brand: Brand) -> some View {
        HStack(spacing: 12) {
            Monogram(name: brand.name, background: BloomTint.stable(for: brand.key).soft, size: 32)
            Text(brand.name)
                .font(.app(size: 17, weight: .semibold))
                .foregroundStyle(Color.bloomInk)
                .lineLimit(1)
            if brand.isCustom {
                Text(L("свой")).font(.app(size: 13)).foregroundStyle(Color.bloomMuted)
            }
            Spacer(minLength: 8)
            if Brand.key(for: selectedBrand) == brand.key { checkmark }
        }
        .frame(minHeight: 56)
        .contentShape(Rectangle())
    }

    private var addOwnRow: some View {
        Button {
            newBrandName = searchText
            showsAddBrand = true
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "plus").accessibilityHidden(true)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Color.bloomInk)
                    .frame(width: 32, height: 32)
                    .background(Color.bloomCanvas, in: Circle())
                Text(L("Свой бренд")).font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                Spacer()
                Image(systemName: "chevron.right").accessibilityHidden(true).font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.bloomChevron)
            }
            .frame(minHeight: 56)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func select(_ name: String) {
        selectedBrand = name
        UISelectionFeedbackGenerator().selectionChanged()
        dismiss()
    }
}
