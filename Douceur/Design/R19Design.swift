import SwiftUI

// MARK: - r19: общие куски для разделов создания карточки

/// Капсула разделов, как в карточке («Главное · Сроки · Оценка · Покупка»): серо-белая дорожка,
/// выбранный — светлая пилюля, которая перетекает между разделами.
struct PillSectionBar<T: Hashable>: View {
    var options: [(T, String)]
    @Binding var selection: T
    @Namespace private var pill

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.0) { value, title in
                let on = selection == value
                Button {
                    if !on { Haptics.selection() }
                    withAnimation(.snappy) { selection = value }
                } label: {
                    Text(title)
                        .font(.app(size: 15, weight: on ? .semibold : .medium))
                        .foregroundStyle(on ? Color.bloomInk : Color.bloomMuted)
                        .lineLimit(1).minimumScaleFactor(0.6)
                        .padding(.horizontal, 6)
                        .frame(maxWidth: .infinity, minHeight: 38)
                        .background {
                            if on {
                                Capsule().fill(Color.bloomPill)
                                    .shadow(color: Color.bloomShadow.opacity(0.08), radius: 3, y: 1)
                                    .matchedGeometryEffect(id: "pill", in: pill)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(3)
        .background(Color(light: 0xE6E6EB, dark: DarkTheme.pick(0x2A292E, 0x2A2635)), in: Capsule())
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }
}

/// Значок-переключатель при создании: цветная иконка, выбранный — с тонким контуром и галочкой.
struct BadgeToggleChip: View {
    var title: String
    var icon: String
    var ink: Color
    @Binding var isOn: Bool

    var body: some View {
        Button {
            withAnimation(.snappy) { isOn.toggle() }
            Haptics.selection()
        } label: {
            HStack(spacing: 7) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(isOn ? ink : Color.bloomChevron)
                Text(title).font(.app(size: 15, weight: isOn ? .semibold : .regular))
                    .foregroundStyle(Color.bloomInk)
                if isOn {
                    Image(systemName: "checkmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(Color.bloomInk)
                }
            }
            .padding(.horizontal, 14)
            .frame(height: 40)
            .background(Color.bloomCard, in: Capsule())
            .overlay(Capsule().strokeBorder(isOn ? Color.bloomInk.opacity(0.85) : .clear, lineWidth: 1.2))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}
