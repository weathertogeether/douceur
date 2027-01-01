import SwiftUI
import SwiftData

/// Получение от бренда: договорённости, дедлайн и продукты. QA N1: в стиле карточки (белые блоки),
/// своя кнопка «Назад» с русской подписью, даты — «18 декабря 2026».
struct ShipmentDetailView: View {
    @Bindable var shipment: BrandShipment
    @Environment(\.dismiss) private var dismiss

    private var receivedBinding: Binding<Date?> {
        Binding(get: { shipment.receivedDate }, set: { if let d = $0 { shipment.receivedDate = d } })
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    RoundIconButton(systemName: "chevron.left", label: L("Назад")) { dismiss() }
                    Spacer()
                }
                .padding(.top, 4)

                BloomTitle(title: shipment.brandName.isEmpty ? L("Получение") : shipment.brandName,
                           subtitle: shipment.hasObligation ? L("Сотрудничество") : L("Подарок от бренда"))
                    .padding(.top, 14)

                section(L("Бренд")) {
                    field(L("Название бренда"), text: $shipment.brandName)
                    divider
                    field(L("Контакт"), text: $shipment.contact)
                    divider
                    BloomDateRow(title: L("Дата получения"), date: receivedBinding, allowsClear: false)
                }

                section(L("Договорённости")) {
                    BloomToggleRow(title: L("Есть обязательства"), isOn: $shipment.hasObligation)
                    if shipment.hasObligation {
                        divider
                        field(L("Что нужно сделать: обзор, сторис…"), text: $shipment.obligationDetails, multiline: true)
                        divider
                        BloomDateRow(title: L("Дедлайн"), date: $shipment.deadline, empty: L("Без дедлайна"))
                        divider
                        HStack(spacing: 12) {
                            Text(L("Статус")).font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                            Spacer(minLength: 8)
                            Menu {
                                Picker(L("Статус"), selection: $shipment.status) {
                                    ForEach(ShipmentStatus.allCases) { Text($0.title).tag($0) }
                                }
                            } label: {
                                HStack(spacing: 4) {
                                    Text(shipment.status.title).font(.app(size: 15))
                                    Image(systemName: "chevron.up.chevron.down").font(.system(size: 10, weight: .semibold)).accessibilityHidden(true)
                                }
                                .foregroundStyle(Color.bloomInk)
                            }
                        }
                        .frame(minHeight: 54)
                        divider
                        field(L("Ссылка на публикацию"), text: $shipment.publicationURL)
                            .keyboardType(.URL)
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                    }
                }

                section(L("Продукты · \(shipment.products.count)")) {
                    if shipment.products.isEmpty {
                        Text(L("При добавлении средства отметьте «Подарок», и оно появится здесь."))
                            .font(.app(size: 13)).foregroundStyle(Color.bloomMuted)
                            .padding(.vertical, 14)
                    } else {
                        ForEach(Array(shipment.products.enumerated()), id: \.element.id) { i, product in
                            if i > 0 { divider }
                            NavigationLink(destination: ProductDetailView(product: product)) {
                                BloomProductLine(product: product)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                section(L("Заметки")) {
                    field(L("Комментарий по договорённостям"), text: $shipment.notes, multiline: true)
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, BloomInsets.tabBar)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .background { BloomBackground() }
        .overlay(alignment: .top) { StatusBarScrim() }
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
        .keyboardDoneBar()
    }

    private var divider: some View { BloomFormDivider() }

    private func section<Content: View>(_ title: String, @ViewBuilder _ content: @escaping () -> Content) -> some View {
        BloomFormSection(title: title, content: content)
    }

    private func field(_ prompt: String, text: Binding<String>, multiline: Bool = false) -> some View {
        BloomFormField(prompt: prompt, text: text, multiline: multiline)
    }
}

// MARK: - Белые блоки формы (получение от бренда, новое получение)

struct BloomFormDivider: View {
    var body: some View { Rectangle().fill(Color.bloomLine).frame(height: 1) }
}

struct BloomFormSection<Content: View>: View {
    let title: String
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                .accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: 0) { content() }
                .padding(.horizontal, 18)
                .bloomSurface(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .bloomCardShadow()
        }
        .padding(.top, 24)
    }
}

struct BloomFormField: View {
    let prompt: String
    @Binding var text: String
    var multiline = false

    var body: some View {
        TextField("", text: $text, prompt: Text(prompt).foregroundStyle(Color.bloomMuted), axis: multiline ? .vertical : .horizontal)
            .font(.app(size: 15))
            .foregroundStyle(Color.bloomInk)
            .lineLimit(multiline ? 1...5 : 1...1)
            .padding(.vertical, 16)
            .accessibilityLabel(prompt)
    }
}

/// Строка с подписью и переключателем в стиле приложения.
struct BloomToggleRow: View {
    let title: String
    @Binding var isOn: Bool

    var body: some View {
        HStack(spacing: 12) {
            Text(title).font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
            Spacer(minLength: 8)
            Toggle(title, isOn: $isOn).toggleStyle(InkToggleStyle()).labelsHidden()
        }
        .frame(minHeight: 54)
    }
}
