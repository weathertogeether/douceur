import SwiftUI
import CoreImage.CIFilterBuiltins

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
        .accessibilityLabel(L("Оценка \(rating) из 5"))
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

/// Оценка на полке: одна звезда с цифрой (решение 30.12). У пятёрки звезда из градиента «Любимого»,
/// у четвёрки золотая, у 1–3 спокойная серая. Без оценки ничего не показываем.
struct TileRatingMark: View {
    let rating: Int

    var body: some View {
        HStack(spacing: 2) {
            Image(systemName: "star.fill")
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(fill)
            Text("\(rating)").font(.app(size: 12, weight: .semibold)).foregroundStyle(Color.bloomInk)
        }
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L("Оценка \(rating) из 5"))
    }

    private var fill: AnyShapeStyle {
        if rating >= 5 { return AnyShapeStyle(LinearGradient(colors: RatingStarPalette.five, startPoint: .leading, endPoint: .trailing)) }
        return AnyShapeStyle(rating == 4 ? Color(hex: 0xE9A23B) : Color.bloomMuted.opacity(0.7))
    }
}

extension Product {
    /// Короткая строка статуса для плитки: срок, если он близко, иначе «новое» или остаток.
    var tileStatus: String {
        if let days = daysUntilExpiry, days <= 30 {
            if days < 0 { return L("срок вышел") }
            if days == 0 { return L("последний день") }
            return L("ещё \(days) \(BloomFormat.days(days))")
        }
        if isBrush { return isUnopened ? L("новое") : L("пользуюсь") }
        if isUnopened { return L("новое, не вскрыто") }
        if remainingPercent >= 100, let date = effectiveExpiry { return L("до \(BloomFormat.untilShort(date))") }
        return L("осталось \(remainingPercent)%")
    }
}

/// r47, вариант А: фото ещё нет. Мягкий перелив из аквы в лаванду, значок фото и подпись «Ждёт фото».
struct AwaitingPhotoFill: View {
    var iconSize: CGFloat = 26
    var contentOpacity: Double = 1
    /// В карточке под серединой обложки стоит кнопка «Добавить фото»: значок и подпись выше неё.
    var lift: CGFloat = 0

    var body: some View {
        LinearGradient(colors: [.bloomAquaSoft, .bloomLavenderSoft], startPoint: .topLeading, endPoint: .bottomTrailing)
            .overlay {
                VStack(spacing: 6) {
                    Image(systemName: "photo").font(.system(size: iconSize, weight: .light))
                    Text(L("Ждёт фото")).font(.app(size: 12, weight: .medium))
                }
                .foregroundStyle(Color.bloomMuted)
                .opacity(contentOpacity)
                .offset(y: -lift)
            }
            .accessibilityHidden(true)
    }
}

struct ProductTile: View {
    @Environment(\.colorScheme) private var scheme
    enum Footer { case none, status, rating }

    let product: Product
    var footer: Footer = .status
    /// Сердечко в углу фото. В «Любимом» не нужно: там все любимые.
    var showsFavorite = true
    var badge: R24BadgeChip.Model? = nil
    var selecting = false
    var isSelected = false

    /// r46 «Витрина»: баночка крупно, под фото три строки без пустой полосы.
    private static let photoHeight: CGFloat = 168
    @Environment(\.dynamicTypeSize) private var typeSize
    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 24, style: .continuous) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            photo
            ribbon
            ZStack(alignment: .topLeading) {
                // Невидимый образец: плитки в ряду выходят одной высоты.
                texts(name: " ", brand: " ", sizer: true).hidden().accessibilityHidden(true)
                texts(name: product.displayName, brand: product.brand.isEmpty ? product.typeTitle : product.brand, sizer: false)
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
        if let strip = TileRibbon.strip(makeup: product.zoneGroup == .makeup, bright: scheme == .dark) {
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
                    WholeProductPhoto(data: data, image: ui).accessibilityHidden(true)
                } else {
                    AwaitingPhotoFill()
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
                        .accessibilityLabel(L("В любимом"))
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
                .lineLimit(typeSize.isAccessibilitySize ? 2 : 1, reservesSpace: sizer)
                .minimumScaleFactor(0.88)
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
                HStack(spacing: 6) {
                    Text(sizer ? " " : statusText)
                        .font(.app(size: 12, weight: statusIsUrgent ? .semibold : .regular))
                        .foregroundStyle(statusColor)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                    Spacer(minLength: 0)
                    if !sizer, product.rating > 0 { TileRatingMark(rating: product.rating) }
                }
                .padding(.top, 6)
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
    private var statusText: String { product.state.isActive ? product.tileStatus : product.title(of: product.state) }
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
    // В тёмной теме лента ярче, той же толщины (решение 01.01).
    private static let careBright = make("cover-aqua-gel.jpg", saturation: 2.6, contrast: 1.25, brightness: -0.05)
    private static let makeupBright = make("cover-lip-gloss.jpg", saturation: 1.8, contrast: 1.2, brightness: -0.02)

    static func strip(makeup isMakeup: Bool, bright: Bool = false) -> UIImage? {
        if bright { return isMakeup ? makeupBright : careBright }
        return isMakeup ? makeup : care
    }

    private static func make(_ name: String, saturation: CGFloat, contrast: CGFloat, brightness: CGFloat) -> UIImage? {
        guard let plain = make(name), let input = CIImage(image: plain) else { return nil }
        let filter = CIFilter.colorControls()
        filter.inputImage = input
        filter.saturation = Float(saturation)
        filter.contrast = Float(contrast)
        filter.brightness = Float(brightness)
        guard let output = filter.outputImage,
              let cg = CIContext().createCGImage(output, from: input.extent) else { return plain }
        return UIImage(cgImage: cg, scale: plain.scale, orientation: .up)
    }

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
