# PaginationDemo · 分页验证 Demo

> **状态：保留（2026-10-05 用户决定）**
>
> 原本定位是「跑一次验证三项未知后即删」。用户决定**不跑**，但**保留代码**。
>
> **保留理由**：`PaginationDemo.swift` 里的 `NativeTextPaginator` 已经是照抄
> `vreader` 验证过写法的**可用分页器实现**，正式实现阅读器时可直接搬，
> 省一轮重写。**它不是死代码，是待复用的参考实现。**

## 目的

一次性验证 `docs/04_章节内分页方案.md` 里标注为「🟡 未验证」的三件事：

| # | 验证什么 | 怎么验 |
|---|---|---|
| 1 | **10000 汉字分页耗时** | 切到「长 10000 字」样本，看顶部耗时数字 |
| 2 | **中文标点避头尾（禁则）** | 切到「短」样本，**逐页看排版** |
| 3 | **改设置后重分页耗时** | 拖动字号/行距滑杆，观察耗时数字变化 |

## ⚠️ 未验证的项（保留本 Demo 的原因）

| 项 | 状态 |
|---|---|
| 10000 字分页耗时 | ❌ **未验证**（等正式实现时才知道）|
| 中文标点避头尾 | ❌ **未验证**（同上）|

正式实现阅读器时，若这两项表现不佳，需回头优化本 Demo 的分页逻辑。

---

## 怎么跑（可选，目前不跑）

### 方式一：单独开工程（推荐，最快）

```bash
# 需要 macOS + XcodeGen
cd 版主小说/Demo/PaginationDemo
xcodegen generate
open PaginationDemo.xcodeproj
# 选你的 iPhone，Cmd+R
```

> Bundle ID: `com.reader.bjvu.paginationdemo`（不签名的也能装，但需要 AltStore/开发者模式）

### 方式二：直接把 PaginationDemo.swift 拖进主工程

`PaginationDemo.swift` 是纯 SwiftUI 单文件，`NavigationDemoView` 可直接复用。

## 看什么

### 验证 2 的具体检查点

样本里专门放了这几类标点，翻页时重点看：

```
第二段开头是一个右括号）：「这样避头尾是否正确？」
第三段：一，（逗号）二。三、四；五：六！七？八……九—十。
第五段：《书名》、《另一本》、「引号」、【方括号】、（小括号）。
```

**要确认的**：
- 行首**没有**出现 `，。、）」》】！？` 这类标点
- 行尾**没有**出现 `（「《【` 这类标点
- 如果出现 → 需要在 `NSParagraphStyle` 上显式设置避头尾策略

> 代码里**故意没有**设置 `lineBreakStrategy`，就是为了验证系统默认行为。

### 验证 1 和 3 的判断标准

| 耗时 | 判断 |
|---|---|
| < 100 ms | ✅ 直接用，不用优化 |
| 100 ~ 300 ms | 🟡 可用，但建议后台线程计算 |
| > 500 ms | 🔴 需要预分页策略 |

## 技术说明

参考 `github.com/lllyys/vreader` → `Views/Reader/NativeTextPaginator.swift`

- TextKit 1：`NSLayoutManager` + 多个 `NSTextContainer`
- **增量建容器**：排完一页再建下一页，排完即撤掉多余容器
- `container.lineFragmentPadding = 0`（默认有 5pt，不清零页边距会不准）
- `page(containing:in:)` 做 offset → 页号反查（印证「存 offset 不存页码」）
