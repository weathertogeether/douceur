import SwiftUI
import WebKit

/// Поиск фото средства в интернете: выдача картинок, нажатие показывает фото, кнопка ставит его в карточку.
struct WebPhotoSearchSheet: View {
    let initialQuery: String
    var onPhoto: (Data) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var url: URL?
    /// Растёт при каждом поиске: тот же запрос тоже открывает выдачу заново.
    @State private var searchCount = 0
    @State private var isLoading = false
    @State private var candidate: WebPhoto.Candidate?
    @State private var photo: Data?
    @State private var failed = false
    @State private var pageFailed = false
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Color.bloomMuted).accessibilityHidden(true)
                    TextField("Бренд и название", text: $text)
                        .font(.app(size: 17)).foregroundStyle(Color.bloomInk)
                        .submitLabel(.search)
                        .autocorrectionDisabled()
                        .focused($focused)
                        .onSubmit(search)
                        .accessibilityLabel("Поиск фото")
                    if !text.isEmpty {
                        Button { text = ""; focused = true } label: {
                            Image(systemName: "xmark.circle.fill").font(.system(size: 16)).foregroundStyle(Color.bloomChevron)
                                .frame(width: 32, height: 44).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Очистить")
                    }
                }
                .padding(.horizontal, 14)
                .frame(minHeight: 48)
                .bloomSurface(Capsule())
                Button { dismiss() } label: {
                    Image(systemName: "xmark").font(.system(size: 14, weight: .bold)).foregroundStyle(Color.bloomInk)
                        .frame(width: 44, height: 44).bloomSurface(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Закрыть")
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            Text("Нажмите на подходящее фото")
                .font(.app(size: 13)).foregroundStyle(Color.bloomMuted)
                .padding(.vertical, 8)
            ZStack {
                if let url {
                    PhotoSearchWebView(url: url, searchCount: searchCount, failed: $pageFailed, isLoading: $isLoading) { pick($0) }
                        .ignoresSafeArea(edges: .bottom)
                        .accessibilityHidden(candidate != nil)
                    if isLoading, !pageFailed {
                        ProgressView().controlSize(.large)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(Color.bloomCanvas)
                            .accessibilityLabel("Поиск открывается")
                    }
                } else {
                    Text("Введите бренд и название, чтобы найти фото")
                        .font(.app(size: 15)).foregroundStyle(Color.bloomMuted)
                        .multilineTextAlignment(.center).padding(32)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                if pageFailed {
                    VStack(spacing: 14) {
                        Text("Поиск не открылся. Проверьте интернет").font(.app(size: 15)).foregroundStyle(Color.bloomInk)
                        Button("Повторить", action: search).buttonStyle(BloomPrimaryButtonStyle()).frame(maxWidth: 220)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.bloomCanvas)
                }
            }
        }
        .background(Color.bloomCanvas.ignoresSafeArea())
        .overlay(alignment: .bottom) { if candidate != nil { preview.transition(.move(edge: .bottom)) } }
        .presentationDragIndicator(.visible)
        .onAppear {
            guard url == nil, text.isEmpty else { return }
            text = initialQuery
            if initialQuery.isEmpty { focused = true } else { search() }
        }
        .task(id: candidate) {
            guard let candidate else { return }
            let data = await WebPhoto.load(candidate)
            guard !Task.isCancelled else { return }
            photo = data
            failed = data == nil
        }
    }

    private var preview: some View {
        WebPhotoPreview(photo: photo, message: failed ? "Это фото не загрузилось. Выберите другое" : nil,
                        cancelTitle: "Выбрать другое") {
            if let photo { onPhoto(photo) }
            dismiss()
        } onCancel: {
            withAnimation(.snappy) { candidate = nil }
        }
        .background(Color.bloomCard, in: UnevenRoundedRectangle(topLeadingRadius: 28, topTrailingRadius: 28, style: .continuous))
        .background(Color.bloomCard.ignoresSafeArea(edges: .bottom).padding(.top, 40))
        .bloomCardShadow()
    }

    private func search() {
        focused = false
        let query = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return }
        pageFailed = false
        candidate = nil
        isLoading = true
        searchCount += 1
        url = WebPhoto.searchURL(query)
    }

    private func pick(_ picked: WebPhoto.Candidate) {
        focused = false
        // То же фото уже показано или загружается.
        guard picked != candidate else { return }
        photo = nil
        failed = false
        withAnimation(.snappy) { candidate = picked }
    }
}

/// Выбранное фото крупно и кнопки: одинаково для поиска и для вставки.
private struct WebPhotoPreview: View {
    let photo: Data?
    /// Почему фото нет; nil, пока оно загружается.
    let message: String?
    let cancelTitle: String
    let onUse: () -> Void
    let onCancel: () -> Void

