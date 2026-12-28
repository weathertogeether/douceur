import SwiftUI
import WebKit

/// Поиск фото средства в интернете: выдача картинок, нажатие показывает фото, кнопка ставит его в карточку.
struct WebPhotoSearchSheet: View {
    let initialQuery: String
    var onPhoto: (Data) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var url: URL?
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
                    PhotoSearchWebView(url: url, failed: $pageFailed) { pick($0) }
                        .ignoresSafeArea(edges: .bottom)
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
        VStack(spacing: 14) {
            Group {
                if let photo, let image = UIImage(data: photo) {
                    Image(uiImage: image).resizable().scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .accessibilityLabel("Выбранное фото")
                } else if failed {
                    Text("Это фото не загрузилось. Выберите другое")
                        .font(.app(size: 15)).foregroundStyle(Color.bloomMuted)
                } else {
                    ProgressView().accessibilityLabel("Фото загружается")
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 240)
            if photo != nil {
                Button("Поставить в карточку") {
                    if let photo { onPhoto(photo) }
                    dismiss()
                }
                .buttonStyle(BloomPrimaryButtonStyle())
            }
            Button { withAnimation(.snappy) { candidate = nil } } label: {
                Text("Выбрать другое").font(.app(size: 15, weight: .semibold)).foregroundStyle(Color.bloomInk)
                    .frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(20)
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
        url = WebPhoto.searchURL(query)
    }

    private func pick(_ picked: WebPhoto.Candidate) {
        focused = false
        photo = nil
        failed = false
        withAnimation(.snappy) { candidate = picked }
    }
}

/// Страница поиска. Нажатие на картинку не открывает сайт, а передаёт её адрес в приложение.
private struct PhotoSearchWebView: UIViewRepresentable {
    let url: URL
    @Binding var failed: Bool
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
        guard context.coordinator.loaded != url || failed == false && context.coordinator.hadError else { return }
        context.coordinator.loaded = url
        context.coordinator.hadError = false
        view.load(URLRequest(url: url))
    }

    static func dismantleUIView(_ view: WKWebView, coordinator: Coordinator) {
        view.configuration.userContentController.removeScriptMessageHandler(forName: "photo")
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
        var parent: PhotoSearchWebView
        var loaded: URL?
        var hadError = false
        init(_ parent: PhotoSearchWebView) { self.parent = parent }

        func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
            guard let text = message.body as? String, let candidate = WebPhoto.candidate(fromSearch: text) else { return }
            parent.onPick(candidate)
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            guard (error as NSError).code != NSURLErrorCancelled else { return }
            hadError = true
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
    @State private var isPasting = false
    @State private var problem: String?

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $showsSearch) { WebPhotoSearchSheet(initialQuery: query, onPhoto: onPhoto) }
            .overlay {
                if isPasting {
                    ProgressView().padding(24)
                        .background(Color.bloomCard, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .bloomCardShadow()
                        .accessibilityLabel("Фото загружается")
                }
            }
            .onChange(of: pasteRequest) { _, _ in
                guard !isPasting else { return }
                isPasting = true
                Task {
                    let result = await WebPhoto.paste()
                    isPasting = false
                    switch result {
                    case .photo(let data): Haptics.soft(); onPhoto(data)
                    case .empty: problem = "Скопируйте фото или ссылку на него в браузере и нажмите «Вставить» ещё раз."
                    case .notFound: problem = "По этой ссылке фото не нашлось. Скопируйте само фото: удерживайте его в браузере и выберите «Скопировать»."
                    }
                }
            }
            .alert("Фото не вставлено", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
                Button("Понятно", role: .cancel) {}
            } message: {
                Text(problem ?? "")
            }
    }
}
