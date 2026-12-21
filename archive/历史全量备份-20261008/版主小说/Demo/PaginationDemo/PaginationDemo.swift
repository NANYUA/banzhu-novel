// PaginationDemo · 分页验证 Demo
//
// 目的：在真机上一次性验证三件事（文档里标注为「未验证」的部分）
//   1. 10000 汉字分页耗时到底多少毫秒？
//   2. 中文标点避头尾（禁则）是否自动生效？
//   3. 字号/行距变化后重新分页耗时多少？
//
// 技术路线：TextKit 1（NSLayoutManager + NSTextContainer）流式填充
// 参考实现：github.com/lllyys/vreader → Views/Reader/NativeTextPaginator.swift
//
// ⚠️ 本 Demo 独立验证用，不属于正式工程架构。验证完即可删除。

import SwiftUI

// MARK: - 分页器

struct PageInfo: Identifiable, Equatable {
    let id: Int
    let charRange: NSRange
}

struct PaginationConfig: Equatable {
    var fontSize: CGFloat = 18
    var lineSpacingMultiple: CGFloat = 1.6   // 行距倍率
    var paragraphSpacing: CGFloat = 12       // 段间距
    var firstLineIndentEm: CGFloat = 2       // 首行缩进几个字
    var horizontalMargin: CGFloat = 20
    var topMargin: CGFloat = 24
    var bottomMargin: CGFloat = 24
}

struct PaginationResult {
    var pages: [PageInfo] = []
    var elapsedMs: Double = 0
    var charCount: Int = 0
}

enum NativeTextPaginator {

    /// 核心：把整段文字切成「视口大小的页」
    /// 采用 vreader 的增量建容器策略：排完一页再建下一页，排完即止。
    static func paginate(_ text: String,
                         viewport: CGSize,
                         config: PaginationConfig) -> PaginationResult {
        let t0 = CFAbsoluteTimeGetCurrent()

        guard !text.isEmpty, viewport.width > 0, viewport.height > 0 else {
            return PaginationResult(elapsedMs: 0)
        }

        let font = UIFont.systemFont(ofSize: config.fontSize)

        let para = NSMutableParagraphStyle()
        para.lineSpacing = config.fontSize * (config.lineSpacingMultiple - 1)
        para.paragraphSpacing = config.paragraphSpacing
        // 首行缩进按「字数 × 字号」计，中文习惯按字符宽度缩进
        para.firstLineHeadIndent = config.firstLineIndentEm * config.fontSize
        para.lineBreakMode = .byWordWrapping
        // 不显式设置 lineBreakStrategy —— 目的正是验证系统默认是否已含避头尾

        let attributed = NSAttributedString(string: text, attributes: [
            .font: font,
            .paragraphStyle: para,
        ])

        // TextKit 1 三件套
        let storage = NSTextStorage(attributedString: attributed)
        let layoutManager = NSLayoutManager()
        storage.addLayoutManager(layoutManager)

        var pages: [PageInfo] = []
        var done = false

        while !done {
            let container = NSTextContainer(size: viewport)
            container.lineFragmentPadding = 0          // ⚠️ 默认有 5pt，必须清零
            container.heightTracksTextView = false
            container.maximumNumberOfLines = 0
            layoutManager.addTextContainer(container)
            layoutManager.ensureLayout(for: container)

            let glyphRange = layoutManager.glyphRange(for: container)

            if glyphRange.length == 0 {
                // 猜多了：撤掉这个空容器
                layoutManager.removeTextContainer(at: layoutManager.textContainers.count - 1)
                done = true
            } else {
                let charRange = layoutManager.characterRange(
                    forGlyphRange: glyphRange, actualGlyphRange: nil)
                pages.append(PageInfo(id: pages.count, charRange: charRange))

                if glyphRange.location + glyphRange.length >= layoutManager.numberOfGlyphs {
                    done = true
                }
            }
        }

        let ms = (CFAbsoluteTimeGetCurrent() - t0) * 1000
        return PaginationResult(pages: pages, elapsedMs: ms, charCount: text.count)
    }

    /// offset → 页号（印证「存 offset 不存页码」）
    static func page(containing offset: Int, in result: PaginationResult) -> PageInfo? {
        result.pages.first { r in
            let end = r.charRange.location + r.charRange.length
            return offset >= r.charRange.location && offset < end
        }
    }
}

// MARK: - 测试正文

enum SampleText {

