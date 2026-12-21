# 06 · vreader 项目参考（重大发现）

> 对象：https://github.com/lllyys/vreader （2026-10-05 用户提供，已核实存在）
> 价值：🔴 **它同时解决了本项目的两个最高风险项——章节内分页 与 Legado 书源兼容**
> ⚠️ 该项目为 AI 辅助生成（提交者为 claude/AI agents），架构思路可借鉴，代码质量需自行判断

---

## 一、这是什么项目

| | |
|---|---|
| 定位 | iOS 阅读器：EPUB / PDF / TXT / Markdown + AI 助手 + 批注 + 全文搜索 |
| 技术栈 | **Swift 6 + SwiftUI + SwiftData** |
| 工程 | **XcodeGen（`project.yml`）** ← 与我们选的一致 |
| 测试 | 有 `TestPlans` / `vreaderTests` / `vreaderUITests` ← 测试齐全 |

---

## 二、🔴 发现 1：分页实现与我们的路线完全一致

### `Views/Reader/NativeTextPaginator.swift`（153 行）

**文件头注释原文**：

```
TextKit 1 paginator ... using NSLayoutManager + multiple NSTextContainers.
- Uses TextKit 1 (NSLayoutManager) to match existing TXT/MD UITextView infra.
- Standalone paginator — not embedded in UITextView.
```

| 我们的判断 | vreader 的实际选择 | 结论 |
|---|---|---|
| 路线 C：NSLayoutManager | ✅ NSLayoutManager | **一致** |
| 分页与 UI 解耦 | ✅ Standalone, not embedded in UITextView | **一致** |
| 显式 frame 尺寸 | ✅ 每容器 = viewport 尺寸 | **一致** |

### ⭐ 它的实现比我们写的更聪明：增量建容器

**我们的写法**（预先分配）：
```swift
for _ in 0..<maxPages {        // ❌ 会预留一堆无用容器
    let c = NSTextContainer(size: pageSize)
    layoutManager.addTextContainer(c)
}
```

**它的写法**（用完才建）：
```swift
while !allGlyphsLaid {
    let container = NSTextContainer(size: viewportSize)
    container.lineFragmentPadding = 0
    layoutManager.addTextContainer(container)
    layoutManager.ensureLayout(for: container)

    let glyphRange = layoutManager.glyphRange(for: container)
    if glyphRange.length == 0 {
        // 猜多了 → 移除这个空容器，结束
        layoutManager.removeTextContainer(at: layoutManager.textContainers.count - 1)
        allGlyphsLaid = true
    } else {
        result.append(NativePageInfo(pageIndex: result.count, charRange: charRange))
        if lastGlyph >= layoutManager.numberOfGlyphs { allGlyphsLaid = true }
    }
}
```

### ⭐ 它印证了「存 offset 不存页码」

```swift
/// Returns the page index containing the given UTF-16 offset, or nil if out of range.
func pageContaining(offsetUTF16: Int) -> Int? {
    for page in pages {
        let start = page.charRange.location
        let end = start + page.charRange.length
        if offsetUTF16 >= start && offsetUTF16 < end { return page.pageIndex }
    }
    return nil
}
```

**这个函数的签名就是证据**：它做的是「offset → 页号」反查，
说明**阅读位置按 offset 存**，页号是算出来的。
→ **从 ChatGPT 采纳的设计是对的，且有现成实现可抄。**

### 可直接借鉴的文件

| 文件 | 用途 |
|---|---|
| `NativeTextPaginator.swift` | 分页器（核心）|
| `NativeTextPagedView.swift` | 分页视图容器 |
| `TXTTextViewBridge.swift` | **UITextView 与 SwiftUI 的桥接** ← 我们要写的那层 |
| `PageTurnAnimator.swift` | **翻页动画** ← 仿真翻页的参考 |
| `ReaderPositionHandoff.swift` | 阅读位置存取 |
| `HighlightableTextView.swift` | 可高亮的文本视图 |

> ⚠️ 它的 EPUB 分页走的是 Readium / WKWebView 的 CSS columns，**不是我们的路线**。
> 我们要抄的是它的 **TXT/MD 那条（Native TextKit）路径**。

---

## 三、🔴 发现 2：它也兼容 Legado 书源

### `Models/BookSource.swift`（159 行）

**文件头注释原文**：
```
- sourceURL is the unique key (@Attribute(.unique)),
  matching Legado's bookSourceUrl PK.
```

| vreader | Legado |
|---|---|
| `ruleSearch` | `ruleSearch` |
| `ruleBookInfo` | `ruleBookInfo` |
| `ruleToc` | `ruleToc` |
| `ruleContent` | `ruleContent` |
| `sourceURL`（唯一键）| `bookSourceUrl` |

**结论：「兼容 Legado」这条路已被第三方验证可行**，且有开源实现可参考。
→ 我们之前倾向 Legado 的判断**得到印证**。

### 它的存储技巧值得抄

```swift
var ruleSearchData: Data?          // 存原始 JSON

@Transient var ruleSearch: BSSearchRule? {   // 用时才解码
    decodeRule(ruleSearchData)
}
```

**规则以原始 `Data` 存、用时才解码**：
- App 解析同一份书源时，不会因结构体改版而丢数据
- 书源原样保真，未来导入新版规则不丢字段

---

## 四、发现 3：架构模式 ——「格式各自 + UI 共用」

```
格式各自的容器：
  EPUBReaderContainerView   ← Readium / WKWebView
  TXTReaderContainerView    ← Native TextKit
  MDReaderContainerView     ← Native TextKit
  PDFReaderContainerView    ← PDFKit

共用的 UI 外壳：
  ReaderTopChrome / ReaderBottomChrome    ← 上下操作栏
  UnifiedPagedView / UnifiedScrollView    ← 统一分页/滚动容器
  ReaderUnifiedCoordinator                ← 统一协调器
  PageAxisResolver / PageTurnAnimator     ← 翻页轴向与动画
```

> **这个模式正好回应了「导航栏要不要固定」的老问题**：
> **把「显示外壳」与「内容引擎」分开**——换格式只换引擎，外壳完全复用。

---

## 五、对我们的直接影响

| 事项 | 结论 |
|---|---|
| **D14 阅读器渲染** | ✅ 采纳其路线，实现细节照抄 `NativeTextPaginator` |
| **D4 界面框架** | ✅ 印证 SwiftUI 为主 + 阅读页 UIKit 包装（它同样用 `TXTTextViewBridge` 桥接）|
| **书源格式** | ✅ **兼容 Legado** 得到印证 |
| **分页 3 项待验证** | ⚠️ **仍未验证**（代码只说明可行，不说明 1 万字耗时）|
| **引入依赖？** | ❌ **不引入**，只读源码借鉴 |

---

## 六、⚠️ 可信度声明

| 已核实 | 未核实 |
|---|---|
| ✅ 仓库真实存在，源码已下载 | 🟡 真机**性能**（1 万字分页耗时）|
| ✅ `NativeTextPaginator.swift` 全文已读 | 🟡 **中文标点避头尾**是否处理 |
| ✅ `BookSource.swift` 的 Legado 兼容声明 | 🟡 它的书源**实际跑通率**（37 个 open issues）|
| ✅ 目录结构 | |

> ⚠️ **一个值得注意的细节**：它的 `paginate` 里**没有显式设置中文避头尾策略**
> （只有 `style.lineBreakMode = .byWordWrapping`）。
> → **这一项我们仍需自己验证**（`NSParagraphStyle` 的避头尾属性）。