import SwiftUI

/// Фон верхней части экрана внутри прокрутки: доходит до самого верха, под часы, и до боковых краёв.
/// Едет вместе с содержимым, а при оттягивании вниз растягивается, чтобы сверху не показался пустой фон.
struct TopBackdrop<Art: View>: View {
    @ViewBuilder var art: Art

    var body: some View {
        GeometryReader { geo in
            // Не меньше высоты строки состояния: при прокрутке вверх картинка не меняет размер.
            let up = max(geo.frame(in: .global).minY, 62)
            art
                .frame(width: geo.size.width, height: geo.size.height + up)
                .clipped()
                .offset(y: -up)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Гель главной: днём «Аква-гель» на 70%, в тёмной теме синий, посветлее обложки (решение 30.12).
/// В тёмной теме гель под текстом размыт и чуть глубже, справа пузырьки остаются (решение 01.01, r54 вариант 2).
struct HomeGel: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        if scheme == .dark {
            Color(hex: 0x24506B)
                .overlay { ArtImage(name: "home-gel-night.jpg").scaledToFill() }
                .overlay {
                    ArtImage(name: "home-gel-night.jpg").scaledToFill()
                        .blur(radius: 18, opaque: true)
                        .mask {
                            LinearGradient(stops: [.init(color: .black, location: 0.48), .init(color: .clear, location: 0.9)],
                                           startPoint: .leading, endPoint: .trailing)
                        }
                }
                .overlay {
                    LinearGradient(stops: [.init(color: Color(hex: 0x0D3650).opacity(0.46), location: 0.3),
                                           .init(color: Color(hex: 0x0D3650).opacity(0), location: 0.88)],
                                   startPoint: .leading, endPoint: .trailing)
                }
        } else {
            Color.white
                .overlay { ArtImage(name: "cover-aqua-gel.jpg").scaledToFill().opacity(0.75) }
        }
    }
}

/// Верх полки: размытый гель, к низу уходит в цвет экрана.
struct ShelfCalmBackdrop: View {
    var day = "shelf-calm.jpg"
    var night = "shelf-calm-night.jpg"
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Color.clear
            .overlay { ArtImage(name: scheme == .dark ? night : day).scaledToFill() }
            .clipped()
            .mask { LinearGradient(colors: [.black, .black.opacity(0.75), .clear], startPoint: .top, endPoint: .bottom) }
    }
}
