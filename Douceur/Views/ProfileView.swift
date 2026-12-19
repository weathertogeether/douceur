import SwiftUI
import SwiftData
import StoreKit
import PhotosUI

/// Ссылки поддержки. Пока не заданы — строки всё равно видны, а по нажатию рядом появляется «Скоро».
enum ProfileLinks {
    /// Адрес для писем с отзывами, например "hello@example.com". Заполнить перед релизом.
    static let feedbackEmail: String? = nil
    /// Apple ID приложения из App Store Connect (только цифры). Нужен для «Оценить в App Store».
    static let appStoreID: String? = nil
    static let privacyPolicy: URL? = nil
    static let support: URL? = nil
}

/// Профиль: имя, Pro, настройки и поддержка. Открывается с аватара на Главной.
struct ProfileView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.requestReview) private var requestReview
    @AppStorage("profile-name") private var name = ""
    @AppStorage(CardColorMode.storageKey) private var colorMode = CardColorMode.standard.rawValue
    @AppStorage(Lifecycle.refillDaysKey) private var refillDays = Lifecycle.defaultRefillDays
    @AppStorage(Lifecycle.currencyKey) private var currency = ""
    @Query private var products: [Product]

    @State private var showPro = false
    @State private var showNotifications = false
    @State private var showOnboarding = false
    /// Строка, рядом с которой сейчас показано «Скоро».
    @State private var soonRow: String?
    @FocusState private var nameFocused: Bool
    @ObservedObject private var avatarStore = ProfilePhotoStore.shared
    @State private var showsAvatarLibrary = false
    @State private var showsAvatarCamera = false
    /// Фото, выбранное для аватара: сначала кадрирование, потом сохранение.
    @State private var cropSource: AvatarCropSource?
    @State private var avatarItem: PhotosPickerItem?

    private var activeCount: Int { products.filter(\.isOnShelf).count }
    /// «Допользовала» — только закончившиеся упаковки, без выброшенного (NEW-15).
    private var finishedCount: Int { Lifecycle.usedUpTotal(products) }

    var body: some View {
        ScrollViewReader { proxy in
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    RoundIconButton(systemName: "chevron.left", label: "Назад") { dismiss() }
                    Spacer()
                }
                .padding(.top, 8)

                BloomTitle(title: "Профиль").padding(.top, 16)

                header.padding(.top, 20)
                proTile.padding(.top, 16)

                sectionTitle("Настройки")
                VStack(spacing: 0) {
                    rowButton("bell", .lavender, "Напоминания", "Когда и о каких сроках напомним") { showNotifications = true }
                    divider
                    NavigationLink { StatsView() } label: {
                        BloomRow(icon: "chart.bar", tint: .peach, title: "Статистика", subtitle: "Траты, пустые баночки, серия дней") { EmptyView() }
                    }
                    .buttonStyle(.plain)
                    divider
                    NavigationLink { CalendarView() } label: {
                        BloomRow(icon: "calendar", tint: .blue, title: "Календарь", subtitle: "Заметки и использование") { EmptyView() }
                    }
                    .buttonStyle(.plain)
                    divider
                    rowButton("sparkles", .pink, "Экраны знакомства", "Показать снова") { showOnboarding = true }
                }
                .bloomCard(radius: 24, padding: 16)

                sectionTitle("Карточка и полка")
                VStack(spacing: 0) {
                    HStack(spacing: 12) {
                        SoftIcon(systemName: "paintpalette", tint: .peach, size: 36)
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Цвет карточки").font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                            Text(colorMode == CardColorMode.product.rawValue ? "Из оттенка или фото" : "Аура Douceur")
                                .font(.app(size: 13)).foregroundStyle(Color.bloomMuted)
                        }
                        Spacer(minLength: 8)
                    }
                    .padding(.top, 10)
                    ColorModeSegmented(selection: $colorMode)
                        .padding(.top, 10)
                        .padding(.bottom, 12)
                    divider
                    Menu {
                        Picker("Держать в «Пора обновить»", selection: $refillDays) {
                            ForEach(Lifecycle.refillOptions, id: \.self) { Text(Lifecycle.refillTitle($0)).tag($0) }
                        }
                    } label: {
                        BloomRow(icon: "arrow.triangle.2.circlepath", tint: .mint, title: "«Пора обновить»",
                                 subtitle: refillSubtitle) {
                            if !ProAccess.isPro { ProTag() }
                        }
                    }
                    .buttonStyle(.plain)
                    .disabled(!ProAccess.isPro)
                    divider
                    Menu {
                        Picker("Валюта по умолчанию", selection: $currency) {
                            Text("Как в телефоне").tag("")
                            ForEach(Lifecycle.currencyOptions, id: \.code) { Text($0.title).tag($0.code) }
                        }
                    } label: {
                        BloomRow(icon: "banknote", tint: .lime, title: "Валюта по умолчанию", subtitle: currencySubtitle) { EmptyView() }
                    }
                    .buttonStyle(.plain)
                }
                .bloomCard(radius: 24, padding: 16)

                sectionTitle("Поддержка")
                VStack(spacing: 0) {
                    rowButton("star", .peach, "Оценить Douceur", "Это нам очень поможет") { rate() }
                    divider
                    linkRow("envelope", .mint, "Написать нам", "Идеи, ошибки, пожелания",
                            url: ProfileLinks.feedbackEmail.flatMap(mailURL))
                    divider
                    linkRow("arrow.clockwise", .blue, "Восстановить покупки", "Если Pro уже был куплен", url: nil)
                    divider
                    linkRow("lock", .lavender, "Политика конфиденциальности", nil, url: ProfileLinks.privacyPolicy)
                }
                .bloomCard(radius: 24, padding: 16)

                Text(versionText)
                    .font(.app(size: 13))
                    .foregroundStyle(Color.bloomMuted)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 28)
                    .id("version")
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 120)
        }
        .onAppear {
            // Только для проверки в симуляторе: `-profile-bottom` прокручивает к концу.
            if ProcessInfo.processInfo.arguments.contains("-profile-bottom") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { proxy.scrollTo("version", anchor: .center) }
            }
        }
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .background { BloomBackground() }
        .overlay(alignment: .top) { StatusBarScrim() }
        .toolbar(.hidden, for: .navigationBar)
        // Ревью r10: в профиле не подсвечиваем вкладку «Главная» — нижней панели здесь нет.
        .hidesBloomTabBar()
        .keyboardDoneBar()
        .sheet(isPresented: $showPro) { ProInfoView() }
        .photosPicker(isPresented: $showsAvatarLibrary, selection: $avatarItem, matching: .images)
        .onChange(of: avatarItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                    cropSource = AvatarCropSource(image: image)
                }
                avatarItem = nil
            }
        }
        .fullScreenCover(isPresented: $showsAvatarCamera) {
            CameraPicker { image in
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { cropSource = AvatarCropSource(image: image) }
            }.ignoresSafeArea()
        }
        .fullScreenCover(item: $cropSource) { source in
            AvatarCropView(image: source.image) { avatarStore.set($0) }
        }
        .onAppear {
            // Только для снимков: `-avatar-crop` — экран кадрирования с картинкой из каталога.
            if ProcessInfo.processInfo.arguments.contains("-avatar-crop"), let demo = UIImage(named: "LaunchOrb") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { cropSource = AvatarCropSource(image: demo) }
            }
        }
        .sheet(isPresented: $showNotifications) { NotificationsView() }
        .fullScreenCover(isPresented: $showOnboarding) {
            OnboardingView { showOnboarding = false }
        }
    }

    private var currencySubtitle: String {
        if currency.isEmpty { return "Как в телефоне · \(Lifecycle.defaultCurrency)" }
        return Lifecycle.currencyOptions.first { $0.code == currency }?.title ?? currency
    }

    private var refillSubtitle: String {
        guard ProAccess.isPro else { return "Месяц, потом в архив" }
        return refillDays == 0 ? "Не убирать в архив" : "\(Lifecycle.refillTitle(refillDays)), потом в архив"
    }

    // MARK: Шапка

    private var header: some View {
        HStack(spacing: 14) {
            // Нажатие на аватар: выбрать фото, снять камерой или убрать.
            Menu {
                Button { showsAvatarLibrary = true } label: { Label("Выбрать из фото", systemImage: "photo.on.rectangle") }
                if ProductPhoto.isCameraAvailable {
                    Button { showsAvatarCamera = true } label: { Label("Сделать фото", systemImage: "camera") }
                }
                if avatarStore.image != nil {
                    Button(role: .destructive) { avatarStore.remove() } label: { Label("Убрать фото", systemImage: "trash") }
                }
            } label: {
                ProfileAvatar(name: name, size: 64, fill: BloomTint.lavender.soft)
                    .overlay(alignment: .bottomTrailing) {
                        Image(systemName: "camera.fill")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 22, height: 22)
                            .background(Color.bloomInk, in: Circle())
                            .overlay(Circle().stroke(Color.white, lineWidth: 2))
                            .offset(x: 2, y: 2)
                    }
            }
            .accessibilityLabel("Фото профиля")
            .accessibilityHint("Выбрать, снять или убрать")
            VStack(alignment: .leading, spacing: 4) {
                TextField("", text: $name, prompt: Text("Ваше имя").foregroundStyle(Color.bloomChevron))
                    .font(.app(size: 22, weight: .semibold))
                    .foregroundStyle(Color.bloomInk)
                    .textInputAutocapitalization(.words)
                    .submitLabel(.done)
                    .onSubmit { nameFocused = false }
                    .focused($nameFocused)
                    .accessibilityLabel("Имя")
                Text("\(activeCount) на полке · закончилось \(finishedCount)")
                    .font(.app(size: 14))
                    .foregroundStyle(Color.bloomMuted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            Spacer(minLength: 0)
            if !nameFocused {
                Image(systemName: "pencil")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Color.bloomChevron)
                    .accessibilityHidden(true)
            }
        }
        .bloomCard(radius: 24, padding: 16)
        .contentShape(Rectangle())
        .onTapGesture { nameFocused = true }
    }

    // MARK: Pro

    private var proTile: some View {
        ShaderTile(shader: .lilac, radius: 28, padding: 20, neon: true) {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("Douceur Pro").font(.app(size: 22, weight: .bold))
                    Spacer()
                    Text("Сейчас бесплатно")
                        .font(.app(size: 13, weight: .medium))
                        .foregroundStyle(Color.bloomLimeText)
                        .padding(.horizontal, 11)
                        .frame(height: 28)
                        .background(Color.bloomLime, in: Capsule())
                }
                VStack(alignment: .leading, spacing: 8) {
                    proPoint("Напоминания о сроках годности")
                    proPoint("Свои разделы и категории")
                    proPoint("Свои значки, например «Для отпуска»")
                }
                .padding(.top, 14)
                Button { showPro = true } label: {
                    Text("Подробнее о Pro")
                }
                .buttonStyle(BloomPrimaryButtonStyle())
                .padding(.top, 18)
            }
        }
    }

    private func proPoint(_ text: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "checkmark")
                .font(.system(size: 12, weight: .bold))
                .frame(width: 22, height: 22)
                .background(Color.white.opacity(0.7), in: Circle())
            Text(text).font(.app(size: 15, weight: .medium))
        }
        .foregroundStyle(Color.bloomInk)
    }

    // MARK: Строки

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(.app(size: 17, weight: .semibold))
            .foregroundStyle(Color(hex: 0x111111))
            .padding(.top, 24)
            .padding(.bottom, 12)
            .padding(.leading, 4)
            .accessibilityAddTraits(.isHeader)
    }

    /// Строка-ссылка. Пока адреса нет — по нажатию справа тихо появляется «Скоро», без системного алерта.
    private func linkRow(_ icon: String, _ tint: BloomTint, _ title: String, _ subtitle: String?, url: URL?) -> some View {
        Button {
            if let url {
                openURL(url)
            } else {
                withAnimation(.snappy) { soonRow = title }
                DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                    withAnimation(.snappy) { if soonRow == title { soonRow = nil } }
                }
            }
        } label: {
            BloomRow(icon: icon, tint: tint, title: title, subtitle: subtitle) {
                if soonRow == title {
                    Text("Скоро")
                        .font(.app(size: 13, weight: .semibold))
                        .foregroundStyle(Color.bloomInk)
                        .padding(.horizontal, 10)
                        .frame(height: 26)
                        .background(Color.bloomCanvas, in: Capsule())
                        .transition(.opacity.combined(with: .scale(scale: 0.9)))
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityHint(url == nil ? "Появится в следующей версии" : "")
    }

    private var divider: some View {
        Rectangle().fill(Color.bloomLine).frame(height: 1).padding(.leading, 48)
    }

    private func rowButton(_ icon: String, _ tint: BloomTint, _ title: String, _ subtitle: String?,
                           action: @escaping () -> Void) -> some View {
        Button(action: action) {
            BloomRow(icon: icon, tint: tint, title: title, subtitle: subtitle) { EmptyView() }
        }
        .buttonStyle(.plain)
    }

    private func rate() {
        if let id = ProfileLinks.appStoreID,
           let url = URL(string: "itms-apps://itunes.apple.com/app/id\(id)?action=write-review") {
            openURL(url)
        } else {
            requestReview()
        }
    }

    private func mailURL(_ email: String) -> URL? {
        var c = URLComponents()
        c.scheme = "mailto"
        c.path = email
        c.queryItems = [URLQueryItem(name: "subject", value: "Douceur: отзыв (\(versionText))")]
        return c.url
    }

    private var versionText: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "—"
        let build = info?["CFBundleVersion"] as? String ?? "—"
        return "Douceur \(version) (\(build))"
    }
}

