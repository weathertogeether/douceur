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
/// В тёмной теме гель не размывается (отзыв на сборку 33): читаемость держит более яркий текст, слева гель лишь чуть глубже.
struct HomeGel: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        if scheme == .dark {
            Color(hex: 0x24506B)
                .overlay { ArtImage(name: "home-gel-night.jpg").scaledToFill() }
                .overlay {
                    LinearGradient(stops: [.init(color: Color(hex: 0x0D3650).opacity(0.26), location: 0.3),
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

/// Фон «Любимого». Пока идёт выбор (отзыв на сборку 33: цвета меньше и тише), варианты включаются
/// только для снимков: `-fav-bg a|b|c`. Без ключа фон прежний.
struct FavoritesBackdrop: View {
    @Environment(\.colorScheme) private var scheme
    private var variant: String? {
        let args = ProcessInfo.processInfo.arguments
        return args.firstIndex(of: "-fav-bg").flatMap { args.indices.contains($0 + 1) ? args[$0 + 1] : nil }
    }

    var body: some View {
        let dark = scheme == .dark
        let tint = dark ? Color(hex: 0x6B5A8E) : Color(hex: 0xF3CBDD)
        switch variant {
        case "a":
            // Та же текстура, но короче (до переключателя) и вдвое прозрачнее.
            TopBackdrop { ShelfCalmBackdrop(day: "fav-calm.jpg", night: "fav-calm-night.jpg").opacity(dark ? 0.55 : 0.5) }.frame(height: 150)
        case "b":
            // Ровный перелив без текстуры: цвет только под заголовком.
            TopBackdrop {
                LinearGradient(stops: [.init(color: tint.opacity(dark ? 0.55 : 0.75), location: 0),
                                       .init(color: tint.opacity(dark ? 0.28 : 0.4), location: 0.55),
                                       .init(color: tint.opacity(0), location: 1)], startPoint: .top, endPoint: .bottom)
            }.frame(height: 160)
        case "c":
            // Свечение в углу за заголовком, остальной экран чистый.
            TopBackdrop {
                RadialGradient(colors: [tint.opacity(dark ? 0.6 : 0.85), tint.opacity(0)],
                               center: UnitPoint(x: 0.12, y: 0.42), startRadius: 0, endRadius: 250)
            }.frame(height: 170)
        default:
            TopBackdrop { ShelfCalmBackdrop(day: "fav-calm.jpg", night: "fav-calm-night.jpg") }.frame(height: 250)
        }
    }
}
