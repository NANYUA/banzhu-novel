@testable import NovelEngine
import XCTest

/// 目录分页回归测试，覆盖书源中的“下页”循环规则。
final class CatalogPagingTests: XCTestCase {
    func test详情目录循环抓取下页并合并去重排序() async throws {
        let pages = [
            "/49/49034/": """
            <ul class=\"chapter-list\">
              <li><a href=\"/49/49034/2.html\">第二章</a></li>
              <li><a href=\"/49/49034/1.html\">第一章</a></li>
            </ul>
            <a href=\"index_2.html\">下页</a>
            """,
            "/49/49034/index_2.html": """
            <ul class=\"chapter-list\">
              <li><a href=\"/49/49034/2.html\">第二章（重复）</a></li>
              <li><a href=\"/49/49034/3.html\">第三章</a></li>
            </ul>
            """,
        ]
        let transport = FakeTransport { url in
            guard let html = pages[url.path] else {
                throw NetworkError.nonHTTPResponse(url.absoluteString)
            }
            return html
        }
        let engine = NovelEngine(network: transport)
        await engine.configureRouting(SiteRoutingConfiguration(host: "https://example.com"))

        let chapters = try await engine.chapters(bookPath: "/49/49034/")

        XCTAssertEqual(chapters.map(\.number), [1, 2, 3])
        XCTAssertEqual(chapters.map(\.name), ["第一章", "第二章", "第三章"])
        let paths = await transport.requestedPaths()
        XCTAssertEqual(paths, ["/49/49034/", "/49/49034/index_2.html"])
    }

    func test详情目录下页自指时只请求一次() async throws {
        let transport = FakeTransport { url in
            XCTAssertEqual(url.path, "/49/49034/")
            return "<a href=\"/49/49034/\">下页</a><a href=\"/49/49034/1.html\">第一章</a>"
        }
        let engine = NovelEngine(network: transport)
        await engine.configureRouting(SiteRoutingConfiguration(host: "https://example.com"))

        let chapters = try await engine.chapters(bookPath: "/49/49034/")

        XCTAssertEqual(chapters.count, 1)
        let paths = await transport.requestedPaths()
        XCTAssertEqual(paths, ["/49/49034/"])
    }
}