/// Фото профиля: хранится только на устройстве (Application Support/profile-avatar.jpg).
@MainActor
final class ProfilePhotoStore: ObservableObject {
    static let shared = ProfilePhotoStore()
    @Published private(set) var image: UIImage?

    private var url: URL? {
        guard let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("profile-avatar.jpg")
    }

    init() {
        if let url, let data = try? Data(contentsOf: url) { image = UIImage(data: data) }
        // Только для проверки в симуляторе: `-demo-avatar` — фото профиля из демо-картинки.
        if image == nil, ProcessInfo.processInfo.arguments.contains("-demo-avatar") {
            let size = CGSize(width: 300, height: 300)
            image = UIGraphicsImageRenderer(size: size).image { ctx in
                let colors = [UIColor(red: 1, green: 0.55, blue: 0.6, alpha: 1).cgColor,
                              UIColor(red: 0.67, green: 0.51, blue: 1, alpha: 1).cgColor] as CFArray
                let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: nil)!
                ctx.cgContext.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 300, y: 300), options: [])
            }
        }
    }

    func set(_ newImage: UIImage) {
        guard let data = ProductPhoto.prepared(newImage, maxSide: 600, quality: 0.85), let url else { return }
        try? data.write(to: url, options: .atomic)
        image = UIImage(data: data)
    }

    func remove() {
        if let url { try? FileManager.default.removeItem(at: url) }
        image = nil
    }
}

