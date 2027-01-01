import SwiftUI
import UIKit

// MARK: - Оттенок: цвет из "#RRGGBB" и обратно

extension Color {
    /// Цвет из строки "#RRGGBB" / "RRGGBB". Пустая или неверная строка → nil.
    init?(hexString: String) {
        let cleaned = hexString.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")
        guard cleaned.count == 6, let value = UInt32(cleaned, radix: 16) else { return nil }
        self.init(hex: value)
    }

    /// "#RRGGBB" в sRGB.
    var hexString: String {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(self).getRed(&r, green: &g, blue: &b, alpha: &a)
        func byte(_ v: CGFloat) -> Int { Int((min(max(v, 0), 1) * 255).rounded()) }
        return String(format: "#%02X%02X%02X", byte(r), byte(g), byte(b))
    }
}

struct ShadePreset: Identifiable, Hashable {
    let name: String
    let hex: String
    var id: String { hex }

    static let all: [ShadePreset] = [
        ShadePreset(name: L("Нюд"), hex: "#E3BCA3"),
        ShadePreset(name: L("Бежевый"), hex: "#D6AE8B"),
        ShadePreset(name: L("Песочный"), hex: "#C29A74"),
        ShadePreset(name: L("Персиковый"), hex: "#F3A98C"),
        ShadePreset(name: L("Коралловый"), hex: "#EE7B67"),
        ShadePreset(name: L("Розовый"), hex: "#E79AB0"),
        ShadePreset(name: L("Пыльная роза"), hex: "#BF7E86"),
        ShadePreset(name: L("Красный"), hex: "#C62B3B"),
        ShadePreset(name: L("Ягодный"), hex: "#8E2B52"),
        ShadePreset(name: L("Сливовый"), hex: "#6A2E4B"),
        ShadePreset(name: L("Коричневый"), hex: "#7A4B34"),
        ShadePreset(name: L("Бронзовый"), hex: "#A86C3F")
    ]
}

/// Круглый образец оттенка. Без цвета — пунктирный пустой круг.
struct ShadeSwatch: View {
    var hex: String
    var size: CGFloat = 22

    var body: some View {
        Group {
            if let color = Color(hexString: hex) {
                Circle().fill(color)
                    .overlay(Circle().strokeBorder(Color.bloomInk.opacity(0.08), lineWidth: 1))
            } else {
                Circle().strokeBorder(Color.bloomChevron, style: StrokeStyle(lineWidth: 1.2, dash: [3, 2.5]))
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Строка «Оттенок» в белой карточке: образец + название или «Не выбран».
struct ShadeRow: View {
    var shade: String
    var shadeHex: String
    var placeholder = L("Не выбран")
    var titleSize: CGFloat = 15
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Text(L("Оттенок")).font(.app(size: titleSize, weight: .semibold)).foregroundStyle(Color.bloomInk)
                    .fixedSize()
                Spacer(minLength: 8)
                if !shade.isEmpty || !shadeHex.isEmpty {
                    ShadeSwatch(hex: shadeHex, size: 20)
                }
                Text(shade.isEmpty ? (shadeHex.isEmpty ? placeholder : L("Свой цвет")) : shade)
                    .font(.app(size: 15))
                    .foregroundStyle(Color.bloomMuted)
                    .lineLimit(1)
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.bloomChevron)
            }
            .frame(minHeight: 54)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(L("Оттенок"))
        .accessibilityValue(shade.isEmpty ? (shadeHex.isEmpty ? placeholder : L("свой цвет")) : shade)
    }
}

/// Лист выбора оттенка: название/номер, готовые образцы, свой цвет, сброс.
struct ShadePickerSheet: View {
    @Binding var shade: String
    @Binding var shadeHex: String
    @Environment(\.dismiss) private var dismiss
    @FocusState private var nameFocused: Bool

    private var customColor: Binding<Color> {
        Binding(
            get: { Color(hexString: shadeHex) ?? Color(hex: 0xD6AE8B) },
            set: { shadeHex = $0.hexString }
        )
    }

