import SwiftUI

// MARK: - Плитка средства: полка, экран категории, подборка, «Любимое»
// Фото до краёв плитки сверху, ниже название, бренд и одна строка: статус или звёзды оценки.

/// Цвета звёзд у оценки 5: пять частей прежнего градиента «Любимого», слева направо.
enum RatingStarPalette {
    /// Прежняя градиентная плашка «лучшего» в «Любимом»: лаванда, розовый, коралл. Звёзды пятёрки вырезаны из неё.
    static let five: [Color] = [
        Color(hex: 0xB9A4FF), Color(hex: 0xF39AC4), Color(hex: 0xFF7E7E), Color(hex: 0xE79AD6),
    ]
}

/// Маленькие звёзды оценки на плитке: у пятёрки вырезаны из одного градиента, у остальных серые.
struct TileRatingStars: View {
    var rating: Int
    var size: CGFloat = 12

    var body: some View {
        Group {
            if rating >= 5 {
                // Градиент один на весь ряд: звёзды работают как трафарет.
                row { _ in Color.black }
                    .hidden()
                    .overlay {
                        LinearGradient(colors: RatingStarPalette.five, startPoint: .leading, endPoint: .trailing)
                            .mask { row { _ in Color.black } }
                    }
            } else {
                row { score in score <= rating ? Color.bloomMuted : Color.bloomLine }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Оценка \(rating) из 5")
    }

    private func row(_ color: @escaping (Int) -> Color) -> some View {
        HStack(spacing: 2) {
            ForEach(1...5, id: \.self) { score in
                Image(systemName: "star.fill")
                    .font(.system(size: size, weight: .semibold))
                    .foregroundStyle(color(score))
            }
        }
    }
}

extension Product {
    /// Короткая строка статуса для плитки: срок, если он близко, иначе «новое» или остаток.
    var tileStatus: String {
        if let days = daysUntilExpiry, days <= 30 {
            if days < 0 { return "срок вышел" }
            if days == 0 { return "последний день" }
            return "ещё \(days) \(BloomFormat.days(days))"
        }
        if isUnopened { return "новое, не вскрыто" }
        if remainingPercent >= 100, let date = effectiveExpiry { return "до \(BloomFormat.dayMonthShort(date))" }
        return "осталось \(remainingPercent)%"
    }
}

struct ProductTile: View {
    enum Footer { case none, status, rating }

    let product: Product
    var footer: Footer = .status
    /// Сердечко в углу фото. В «Любимом» не нужно: там все любимые.
    var showsFavorite = true
    var badge: R24BadgeChip.Model? = nil
    var selecting = false
    var isSelected = false

    private static let photoHeight: CGFloat = 120
    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 24, style: .continuous) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            photo
            ribbon
            ZStack(alignment: .topLeading) {
                // Невидимый образец в две строки названия: плитки в ряду выходят одной высоты.
                texts(name: " ", brand: " ", sizer: true).hidden().accessibilityHidden(true)
                texts(name: product.displayName, brand: product.brand.isEmpty ? product.category.title : product.brand, sizer: false)
            }
            .padding(.horizontal, 12)
            .padding(.top, 10)
            .padding(.bottom, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Color.bloomCard)
        .clipShape(shape)
        .overlay(shape.strokeBorder(isSelected && selecting ? Color.bloomInk : Color.bloomCardLine,
                                    lineWidth: isSelected && selecting ? 1.5 : 1).allowsHitTesting(false))
        .bloomCardShadow()
        .contentShape(shape)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selecting && isSelected ? .isSelected : [])
    }

    /// r37, вариант 3: тонкая лента из обложки отделяет фото от названия и показывает раздел.
    /// У ухода «Аква-гель», у косметички тёплый «Блеск для губ».
    @ViewBuilder private var ribbon: some View {
        if let strip = TileRibbon.strip(makeup: product.zoneGroup == .makeup) {
            Image(uiImage: strip)
                .resizable()
                .scaledToFill()
                .frame(height: 3)
                .frame(maxWidth: .infinity)
                .clipped()
                .accessibilityHidden(true)
        } else {
            Rectangle().fill(Color.bloomCardLine).frame(height: 1)
        }
    }

    private var photo: some View {
        Color.bloomPlate
            .frame(height: Self.photoHeight)
            .frame(maxWidth: .infinity)
            .overlay {
                if let data = product.photoData, let ui = UIImage(data: data) {
                    Image(uiImage: ui).resizable().scaledToFill().accessibilityHidden(true)
                } else {
                    Image(systemName: product.category.systemImage)
                        .font(.system(size: 28, weight: .light))
                        .foregroundStyle(Color.bloomPlateIcon)
                        .accessibilityHidden(true)
                }
            }
            .clipped()
            .overlay(alignment: .topTrailing) {
                if selecting {
                    R24SelectMark(isOn: isSelected)
                        .background(Color.bloomCard, in: Circle())
                        .padding(8)
                } else if showsFavorite, product.isFavorite {
                    Image(systemName: "heart.fill")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(Color.heartOn)
                        .frame(width: 26, height: 26)
                        .background(Color.bloomCard, in: Circle())
                        .padding(8)
                        .accessibilityLabel("В любимом")
                }
            }
            .overlay(alignment: .bottomLeading) {
                if let badge { R24BadgeChip(model: badge).padding(8) }
            }
    }

    @ViewBuilder private func texts(name: String, brand: String, sizer: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(name)
                .font(.app(size: 15, weight: .semibold))
                .foregroundStyle(Color.bloomInk)
                .lineLimit(2, reservesSpace: sizer)
                .multilineTextAlignment(.leading)
            Text(brand)
                .font(.app(size: 12.5, weight: .medium))
                .foregroundStyle(Color.bloomMuted)
                .lineLimit(1)
                .padding(.top, 2)
            switch footer {
            case .none:
                EmptyView()
            case .status:
                Text(sizer ? " " : statusText)
                    .font(.app(size: 12, weight: statusIsUrgent ? .semibold : .regular))
                    .foregroundStyle(statusColor)
                    .lineLimit(1)
                    .padding(.top, 8)
            case .rating:
                // Место под звёзды есть у всех плиток, сами звёзды только у средств с оценкой.
                TileRatingStars(rating: product.rating)
                    .padding(.top, 8)
                    .opacity(!sizer && product.rating > 0 ? 1 : 0)
                    .accessibilityHidden(sizer || product.rating == 0)
            }
        }
    }

    /// В архиве и «Пора обновить» вместо срока — состояние («Закончилось»).
    private var statusText: String { product.state.isActive ? product.tileStatus : product.state.title }
    private var statusIsUrgent: Bool { product.state.isActive && (product.daysUntilExpiry ?? 999) <= 7 }
    private var statusColor: Color {
        guard product.state.isActive, let days = product.daysUntilExpiry else { return .bloomMuted }
        if days < 0 { return .bloomExpText }
        return days <= 7 ? .bloomInk : .bloomMuted
    }
}

/// Узкие полоски из обложек для ленты на плитке. Режутся один раз: обложка большая, а плиток на полке много.
enum TileRibbon {
    private static let care = make("cover-aqua-gel.jpg")
    private static let makeup = make("cover-lip-gloss.jpg")

    static func strip(makeup isMakeup: Bool) -> UIImage? { isMakeup ? makeup : care }

    private static func make(_ name: String) -> UIImage? {
        guard let source = UIImage(named: name)?.cgImage else { return nil }
        // Горизонтальная полоса из середины обложки, уменьшенная до ширины плитки.
        let band = CGRect(x: 0, y: source.height / 2 - source.height / 24, width: source.width, height: source.height / 12)
        guard let cut = source.cropping(to: band) else { return nil }
        let size = CGSize(width: 360, height: 360 * CGFloat(cut.height) / CGFloat(cut.width))
        return UIGraphicsImageRenderer(size: size).image { _ in
            UIImage(cgImage: cut).draw(in: CGRect(origin: .zero, size: size))
        }
    }
}