    var body: some View {
        let image = photo.flatMap(UIImage.init(data:))
        VStack(spacing: 14) {
            Group {
                if let image {
                    Image(uiImage: image).resizable().scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .accessibilityLabel("Выбранное фото")
                } else if let message {
                    Text(message)
                        .font(.app(size: 15)).foregroundStyle(Color.bloomMuted)
                        .multilineTextAlignment(.center)
                } else {
                    ProgressView().accessibilityLabel("Фото загружается")
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 240)
            if let image {
                if WebPhoto.isSmall(image) {
                    Text("Фото небольшое, в карточке может выглядеть нечётко")
                        .font(.app(size: 13)).foregroundStyle(Color.bloomMuted).multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Button("Поставить в карточку", action: onUse).buttonStyle(BloomPrimaryButtonStyle())
            }
            Button(action: onCancel) {
                Text(cancelTitle).font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                    .frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(20)
    }
}

/// Вставка из буфера: сначала показываем, что вставится, прежнее фото меняем только по кнопке.
private struct WebPhotoPasteSheet: View {
    let onPhoto: (Data) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var photo: Data?
    @State private var message: String?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        WebPhotoPreview(photo: photo, message: message, cancelTitle: message == nil ? "Отменить" : "Понятно") {
            if let photo { onPhoto(photo) }
            Haptics.soft()
            dismiss()
        } onCancel: {
            dismiss()
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .padding(.top, 12)
        .background(Color.bloomCard.ignoresSafeArea())
        // С крупным шрифтом подписи и кнопки выше (R20-14).
        .presentationDetents([typeSize.isAccessibilitySize ? .large : .height(430)])
        .presentationCornerRadius(32)
        .task {
            let result = await WebPhoto.paste()
            guard !Task.isCancelled else { return }
            switch result {
            case .photo(let data): photo = data
            case .empty: message = "Скопируйте фото или ссылку на него в браузере и снова выберите «Вставить скопированное»."
            case .notFound: message = "По этой ссылке фото не нашлось. Скопируйте само фото: удерживайте его в браузере и выберите «Скопировать»."
            case .denied: message = "Нет доступа к скопированному. Разрешите вставку: Настройки, Приложения, Douceur, «Вставка из других приложений»."
            }
        }
    }
}

/// Страница поиска. Нажатие на картинку не открывает сайт, а передаёт её адрес в приложение.
private struct PhotoSearchWebView: UIViewRepresentable {
    let url: URL
    let searchCount: Int
    @Binding var failed: Bool
    @Binding var isLoading: Bool
    let onPick: (WebPhoto.Candidate) -> Void

    private static let script = """
    document.addEventListener('click', function (e) {
      var send = function (text) {
        e.preventDefault(); e.stopImmediatePropagation();
        window.webkit.messageHandlers.photo.postMessage(text);
      };
      var link = e.target.closest ? e.target.closest('a.iusc') : null;
      if (link && link.getAttribute('m')) { send(link.getAttribute('m')); return; }
      var img = e.target.tagName === 'IMG' ? e.target : null;
      if (img && /^https?:/.test(img.currentSrc || img.src) && img.clientWidth >= 90 && img.clientHeight >= 90) {
        send(JSON.stringify({ murl: img.currentSrc || img.src }));
      }
    }, true);
    """

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.userContentController.addUserScript(WKUserScript(source: Self.script, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        config.userContentController.add(context.coordinator, name: "photo")
        let view = WKWebView(frame: .zero, configuration: config)
        view.navigationDelegate = context.coordinator
        view.allowsBackForwardNavigationGestures = true
        view.allowsLinkPreview = false
        return view
    }

    func updateUIView(_ view: WKWebView, context: Context) {
        context.coordinator.parent = self
        guard context.coordinator.loaded != searchCount else { return }
        context.coordinator.loaded = searchCount
        view.load(URLRequest(url: url, timeoutInterval: 20))
    }

    static func dismantleUIView(_ view: WKWebView, coordinator: Coordinator) {
        view.configuration.userContentController.removeScriptMessageHandler(forName: "photo")
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
        var parent: PhotoSearchWebView
        var loaded: Int?
        init(_ parent: PhotoSearchWebView) { self.parent = parent }

        func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
            guard let text = message.body as? String, let candidate = WebPhoto.candidate(fromSearch: text) else { return }
            parent.onPick(candidate)
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            let error = error as NSError
            // Переход отменили мы сами: на чужой сайт или с ответом об ошибке.
            guard error.domain == NSURLErrorDomain, error.code != NSURLErrorCancelled else { return }
            fail()
        }

        func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) { parent.isLoading = false }

        func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
            guard action.targetFrame?.isMainFrame ?? true, let url = action.request.url else { return .allow }
            return WebPhoto.staysInSearch(url) ? .allow : .cancel
        }

        func webView(_ webView: WKWebView, decidePolicyFor response: WKNavigationResponse) async -> WKNavigationResponsePolicy {
            guard response.isForMainFrame, let http = response.response as? HTTPURLResponse, http.statusCode >= 400 else { return .allow }
            fail()
            return .cancel
        }

        private func fail() {
            parent.isLoading = false
            parent.failed = true
        }
    }
}

/// Лист поиска и вставка из буфера: общее для карточки и формы добавления.
struct WebPhotoActions: ViewModifier {
    @Binding var showsSearch: Bool
    /// Меняется при каждом нажатии «Вставить».
    let pasteRequest: Int
    let query: String
    let onPhoto: (Data) -> Void
    @State private var showsPaste = false

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $showsSearch) { WebPhotoSearchSheet(initialQuery: query, onPhoto: onPhoto) }
            .sheet(isPresented: $showsPaste) { WebPhotoPasteSheet(onPhoto: onPhoto) }
            .onChange(of: pasteRequest) { _, _ in showsPaste = true }
    }
}
