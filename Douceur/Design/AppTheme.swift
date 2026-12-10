import SwiftUI
import UIKit

extension Color {
    static let appCanvas = Color(red: 0.975, green: 0.970, blue: 0.983)
    static let appPaper = Color(red: 0.998, green: 0.997, blue: 1.0)
    static let appInk = Color(red: 0.105, green: 0.098, blue: 0.122)
    static let appSecondary = Color(red: 0.39, green: 0.37, blue: 0.43)
    static let appFaint = Color(red: 0.91, green: 0.90, blue: 0.925)
    static let appWarmPink = Color(red: 242.0 / 255.0, green: 186.0 / 255.0, blue: 175.0 / 255.0)
    static let appOrchid = Color(red: 0.90, green: 0.37, blue: 0.65)
    static let appViolet = Color(red: 0.52, green: 0.38, blue: 0.90)
    static let appBlush = Color(red: 1.0, green: 0.92, blue: 0.94)
    static let appLavender = Color(red: 0.94, green: 0.91, blue: 0.99)
    static let appNewGreen = Color(red: 0.20, green: 0.64, blue: 0.38)
}

extension Font {
    static func app(size: CGFloat, weight: Font.Weight = .regular) -> Font {
        let suffix: String
        switch weight {
        case .thin, .ultraLight: suffix = "Thin"
        case .light: suffix = "Light"
        case .medium: suffix = "Medium"
        case .semibold: suffix = "DemiBold"
        case .bold: suffix = "Bold"
        case .heavy: suffix = "ExtraBold"
        case .black: suffix = "Black"
        default: suffix = "Regular"
        }
        let name = "TTHovesPro-\(suffix)"
        if UIFont(name: name, size: size) != nil {
            return .custom(name, size: size)
        }
        return .system(size: size, weight: weight)
    }
}

struct AppBackground: View {
    var body: some View {
        ZStack {
            Color.appCanvas
            RadialGradient(
                colors: [Color.appWarmPink.opacity(0.12), .clear],
                center: .topTrailing,
                startRadius: 8,
                endRadius: 300
            )
            RadialGradient(
                colors: [Color.appViolet.opacity(0.035), .clear],
                center: .bottomLeading,
                startRadius: 8,
                endRadius: 280
            )
        }
        .ignoresSafeArea()
    }
}

private struct AppCardModifier: ViewModifier {
    var radius: CGFloat

    func body(content: Content) -> some View {
        content
            .background {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(Color.appPaper.opacity(0.97))
                    .overlay {
                        RoundedRectangle(cornerRadius: radius, style: .continuous)
                            .stroke(.white.opacity(0.95), lineWidth: 1)
                    }
                    .shadow(color: .black.opacity(0.045), radius: 14, y: 6)
            }
    }
}

extension View {
    func appCard(radius: CGFloat = 22) -> some View {
        modifier(AppCardModifier(radius: radius))
    }
}

struct BrandBar: View {
    var notificationAction: (() -> Void)?

    var body: some View {
        HStack(spacing: 12) {
            HStack(spacing: 8) {
            }
            Spacer()
            Button {
                notificationAction?()
            } label: {
                Image(systemName: "bell")
                    .font(.system(size: 14, weight: .semibold))
                    .frame(width: 34, height: 34)
                    .background(.regularMaterial, in: Circle())
                    .overlay(alignment: .topTrailing) {
                        Circle()
                            .fill(Color.appOrchid)
                            .frame(width: 7, height: 7)
                            .overlay(Circle().stroke(.white, lineWidth: 1.5))
                            .offset(x: -1, y: 1)
                    }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Напоминания")
            Text("М")
                .font(.app(size: 12, weight: .semibold))
                .frame(width: 34, height: 34)
                .background(Color.appBlush, in: Circle())
                .overlay(Circle().stroke(.white, lineWidth: 1))
        }
        .foregroundStyle(Color.appInk)
        .frame(height: 36)
    }
}

struct AppHeader: View {
    let title: String
    let subtitle: String
    var addLabel = "Добавить продукт"
    var addAction: (() -> Void)?
    var searchAction: (() -> Void)?
    var notificationAction: (() -> Void)?

    var body: some View {
        VStack(spacing: 17) {
            BrandBar(notificationAction: notificationAction)
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(title)
                        .font(.app(size: 30, weight: .bold))
                        .foregroundStyle(Color.appInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                    Text(subtitle)
                        .font(.app(size: 12, weight: .medium))
                        .foregroundStyle(Color.appSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                if let searchAction {
                    Button(action: searchAction) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(Color.appInk)
                            .frame(width: 40, height: 40)
                            .background(Color.appPaper, in: Circle())
                    }
                    .accessibilityLabel("Поиск средств")
                }
                if let addAction {
                    Button(action: addAction) {
                        Image(systemName: "plus")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 40, height: 40)
                            .background(Color.appInk, in: Circle())
                            .shadow(color: .black.opacity(0.12), radius: 8, y: 4)
                    }
                    .accessibilityLabel(addLabel)
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 17)
    }
}

struct AppPrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.app(size: 12.5, weight: .semibold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 41)
            .background(Color.appInk, in: Capsule())
            .opacity(configuration.isPressed ? 0.75 : 1)
    }
}

struct AppSecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.app(size: 12.5, weight: .semibold))
            .foregroundStyle(Color.appViolet)
            .frame(maxWidth: .infinity)
            .frame(height: 41)
            .background(Color.appLavender, in: Capsule())
            .opacity(configuration.isPressed ? 0.65 : 1)
    }
}