/// Круглый аватар: фото профиля, иначе первая буква имени, а без имени — наш шарик.
struct ProfileAvatar: View {
    var name: String
    var size: CGFloat = 44
    var fill: Color = .white
    @ObservedObject private var photo = ProfilePhotoStore.shared

    private var initial: String? {
        name.trimmingCharacters(in: .whitespacesAndNewlines).first.map { String($0).uppercased() }
    }

    var body: some View {
        Group {
            if let image = photo.image {
                Image(uiImage: image).resizable().scaledToFill()
                    .frame(width: size, height: size)
                    .clipShape(Circle())
                    .accessibilityLabel("Фото профиля")
            } else {
                // Первая буква имени; без имени — нейтральный человечек (не шарик, чтобы не путать со Спуном).
                if let initial {
                    Text(initial).font(.app(size: size * 0.4, weight: .semibold))
                } else {
                    Image(systemName: "person.fill")
                        .font(.system(size: size * 0.4, weight: .medium))
                        .accessibilityHidden(true)
                }
            }
        }
        .foregroundStyle(Color.bloomInk)
        .frame(width: size, height: size)
        .modifier(GlassCircleBackground(enabled: glass && photo.image == nil, fill: fill))
    }

    @Environment(\.headerGlass) private var glass
}

/// «Стандартный / По средству» — тот же вид, что у «Откуда» в карточке.
private struct ColorModeSegmented: View {
    @Binding var selection: String
    var body: some View {
        HStack(spacing: 2) {
            ForEach(CardColorMode.allCases) { mode in
                let on = selection == mode.rawValue
                Button {
                    withAnimation(.snappy) { selection = mode.rawValue }
                    UISelectionFeedbackGenerator().selectionChanged()
                } label: {
                    Text(mode.title)
                        .font(.app(size: 15, weight: on ? .semibold : .medium))
                        .foregroundStyle(on ? Color.bloomInk : Color.bloomMuted)
                        .frame(maxWidth: .infinity, minHeight: 38)
                        .background(on ? Color.white : .clear, in: Capsule())
                        .shadow(color: on ? Color(hex: 0x1E1932).opacity(0.08) : .clear, radius: 3, y: 1)
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(3)
        .background(Color.bloomCanvas, in: Capsule())
    }
}

struct AvatarCropSource: Identifiable {
    let id = UUID()
    let image: UIImage
}
