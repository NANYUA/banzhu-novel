import ComposableArchitecture
@testable import NovelCore
import NovelEngine
import XCTest

/// 书城的分类与首屏书目加载（`.task` / 选分类 / 首屏失败）。
///
/// 夹具与调用记录器见 `ExploreTestSupport.swift`；分页用例见 `ExplorePagingTests`；
/// 失败与重试的用例见 `ExploreFailureTests`（拆开是为了守住 `file_length` 与 `type_body_length`）。
@MainActor
final class ExploreFeatureTests: XCTestCase {
    // MARK: - ① 有缓存：直接用缓存，不发网络请求

    func test有缓存时直接用缓存不发网络请求() async {
        let cached = [ExploreTestData.category]
        let recorder = ExploreCallRecorder()
        let store = TestStore(initialState: ExploreFeature.State()) {
            ExploreFeature()
        } withDependencies: {
            $0.exploreCategoryStore.load = { cached }
            $0.exploreCategoryStore.save = { categories in
                await recorder.recordSave(categories)
            }
            $0.exploreService.categories = {
                await recorder.recordCategories()
                return cached
            }
        }

        await store.send(.task) {
            $0.isLoading = true
        }
        await store.receive(.categoriesLoaded(cached)) {
            $0.categories = cached
            $0.isLoading = false
        }
        await store.finish()

        let categoriesCalls = await recorder.categoryCallCount()
        let saveBatches = await recorder.saveBatches()
        XCTAssertEqual(categoriesCalls, 0, "缓存命中时不应再联网拉分类")
        XCTAssertTrue(saveBatches.isEmpty, "缓存命中时不应重复落盘")
    }

    // MARK: - ② 无缓存：拉一次网并落盘

    func test无缓存时拉一次网并落盘() async {
        let fetched = [ExploreTestData.category]
        let recorder = ExploreCallRecorder()
        let store = TestStore(initialState: ExploreFeature.State()) {
            ExploreFeature()
        } withDependencies: {
            $0.exploreCategoryStore.load = { nil }
            $0.exploreCategoryStore.save = { categories in
                await recorder.recordSave(categories)
            }
            $0.exploreService.categories = {
                await recorder.recordCategories()
                return fetched
            }
        }

        await store.send(.task) {
            $0.isLoading = true
        }
        XCTAssertTrue(store.state.isLoading, "首次没有分类时仍要进入首屏加载态")
        await store.receive(.categoriesLoaded(fetched)) {
            $0.categories = fetched
            $0.isLoading = false
        }
        await store.finish()

        let categoriesCalls = await recorder.categoryCallCount()
        let saveBatches = await recorder.saveBatches()
        XCTAssertEqual(categoriesCalls, 1, "无缓存时应恰好联网一次")
        XCTAssertEqual(saveBatches.count, 1, "拉到的分类应恰好落盘一次")
        XCTAssertEqual(saveBatches.first?.map(\.title), ["示例分类"])
        XCTAssertEqual(saveBatches.first?.first?.urlTemplate, "/catalog/1_{{page}}.html")
    }

    func test首页解析不出分类时不落盘并提示() async {
        let recorder = ExploreCallRecorder()
        let store = TestStore(initialState: ExploreFeature.State()) {
            ExploreFeature()
        } withDependencies: {
            $0.exploreCategoryStore.load = { nil }
            $0.exploreCategoryStore.save = { categories in
                await recorder.recordSave(categories)
            }
            // 引擎对「解析不出分类」不抛错，而是返回空数组。
            $0.exploreService.categories = { [] }
        }

        await store.send(.task) {
            $0.isLoading = true
        }
        await store.receive(.categoriesFailed("未解析到书城分类，请稍后重试。")) {
            $0.isLoading = false
            $0.errorMessage = "未解析到书城分类，请稍后重试。"
            $0.failedStep = .categories
        }
        await store.finish()

        let saveBatches = await recorder.saveBatches()
        XCTAssertTrue(saveBatches.isEmpty, "一次空结果不得覆盖已有缓存")
        XCTAssertFalse(store.state.isLoading, "空结果也必须复位 loading")
    }

    // MARK: - ⑥ 切回页面再发 `.task`：静默刷新，不进首屏加载态

