import SwiftUI

/// Дизайн r9: тот же аватар «М», что на главной, — в правом верхнем углу Полки, Брендов и Любимого.
/// Открывает профиль в стеке текущей вкладки. Коралловая точка срочного — только на главной.
struct ProfileHeaderButton: View {
    @AppStorage("profile-name") private var profileName = ""

    var body: some View {
        NavigationLink {
            ProfileView()
        } label: {
            ProfileAvatar(name: profileName)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Профиль")
    }
}
