import Foundation

/// Средство со страницы магазина, которую человек открыл внутри приложения.
/// Читаем только то, что страница сама описывает для поисковиков и соцсетей (JSON-LD, meta и микроразметка).
/// Цену не берём (решение 30.12): бонусы и промокоды на странице не видны, траты в статистике вышли бы неточными.
struct ShopPage: Equatable {
    var name = ""
    var brand = ""
    var image: URL?
    var shop = ""
    /// Полное название из заголовка страницы («Молочный тонер для лица…»): по нему угадываем тип.
    var typeHint = ""

    /// Собирает на странице описание товара: `application/ld+json`, meta, микроразметку и заголовок.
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
      // Микроразметка («Золотое Яблоко»): имена в meta itemprop там принадлежат отзывам, поэтому бренд берём из заголовка.
      var item = document.querySelector('[itemtype*="schema.org/Product"]');
      var micro = null;
      if (item) {
        var link = h1 ? h1.querySelector('a') : null;
        // textContent, а не innerText: оформление сайта рисует бренд заглавными, а название строчными.
        var rest = h1 ? h1.cloneNode(true) : null;
        // «Летуаль»: ссылки в заголовке нет, бренд лежит в блоке itemprop="brand" внутри h1.
        var mark = h1 ? h1.querySelector('[itemprop="brand"]') : null;
        var markName = mark ? mark.querySelector('meta[itemprop="name"]') : null;
        var brand = markName ? markName.getAttribute('content') : (mark || link || {}).textContent;
        if (rest) { rest.querySelectorAll(mark ? '[itemprop="brand"]' : 'a').forEach(function (a) { a.remove(); }); }
        micro = { brand: brand || '', name: rest ? rest.textContent : '' };
      }
      return JSON.stringify({ meta: meta, ld: ld, h1: h1 ? h1.innerText : '', title: document.title || '', micro: micro });
    })()
    """

    /// nil, если это не страница товара: ни описания товара, ни главного фото с названием.
    init?(json: String, page: URL) {
        guard let root = Self.object(json) as? [String: Any] else { return nil }
        let meta = root["meta"] as? [String: String] ?? [:]
        let product = (root["ld"] as? [String] ?? []).compactMap(Self.object).lazy.compactMap(Self.product).first
        let micro = root["micro"] as? [String: Any]
        guard product != nil || micro != nil || meta["og:type"]?.lowercased().contains("product") == true || meta["product:price:amount"] != nil else { return nil }

        brand = Self.text(product?["brand"]) ?? meta["product:brand"] ?? Self.text(micro?["brand"]) ?? meta["brand"] ?? ""
        let heading = (root["h1"] as? String)?.replacingOccurrences(of: "\n", with: " ")
        name = Self.clean(Self.text(product?["name"]) ?? Self.text(micro?["name"]) ?? heading ?? meta["og:title"] ?? "", brand: brand)
        guard !name.isEmpty else { return nil }

        let picture = Self.link(product?["image"]) ?? meta["og:image"]
        image = picture.flatMap { URL(string: WebPhoto.decoded($0), relativeTo: page)?.absoluteURL }.flatMap(WebPhoto.secure)

        typeHint = root["title"] as? String ?? ""
        shop = Self.shopName(host: page.host() ?? "", siteName: meta["og:site_name"])
    }

    /// «goldapple.ru» → «Золотое Яблоко», остальные магазины как называют себя сами.
    static func shopName(host: String, siteName: String?) -> String {
        let host = host.lowercased().replacingOccurrences(of: "www.", with: "")
        if host.hasPrefix("goldapple.") || host.contains(".goldapple.") { return L("Золотое Яблоко") }
        if host == "letu.ru" || host.hasSuffix(".letu.ru") { return L("Летуаль") }
        if host.split(separator: ".").contains("sephora") { return "Sephora" }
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

    /// Бренд хранится отдельно, поэтому из начала названия его убираем.
    private static func clean(_ text: String, brand: String) -> String {
        var name = text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        if !brand.isEmpty, name.lowercased().hasPrefix(brand.lowercased() + " ") {
            name = String(name.dropFirst(brand.count)).trimmingCharacters(in: .whitespaces)
        }
        return name
    }
}
