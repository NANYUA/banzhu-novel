# 版主小说（重构项目）

> **本项目与 `小说阅读App_项目报告`（mumu 小说 App）是两个完全独立的项目。**
> 旧项目仅作为**可参考的已验证实现**被查阅，**不共享任何代码目录**。

创建：2026-10-05
最后更新：2026-10-06
状态：**业务开发阶段（骨架完成，CI 全绿，第一个 feature 已落地）**

| 项 | 值 |
|---|---|
| App 名称 | **版主小说** |
| Bundle ID | **com.reader.bjvu** |
| 最低系统版本 | **iOS 17.0**（D5，SwiftData 的硬门槛） |
| 状态管理 | **TCA**（D2，Point-Free 1.23.0 exact 锁定） |

---

## 一、为什么要做这个项目

旧项目在「抽屉交互」这一个功能上，从 v1.25.0 到 v1.26.8 打了 **8 个版本**的补丁，
根因是架构性的：

1. **在含 UIKit 托管内容的实时视图树上做交互变换**
   （`TabView` / `NavigationStack` / `List` 外层套 `.scaleEffect`）——雷区当时未被识别
2. **无证据的假设驱动开发**——连续猜错 5 次，每套理论听着都合理，全无数据支撑
3. **约束是软的**——「UI 不该碰引擎」只写在文档里，编译器不拦，规矩慢慢就破了
4. **架构决策没有留档**——每轮都在重复论证同一个问题

本项目的目标**不是重写一切，而是把这四个坑从结构上堵死。**

---

## 二、核心原则

| # | 原则 | 落地方式（**强制**，非建议） |
|---|---|---|
| 1 | 依赖方向不可逆 | SPM 包隔离，违反即编译失败 |
| 2 | 状态只能从唯一入口改变 | TCA（Point-Free） |
| 3 | 决策必须留档 | ADR：选了什么 / 放弃了什么 / **什么条件下要改** |
| 4 | 一次只解决一个问题 | 决策按序推进，确认后再进下一个 |
| 5 | 不引入用不上的复杂度 | 拒绝过度设计（详见已否决项） |

---

## 三、当前状态

```
阶段：业务开发（骨架 → 第一个 feature 已落地）
代码：29 个 Swift 文件（不含 Demo）；引擎 884 行（冻结）+ NovelCore（模型/存储/书架）+ 测试 103 例
CI  ：五道关卡全绿（run 37443642799，sha 9cca4e0）
```

> ⚠️ 测试函数源码内共 45 个 `func test`，CI 实际执行 103 例 ——
> 差额来自参数化/多断言展开。**以 CI 输出的 Executed 数字为准。**

> 🔴 **新接手请先读 [`docs/09_交接文档.md`](docs/09_交接文档.md)**

### 已完成

| 组 | 决策 | 状态 |
|---|---|---|
| A 架构与边界 | D1 架构分层方式 | ✅ **SPM 三包单向依赖** |
| B 状态与数据 | D2 状态管理 | ✅ **TCA 1.23.0**（宏改为手写协议，见下） |
| | D3 数据持久化 | ✅ **SwiftData** |
| C 技术栈 | D4 界面框架 | ✅ SwiftUI + UIKit 阅读页 |
| | D5 最低系统版本 | ✅ **iOS 17.0** |
| | D6 网络层 | ✅ URLSession |
| | D7 并发模型 | ✅ async/await |
| D 工程与质量 | D8 工程生成方式 | ✅ XcodeGen |
| | D9 第三方依赖管理 | ✅ SPM |
| | D10 静态检查与格式化 | ✅ SwiftFormat + SwiftLint |
| | D11 测试框架 | ✅ XCTest |
| | D12 CI 强制校验 | ✅ GitHub Actions 五道关卡 |
| E 产品交互 | D13 最近阅读呈现方式 | ✅ 书架列表 |
| | D14 阅读器渲染方案 | ✅ UITextView + NSLayoutManager |
| | D15 书架/书城列表实现 | ✅ SwiftUI List |

