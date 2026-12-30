import Foundation

/// Средство со страницы магазина, которую человек открыл внутри приложения.
/// Читаем только то, что страница сама описывает для поисковиков и соцсетей (JSON-LD, meta и микроразметка).
struct ShopPage: Equatable {
    var name = ""
    var brand = ""
    var image: URL?
    var price: Double?
    var currency = ""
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
        var offers = [];
        item.querySelectorAll('[itemprop="offers"]').forEach(function (o) { offers.push(o.innerText || ''); });
        // textContent, а не innerText: оформление сайта рисует бренд заглавными, а название строчными.
        var rest = h1 ? h1.cloneNode(true) : null;
        if (rest && link) { rest.querySelectorAll('a').forEach(function (a) { a.remove(); }); }
        micro = { brand: link ? link.textContent : '', name: rest ? rest.textContent : '', offers: offers.join(' \\n ') };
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

        let offer = Self.first(product?["offers"])
        price = Self.number(offer?["price"] ?? offer?["lowPrice"] ?? meta["product:price:amount"])
        currency = (Self.text(offer?["priceCurrency"]) ?? meta["product:price:currency"] ?? "").uppercased()
        if price == nil, let shown = Self.singlePrice(in: micro?["offers"] as? String ?? "") {
            price = shown.value
            currency = shown.currency
        }
        typeHint = root["title"] as? String ?? ""
        shop = Self.shopName(host: page.host() ?? "", siteName: meta["og:site_name"])
    }

    /// Цена из текста на странице. Если цен несколько (обычная и по карте), не гадаем, сколько заплатил человек.
    static func singlePrice(in text: String) -> (value: Double, currency: String)? {
        let codes = ["₽": "RUB", "₸": "KZT", "€": "EUR", "$": "USD"]
        // Разряды только через пробел в той же строке: бонусы «+68» над ценой к ней не приклеиваются (R22-11).
        // «от 1 700 ₽ × 4 платежа» это рассрочка, а не вторая цена.
        let found = text.matches(of: /((?:\d{1,3}(?:[ \u{00A0}\u{202F}\u{2009}]\d{3})+|\d+)(?:[.,]\d{1,2})?)[ \u{00A0}\u{202F}\u{2009}]*([₽₸€$])/).compactMap { match -> (value: Double, currency: String)? in
            let before = text[..<match.range.lowerBound].trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let after = text[match.range.upperBound...].trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if before.split(whereSeparator: \.isWhitespace).last == "от" || ["×", "x", "х"].contains(where: after.hasPrefix) { return nil }
            return number(String(match.output.1)).map { (value: $0, currency: codes[String(match.output.2)] ?? "") }
        }
        guard let first = found.first, found.allSatisfy({ $0.value == first.value && $0.currency == first.currency }) else { return nil }
        return first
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
