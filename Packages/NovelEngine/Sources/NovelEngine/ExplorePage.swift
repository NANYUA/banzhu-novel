/// 分类书目分页结果。
public struct ExplorePage: Equatable, Sendable {
    /// 当前页解析出的书目。
    public let books: [Book]

    /// 本次请求的页码，从 1 起。
    public let page: Int

    /// 从明确的末页标记中解析的源站总页数。无法确认时为 nil。
    public let totalPages: Int?

    /// 当前页面可见的最大分类页码，只能用于页码选择的已知边界。
    public let maximumPage: Int?

    public init(books: [Book], page: Int, totalPages: Int?, maximumPage: Int? = nil) {
        self.books = books
        self.page = page
        self.totalPages = totalPages
        self.maximumPage = maximumPage
    }
}