### 三个必须知道的踩坑结论

1. **`@Reducer` / `@ObservableState` 宏在 CI 上不可用**
   Xcode 16.4 + macos-15 runner 下，TCA 1.23.0 的宏插件报
   `produced malformed response`，两层 `-skip*Validation` 都无效。
   → **所有 feature 手写 `Reducer` 协议**，只保留 `@Dependency`（它是 property wrapper，不是宏）。
   → View 层用 `WithViewStore` 观察状态，不用 `store.state`（后者要求 `ObservableState`）。

2. **SwiftFormat 与 SwiftLint 有直接冲突项**
   `trailingComma`（Format 要求加 / Lint 要求不要）、
   `multiple_closures_with_trailing_closure`（与 `trailingClosures` 打架）。
   → 格式归 SwiftFormat 独家负责，冲突的 Lint 规则已在 `.swiftlint.yml` 关闭。

3. **Fixtures 必须声明为 SwiftPM 资源**
   否则测试读不到文件 → 空字符串 → 解析出 0 条 → **数组越界崩溃**。
   且不能用 `Bundle.module`（xcodebuild 场景下不生成）。

**全部方案与优劣** → [`docs/02_技术选型方案.md`](docs/02_技术选型方案.md)
**ADR 全文** → [`docs/01_架构决策与待办.md`](docs/01_架构决策与待办.md)

---

## 四、可参考的旧资产（旧项目 `/var/minis/workspace/小说阅读App_项目报告/`）

已勘察结论：**域逻辑是健康资产，问题集中在 UI 层。**

| 层 | 行数 | 可复用性 |
|---|---|---|
| Engine | 884 | ✅ **零 UI 依赖、已实测验证 → 已移植进 NovelEngine** |
| Models | 37 | ✅ 已移植进 NovelCore |
| Store | 385 | 🟡 部分依赖 SwiftUI，已改造为 SwiftData + TCA |
| UI | 2929 | ❌ 交互方案重做（已去掉抽屉） |
| App | 101 | ❌ 重写 |

---

## 五、目录结构（当前实际）

```
版主小说/                        com.reader.bjvu
├── CLAUDE.md                    ← 本文件，项目总入口
├── project.yml                  ← XcodeGen 工程定义
├── .swiftformat / .swiftlint.yml
├── App/
│   ├── Resources/Info.plist
│   └── Sources/
│       ├── AppMain.swift        ← @main 入口
│       ├── RootView.swift       ← 根视图（当前直接展示书架）
│       └── BookshelfView.swift  ← 书架列表 UI
├── Packages/
│   ├── NovelEngine/             ← 纯逻辑层（网络/解析/解码，零 UI 依赖）
│   │   ├── Package.swift
│   │   ├── README.md            ← 资产清单 + 冻结时发现的问题
│   │   ├── Sources/NovelEngine/ ← 9 个文件
│   │   └── Tests/               ← 2 个测试文件 / 23 例（含 Fixtures 快照测试）
│   └── NovelCore/               ← 状态 + 存储层
│       ├── Package.swift        ← 依赖 NovelEngine + TCA
│       ├── Sources/NovelCore/
│       │   ├── Models/          ← BookRecord / ChapterRecord / BookGroup / DownloadTask
│       │   ├── Storage/         ← NovelStore（SwiftData）
│       │   ├── Shelf/           ← BookshelfFeature / ShelfRow / ShelfLoader
│       │   └── GuardState.swift
│       └── Tests/               ← 3 个测试文件 / 22 例
├── Demo/PaginationDemo/         ← 分页参考实现（保留，不纳入格式管控）
├── docs/                        ← 10 份文档（02 起为技术选型，09 为交接）
└── scripts/
    └── check-architecture.sh    ← 5 条架构约束，CI 关卡 0
```

**依赖方向（单向，不可逆）**：
```
App → NovelCore → NovelEngine
```
`Packages/` 内禁止 `import SwiftUI`（WebKit 有意豁免），由 CI 关卡 0 强制。

---
