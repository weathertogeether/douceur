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
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        CollectionCoverImage(image: collection.coverImage(for: scheme))
            .frame(width: width, height: (width * 2 / 3).rounded())
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
    }
}

/// До трёх квадратных обложек внахлёст: строка «Подборки» на полке.
struct CollectionCoverStack: View {
    let collections: [ProductCollection]
    var size: CGFloat = 44
    var step: CGFloat = 21
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let items = Array(collections.prefix(3))
        ZStack(alignment: .leading) {
            ForEach(Array(items.enumerated()), id: \.element.uid) { i, c in
                CollectionCoverImage(image: c.coverImage(for: scheme))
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
    @Environment(\.colorScheme) private var scheme
    @Bindable var collection: ProductCollection

    private enum Tone: Hashable { case light, dark }
    /// Вкладка, выбранная вручную; пока не выбрана, открыта вкладка текущей обложки.
    @State private var pickedTone: Tone?
    @State private var photoItem: PhotosPickerItem?
    @State private var showsLibrary = false
    @State private var showsPro = false

    init(collection: ProductCollection) {
        self.collection = collection
    }

    /// Открываем вкладку текущей обложки; у своего фото «Светлые». У авто-обложки вкладка зависит от темы.
    private var tone: Tone {
        if let pickedTone { return pickedTone }
        let dark = collection.coverID != CollectionCover.customID && collection.cover(for: scheme).isDark
        return dark ? .dark : .light
    }

    private var toneBinding: Binding<Tone> {
        Binding(get: { tone }, set: { pickedTone = $0 })
    }

    /// Обложка, отмеченная в сетке: у авто-обложки та звёздная, что сейчас показана.
    private var currentCoverID: String { CollectionCover.resolvedID(collection.coverID, for: scheme) }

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

                BloomSwitch(options: [(Tone.light, "Светлые"), (.dark, "Тёмные")], selection: toneBinding).padding(.top, 16)

                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 12) {
                    ForEach(covers) { cover in
                        let selected = !usesCustom && currentCoverID == cover.id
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

    private func choose(_ cover: CollectionCover) {
        Haptics.selection()
        // Вкладка остаётся той, на которой выбирали, даже если тема потом сменится.
        if pickedTone == nil { pickedTone = tone }
        withAnimation(.snappy) { collection.coverID = cover.id }
        try? modelContext.save()
    }
}