    /// 短样本：肉眼检查排版用
    static let short = """
    这是第一段，用来检查基本的排版效果。行首应该从「这是」开始。

    第二段开头是一个右括号）：「这样避头尾是否正确？」后面跟着正文内容。

    第三段专门测试标点：一，（逗号）二。三、四；五：六！七？八……九—十。

    第四段测试中英文混排：这里有 English words 和数字 1234567890 混在一起排版。

    第五段测试连续标点：《书名》、《另一本》、「引号」、【方括号】、（小括号）。
    """

    /// 长样本：性能测试用（生成约 10000 字）
    static func makeLong(chars target: Int = 10_000) -> String {
        let seed = "春风又绿江南岸，明月何时照我还。（烟雨江南，卷二第37章）"
        var out = ""
        var i = 0
        while out.count < target {
            i += 1
            out += "第\(i)段。" + seed + "\n\n"
        }
        return String(out.prefix(target))
    }
}

// MARK: - 主界面

struct PaginationDemoView: View {
    @State private var config = PaginationConfig()
    @State private var useLong = false
    @State private var result = PaginationResult()
    @State private var pageIndex = 0
    @State private var text: String = SampleText.short

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            settings
            Divider()
            pageView
            Divider()
            footer
        }
    }

    /// 可视区域（Demo 里写死一个安全区尺寸，真实工程用 GeometryReader 取）
    private var viewport: CGSize {
        CGSize(width: 393 - config.horizontalMargin * 2,
                height: 700 - config.topMargin - config.bottomMargin)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("分页验证 Demo").font(.headline)
            Text("字数 \(result.charCount) → \(result.pages.count) 页 ｜ "
                 + String(format: "分页耗时 %.1f ms", result.elapsedMs))
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
    }

    private var settings: some View {
        VStack(spacing: 6) {
            HStack {
                Text("字号 \(Int(config.fontSize))").frame(width: 92, alignment: .leading)
                Slider(value: $config.fontSize, in: 14...28, step: 1)
                    .onChange(of: config.fontSize) { _, _ in run() }
            }
            HStack {
                Text("行距 \(String(format: "%.1f", config.lineSpacingMultiple))")
                    .frame(width: 92, alignment: .leading)
                Slider(value: $config.lineSpacingMultiple, in: 1.0...2.5, step: 0.1)
                    .onChange(of: config.lineSpacingMultiple) { _, _ in run() }
            }
            HStack {
                Text("首行缩进 \(Int(config.firstLineIndentEm)) 字")
                    .frame(width: 92, alignment: .leading)
                Slider(value: $config.firstLineIndentEm, in: 0...4, step: 1)
                    .onChange(of: config.firstLineIndentEm) { _, _ in run() }
            }
            HStack {
                Text("样本").frame(width: 92, alignment: .leading)
                Picker("", selection: $useLong) {
                    Text("短（查排版）").tag(false)
                    Text("长 10000 字（测性能）").tag(true)
                }
                .pickerStyle(.segmented)
                .onChange(of: useLong) { _, _ in run() }
            }
            Button("重新分页") { run() }.buttonStyle(.borderedProminent)
        }
        .padding(12)
        .font(.caption)
    }

    private var pageView: some View {
        ScrollView {
            Text(currentPageText)
                .font(.system(size: config.fontSize))
                .lineSpacing(config.fontSize * (config.lineSpacingMultiple - 1))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, config.horizontalMargin)
                .padding(.top, config.topMargin)
        }
        .frame(height: 700)
        .background(Color(.systemGroupedBackground))
    }

    private var currentPageText: String {
        guard result.pages.indices.contains(pageIndex) else { return "" }
        let r = result.pages[pageIndex].charRange
        let ns = text as NSString
        guard r.location + r.length <= ns.length else { return "" }
        return ns.substring(with: r)
    }

    private var footer: some View {
        HStack {
            Button("◀ 上一页") { pageIndex = max(0, pageIndex - 1) }
                .disabled(pageIndex == 0)
            Spacer()
            Text("第 \(pageIndex + 1) / \(max(result.pages.count, 1)) 页")
                .font(.caption)
            Spacer()
            Button("下一页 ▶") { pageIndex = min(result.pages.count - 1, pageIndex + 1) }
                .disabled(pageIndex >= result.pages.count - 1)
        }
        .padding(12)
    }

    private func run() {
        text = useLong ? SampleText.makeLong() : SampleText.short
        pageIndex = 0
        result = NativeTextPaginator.paginate(text, viewport: viewport, config: config)
    }
}

#Preview {
    PaginationDemoView()
}