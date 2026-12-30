import WebKit
import XCTest
@testable import Douceur

final class WebPhotoTests: XCTestCase {
    func testPageImageFromMetaTags() {
        let base = URL(string: "https://shop.example/p/1")!
        XCTAssertEqual(WebPhoto.pageImage(html: #"<meta content="/i/a.jpg?w=1&amp;h=2" property="og:image">"#, base: base)?.absoluteString,
                       "https://shop.example/i/a.jpg?w=1&h=2")
        XCTAssertEqual(WebPhoto.pageImage(html: "<META name='twitter:image' content='http://cdn.example/b.png'/>", base: base)?.absoluteString,
                       "https://cdn.example/b.png", "http меняем на https")
        XCTAssertNil(WebPhoto.pageImage(html: "<meta property=\"og:title\" content=\"x\">", base: base))
    }

    /// R20-8: адрес без кавычек и с кодами вместо косой черты.
    func testPageImageUnusualMarkup() {
        let base = URL(string: "https://shop.example/p/1")!
        XCTAssertEqual(WebPhoto.pageImage(html: "<meta property=og:image content=https://cdn.example/a.jpg>", base: base)?.absoluteString,
                       "https://cdn.example/a.jpg")
        XCTAssertEqual(WebPhoto.pageImage(html: #"<meta property="og:image" content="https:&#x2F;&#47;cdn.example&#x2F;b.jpg">"#, base: base)?.absoluteString,
                       "https://cdn.example/b.jpg")
    }

    /// R20-3: из поиска нельзя уйти на чужой сайт или в другой раздел.
    func testSearchStaysOnImages() {
        XCTAssertTrue(WebPhoto.staysInSearch(WebPhoto.searchURL("Rhode")!))
        XCTAssertTrue(WebPhoto.staysInSearch(URL(string: "https://www.bing.com/images/search?view=detailV2")!))
        XCTAssertFalse(WebPhoto.staysInSearch(URL(string: "https://www.bing.com/search?q=rhode")!))
        XCTAssertFalse(WebPhoto.staysInSearch(URL(string: "https://notbing.com/images/search")!))
        XCTAssertFalse(WebPhoto.staysInSearch(URL(string: "https://www.cosrx.com/")!))
    }

    func testCandidateKeepsFullImageFirst() {
        let c = WebPhoto.candidate(fromSearch: #"{"murl":"https://a.example/full.jpg","turl":"https://b.example/small"}"#)
        XCTAssertEqual(c?.urls.map(\.absoluteString), ["https://a.example/full.jpg", "https://b.example/small"])
        XCTAssertNil(WebPhoto.candidate(fromSearch: #"{"murl":"javascript:alert(1)"}"#))
        XCTAssertNil(WebPhoto.candidate(fromSearch: "не json"))
    }

    func testLinkInCopiedText() {
        XCTAssertEqual(WebPhoto.link(in: "Смотри: http://shop.example/p/1 крем")?.absoluteString, "https://shop.example/p/1")
        XCTAssertNil(WebPhoto.link(in: "просто текст"))
    }

    func testSearchQuery() {
        XCTAssertEqual(WebPhoto.query(brand: " Rhode ", name: "Peptide"), "Rhode Peptide")
        XCTAssertEqual(WebPhoto.query(brand: "", name: "Крем"), "Крем")
        XCTAssertTrue(WebPhoto.searchURL("Крем & гель")?.absoluteString.contains("%26") ?? false)
    }

    /// Проба «средство по ссылке»: описание товара со страницы магазина.
    func testShopPageReadsProduct() throws {
        let page = try XCTUnwrap(URL(string: "https://goldapple.ru/123-noni"))
        let ld = #"{"@graph":[{"@type":"BreadcrumbList"},{"@type":"Product","name":"celimax Noni Energy Ampoule","brand":{"name":"celimax"},"image":["/i/1.jpg"],"offers":[{"price":"2 490,50","priceCurrency":"rub"}]}]}"#
        let data = try JSONSerialization.data(withJSONObject: ["meta": [String: String](), "ld": ["broken {", ld], "h1": ""])
        let product = try XCTUnwrap(ShopPage(json: String(decoding: data, as: UTF8.self), page: page))
        XCTAssertEqual(product.name, "Noni Energy Ampoule")
        XCTAssertEqual(product.brand, "celimax")
        XCTAssertEqual(product.image?.absoluteString, "https://goldapple.ru/i/1.jpg")
        XCTAssertEqual(product.shop, "Золотое Яблоко")
        // Проверка устройства или главная магазина: это не товар.
        let check = #"{"meta":{"og:title":"Gold Apple"},"ld":[],"h1":"checking device"}"#
        XCTAssertNil(ShopPage(json: check, page: page))
    }

    /// «Золотое Яблоко»: JSON-LD нет, товар описан микроразметкой, имена в meta принадлежат отзывам.
    func testShopPageReadsMicrodata() throws {
        let page = try XCTUnwrap(URL(string: "https://goldapple.ru/19000107961-dual-barrier"))
        let root: [String: Any] = ["meta": ["og:type": "website", "og:image": "https://pcdn.goldapple.ru/p/1.jpg", "name": "Анна", "price": "0"],
                                   "ld": [String](), "h1": "CELIMAXdual barrier", "title": "Молочный тонер для лица Dual Barrier 150 мл",
                                   "micro": ["brand": " Celimax ", "name": " Dual Barrier "]]
        let read = try XCTUnwrap(ShopPage(json: String(decoding: JSONSerialization.data(withJSONObject: root), as: UTF8.self), page: page))
        XCTAssertEqual(read.name, "Dual Barrier")
        XCTAssertEqual(read.brand, "Celimax")
        XCTAssertEqual(read.image?.absoluteString, "https://pcdn.goldapple.ru/p/1.jpg")
        XCTAssertNotNil(TypeGuess.guess(name: read.typeHint, existing: []), "Тип виден из заголовка страницы")
    }

    /// «Летуаль»: бренд внутри заголовка в itemprop="brand", ссылки нет. Прогоняем настоящий скрипт на такой разметке.
    @MainActor
    func testShopScriptReadsLetual() async throws {
        let html = """
        <html><head><title>Сыворотка для лица</title></head><body><div itemscope itemtype="https://schema.org/Product">
        <h1 itemprop="name"><span itemprop="brand" itemscope itemtype="https://schema.org/Brand"><meta content="L'ORÉAL PARIS" itemprop="name">L'ORÉAL PARIS </span> Сыворотка Revitalift, 30 мл</h1>
        </div></body></html>
        """
        let page = try XCTUnwrap(URL(string: "https://www.letu.ru/product/1"))
        let view = WKWebView()
        view.loadHTMLString(html, baseURL: page)
        var json: String?
        for _ in 0..<100 {
            try await Task.sleep(for: .milliseconds(100))
            let found = try? await view.evaluateJavaScript("document.readyState === 'complete' && document.querySelector('h1') !== null") as? Bool
            if found == true { json = try await view.evaluateJavaScript(ShopPage.script) as? String; break }
        }
        let read = try XCTUnwrap(ShopPage(json: try XCTUnwrap(json), page: page))
        XCTAssertEqual(read.brand, "L'ORÉAL PARIS")
        XCTAssertEqual(read.name, "Сыворотка Revitalift, 30 мл")
        XCTAssertEqual(read.shop, "Летуаль")
    }

    func testShopNames() {
        XCTAssertEqual(ShopPage.shopName(host: "www.letu.ru", siteName: nil), "Летуаль")
        XCTAssertEqual(ShopPage.shopName(host: "www.sephora.ae", siteName: "Sephora UAE"), "Sephora")
        XCTAssertEqual(ShopPage.shopName(host: "goldapple.ae", siteName: nil), "Золотое Яблоко")
    }

    /// Баночка на ровном фоне показывается целиком, обычный снимок заполняет плитку до краёв.
    func testPhotoEdgesFindPlainBackground() {
        func image(_ draw: (CGContext) -> Void) -> UIImage {
            UIGraphicsImageRenderer(size: CGSize(width: 200, height: 200)).image { draw($0.cgContext) }
        }
        let jar = image { c in
            c.setFillColor(UIColor.white.cgColor); c.fill(CGRect(x: 0, y: 0, width: 200, height: 200))
            c.setFillColor(UIColor.systemPink.cgColor); c.fill(CGRect(x: 80, y: 0, width: 40, height: 200))
        }
        XCTAssertNotNil(PhotoEdges.plainColor(of: jar), "Высокая баночка касается краёв, но фон ровный")
        let wide = image { c in
            c.setFillColor(UIColor.white.cgColor); c.fill(CGRect(x: 0, y: 0, width: 200, height: 200))
            c.setFillColor(UIColor.systemPink.cgColor); c.fill(CGRect(x: 20, y: 0, width: 160, height: 200))
        }
        XCTAssertNotNil(PhotoEdges.plainColor(of: wide), "Средство вплотную к верху и низу, бока ровные")
        let scene = image { c in
            for i in 0..<10 {
                c.setFillColor((i.isMultiple(of: 2) ? UIColor.brown : UIColor.white).cgColor)
                c.fill(CGRect(x: i * 20, y: 0, width: 20, height: 200))
            }
        }
        XCTAssertNil(PhotoEdges.plainColor(of: scene))
    }

    func testWhatsNewShowsOnceAfterUpdate() throws {
        let name = "whats-new-test"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defaults.removePersistentDomain(forName: name)
        XCTAssertFalse(WhatsNewSheet.claim(defaults), "Новому человеку не показываем")
        defaults.removePersistentDomain(forName: name)
        defaults.set(true, forKey: "onboarding-seen")
        XCTAssertTrue(WhatsNewSheet.claim(defaults))
        XCTAssertFalse(WhatsNewSheet.claim(defaults))
        defaults.removePersistentDomain(forName: name)
    }
}
