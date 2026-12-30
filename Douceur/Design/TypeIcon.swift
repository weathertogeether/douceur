import SwiftUI

/// Значок типа: свой рисунок из каталога (`type-…`) или системный символ (свои категории, «Другое»).
struct TypeIcon: View {
    var name: String
    /// Размер шрифта системного символа; рисунок из каталога под него подогнан.
    var size: CGFloat
    var weight: Font.Weight = .medium

    var body: some View {
        if name.hasPrefix("type-") {
            Image(name).renderingMode(.template).resizable().scaledToFit()
                .frame(width: size * 1.4, height: size * 1.4)
        } else {
            Image(systemName: name).font(.system(size: size, weight: weight))
        }
    }
}
