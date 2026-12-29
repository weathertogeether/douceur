import Foundation

/// Средство со страницы магазина, которую человек открыл внутри приложения.
/// Читаем только то, что страница сама описывает для поисковиков и соцсетей (JSON-LD и meta).
struct ShopPage: Equatable {
    var name = ""
    var brand = ""
    var image: URL?
    var price: Double?
    var currency = ""
    var shop = ""

    /// Собирает на странице описание товара: `application/ld+json`, meta и заголовок.
    static let script = """
    (function () {
      var meta = {};
      document.querySelectorAll('meta[property],meta[name],meta[itemprop]').forEach(function (m) {
        var key = m.getAttribute('property') || m.getAttribute('name') || m.getAttribute('itemprop');
        if (key && !(key.toLowerCase() in meta)) { meta[key.toLowerCase()] = m.getAttribute('content') || ''; }
      });
      var ld = [];
      document.querySelectorAll('script[type="application/ld+json"]').forEach(function (s) { ld.push(s.textContent); });
      var h1 = document.querySelector('h1');
      return JSON.stringify({ meta: meta, ld: ld, h1: h1 ? h1.innerText : '' });
    })()
    """

    /// nil, если это не страница товара: ни описания товара, ни главного фото с названием.
    init?(json: String, page: URL) {
        guard let root = Self.object(json) as? [String: Any] else { return nil }
        let meta = root["meta"] as? [String: String] ?? [:]
        let product = (root["ld"] as? [String] ?? []).compactMap(Self.object).lazy.compactMap(Self.product).first
        guard product != nil || meta["og:type"]?.lowercased().contains("product") == true || meta["product:price:amount"] != nil else { return nil }

        brand = Self.text(product?["brand"]) ?? meta["product:brand"] ?? meta["brand"] ?? ""
        let heading = (root["h1"] as? String)?.replacingOccurrences(of: "\n", with: " ")
        name = Self.clean(Self.text(product?["name"]) ?? heading ?? meta["og:title"] ?? "", brand: brand)
        guard !name.isEmpty else { return nil }

        let picture = Self.link(product?["image"]) ?? meta["og:image"]
        image = picture.flatMap { URL(string: WebPhoto.decoded($0), relativeTo: page)?.absoluteURL }.flatMap(WebPhoto.secure)

        let offer = Self.first(product?["offers"])
        price = Self.number(offer?["price"] ?? offer?["lowPrice"] ?? meta["product:price:amount"])
        currency = (Self.text(offer?["priceCurrency"]) ?? meta["product:price:currency"] ?? "").uppercased()
        shop = Self.shopName(host: page.host() ?? "", siteName: meta["og:site_name"])
    }

    /// «goldapple.ru» → «Золотое Яблоко», остальные магазины как называют себя сами.
    static func shopName(host: String, siteName: String?) -> String {
        let host = host.lowercased().replacingOccurrences(of: "www.", with: "")
        if host.hasPrefix("goldapple.") || host.contains(".goldapple.") { return "Золотое Яблоко" }
        let site = siteName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return site.isEmpty ? host : site
    }

    private static func object(_ text: String) -> Any? {
        text.data(using: .utf8).flatMap { try? JSONSerialization.jsonObject(with: $0, options: [.fragmentsAllowed]) }
    }

    /// Товар может лежать внутри списка, `@graph` или `mainEntity`.
    private static func product(_ any: Any) -> [String: Any]? {
        if let list = any as? [Any] { return list.lazy.compactMap(product).first }
        guard let item = any as? [String: Any] else { return nil }
        let types = (item["@type"] as? [String]) ?? (item["@type"] as? String).map { [$0] } ?? []
        if types.contains("Product") || types.contains("ProductGroup") { return item }
        return ["@graph", "mainEntity", "itemListElement", "item"].lazy.compactMap { item[$0].flatMap(product) }.first
    }

    private static func first(_ any: Any?) -> [String: Any]? {
        (any as? [String: Any]) ?? (any as? [Any])?.first as? [String: Any]
    }

    private static func text(_ any: Any?) -> String? {
        let raw = (any as? String) ?? first(any)?["name"] as? String
        guard let value = raw.map(WebPhoto.decoded)?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else { return nil }
        return value
    }

    private static func link(_ any: Any?) -> String? {
        if let text = any as? String { return text.isEmpty ? nil : text }
        if let list = any as? [Any] { return list.lazy.compactMap(link).first }
        let item = any as? [String: Any]
        return (item?["url"] ?? item?["contentUrl"]) as? String
    }

    private static func number(_ any: Any?) -> Double? {
        let value = (any as? NSNumber)?.doubleValue
            ?? (any as? String).flatMap { Double($0.filter { !$0.isWhitespace }.replacingOccurrences(of: ",", with: ".")) }
        return value.flatMap { $0 > 0 ? $0 : nil }
    }

    /// Бренд хранится отдельно, поэтому из начала названия его убираем.
    private static func clean(_ text: String, brand: String) -> String {
        var name = text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        if !brand.isEmpty, name.lowercased().hasPrefix(brand.lowercased() + " ") {
            name = String(name.dropFirst(brand.count)).trimmingCharacters(in: .whitespaces)
        }
        return name
    }
}