    func test已有分类时再发task静默刷新不进入加载态() async {
        let cached = [ExploreTestData.category]
        let recorder = ExploreCallRecorder()
        let store = TestStore(
            initialState: ExploreFeature.State(categories: cached)
        ) {
            ExploreFeature()
        } withDependencies: {
            $0.exploreCategoryStore.load = { cached }
            $0.exploreService.categories = {
                await recorder.recordCategories()
                return cached
            }
        }

        // ⚠️ 这一次 `.task` 不改变任何状态（手上已经有分类 ⇒ 不置 loading；失败文案本来就是空的）
        // ⇒ 不能传尾随闭包：不传 = 断言状态没变，`isLoading` 也就不可能在「中途」被置 true。
        await store.send(.task)
        XCTAssertFalse(store.state.isLoading, "已有分类时再发 .task 不得进入首屏加载态（会把已展示的内容换成 spinner）")
        // 缓存里还是同一份分类 ⇒ `categoriesLoaded` 同样不改变状态，也不传尾随闭包。
        await store.receive(.categoriesLoaded(cached))
        await store.finish()

        XCTAssertFalse(store.state.isLoading)
        let categoriesCalls = await recorder.categoryCallCount()
        XCTAssertEqual(categoriesCalls, 0, "缓存命中时重复触发 .task 仍然不得联网")
    }

    // MARK: - ③ 选中分类：拉第 1 页并填入书目

    func test选中分类拉第1页并填入书目() async {
        let book = Book(path: "/book/1_1/", title: "示例书")
        let recorder = ExploreCallRecorder()
        let store = TestStore(
            initialState: ExploreFeature.State(categories: [ExploreTestData.category])
        ) {
            ExploreFeature()
        } withDependencies: {
            $0.exploreService.books = { category, page in
                try await recorder.recordBooks(title: category.title, page: page)
                return ExploreTestData.result([book], page: page, totalPages: 4)
            }
        }

        await store.send(.categorySelected(ExploreTestData.category)) {
            $0.selectedCategory = ExploreTestData.category
            $0.isLoading = true
            $0.requestedPage = 1
            $0.requestGeneration = 1
        }
        let result = ExploreTestData.result([book], page: 1, totalPages: 4)
        await store.receive(.booksLoaded(result, generation: 1)) {
            $0.books = [book]
            $0.pageBoundaries = [ExplorePageBoundary(page: 1, startIndex: 0)]
            $0.isLoading = false
            $0.totalPages = 4
            $0.hasMore = true
            $0.requestedPage = nil
        }
        await store.finish()

        let calls = await recorder.bookCalls()
        XCTAssertEqual(calls.first?.title, "示例分类")
        XCTAssertEqual(calls.first?.page, 1, "选中分类应拉第 1 页")
    }

    // MARK: - ⑤ 失败路径：写 errorMessage 且复位 loading

    func test书目加载失败写入错误文案并复位加载态() async {
        let recorder = ExploreCallRecorder()
        let store = TestStore(
            initialState: ExploreFeature.State(categories: [ExploreTestData.category])
        ) {
            ExploreFeature()
        } withDependencies: {
            $0.exploreService.books = { _, page in
                try await recorder.recordBooks(title: ExploreTestData.category.title, page: page)
                throw ExploreTestFailure()
            }
        }

        await store.send(.categorySelected(ExploreTestData.category)) {
            $0.selectedCategory = ExploreTestData.category
            $0.isLoading = true
            $0.requestedPage = 1
            $0.requestGeneration = 1
        }
        await store.receive(.booksFailed("书目加载失败：网络不可用。", generation: 1)) {
            $0.isLoading = false
            $0.requestedPage = nil
            $0.errorMessage = "书目加载失败：网络不可用。"
            $0.failedStep = .firstPage
        }
        await store.finish()

        XCTAssertFalse(store.state.isLoading, "失败后必须复位 loading")
    }

    func test分类失败后重试可重新拉取() async {
        let fetched = [ExploreTestData.category]
        let store = TestStore(
            initialState: ExploreFeature.State(
                errorMessage: "分类加载失败：连接超时。",
                failedStep: .categories
            )
        ) {
            ExploreFeature()
        } withDependencies: {
            $0.exploreCategoryStore.load = { nil }
            $0.exploreService.categories = { fetched }
        }

        await store.send(.retry) {
            $0.isLoading = true
            $0.errorMessage = nil
            $0.failedStep = nil
        }
        await store.receive(.categoriesLoaded(fetched)) {
            $0.categories = fetched
            $0.isLoading = false
        }
        await store.finish()
    }

    // MARK: - 落盘快照：能存能读

    func test分类快照JSON往返保留标题与路径模板() throws {
        let original = [ExploreTestData.category]
        let data = try JSONEncoder().encode(original.map { ExploreCategorySnapshot($0) })
        let decoded = try JSONDecoder().decode([ExploreCategorySnapshot].self, from: data)

        XCTAssertEqual(decoded.map(\.category), original)
        XCTAssertEqual(decoded.first?.title, "示例分类")
        XCTAssertEqual(decoded.first?.urlTemplate, "/catalog/1_{{page}}.html")
    }
}
