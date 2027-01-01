import SwiftUI
import SwiftData

// MARK: - r16: статус под фото, кнопка «Значки», значки на фото, лист «Значки»

// MARK: Статус под фото

/// Статус: белая дорожка, выбранный — на аква-подложке с тёмно-аквовым текстом (27.12).
struct PhaseTrack: View {
    @Binding var selection: ShelfPhase
    var compact = false
    var brush = false
    @Namespace private var pill

    var body: some View {
        HStack(spacing: 2) {
            ForEach(ShelfPhase.allCases, id: \.self) { phase in
                let on = selection == phase
                Button {
                    guard !on else { return }
                    Haptics.selection()
                    withAnimation(.spring(response: 0.38, dampingFraction: 0.8)) { selection = phase }
                } label: {
                    HStack(spacing: 4) {
                        if on && !compact { Image(systemName: phase.icon).font(.system(size: 11, weight: .bold)).accessibilityHidden(true) }
                        Text(phase.title(brush: brush)).font(.app(size: compact ? 14 : 15, weight: on ? .semibold : .medium))
                            .lineLimit(1).minimumScaleFactor(0.6)
                    }
                    .padding(.horizontal, 2)
                    .foregroundStyle(on ? MarkPalette.aqua.ink : Color.bloomMuted)
                    .frame(maxWidth: .infinity, minHeight: 40)
                    .background {
                        if on { Capsule().fill(MarkPalette.aqua.soft).matchedGeometryEffect(id: "pill", in: pill) }
                    }
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(phase.title(brush: brush))
                .accessibilityHint(L("Статус средства"))
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(4)
        .bloomSurface(Capsule())
        .bloomCardShadow()
    }
}

/// Кнопка «Значки» рядом со статусом: открывает лист «Значки».
struct BadgesButton: View {
    var count: Int
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                // Коротко: значок метки и число — чтобы «Закончилось» в статусе помещалось целиком.
                Image(systemName: count > 0 ? "tag.fill" : "tag").font(.system(size: 14, weight: .semibold)).accessibilityHidden(true)
                    .foregroundStyle(BloomTint.lavender.ink)
                if count == 0 { Image(systemName: "plus").font(.system(size: 11, weight: .bold)) }
                if count > 0 {
                    Text("\(count)").font(.app(size: 12, weight: .bold))
                        .foregroundStyle(BloomTint.lavender.ink)
                        .frame(minWidth: 20, minHeight: 20)
                        .background(BloomTint.lavender.soft, in: Circle())
                }
            }
            .foregroundStyle(Color.bloomInk)
            .padding(.horizontal, 13)
            .frame(height: 48)
            .bloomSurface(Capsule())
            .bloomCardShadow()
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L("Значки, отмечено \(count)"))
    }
}

// MARK: Значки на фото

/// Проставленные значки поверх фото: цветные иконки на пастельных кружках с белым ободком.
struct PhotoMarksRow: View {
    let product: Product
    var customIcons: [String] = []

    var body: some View {
        HStack(spacing: 6) {
            ForEach(product.activeMarks) { MarkIcon(mark: $0, size: 34) }
            ForEach(customIcons, id: \.self) { icon in
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(BloomTint.lavender.ink)
                    .frame(width: 34, height: 34)
                    .background(BloomTint.lavender.soft, in: Circle())
                    .overlay(Circle().stroke(Color.bloomCard, lineWidth: 1.5))
                    .accessibilityHidden(true)
            }
        }
        .shadow(color: Color.bloomShadow.opacity(0.10), radius: 6, y: 2)
    }
}

// MARK: Лист «Значки»

struct BadgesSheet: View {
    @Bindable var product: Product
    @State private var askPermanent: Product?
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \CustomBadge.createdAt) private var customBadges: [CustomBadge]

    var body: some View {
        NavigationStack {
            ZStack {
                BloomBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        BloomSheetHeader(title: L("Значки")) { dismiss() }
                        Text(L("Отмеченные значки видны прямо на фото. Любимое можно отметить и двойным тапом по фото."))
                            .font(.app(size: 13))
                            .foregroundStyle(Color.bloomMuted)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, 6)
                        VStack(spacing: 0) {
                            ForEach(Array(ProductMark.allCases.enumerated()), id: \.element.id) { i, mark in
                                if i > 0 { Rectangle().fill(Color.bloomLine).frame(height: 1).padding(.leading, 52) }
                                row(mark)
                            }
                        }
                        .padding(.horizontal, 16)
                        .bloomSurface(RoundedRectangle(cornerRadius: 24, style: .continuous))
                        .bloomCardShadow()
                        .padding(.top, 14)

                        HStack(spacing: 8) {
                            Text(L("Свои значки")).font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                            if !ProAccess.isPro { ProTag() }
                        }
                        .padding(.top, 22)
                        VStack(spacing: 0) {
                            ForEach(customBadges) { badge in
                                customRow(badge)
                                Rectangle().fill(Color.bloomLine).frame(height: 1).padding(.leading, 52)
                            }
                            NavigationLink(destination: CustomBadgesView(product: product)) {
                                HStack(spacing: 12) {
                                    Image(systemName: "plus").accessibilityHidden(true).font(.system(size: 15, weight: .semibold))
                                        .foregroundStyle(Color.bloomMuted)
                                        .frame(width: 36, height: 36)
                                        .overlay(Circle().strokeBorder(Color.bloomChevron.opacity(0.6),
                                                                       style: StrokeStyle(lineWidth: 1.2, dash: [4, 3])))
                                    Text(L("Свой значок")).font(.app(size: 17)).foregroundStyle(Color.bloomInk)
                                    Spacer()
                                    Text(L("до 3")).font(.app(size: 15)).foregroundStyle(Color.bloomMuted)
                                }
                                .frame(minHeight: 56)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 16)
                        .bloomSurface(RoundedRectangle(cornerRadius: 24, style: .continuous))
                        .bloomCardShadow()
                        .padding(.top, 10)
                    }
                    .padding(.horizontal, 24)
                    .padding(.bottom, 24)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
        }
        .modifier(PermanentCareQuestion(product: $askPermanent))
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func row(_ mark: ProductMark) -> some View {
        HStack(spacing: 12) {
            MarkIcon(mark: mark, size: 36, ring: false)
            Text(mark.longTitle(for: product)).font(.app(size: 17)).foregroundStyle(Color.bloomInk)
            Spacer()
            Toggle(mark.longTitle(for: product), isOn: Binding(get: { mark.isOn(product) }, set: { _ in
                withAnimation(.spring(response: 0.35, dampingFraction: 0.6)) { mark.tap(product) { askPermanent = $0 } }
                Haptics.selection()
            }))
            .labelsHidden()
            .toggleStyle(InkToggleStyle())
        }
        .frame(minHeight: 56)
    }

    private func customRow(_ badge: CustomBadge) -> some View {
        HStack(spacing: 12) {
            Image(systemName: badge.systemImage)
                .accessibilityHidden(true)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(BloomTint.lavender.ink)
                .frame(width: 36, height: 36)
                .background(BloomTint.lavender.soft, in: Circle())
            Text(badge.title).font(.app(size: 17)).foregroundStyle(Color.bloomInk)
            Spacer()
            Toggle(badge.title, isOn: Binding(get: { product.customBadgeIDs.contains(badge.id) }, set: { on in
                if on { product.customBadgeIDs.append(badge.id) } else { product.customBadgeIDs.removeAll { $0 == badge.id } }
            }))
            .labelsHidden()
            .toggleStyle(InkToggleStyle())
        }
        .frame(minHeight: 56)
    }
}
