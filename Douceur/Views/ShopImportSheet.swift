import SwiftUI
import WebKit

/// Средство по ссылке из магазина: страница открывается внутри приложения, данные берём с неё по кнопке.
/// Если магазин просит подтвердить, что вы не робот, это делает сам человек.
struct ShopImportSheet: View {
    var onProduct: (ShopPage, Data?) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var text = DebugArgs.value("-shop-link") ?? ""
    @State private var url: URL?
    @State private var loads = 0
    @State private var isLoading = false
    @State private var isReading = false
    @State private var message: String?
    @State private var failed = false
    @State private var browser = ShopBrowser()
    @State private var reading: Task<Void, Never>?
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                TextField(L("Ссылка на средство"), text: $text)
                    .font(.app(size: 17)).foregroundStyle(Color.bloomInk)
                    .keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                    .submitLabel(.go)
                    .focused($focused)
                    .onSubmit(open)
                    .padding(.horizontal, 16)
                    .frame(minHeight: 48)
                    .bloomSurface(Capsule())
                Button { reading?.cancel(); dismiss() } label: {
                    Image(systemName: "xmark").font(.system(size: 14, weight: .bold)).foregroundStyle(Color.bloomInk)
                        .frame(width: 44, height: 44).bloomSurface(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L("Закрыть"))
            }
            .padding(16)
            if let url {
                ShopWebView(url: url, loads: loads, browser: browser, isLoading: $isLoading, onMove: moved) {
                    failed = true
                    message = L("Страница не открылась. Проверьте ссылку и интернет")
                }
                    .overlay(alignment: .top) { if isLoading { ProgressView().padding(24) } }
            } else {
                ScrollView {
                VStack(spacing: 10) {
                    Text(L("Скопируйте ссылку в магазине и вставьте её сюда"))
                        .font(.app(size: 17, weight: .semibold)).foregroundStyle(Color.bloomInk)
                    Text(L("Откроется страница средства. С неё можно взять название, бренд и фото. Работает с «Золотым Яблоком», «Летуаль» и Sephora, в других магазинах может не сработать."))
                        .font(.app(size: 15)).foregroundStyle(Color.bloomMuted)
                    Button(L("Открыть"), action: open).buttonStyle(BloomPrimaryButtonStyle())
                        .disabled(WebPhoto.link(in: text) == nil)
                        .padding(.top, 10)
                }
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(28)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        }
        .background(Color.bloomCanvas.ignoresSafeArea())
        .safeAreaInset(edge: .bottom) { if url != nil { takeBar } }
        .presentationDragIndicator(.visible)
        .onAppear { if text.isEmpty { focused = true } else { open() } }
        // Закрыли лист, пока читали страницу: в форму ничего не подставляем (R23-8).
        .onDisappear { reading?.cancel() }
    }

    private var takeBar: some View {
        VStack(spacing: 8) {
            if let message {
                Text(message).font(.app(size: 13)).foregroundStyle(Color.bloomMuted)
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            }
            Button(isReading ? L("Читаем страницу…") : L("Взять с этой страницы"), action: take)
                .buttonStyle(BloomPrimaryButtonStyle())
                .disabled(isLoading || isReading || failed)
                .accessibilityIdentifier("shop-take")
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
        .background(Color.bloomCard.ignoresSafeArea(edges: .bottom))
    }

    private func open() {
        focused = false
        guard let link = WebPhoto.link(in: text) else { return }
        message = nil
        failed = false
        isLoading = true
        loads += 1
        url = link
    }

    /// Человек перешёл на другую страницу магазина: адрес в поле и подсказка внизу относятся уже к ней.
    private func moved(to page: URL) {
        message = nil
        failed = false
        if !focused { text = page.absoluteString }
    }

    private func take() {
        isReading = true
        message = nil
        reading = Task {
            defer { isReading = false }
            guard let page = await browser.readWhenReady() else {
                guard !Task.isCancelled else { return }
                message = L("Здесь не нашлось описания средства. Откройте страницу одного средства и дождитесь, пока она загрузится")
                return
            }
            var photo: Data?
            if let image = page.image { photo = await WebPhoto.load(image, followsPage: false) }
            guard !Task.isCancelled else { return }
            onProduct(page, photo)
            dismiss()
        }
    }
}

/// Доступ к открытой странице: читаем её только по нажатию кнопки.
@MainActor
final class ShopBrowser {
    weak var view: WKWebView?

    /// «Золотое Яблоко» и «Летуаль» дорисовывают товар скриптом: ждём его до 8 секунд (R23-7).
    func readWhenReady() async -> ShopPage? {
        let deadline = Date.now.addingTimeInterval(8)
        while view != nil {
            if let page = await read() { return page }
            guard Date.now < deadline, (try? await Task.sleep(for: .milliseconds(400))) != nil else { return nil }
        }
        return nil
    }

    func read() async -> ShopPage? {
        guard let view, let page = view.url,
              let json = try? await view.evaluateJavaScript(ShopPage.script) as? String else { return nil }
        return ShopPage(json: json, page: page)
    }
}

private struct ShopWebView: UIViewRepresentable {
    let url: URL
    let loads: Int
    let browser: ShopBrowser
    @Binding var isLoading: Bool
    let onMove: (URL) -> Void
    let onFail: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> WKWebView {
        // Ролики на странице товара не должны сами открываться на весь экран и закрывать кнопку.
        let configuration = WKWebViewConfiguration()
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = .all
        // Описание товара готово вместе с разметкой: счётчики и картинки (до полуминуты у Sephora) не ждём.
        configuration.userContentController.addUserScript(
            WKUserScript(source: "window.webkit.messageHandlers.ready.postMessage('')", injectionTime: .atDocumentEnd,
                         forMainFrameOnly: true, in: .defaultClient))
        configuration.userContentController.add(context.coordinator, contentWorld: .defaultClient, name: "ready")
        let view = WKWebView(frame: .zero, configuration: configuration)
        context.coordinator.watch(view)
        view.navigationDelegate = context.coordinator
        view.allowsBackForwardNavigationGestures = true
        browser.view = view
        return view
    }

    func updateUIView(_ view: WKWebView, context: Context) {
        context.coordinator.parent = self
        guard context.coordinator.loaded != loads else { return }
        context.coordinator.loaded = loads
        view.load(URLRequest(url: url, timeoutInterval: 30))
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
        var parent: ShopWebView
        var loaded: Int?
        private var address: NSKeyValueObservation?
        private var last: URL?
        init(_ parent: ShopWebView) { self.parent = parent }

        func watch(_ view: WKWebView) {
            address = view.observe(\.url, options: [.new]) { [weak self] view, _ in
                Task { @MainActor in
                    guard let self, let url = view.url, url != self.last else { return }
                    self.last = url
                    self.parent.onMove(url)
                }
            }
        }

        func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) { parent.isLoading = false }
        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) { parent.isLoading = false }
        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { parent.isLoading = false }
        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            parent.isLoading = false
            if (error as NSError).code != NSURLErrorCancelled { parent.onFail() }
        }
        /// Только веб-страницы: ссылки на установленное приложение магазина не открываем.
        func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
            ["http", "https", "about", "blob", "data"].contains(action.request.url?.scheme?.lowercased() ?? "") ? .allow : .cancel
        }
    }
}
