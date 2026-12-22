@testable import NovelEngine
import XCTest

/// 书城分类页码链接解析测试。所有链接均使用 example.com 与合成路径。
final class ExplorePaginationTests: XCTestCase {
    private let category = ExploreCategory(
        title: "Synthetic",
        urlTemplate: "/catalog/7_{{page}}.html"
    )

    private func fixture(_ name: String) throws -> String {
        let testDir = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        let candidates = [
            testDir.appendingPathComponent("Fixtures/\(name)"),
            testDir.deletingLastPathComponent().appendingPathComponent("Fixtures/\(name)"),
        ]
        for url in candidates where FileManager.default.fileExists(atPath: url.path) {
            return try String(contentsOf: url, encoding: .utf8)
        }
        XCTFail("找不到合成分页 Fixture：\(candidates.map(\.path).joined(separator: "\n"))")
        return ""
    }

    func test书目不足一页时仍能抽取页面可见最大页码() throws {
        let html = try fixture("explore_page_short_multi.html")

        XCTAssertEqual(
            HTMLParser.parseBookList(html).map(\.title),
            ["Synthetic Book One", "Synthetic Book Two"]
        )
        XCTAssertEqual(
            HTMLParser.parseExplorePagination(html, category: category, requestedPage: 2).maximumPage,
            5
        )
        XCTAssertEqual(
            HTMLParser.parseExplorePagination(html, category: category, requestedPage: 2).totalPages,
            5
        )
    }

    func test末页链接缺席时保留页面可见最大页码() throws {
        let html = try fixture("explore_page_last.html")

        XCTAssertEqual(
            HTMLParser.parseExplorePagination(html, category: category, requestedPage: 5).maximumPage,
            5
        )
        XCTAssertNil(
            HTMLParser.parseExplorePagination(html, category: category, requestedPage: 5).totalPages
        )
    }

    func test没有分页标记时总页数未知() throws {
        let html = try fixture("explore_page_single.html")

        let pagination = HTMLParser.parseExplorePagination(html, category: category, requestedPage: 1)
        XCTAssertEqual(pagination.maximumPage, 1)
        XCTAssertNil(pagination.totalPages, "没有分页链接不能推断分类总页数")
    }

    func testexplore返回书目请求页和总页数() async throws {
        let html = try fixture("explore_page_short_multi.html")
        let transport = FakeTransport { url in
            guard url.absoluteString == "https://example.com/catalog/7_2.html" else {
                throw NetworkError.invalidURL(url.absoluteString)
            }
            return html
        }
        let engine = NovelEngine(network: transport)
        await engine.configureRouting(SiteRoutingConfiguration(host: "https://example.com"))

        let result = try await engine.explore(category: category, page: 2)

        XCTAssertEqual(result.books.count, 2)
        XCTAssertEqual(result.page, 2)
        XCTAssertEqual(result.totalPages, 5)
        XCTAssertEqual(result.maximumPage, 5)
        let requestedPaths = await transport.requestedPaths()
        XCTAssertEqual(requestedPaths, ["/catalog/7_2.html"])
    }
}
