import SwiftUI

/// Переключатель в цветах приложения.
struct AppToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) { configuration.isOn.toggle() }
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        } label: {
            HStack {
                configuration.label
                    .foregroundStyle(Color.appInk)
                Spacer(minLength: 12)
                ZStack(alignment: configuration.isOn ? .trailing : .leading) {
                    Capsule()
                        .fill(configuration.isOn ? Color.appViolet : Color(red: 0.87, green: 0.84, blue: 0.92))
                        .frame(width: 48, height: 28)
                    Circle()
                        .fill(.white)
                        .shadow(color: Color.bloomShadow.opacity(0.15), radius: 2, y: 1)
                        .frame(width: 22, height: 22)
                        .padding(3)
                }
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isToggle)
        .accessibilityValue(configuration.isOn ? L("включено") : L("выключено"))
    }
}

/// Счётчик со знаками минус и плюс в стиле приложения.
struct AppStepper: View {
    let title: String
    @Binding var value: Int
    let range: ClosedRange<Int>

    var body: some View {
        HStack {
            Text(title).foregroundStyle(Color.appInk)
            Spacer(minLength: 12)
            HStack(spacing: 10) {
                stepButton("minus", label: L("Уменьшить"), enabled: value > range.lowerBound) { value -= 1 }
                stepButton("plus", label: L("Увеличить"), enabled: value < range.upperBound) { value += 1 }
            }
        }
        .frame(minHeight: 44)
    }

    private func stepButton(_ symbol: String, label: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button {
            action()
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(enabled ? Color.appViolet : Color.appSecondary.opacity(0.5))
                .frame(width: 36, height: 36)
                .background(Color.appLavender, in: Circle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityLabel(label)
    }
}
