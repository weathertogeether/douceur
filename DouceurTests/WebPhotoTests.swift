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
        XCTAssertEqual(product.price, 2490.5)
        XCTAssertEqual(product.currency, "RUB")
        XCTAssertEqual(product.shop, "Золотое Яблоко")
        // Проверка устройства или главная магазина: это не товар.
        let check = #"{"meta":{"og:title":"Gold Apple"},"ld":[],"h1":"checking device"}"#
        XCTAssertNil(ShopPage(json: check, page: page))
    }

    /// «Золотое Яблоко»: JSON-LD нет, товар описан микроразметкой, имена в meta принадлежат отзывам.
    func testShopPageReadsMicrodata() throws {
        let page = try XCTUnwrap(URL(string: "https://goldapple.ru/19000107961-dual-barrier"))
        func read(offers: String) throws -> ShopPage {
            let root: [String: Any] = ["meta": ["og:type": "website", "og:image": "https://pcdn.goldapple.ru/p/1.jpg", "name": "Анна", "price": "0"],
                                       "ld": [String](), "h1": "CELIMAXdual barrier", "title": "Молочный тонер для лица Dual Barrier 150 мл",
                                       "micro": ["brand": " Celimax ", "name": " Dual Barrier ", "offers": offers]]
            return try XCTUnwrap(ShopPage(json: String(decoding: JSONSerialization.data(withJSONObject: root), as: UTF8.self), page: page))
        }
        let two = try read(offers: "1\u{00A0}345 ₽ \n 2 361 ₽")
        XCTAssertEqual(two.name, "Dual Barrier")
        XCTAssertEqual(two.brand, "Celimax")
        XCTAssertEqual(two.image?.absoluteString, "https://pcdn.goldapple.ru/p/1.jpg")
        XCTAssertNil(two.price, "Цен две: не гадаем, сколько заплатил человек")
        XCTAssertNotNil(TypeGuess.guess(name: two.typeHint, existing: []), "Тип виден из заголовка страницы")
        let one = try read(offers: "6 801 ₽ \n от 1 700 ₽ × 4 платежа")
        XCTAssertEqual(one.price, 6801)
        XCTAssertEqual(one.currency, "RUB")
        // Настоящий текст блока цены: сверху бонусы, снизу рассрочка.
        let bonus = try read(offers: "+68\n+68\n6\u{00A0}801 ₽\nавторизуйся и получай бонусы\nот\n1\u{00A0}700 ₽\n×\n4\nплатежа\nподробнее")
        XCTAssertEqual(bonus.price, 6801)
        XCTAssertEqual(try read(offers: "+68 6 801 ₽").price, 6801)
        XCTAssertEqual(try read(offers: "12 345,50 ₽").price, 12345.5)
        XCTAssertEqual(try read(offers: "990₽").price, 990)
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
