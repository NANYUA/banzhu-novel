import ComposableArchitecture
@testable import NovelCore
import NovelEngine
import XCTest

/// 书城分页、页码跳转和过期响应保护。
@MainActor
final class ExplorePagingTests: XCTestCase {
    func test加载下一页追加书目并优先使用书源总页数() async {
        let pageOne = ExploreTestData.fullPage(1)
        let pageTwo = [Book(path: "/book/2_1/", title: "示例书 2-1")]
        let recorder = ExploreCallRecorder()
        let store = TestStore(
            initialState: ExploreFeature.State(
                categories: [ExploreTestData.category],
                selectedCategory: ExploreTestData.category,
                books: pageOne,
                page: 1,
                hasMore: true,
                totalPages: 5
            )
        ) {
            ExploreFeature()
        } withDependencies: {
            $0.exploreService.books = { category, page in
                try await recorder.recordBooks(title: category.title, page: page)
                return ExploreTestData.result(pageTwo, page: page, totalPages: 5)
            }
        }

        await store.send(.loadMore) {
            $0.isLoadingMore = true
            $0.requestedPage = 2
            $0.requestGeneration = 1
        }
        await store.receive(
            .moreLoaded(ExploreTestData.result(pageTwo, page: 2, totalPages: 5), generation: 1)
        ) {
            $0.books = pageOne + pageTwo
            $0.pageBoundaries = [
                ExplorePageBoundary(page: 1, startIndex: 0),
                ExplorePageBoundary(page: 2, startIndex: pageOne.count),
            ]
            $0.page = 2
            $0.isLoadingMore = false
            $0.hasMore = true
            $0.requestedPage = nil
            $0.totalPages = 5
        }
        await store.finish()

        let pages = await recorder.pageNumbers()
        XCTAssertEqual(pages, [2], "下一页应请求第 2 页")
    }

    func test加载中重复触发加载下一页是空操作() async {
        let recorder = ExploreCallRecorder()
        let store = TestStore(
            initialState: ExploreFeature.State(
                categories: [ExploreTestData.category],
                selectedCategory: ExploreTestData.category,
                books: ExploreTestData.fullPage(1),
                isLoadingMore: true,
                hasMore: true,
                requestedPage: 2,
                requestGeneration: 1
            )
        ) {
            ExploreFeature()
        } withDependencies: {
            $0.exploreService.books = { category, page in
                try await recorder.recordBooks(title: category.title, page: page)
                return ExploreTestData.result([], page: page, totalPages: nil)
            }
        }

        await store.send(.loadMore)
        await store.finish()

        let calls = await recorder.bookCalls()
        XCTAssertTrue(calls.isEmpty, "已在加载下一页时不得重复发请求")
    }

    func test总页数未知时加载空页结束分页且保留当前页号() async {
        let pageOne = ExploreTestData.fullPage(1)
        let store = TestStore(
            initialState: ExploreFeature.State(
                categories: [ExploreTestData.category],
                selectedCategory: ExploreTestData.category,
                books: pageOne,
                page: 1,
                hasMore: true
            )
        ) {
            ExploreFeature()
        } withDependencies: {
            $0.exploreService.books = { _, page in
                ExploreTestData.result([], page: page, totalPages: nil)
            }
        }

        await store.send(.loadMore) {
            $0.isLoadingMore = true
            $0.requestedPage = 2
            $0.requestGeneration = 1
        }
        await store.receive(
            .moreLoaded(ExploreTestData.result([], page: 2, totalPages: nil), generation: 1)
        ) {
            $0.isLoadingMore = false
            $0.hasMore = false
            $0.requestedPage = nil
        }
        await store.finish()

        XCTAssertEqual(store.state.page, 1, "未知总页数下空页不应推进已显示页号")
        XCTAssertEqual(store.state.books, pageOne)
    }

    func test下一页只有重复书目时停止继续请求() async {
        let pageOne = ExploreTestData.fullPage(1)
        let store = TestStore(
            initialState: ExploreFeature.State(
                categories: [ExploreTestData.category],
                selectedCategory: ExploreTestData.category,
                books: pageOne,
                page: 1,
                hasMore: true,
                totalPages: 5
            )
        ) {
            ExploreFeature()
        } withDependencies: {
            $0.exploreService.books = { _, page in
                ExploreTestData.result([pageOne[0]], page: page, totalPages: 5)
            }
        }

        await store.send(.loadMore) {
            $0.isLoadingMore = true
            $0.requestedPage = 2
            $0.requestGeneration = 1
        }
        await store.receive(
            .moreLoaded(ExploreTestData.result([pageOne[0]], page: 2, totalPages: 5), generation: 1)
        ) {
            $0.isLoadingMore = false
            $0.hasMore = false
            $0.requestedPage = nil
        }
        await store.finish()

        XCTAssertEqual(store.state.page, 1)
        XCTAssertEqual(store.state.books, pageOne)
    }
}

