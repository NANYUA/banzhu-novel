import XCTest
@testable import NovelEngine

/// HTML 解析器快照测试。
///
/// 测试数据来自 `Fixtures/` 目录的真实 HTML 样本，
/// 而非硬编码字符串。这样当站点改版时，快照测试会第一个报警。
final class HTMLParserTests: XCTestCase {
    private func fixture(_ name: String) -> String {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .appendingPathComponent("Fixtures/\(name)")
        return (try? String(contentsOf: url)) ?? ""
    }

    func test解析搜索页() throws {
        let html = fixture("search.html")
        let results = HTMLParser.parseSearch(html)
        XCTAssertEqual(results.count, 2)
        XCTAssertEqual(results[0].title, "第一章 开始")
        XCTAssertEqual(results[0].path, "/1/1.html")
    }

    func test解析目录页() throws {
        let html = fixture("toc.html")
        let chapters = HTMLParser.parseTOC(html)
        XCTAssertEqual(chapters.count, 3)
        XCTAssertEqual(chapters[0].name, "第一章 开始")
        XCTAssertEqual(chapters[0].path, "/1/1.html")
    }

    func test解析正文页() throws {
        let html = fixture("content.html")
        let text = HTMLParser.parseContent(html)
        XCTAssertTrue(text.contains("这是第一章的内容"))
        XCTAssertTrue(text.contains("继续阅读更多精彩内容"))
    }
}