    private var isPresetColor: Bool { ShadePreset.all.contains { $0.hex == shadeHex } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                BloomSheetHeader(title: L("Оттенок")) { dismiss() }

                HStack(spacing: 14) {
                    ShadeSwatch(hex: shadeHex, size: 40)
                    TextField("", text: $shade, prompt: Text(L("Название или номер, например 02 Nude Beige"))
                        .foregroundStyle(Color(hex: 0xA7A3B3)))
                        .font(.app(size: 17))
                        .foregroundStyle(Color.bloomInk)
                        .focused($nameFocused)
                        .submitLabel(.done)
                        .onSubmit { nameFocused = false }
                        .autocorrectionDisabled()
                        .accessibilityLabel(L("Название оттенка"))
                }
                .padding(.horizontal, 14)
                .frame(minHeight: 64)
                .bloomSurface(RoundedRectangle(cornerRadius: 20, style: .continuous))

                Text(L("Цвет"))
                    .font(.app(size: 13, weight: .medium))
                    .foregroundStyle(Color.bloomMuted)

                VStack(spacing: 14) {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 6), spacing: 14) {
                        ForEach(ShadePreset.all) { preset in
                            presetButton(preset)
                        }
                    }
                    Rectangle().fill(Color.bloomLine).frame(height: 1)
                    HStack(spacing: 10) {
                        Text(L("Свой цвет")).font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                        Spacer()
                        // Свой кружок 28 pt с «+» вместо радужного системного кольца;
                        // сам ColorPicker лежит поверх почти прозрачным и ловит нажатие.
                        ZStack {
                            let custom = !shadeHex.isEmpty && !isPresetColor
                            Circle()
                                .fill(custom ? (Color(hexString: shadeHex) ?? Color.bloomCanvas) : Color.bloomCanvas)
                                .overlay(Circle().strokeBorder(custom ? Color.bloomInk : Color.bloomLine, lineWidth: custom ? 2 : 1))
                                .frame(width: 28, height: 28)
                            Image(systemName: custom ? "checkmark" : "plus")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(custom ? Color.bloomOnInk : Color.bloomInk)
                                .shadow(color: custom ? .black.opacity(0.25) : .clear, radius: 1)
                            ColorPicker(L("Свой цвет"), selection: customColor, supportsOpacity: false)
                                .labelsHidden()
                                .scaleEffect(1.6)
                                .frame(width: 44, height: 44)
                                .opacity(0.02)
                        }
                        .frame(width: 44, height: 44)
                        .accessibilityElement(children: .contain)
                    }
                    .frame(minHeight: 44)
                }
                .padding(16)
                .bloomSurface(RoundedRectangle(cornerRadius: 22, style: .continuous))

                if !shade.isEmpty || !shadeHex.isEmpty {
                    Button {
                        shade = ""
                        shadeHex = ""
                        Haptics.selection()
                    } label: {
                        Text(L("Сбросить оттенок"))
                            .font(.app(size: 15, weight: .semibold))
                            .foregroundStyle(Color.bloomInk)
                            .padding(.horizontal, 18)
                            .frame(minHeight: 44)
                            .bloomSurface(Capsule())
                    }
                    .buttonStyle(.plain)
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        .keyboardDoneBar()
        .onAppear {
            // Только для проверки в симуляторе: поле оттенка сразу в фокусе.
            if ProcessInfo.processInfo.arguments.contains("-focus-shade") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { nameFocused = true }
            }
        }
        .background(Color.bloomCanvas.ignoresSafeArea())
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func presetButton(_ preset: ShadePreset) -> some View {
        let isOn = shadeHex == preset.hex
        return Button {
            // Название подставляем, только если его не вводили или там другой готовый оттенок.
            if shade.isEmpty || ShadePreset.all.contains(where: { $0.name == shade }) {
                shade = preset.name
            }
            shadeHex = preset.hex
            UISelectionFeedbackGenerator().selectionChanged()
        } label: {
            ZStack {
                Circle()
                    .strokeBorder(isOn ? Color.bloomInk : .clear, lineWidth: 2)
                    .frame(width: 46, height: 46)
                ShadeSwatch(hex: preset.hex, size: 36)
            }
            .frame(width: 46, height: 46)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(preset.name)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

extension Product {
    /// Оттенок есть только у средств из косметички.
    var supportsShade: Bool { category.group == .makeup }
}
