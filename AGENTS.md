# 项目执行规范

本文件适用于仓库内的开发和文档任务。系统与用户指令优先级更高。

## 规范依据

- 本文件定义项目级执行规则。
- 根目录 CLAUDE.md 记录当前实现、模块结构和常用命令。
- docs/产品需求.md 记录产品决定及实现状态。
- docs/架构决策.md 记录技术决定及其理由。
- docs/站点解析规范.md 记录站点页面处理约定。
- archive/历史全量备份-20261008 保存完整旧快照，仅供追溯。其交接进度、旧待办和早期设想不能当作现行要求。

需求文档描述预期行为，代码与测试用于判断实现状态。二者不一致时，记录差异，不把代码现状误写成已确认需求，也不静默改变产品决定。

## 项目边界

- 产品面向单一目标站点。不建设通用书源系统、任意规则解释器或用户脚本执行环境。
- Swift Package 依赖保持单向无环。NovelEngine 不依赖 NovelCore，NovelCore 不新增其他本地包依赖。
- NovelEngine 不导入 UI 框架。NovelCore 不导入 SwiftUI、UIKit 或 AppKit。NovelPagination 是当前用于 TextKit 度量的 UIKit 白名单包。
- App 放置视图、导航和平台 UI。业务状态和可测试业务规则放在 NovelCore。
- 章节正文存文件系统。SwiftData 保存书目、章节索引、来源标记、下载任务和阅读元数据。
- 任一缓存删除路径都必须检查 ChapterSource.isEvictable。自动缓存按章节清理，用户下载章节不得被 LRU 淘汰。
- 阅读进度保存字符偏移，不保存页码。排版改变后应按偏移重新定位。

## Swift 实现规则

- Feature 手写遵循 Reducer 协议，通过 Action 改变状态。IO 能力通过 Dependencies 注入，测试替换依赖实现。
- 当前 TCA 版本为 1.23.0。CI 尚不能可靠验证 reducer 宏，新增 Feature 延续手写 Reducer。改变此决定前，先在 CI 验证完整编译和测试。
- 不跨 Effect 传递 SwiftData @Model。异步边界使用 Sendable 值类型或快照。
- 业务异步逻辑使用 Swift concurrency 和 async/await。不要新加 GCD 或自行编排 Combine 流程。
- SwiftData @Model 初始化器中，参数遮蔽属性时保留显式 self. 赋值。格式化豁免只包住必要语句。
- 遵守 .swiftformat 与 .swiftlint.yml。SwiftFormat 负责格式，CI 以 SwiftLint strict 为准。不要放宽规则来掩盖实现问题。
- 不新增强制解包、正式代码调试打印或遗留 TODO。阈值以 .swiftlint.yml 为准。

## 测试与验证

- 纯逻辑、状态迁移、持久化边界和错误分类应有 XCTest 覆盖。
- Fixture 使用中性域名和合成内容，不加入真实站点身份、账号或凭据。测试资源声明与定位沿用现有 SwiftPM 和 #filePath 方式，不改为 Bundle.module。
- 代码变更后运行 scripts/check-architecture.sh 和受影响包测试。具备环境时运行完整 CI 编译与测试。
- Windows 本机没有 Xcode 工具链时，明确说明 Swift 编译与测试未运行。GitHub Actions 的通过状态以对应提交结果为准。
- CI 失败时先读失败步骤和完整日志，不删除质量关卡来解决问题。

## 仓库安全

- 不提交 token、密码、Cookie、私钥或本机 .env 文件。沿用 .gitignore 和 .env.example 中的本地配置方式。
- 当前仓库中的站点配置和测试数据保持中性。真实 host、镜像域名、专用 User-Agent 和真实页面不能加入对外仓库。
- 不在日志、错误或文档中回显密钥和完整认证头。
- 未经明确授权，不向远端推送代码，不向外部发送消息或发布构建产物。
- 删除、覆盖、重置等不可逆操作前，逐次说明影响范围并取得明确同意。

## 文档维护

- 目录结构、文件增删、构建命令或数据契约改变时，同一任务更新根 CLAUDE.md。
- 产品范围变化时更新 docs/产品需求.md，并在 docs/架构决策.md 记录技术影响。
- 解析规则变化时更新 docs/站点解析规范.md，并更新对应测试。
- 不把未经确认的推测写成已确认需求。尚未实现的要求保留待实现状态。
