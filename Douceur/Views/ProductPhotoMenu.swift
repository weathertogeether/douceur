import SwiftUI
import PhotosUI

/// Фото средства: лист снизу с вариантами. Общий для добавления, карточки и «Изменить».
struct ProductPhotoMenu: ViewModifier {
    @Binding var isPresented: Bool
    let photo: Data?
    let query: String
    let onPhoto: (Data) -> Void
    let onDelete: () -> Void

    private enum Choice { case web, library, camera, cutout, delete }
    /// Что выбрали: выполняем, когда лист уже закрылся, иначе следующий экран не откроется.
    @State private var choice: Choice?
    @State private var showsWeb = false
    @State private var showsLibrary = false
    @State private var showsCamera = false
    @State private var item: PhotosPickerItem?
    @State private var isCutting = false
    @State private var cutFailed = false
    @AppStorage("web-photo-tried") private var webTried = false
    @AppStorage("photo-cutout-tried") private var cutTried = false

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $isPresented, onDismiss: perform) { menu }
            .sheet(isPresented: $showsWeb) { WebPhotoSearchSheet(initialQuery: query, onPhoto: onPhoto) }
            .photosPicker(isPresented: $showsLibrary, selection: $item, matching: .images)
            .onChange(of: item) { _, picked in
                guard let picked else { return }
                Task {
                    if let data = try? await picked.loadTransferable(type: Data.self),
                       let prepared = ProductPhoto.prepared(data) { onPhoto(prepared) }
                    item = nil
                }
            }
            .fullScreenCover(isPresented: $showsCamera) {
                CameraPicker { image in
                    if let prepared = ProductPhoto.prepared(image) { onPhoto(prepared) }
                }
                .ignoresSafeArea()
            }
            .overlay {
                if isCutting {
                    ProgressView().padding(24)
                        .background(Color.bloomCard, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .bloomCardShadow()
                        .accessibilityLabel(L("Убираем фон"))
                }
            }
            .alert(L("Фон не убран"), isPresented: $cutFailed) {
                Button(L("Понятно"), role: .cancel) {}
            } message: {
                Text(L("Не получилось отделить средство от фона. Попробуйте фото, где баночка видна целиком."))
            }
    }

    private var menu: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(L("Фото средства")).font(.app(size: 22, weight: .semibold)).foregroundStyle(Color.bloomInk)
                .accessibilityAddTraits(.isHeader)
                .padding(.bottom, 10)
            row(L("Найти в интернете"), icon: "magnifyingglass", choice: .web, isNew: !webTried)
            row(L("Выбрать из галереи"), icon: "photo.on.rectangle", choice: .library)
            if ProductPhoto.isCameraAvailable { row(L("Сфотографировать"), icon: "camera", choice: .camera) }
            if photo != nil {
                row(L("Убрать фон"), icon: "wand.and.stars", choice: .cutout, isNew: !cutTried)
                row(L("Удалить фото"), icon: "trash", choice: .delete)
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 28)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.bloomCard.ignoresSafeArea())
        .presentationDetents(detents)
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(32)
    }

    @Environment(\.dynamicTypeSize) private var typeSize
    private var detents: Set<PresentationDetent> {
        if typeSize.isAccessibilitySize { return [.large] }
        let rows = 2 + (ProductPhoto.isCameraAvailable ? 1 : 0) + (photo != nil ? 2 : 0)
        return [.height(CGFloat(96 + rows * 56))]
    }

    private func row(_ title: String, icon: String, choice picked: Choice, isNew: Bool = false) -> some View {
        Button {
            choice = picked
            isPresented = false
        } label: {
            HStack(spacing: 14) {
                Image(systemName: icon).font(.system(size: 17, weight: .medium))
                    .frame(width: 28).accessibilityHidden(true)
                Text(title).font(.app(size: 17, weight: .medium))
                if isNew {
                    TryItLabel()
                }
                Spacer(minLength: 0)
            }
            .foregroundStyle(picked == .delete ? Color.bloomExpText : Color.bloomInk)
            .frame(minHeight: 56)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func perform() {
        defer { choice = nil }
        switch choice {
        case .web: webTried = true; showsWeb = true
        case .library: showsLibrary = true
        case .camera: showsCamera = true
        case .cutout: cutTried = true; cutOut()
        case .delete: onDelete()
        case nil: break
        }
    }

    private func cutOut() {
        guard let photo, !isCutting else { return }
        isCutting = true
        Task {
            let result = await ProductPhoto.withoutBackground(photo)
            isCutting = false
            if let result { Haptics.soft(); onPhoto(result) } else { cutFailed = true }
        }
    }
}

/// Маленькое цветное «попробуйте!» у новой возможности, пока ею не воспользовались.
struct TryItLabel: View {
    var body: some View {
        Text(L("попробуйте!")).font(.app(size: 13, weight: .semibold))
            .foregroundStyle(LinearGradient(colors: [Color(hex: 0x8A6BF0), Color(hex: 0xE873A8)],
                                            startPoint: .leading, endPoint: .trailing))
            .lineLimit(1)
    }
}
