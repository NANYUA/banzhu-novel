# 版主小说

iOS 单站点阅读器（`com.reader.bjvu`）。

## 🚨 铁律：公开版零容忍

**公开版（GitHub）不允许包含任何敏感信息：**
- ❌ 站点域名、URL、标识
- ❌ 历史项目名称、关系
- ❌ API key、token、密码
- ❌ 个人路径、邮箱
- ❌ Bundle ID、应用名称（如有必要可保留）

**本地敏感信息管理：**
- 所有 secrets 写在 `.env`（已加入 `.gitignore`）
- 模板见 `.env.example`
- 完整文档（需求、ADR、交接）留在本地，不纳入公开版

## 开发

```bash
# 架构校验
sh scripts/check-architecture.sh

# 本地运行（需 macOS + Xcode）
xcodegen generate
open BanzhuNovel.xcodeproj
```

## 目录结构

```
App/Sources/              # SwiftUI 界面
Packages/NovelCore/       # 业务逻辑 + TCA
Packages/NovelEngine/     # 网络、解析、站点逻辑
docs/                     # 需求/ADR/交接（本地保留）
scripts/                  # 架构校验
```

## License

MIT
