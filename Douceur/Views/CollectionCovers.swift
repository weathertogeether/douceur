import SwiftUI
import SwiftData
import PhotosUI

// MARK: - Обложки подборок (27.12, r31)
// Готовые обложки лежат картинками в Resources/Art (cover-*.jpg) и бесплатны; своё фото входит в Pro.

/// Картинка обложки, заполняет отведённое место (обрезается по центру).
struct CollectionCoverImage: View {
    let image: UIImage?

    var body: some View {
        // Картинка лежит поверх прозрачной основы: так её размер не раздвигает раскладку.
        Color.bloomPlate
            .overlay {
                if let image {
                    Image(uiImage: image).resizable().scaledToFill()
                }
            }
            .clipped()
            .accessibilityHidden(true)
    }
}

/// Маленькая обложка 3:2 со скруглением: строки списка подборок и листа «В подборку».
struct CollectionCoverThumb: View {
    let collection: ProductCollection
    var width: CGFloat = 66
    var radius: CGFloat = 14

    var body: some View {
        CollectionCoverImage(image: collection.coverImage)
            .frame(width: width, height: (width * 2 / 3).rounded())
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
    }
}

/// До трёх квадратных обложек внахлёст: строка «Подборки» на полке.
struct CollectionCoverStack: View {
    let collections: [ProductCollection]
    var size: CGFloat = 44
    var step: CGFloat = 21

    var body: some View {
        let items = Array(collections.prefix(3))
        ZStack(alignment: .leading) {
            ForEach(Array(items.enumerated()), id: \.element.uid) { i, c in
                CollectionCoverImage(image: c.coverImage)
                    .frame(width: size, height: size)
                    .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).strokeBorder(Color.bloomCard, lineWidth: 2.5).padding(-2.5))
                    .offset(x: CGFloat(i) * step)
            }
        }
        .frame(width: size + CGFloat(max(items.count - 1, 0)) * step, height: size, alignment: .leading)
        .accessibilityHidden(true)
    }
}

// MARK: - Выбор обложки

/// Лист «Обложка»: «Светлые / Тёмные», сетка в три столбца без подписей, строка «Своё фото» (Pro).
struct CoverPickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Bindable var collection: ProductCollection

    private enum Tone: Hashable { case light, dark }
    @State private var tone: Tone
    @State private var photoItem: PhotosPickerItem?
    @State private var showsLibrary = false
    @State private var showsPro = false

    init(collection: ProductCollection) {
        self.collection = collection
        // Открываем вкладку текущей обложки; у своего фото — «Светлые».
        let dark = collection.coverID != CollectionCover.customID && collection.cover.isDark
        _tone = State(initialValue: dark ? .dark : .light)
    }

    private var covers: [CollectionCover] { tone == .light ? CollectionCover.light : CollectionCover.dark }
    private var usesCustom: Bool { collection.coverID == CollectionCover.customID && collection.customCoverData != nil }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .center) {
                    Text("Обложка").font(.display(size: 26)).foregroundStyle(Color.bloomInk)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 12)
                    Button { dismiss() } label: {
                        Text("Готово").font(.app(size: 14, weight: .semibold))
                            .foregroundStyle(Color.bloomOnAction)
                            .padding(.horizontal, 18).frame(height: 38)
                            .background(Color.bloomAction, in: Capsule())
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }

                toneSwitch.padding(.top, 16)

                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 12) {
                    ForEach(covers) { cover in
                        let selected = !usesCustom && collection.coverID == cover.id
                        Button { choose(cover) } label: {
                            CollectionCoverImage(image: cover.image)
                                .frame(height: 96)
                                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                                .padding(5)
                                .overlay {
                                    if selected {
                                        RoundedRectangle(cornerRadius: 27, style: .continuous).strokeBorder(Color.bloomInk, lineWidth: 2)
                                    }
                                }
                                .padding(-5)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Обложка «\(cover.title)»")
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
                .padding(.top, 16)

                Button { if ProAccess.isPro { showsLibrary = true } else { showsPro = true } } label: {
                    HStack(spacing: 12) {
                        if usesCustom {
                            CollectionCoverThumb(collection: collection, width: 48, radius: 10)
                                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color.bloomInk, lineWidth: 2).padding(-3))
                                .padding(.leading, 3)
                        }
                        Text(usesCustom ? "Заменить своё фото" : "Своё фото").font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                        Spacer(minLength: 8)
                        if !ProAccess.isPro {
                            ProTag()
                        } else {
                            Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.bloomChevron)
                        }
                    }
                    .padding(.horizontal, 16)
                    .frame(height: 54)
                    .bloomSurface(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .bloomCardShadow()
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(ProAccess.isPro ? "Своё фото" : "Своё фото, функция Pro")
                .padding(.top, 18)
            }
            .padding(.horizontal, 20)
            .padding(.top, 24)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .background(Color.bloomCanvas.ignoresSafeArea())
        .presentationDetents([.height(540), .large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(38)
        .photosPicker(isPresented: $showsLibrary, selection: $photoItem, matching: .images)
        .onChange(of: photoItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self),
                   let prepared = ProductPhoto.prepared(data, maxSide: 1600, quality: 0.82) {
                    collection.customCoverData = prepared
                    collection.coverID = CollectionCover.customID
                    try? modelContext.save()
                    Haptics.selection()
                }
                photoItem = nil
            }
        }
        .sheet(isPresented: $showsPro) { ProInfoView() }
    }

    /// Переключатель из макета: светлая подложка, выбранный сегмент белый.
    private var toneSwitch: some View {
        HStack(spacing: 0) {
            toneButton(.light, "Светлые")
            toneButton(.dark, "Тёмные")
        }
        .padding(3)
        .background(Color(light: 0xEBF0F0, dark: DarkTheme.pick(0x2A292C, 0x2D2740)), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func toneButton(_ value: Tone, _ title: String) -> some View {
        let on = tone == value
        return Button {
            if !on { Haptics.selection() }
            withAnimation(.snappy) { tone = value }
        } label: {
            Text(title).font(.app(size: 14, weight: on ? .semibold : .medium))
                .foregroundStyle(on ? Color.bloomInk : Color.bloomMuted)
                .frame(maxWidth: .infinity, minHeight: 38)
                .background(on ? Color.bloomPill : .clear, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func choose(_ cover: CollectionCover) {
        Haptics.selection()
        withAnimation(.snappy) { collection.coverID = cover.id }
        try? modelContext.save()
    }
}
