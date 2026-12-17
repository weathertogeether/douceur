import SwiftUI

/// Картинка 9:16 для публикации: три лучших средства раздела.
struct ShareCardView: View {
    let title: String
    let subtitle: String
    let products: [Product]

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.99, green: 0.95, blue: 0.96), Color(red: 0.94, green: 0.92, blue: 0.99)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            GrainOverlay(opacity: 0.06)
            if UIImage(named: "share-frame") != nil {
                ArtImage(name: "share-frame").scaledToFill()
            } else {
                SoftBlobs()
                SprigArt().frame(width: 150, height: 150).opacity(0.6)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .padding(.top, 36).padding(.trailing, 20)
            }
            VStack(spacing: 22) {
                Spacer(minLength: 150)
                // Бренд — как он пишется официально (celimax, NARS), без перевода в заглавные.
                Text(subtitle)
                    .font(.app(size: 15, weight: .semibold))
                    .tracking(0.5)
                    .foregroundStyle(Color.appSecondary)
                Text(title)
                    .font(.app(size: 40, weight: .bold))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(Color.appInk)
                    .lineLimit(3)
                    .minimumScaleFactor(0.7)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 32)
                VStack(spacing: 14) {
                    ForEach(Array(products.prefix(3).enumerated()), id: \.offset) { index, product in
                        HStack(spacing: 14) {
                            Text("\(index + 1)")
                                .font(.app(size: 28, weight: .bold))
                                .foregroundStyle(Color.appViolet)
                                .frame(width: 34)
                            ProductGlyph(kind: GlyphKind(category: product.category), size: 56, seed: product.displayName)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(product.displayName)
                                    .font(.app(size: 16, weight: .semibold))
                                    .foregroundStyle(Color.appInk)
                                    .lineLimit(2)
                                if !product.brand.isEmpty {
                                    Text(product.brand)
                                        .font(.app(size: 13))
                                        .foregroundStyle(Color.appSecondary)
                                }
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(14)
                        .background(Color.white.opacity(0.85), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                    }
                }
                .padding(.horizontal, 28)
                Spacer()
                Text("Douceur")
                    .font(.app(size: 24, weight: .bold))
                    .foregroundStyle(Color.appInk.opacity(0.7))
                    .padding(.bottom, 56)
            }
        }
        .frame(width: 390, height: 693)
        .clipped()
    }

    @MainActor
    static func render(title: String, subtitle: String, products: [Product]) -> Image? {
        let renderer = ImageRenderer(content: ShareCardView(title: title, subtitle: subtitle, products: products))
        renderer.scale = 3
        guard let ui = renderer.uiImage else { return nil }
        return Image(uiImage: ui)
    }
}