extension ExplorePagingTests {
    func test页码跳转请求指定页并替换当前书目() async {
        let currentBooks = ExploreTestData.fullPage(1)
        let targetBooks = [Book(path: "/book/4_1/", title: "目标页书籍")]
        let recorder = ExploreCallRecorder()
        let store = TestStore(
            initialState: ExploreFeature.State(
                categories: [ExploreTestData.category],
                selectedCategory: ExploreTestData.category,
                books: currentBooks,
                page: 1,
                hasMore: true,
                totalPages: 6
            )
        ) {
            ExploreFeature()
        } withDependencies: {
            $0.exploreService.books = { category, page in
                try await recorder.recordBooks(title: category.title, page: page)
                return ExploreTestData.result(targetBooks, page: page, totalPages: 6)
            }
        }

        await store.send(.pageSelected(4)) {
            $0.isLoadingMore = true
            $0.requestedPage = 4
            $0.requestGeneration = 1
        }
        await store.receive(
            .pageLoaded(ExploreTestData.result(targetBooks, page: 4, totalPages: 6), generation: 1)
        ) {
            $0.books = targetBooks
            $0.pageBoundaries = [ExplorePageBoundary(page: 4, startIndex: 0)]
            $0.page = 4
            $0.hasMore = true
            $0.isLoadingMore = false
            $0.requestedPage = nil
        }
        await store.finish()

        let pages = await recorder.pageNumbers()
        XCTAssertEqual(pages, [4], "页码跳转必须请求用户选择的页")
    }

    func test页码跳转结果没有总页数时保留已知总页数() async {
        let targetBooks = [Book(path: "/book/3_1/", title: "目标页书籍")]
        let store = TestStore(
            initialState: ExploreFeature.State(
                categories: [ExploreTestData.category],
                selectedCategory: ExploreTestData.category,
                books: ExploreTestData.fullPage(1),
                page: 1,
                hasMore: true,
                totalPages: 5
            )
        ) {
            ExploreFeature()
        } withDependencies: {
            $0.exploreService.books = { _, page in
                ExploreTestData.result(targetBooks, page: page, totalPages: nil)
            }
        }

        await store.send(.pageSelected(3)) {
            $0.isLoadingMore = true
            $0.requestedPage = 3
            $0.requestGeneration = 1
        }
        await store.receive(
            .pageLoaded(ExploreTestData.result(targetBooks, page: 3, totalPages: nil), generation: 1)
        ) {
            $0.books = targetBooks
            $0.pageBoundaries = [ExplorePageBoundary(page: 3, startIndex: 0)]
            $0.page = 3
            $0.hasMore = true
            $0.isLoadingMore = false
            $0.requestedPage = nil
        }
        await store.finish()

        XCTAssertEqual(store.state.totalPages, 5)
    }

    func test页码跳转拒绝非法页和当前页() async {
        let recorder = ExploreCallRecorder()
        let store = TestStore(
            initialState: ExploreFeature.State(
                categories: [ExploreTestData.category],
                selectedCategory: ExploreTestData.category,
                books: ExploreTestData.fullPage(1),
                page: 2,
                hasMore: true,
                totalPages: 4
            )
        ) {
            ExploreFeature()
        } withDependencies: {
            $0.exploreService.books = { category, page in
                try await recorder.recordBooks(title: category.title, page: page)
                return ExploreTestData.result([], page: page, totalPages: 4)
            }
        }

        await store.send(.pageSelected(0))
        await store.send(.pageSelected(5))
        await store.send(.pageSelected(2))
        await store.finish()

        let calls = await recorder.bookCalls()
        XCTAssertTrue(calls.isEmpty, "非法页码和当前页不得发请求")
    }

    func test过期的指定页响应不会覆盖当前状态() async {
        let currentBooks = [Book(path: "/book/current/", title: "当前书籍")]
        let store = TestStore(
            initialState: ExploreFeature.State(
                categories: [ExploreTestData.category],
                selectedCategory: ExploreTestData.category,
                books: currentBooks,
                page: 3,
                isLoadingMore: true,
                hasMore: true,
                totalPages: 8,
                requestedPage: 5,
                requestGeneration: 9
            )
        ) {
            ExploreFeature()
        }
        let stale = ExploreTestData.result(
            [Book(path: "/book/stale/", title: "过期书籍")],
            page: 4,
            totalPages: 8
        )

        await store.send(.pageLoaded(stale, generation: 8))
        await store.finish()

        XCTAssertEqual(store.state.books, currentBooks)
        XCTAssertEqual(store.state.page, 3)
        XCTAssertEqual(store.state.requestedPage, 5)
        XCTAssertTrue(store.state.isLoadingMore)
    }
}
