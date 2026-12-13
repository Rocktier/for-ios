# Deeplog

*See your deliberate practice compound. Long-term progress, made visible.*

Deeplog 是一款面向海外市场的极简 iOS 长期投入追踪应用：不喊「一万小时成为专家」，
只做一件事——让长期刻意练习与时间复利变得可见。

- **平台**：iOS 17+（SwiftUI · Swift 6 严格并发）
- **架构**：SwiftPM 本地三包 + 单 App Target（`DeeplogCore` 计时与聚合的唯一真相源）
- **数据**：SwiftData + CloudKit 自动同步（无自建后端；无 entitlement 时优雅降级本地）
- **商业化**：免费 1 项目 / 30 天热力图 / 14 天历史；$6.99 一次性买断 + 3 天试用

## 工程结构

```
Deeplog/
├── Sources/
│   ├── DeeplogApp/        # App target：视图层 + SwiftData 仓库 + StoreKit + 状态容器
│   └── DeeplogWidget/     # Widget Extension 源码（见下方「手动添加」）
├── Packages/
│   ├── DeeplogCore/       # 纯 Swift：领域模型、绝对时间戳计时引擎、聚合逻辑
│   ├── DeeplogData/       # PlanLimits 免费版裁剪、仓库协议、CSV 导出、Widget 快照
│   └── DeeplogUI/         # 设计 Token（8 款 iPhone 配色主题）、ProgressRing、HeatmapView
├── project.yml            # XcodeGen 配置（App target + entitlements）
├── docs/
│   ├── PROJECT_BRIEF.md   # 唯一事实源（产品基线）
│   ├── plans/             # 13 Task 实现计划
│   ├── superpowers/specs/ # 设计规格 v1.0（已批准）
│   └── design/            # OpenPencil 设计稿（.fig + 可复现脚本）
└── .github/workflows/ci.yml
```

## 在 Xcode 里打开

1. `xcodegen generate --spec project.yml`（或直接打开已生成的 `Deeplog.xcodeproj`）
2. 在 Signing & Capabilities 里填你的 **DEVELOPMENT_TEAM**
3. 首次运行前注册 App ID 能力：iCloud（CloudKit，容器 `iCloud.com.rocktier.deeplog`）
   与 App Group `group.com.rocktier.deeplog`

### Widget Extension

`DeeplogWidget`（`type: app-extension`）已写在 `project.yml` 里，CI 用 brew 装的最新 xcodegen 生成。

本地若是 2.46 精简版会报 `Unknown Target type: app_extension` — `brew upgrade xcodegen` 即可。
**不要**再去 Xcode 里手工新建 target，那样会和 `project.yml` 打架。

- bundle id：`com.rocktier.deeplog.widget`（已在 Developer Portal 注册）
- App Group：与主 App 共用 `group.com.rocktier.deeplog`
- 签名链路体检：`gh workflow run archive-check.yml --repo Rocktier/deeplog`（只 archive 不导出）

## 本地验证（无完整 Xcode 环境也可跑）

```bash
# 纯 Swift 单元测试（零依赖 runner，无需 XCTest）
swift run --package-path Packages/DeeplogCore CoreTests   # 25 passed
swift run --package-path Packages/DeeplogData DataTests   # 26 passed

# UI 包语法检查（macOS 14 API 与 iOS 17 对齐）
swift build --package-path Packages/DeeplogUI
```

完整 iOS 编译与模拟器运行由 CI 完成（push 自动触发）。

## CI

`.github/workflows/ci.yml`，push 自动触发：

| job | 干什么 | 产出 |
|---|---|---|
| `test-and-build` | 纯 Swift 单测（Core/Data）→ XcodeGen → `xcodebuild build`（generic iOS Simulator、免签名） | — |
| `widget-compile` | 单独编 widget 扩展 target（模拟器、`CODE_SIGNING_ALLOWED=NO`），兜住扩展代码从未被编译的盲区 | — |
| `storekit-test` | `DeeplogTests`（付费判定 13 条）+ `WidgetLayoutRenderTests`（三尺寸出图 2 条）+ `PaywallTapUITests` | `storekit-test-results`、`widget-renders` |
| `screenshots` | `workflow_dispatch` 手动触发，iPhone 17 Pro Max（6.9"，1320×2868——ASC 只收 6.9"/6.5"）跑 11 屏走查 | `appstore-screenshots` |

`archive-check.yml` 只 archive 不导出，断言扩展 profile 带 `application-groups`；`asc-status.yml` 只读查版本/构建/内购状态。

`widget-renders` 里是组件三尺寸 + 空态的 PNG（`scripts/export-widget-pngs.sh` 从 xcresult 导出）。**这个 artifact 是要人看的**：字节数与亮度跨度只能挡住「整片空白/整片同色」，挡不住「局部清楚但主体读不出」。

走查踩坑清单见 git log 与 HANDOFF.md（破坏性操作后必须等状态锚点再 terminate）。

## 真机验证清单（上架前，Phase 5）

- [ ] 后台/锁屏/杀进程后的计时恢复（绝对时间戳，应精确还原）
- [ ] Deep Mode：屏幕常亮、离开 App 的中断标记、完成时刻触觉
- [ ] Widget 刷新（会话变化 → reloadAllTimelines）
- [ ] CloudKit 双设备同步
- [ ] StoreKit 沙盒：试用到期、买断、恢复购买
- [ ] 引导式访问（Guided Access）配合 Deep Mode 的真锁机

## 上架待办（Phase 6）

- [x] App Store Connect：App 记录（Deeplog - Practice Timer，App ID 6840284722）+ IAP
      `com.rocktier.deeplog.pro` $6.99（销售剔除中国大陆）+ TestFlight 内测组
- [x] Developer Portal：Widget App ID `com.rocktier.deeplog.widget`（portal id `46ZR6XDJ79`）
      + App Group `group.com.rocktier.deeplog` 分配（2026-12-01，archive 验签通过）
- [x] 商店文案定稿（桌面 deeplog-appstore-copy.md，Grok 打磨版）+ 隐私标签「未收集数据」
- [x] 截图链封版（CI 走查 11 屏，6.9" 合规尺寸，零测试残留）
- [x] 隐私清单 PrivacyInfo.xcprivacy（UserDefaults CA92.1）
- [x] 隐私政策页上线（rocktier.com/privacy/deeplog）+ SettingsView privacyURL 已切到专用页
- [ ] ASC「Privacy Policy URL」字段切到 `https://rocktier.com/privacy/deeplog`
- [ ] ASC 版本页：挂 build → What's New → 审核联系信息 → 年龄分级 4+
- [ ] 真机验证（上方清单）→ 提审（App + IAP 一起）

## 设计决策速览

见 `docs/PROJECT_BRIEF.md`（产品基线）、`docs/superpowers/specs/`（设计规格）、
`findings.md`（决策树全记录：两轮 grilling 19 题 + Apple HIG 约束 + best-minds 复核裁决）。
