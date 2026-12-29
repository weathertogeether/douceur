import UIKit

/// Фото средства из интернета: по адресу картинки, по ссылке на страницу или из буфера обмена.
/// Картинка сохраняется только в карточке на устройстве.
enum WebPhoto {
    /// Что нажали в поиске: полная картинка и запасная миниатюра.
    struct Candidate: Equatable, Identifiable {
        var id: String { urls.map(\.absoluteString).joined(separator: "|") }
        let urls: [URL]
    }

    private static let maxBytes = 20_000_000

    private static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 15
        config.timeoutIntervalForResource = 30
        return URLSession(configuration: config)
    }()

    /// Первая картинка, которую удалось загрузить: сначала полная, потом миниатюра.
    static func load(_ candidate: Candidate) async -> Data? {
        for url in candidate.urls {
            if Task.isCancelled { return nil }
            if let data = await load(url, followsPage: false) { return data }
        }
        return nil
    }

    /// Картинка по ссылке. Ссылка на страницу магазина: берём её главное фото (`og:image`).
    static func load(_ url: URL, followsPage: Bool = true) async -> Data? {
        guard let url = secure(url) else { return nil }
        var request = URLRequest(url: url)
        request.setValue("image/*,text/html;q=0.8", forHTTPHeaderField: "Accept")
        guard let (data, response) = try? await session.data(for: request),
              (response as? HTTPURLResponse).map({ 200..<300 ~= $0.statusCode }) ?? false,
              data.count <= maxBytes else { return nil }
        if let prepared = ProductPhoto.prepared(data) { return prepared }
        guard followsPage, let html = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1),
              let image = pageImage(html: html, base: response.url ?? url) else { return nil }
        return await load(image, followsPage: false)
    }

    /// Только веб-адреса; `http` меняем на `https`: незащищённые адреса система не открывает.
    static func secure(_ url: URL) -> URL? {
        guard var parts = URLComponents(url: url, resolvingAgainstBaseURL: true),
              let scheme = parts.scheme?.lowercased(), ["http", "https"].contains(scheme),
              parts.host?.isEmpty == false else { return nil }
        parts.scheme = "https"
        return parts.url
    }

    /// Главное фото страницы: `og:image`, затем `twitter:image`.
    static func pageImage(html: String, base: URL) -> URL? {
        let tags = matches("<meta\\b[^>]*>", in: html)
        for key in ["og:image:secure_url", "og:image", "twitter:image"] {
            for tag in tags {
                let name = attribute("property", in: tag) ?? attribute("name", in: tag)
                guard name?.lowercased() == key, let content = attribute("content", in: tag), !content.isEmpty else { continue }
                let clean = decoded(content)
                if let url = URL(string: clean, relativeTo: base)?.absoluteURL, let safe = secure(url) { return safe }
            }
        }
        return nil
    }

    /// Описание картинки из выдачи поиска: `murl` полная, `turl` миниатюра.
    static func candidate(fromSearch json: String) -> Candidate? {
        guard let data = json.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        let urls = ["murl", "turl"].compactMap { object[$0] as? String }.compactMap(URL.init(string:)).compactMap(secure)
        return urls.isEmpty ? nil : Candidate(urls: urls)
    }

    static func searchURL(_ query: String) -> URL? {
        var parts = URLComponents(string: "https://www.bing.com/images/search")
        parts?.queryItems = [URLQueryItem(name: "q", value: query), URLQueryItem(name: "adlt", value: "strict")]
        return parts?.url
    }

    static func query(brand: String, name: String) -> String {
        [brand, name].map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }.joined(separator: " ")
    }

    /// Ссылка в скопированном тексте («Смотри: https://…»).
    static func link(in text: String) -> URL? {
        let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
        let range = NSRange(text.startIndex..., in: text)
        return detector?.matches(in: text, range: range).compactMap(\.url).compactMap(secure).first
    }

    enum PasteResult: Equatable { case photo(Data), empty, notFound, denied }

    /// Скопированное фото или ссылка. Система сама спрашивает разрешение на вставку.
    @MainActor
    static func paste() async -> PasteResult {
        let board = UIPasteboard.general
        if board.hasImages {
            // Картинка есть, но её не отдали: человек запретил вставку.
            guard let image = board.image else { return .denied }
            if let data = ProductPhoto.prepared(image) { return .photo(data) }
        }
        guard board.hasURLs || board.hasStrings else { return .empty }
        let copied = board.url, text = board.string
        if copied == nil, text == nil { return .denied }
        guard let url = copied.flatMap(secure) ?? text.flatMap(link(in:)) else { return .empty }
        guard let data = await load(url) else { return .notFound }
        return .photo(data)
    }

    // MARK: - Разбор страницы

    /// Адрес внутри страницы может быть записан кодами: `&amp;`, `&#x2F;`, `&#47;`.
    static func decoded(_ text: String) -> String {
        var result = text
        if let regex = try? NSRegularExpression(pattern: "&#(x[0-9a-f]+|[0-9]+);", options: [.caseInsensitive]) {
            for match in regex.matches(in: text, range: NSRange(text.startIndex..., in: text)).reversed() {
                guard let whole = Range(match.range, in: text), let part = Range(match.range(at: 1), in: text) else { continue }
                let code = text[part].lowercased()
                let value = code.hasPrefix("x") ? UInt32(code.dropFirst(), radix: 16) : UInt32(code)
                guard let scalar = value.flatMap(Unicode.Scalar.init) else { continue }
                result = result.replacingOccurrences(of: String(text[whole]), with: String(Character(scalar)))
            }
        }
        return result.replacingOccurrences(of: "&amp;", with: "&")
    }

    /// Поиск открывает только выдачу картинок: переход на другие сайты и вкладки закрыт.
    static func staysInSearch(_ url: URL) -> Bool {
        guard let host = url.host()?.lowercased(), host == "bing.com" || host.hasSuffix(".bing.com") else { return false }
        return url.path().hasPrefix("/images")
    }

    /// Меньшая сторона фото в точках: маленькое в карточке выглядит мягким.
    static func isSmall(_ image: UIImage) -> Bool { min(image.size.width, image.size.height) * image.scale < 500 }

    private static func matches(_ pattern: String, in text: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return [] }
        return regex.matches(in: text, range: NSRange(text.startIndex..., in: text))
            .compactMap { Range($0.range, in: text).map { String(text[$0]) } }
    }

    private static func attribute(_ name: String, in tag: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: "\\b\(name)\\s*=\\s*(?:\"([^\"]*)\"|'([^']*)'|([^\\s\"'>]+))", options: [.caseInsensitive]),
              let match = regex.firstMatch(in: tag, range: NSRange(tag.startIndex..., in: tag)) else { return nil }
        return (1...3).lazy.compactMap { Range(match.range(at: $0), in: tag).map { String(tag[$0]) } }.first
    }
}
