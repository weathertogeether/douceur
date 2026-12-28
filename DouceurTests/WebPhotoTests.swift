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
}
