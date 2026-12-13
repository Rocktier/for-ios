# Task Plan: Longown — 从 0 到可上架的长期持有物品成本追踪 iOS 应用

<!--
  WHAT: Longown 项目的完整开发路线图与磁盘工作记忆。
  WHY: 跨越多个会话保持产品定位、架构不变量与执行顺序不跑偏。
  WHEN: 每个 Phase 或重要里程碑完成后更新状态。
-->

## Goal

在 `/Users/danglei/Documents/vibe coding/iOS/Longown` 从零构建 **Longown**（`Longown - Cost Per Day Tracker`）：一款面向海外市场（剔除中国大陆）、采用 **Swift 6 + SwiftUI + SwiftData/CloudKit + StoreKit 2 + WidgetKit** 的极简 iOS 物品长期持有与日均成本追踪应用，视觉与工程质量全面对齐同源独立应用 **Deeplog**。

---

## Current Phase

- **当前阶段**：**1.0 被拒（Guideline 2.1 – Information Needed）**——需物理设备录屏 + 7 项说明，补齐后与 IAP（`可供审核`）同单重提；处理方案见 `HANDOFF.md` Dispatch 6。1.1（Phase 7）仍等 1.0 上架后启动。
- **已就绪输入**：
  - 需求与立项基线：[PROJECT_BRIEF.md](file:///Users/danglei/Documents/vibe%20coding/iOS/Longown/PROJECT_BRIEF.md)
  - Deeplog 同源家族风格 v2 原型图（4 张 2x PNG + `.fig`）：`/Users/danglei/Downloads/longown-prototype-v2/`

---

## 核心技术架构（借鉴 Deeplog 经验证的模块化方案）

采用 **SwiftPM 本地包 + XcodeGen 双 Target** 架构，保证领域逻辑与计算公式只有一份实现，且纯 Swift 包可在本机无 Xcode 环境下直接编译单测：

```text
Longown/
├── project.yml                  # XcodeGen 工程真值源（生成 LongownApp + LongownWidget + Tests）
├── Packages/
│   ├── LongownCore/             # 纯 Swift（无 UIKit/SwiftUI）：状态机、Cost÷Time、里程碑、保修推算
│   ├── LongownData/             # 仓储协议、SwiftData/Memory 实现、Limits、WidgetSnapshot、CSV/JSON 导出
│   └── LongownUI/               # Theme（Blue Hour/Sage 等 8 套）、StatBlock、ProgressBar、DesignTokens
├── Sources/
│   ├── LongownShared/           # App 与 Widget 共享：Persistence、Formatters、WidgetTheme、WidgetViews
│   ├── LongownApp/              # 主 App 视图（ItemsView / AddItemSheet / ItemDetailView / InsightsView / SettingsView / PaywallView）、AppModel、StoreManager
│   ├── LongownWidget/           # Small / Medium / Lock Screen Widget Extension
│   ├── LongownTests/            # XCTest（StoreKitEntitlementTests、LocalizationCoverageTests、WidgetLayoutRenderTests）
│   └── LongownUITests/          # XCUITest（自动化截屏走查 + 核心流程验收）
├── Resources/
│   └── Localizable.xcstrings    # 唯一多语言真值源
├── Localizations/               # scripts/sync_localizations.py 生成的 *.lproj/Localizable.strings
├── scripts/
│   ├── sync_localizations.py    # 词条同步与 --check 校验脚本
│   └── compose-store-screenshots.swift  # 暖纸白 ASO 宣传图批处理脚本
└── .github/workflows/
    ├── ci.yml                   # test-and-build + widget-compile + storekit-test + screenshots + storekit-live
    └── release.yml              # 签名打包并上传 App Store Connect / TestFlight
```

---

## 分阶段详细计划

### Phase 0：工程骨架与 CI 基础设施
- [x] 初始化 Git 仓库与 `.gitignore`，确立 `master` 分支规范。
- [x] 搭建 `Packages/LongownCore`、`Packages/LongownData`、`Packages/LongownUI` 三个本地 SwiftPM 包（平台声明 `.iOS(.v17)` + `.macOS(.v14)` 以支持本机测试）。
- [x] 编写 `project.yml` 定义 `LongownApp`、`LongownWidget`、`LongownTests`、`LongownUITests` 四个 Target，配置 App Group（`group.com.rocktier.longown`）与 iCloud 容器（`iCloud.com.rocktier.longown`）。
- [x] 配置 `.github/workflows/`（完整复刻 `Deeplog` 的四条托管流水线：`ci.yml`、`archive-check.yml`、`release.yml`、`asc-status.yml`）与 `scripts/prune_api_dev_certs.py`（因本机无 Xcode，全部 iOS 构建/签名/发包均走云端）。
- **Status:** done (2026-12-08)

### Phase 1：`LongownCore` & `LongownData` 领域内核（测试先行）
- [x] **领域模型（`OwnedItem` · 一次预留全球化字段）**：
  - 核心字段：`id (UUID)`、`name (String)`、`categoryRaw (String)`、`price (Double)`、`currencyCode (String)`、`purchasedAt (Date)`、`statusRaw (active/retired/sold)`、`endedAt (Date?)`、`soldPrice (Double?)`、`warrantyExpiresAt (Date?)`、`photoFilename (String?)`、`note (String?)`、`createdAt (Date)`。
  - **全球化长期预留字段**（设默认值/可选，不增 MVP 界面复杂度，防后期迁移）：
    - `trackingModeRaw (String = "perDay")`（预留 `perDay` 按天 / `perUse` 欧美 Cost Per Wear 按次模式）。
    - `usageCount (Int = 0)`（按次使用计数器）。
    - `receiptPhotoFilename (String?)` & `serialNumber (String?)`（面向欧美保险理赔/报税及东南亚/中东保修凭证存证）。
- [x] **状态机与 `Cost ÷ Time` / `Cost ÷ Use` 计算引擎（`OwnershipEngine`）**：
  - `Active` 持有天数 = `max(1, calendarDaysBetween(startOfDay(purchasedAt), startOfDay(now)) + 1)`（含购买当天计 1 天，避免除零）。
  - `Retired` 锁定天数 = `max(1, calendarDaysBetween(startOfDay(purchasedAt), startOfDay(endedAt ?? now)) + 1)`。
  - `Sold` 净成本 = `max(0, price - (soldPrice ?? 0))`，按卖出日锁定天数与日均成本。
  - `PerUse` 单次成本 = `netCost / Double(max(1, usageCount))`（满足鞋服/户外装备/相机等低频耐用品真实摊薄）。
  - **在役汇总指标**：总持有价值 `totalHeld`（按主币种或分币种汇总）、总每日摊销 `dailyBurn = sum(activeItems.dailyCost)`、平均持有天数 `avgDaysHeld`。
- [x] **多币种与地区格式化引擎（`CurrencyFormat`）**：
  - 严禁硬编码 `"$"` 或固定小数点；统一走 Swift `FormatStyle.Currency`。
  - **零小数币种适配**：日元（`JPY`）、韩元（`KRW`）、越南盾（`VND`）等自动隐藏无意义 `.00` 小数位；支持欧陆逗号小数与后置币符（`1,99 €`），长数字（如 `₩2,500,000`）UI 强制 `minimumScaleFactor`。
- [x] **正向里程碑与保修计算**：
  - 里程碑阶梯表：`[100, 50, 20, 10, 5, 2, 1, 0.5, 0.25, 0.1]`（按当前货币单位自适应）。
  - 计算已跨过的里程碑及达成天数、距离下一个里程碑还需持有多少天（`ceil(netCost / nextThreshold) - currentDays`）。
  - 保修期剩余天数与状态（有效 / 30 天内即将到期 / 已过保）。
- [x] **数据层 & 商业化限额（`LongownData`）**：
  - `PlanLimits`：免费版 `maxActiveItems = 10`（已归档 `Retired`/`Sold` 不占活跃名额，鼓励正向归档！）；Pro 买断无限数量 + iCloud 同步 + CSV/JSON 导出。
  - `WidgetSnapshot`：纯值快照结构体，供 App 写入 App Group 并通知 Widget 刷新。
  - `CSVExporter` & `BackupCodec`：ISO 8601 日期、英文表头与字段格式，支持全量备份与恢复。
- [x] 编写完整 `CoreTests` 与 `DataTests`，在本机 `swift run` 验证 100% 通过。
- **Status:** done (2026-12-08)

### Phase 2：`LongownUI` 设计系统与核心视图（对齐 Deeplog 质感）
- [x] **Theme 与 DesignTokens**：
  - 复用 Deeplog 8 套低饱和主题（默认 `Blue Hour` `#0E1116` + `#9ED4F2`，浅色默认 `Sage` `#F5F2EB` + `#8CAD8C`，次级文字统一 `foreground.opacity(0.6 / 0.4)`）。
  - 所有金额与天数字体一律 `.monospacedDigit()` 防抖动。
  - **RTL 原生约束**：全部布局使用 `.leading` / `.trailing` 与语义化组件，禁止写死左/右物理坐标，确保后续阿拉伯语（中东）零布局返工。
- [x] **核心页面开发（对照 v2 原型图）**：
  1. `ItemsView`（首页）：顶部 Daily Burn 汇总卡 + `Active / Archived` 分段 + 物品卡片列表（缩略图/首字母徽标、名称、持有天数、购买价、大字日均成本）。
  2. `AddEditItemSheet`（极速录入）：相机拍照 / 相册选择（`PhotosPicker`）、名称、价格、购买日期（默认今天）、分类胶囊（Tech / Gear / Home / Clothing / Consumable）、可选保修到期日、底部实时预览起始日均成本。
  3. `ItemDetailView`（物品详情）：大图/徽标卡、大字 `$X.XX / day`、持有天数与总投入、正向里程碑进度条、保修倒计时、`Mark as Retired` / `Mark as Sold` 状态流转面板，以及 **突破里程碑/结清退役瞬间的「Share Card」强触发入口**。
  4. `ShareStudioView`（精细化分享与拉新引擎 · **MVP 1.0 核心**）：
     - **三套高审美海报模板**：① `Single Item Poster`（单品大字日均 + 实拍/徽标）；② `Milestone Journey`（从 Day 1 原价到今日低日均的阶梯对比小票卡，极具社交传播张力）；③ `Collection Snapshot`（我的长期主义 Top 3 大件总览）。
     - **用户刺激与传播细节**：
       - **隐私脱敏开关**：支持一键隐藏买入原价（仅展示持有天数与当前日均，消除欧美用户发 SNS 露富顾虑）。
       - **画幅一键切换**：支持 `3:4`（X/Reddit/小红书信息流）与 `9:16`（IG Story/Reels）。
       - **黄金触发时机**：达成整数日均里程碑（如 `< $1/day`、`365 days`）或完成 `Retired`/`Sold` 结单瞬间，直接给出「Preview Share Card」温和引导。
       - **克制拉新印记**：卡片底角留极简角标 `Longown · Cost Per Day`（高审美不丑陋，激发评论区主动询问 App 名）。
  5. `InsightsView`（洞察）：按品类分布条形图、历史里程碑墙、已归档物品总结（累计省下/回收多少闲置价值）。
  6. `SettingsView` & `PaywallView`：8 主题切换、默认货币/iCloud 开关、CSV/JSON 导出、克制买断付费墙（无倒计时/无焦虑营销）。
- **Status:** done (2026-12-08)

### Phase 3：持久化、照片存储、StoreKit 2 与 WidgetKit
- [x] **SwiftData + CloudKit + 照片存储**：
  - `@Model` 实体全字段设默认值或可选，严禁 `@Attribute(.unique)`。
  - 照片压缩后使用 `@Attribute(.externalStorage)`（随 CloudKit 同步，缩略图缓存至本地加快首页滚动）。
- [x] **StoreKit 2 买断制**：
  - 复用 `EntitlementSource` 协议 + `TimeoutResumeGate` 硬超时架构（`StoreManager` 仅以 `Transaction.currentEntitlements` 为真值源，支持退款实时撤销）。
- [x] **WidgetKit（`LongownWidget`）**：
  - **Small Widget**：Pinned 单个最关心大件的实时日均成本与持有天数。
  - **Medium Widget**：总 Daily Burn + Top 3 在役核心物品。
  - **Lock Screen Rectangular**：单件里程碑进度与日均成本。
  - 通过 App Group `UserDefaults` + `WidgetTheme` 实现深浅主题与主 App 严格同色。
- **Status:** done (2026-12-08)

### Phase 4：多语言国际化与 CI 全量验证
- [x] 首先完备英文 `en` 原生文案（符合欧美 BIFL 与理性消费表达）。
- [x] 接入 `Localizable.xcstrings` 多语言工作流（首批至少覆盖 `en`、`zh-Hant`、`ja`、`ko`、`de`、`es`、`pt-BR`、`fr` 等非大陆高净值海外市场）与 `LocalizationCoverageTests`。
- [x] 跑通 GitHub Actions 5-job（`test-and-build`、`widget-compile`、`storekit-test`、`screenshots`、`storekit-live`），并对 18 屏 UI 截图与 Widget 渲染图逐张肉眼验收。
- **Status:** done (2026-12-08)

### Phase 5：App Store Connect 上架与区域化定价
- [x] Developer Portal 注册 Bundle ID（`com.rocktier.longown` & `com.rocktier.longown.widget`），开通 App Group + iCloud/CloudKit + In-App Purchase。
- [x] App Store Connect 建 App（定名 `Longown - Cost Per Day Tracker`，**销售区域剔除中国大陆**），创建一次性买断 IAP 商品；基准价 $6.99 已设，**东南亚 PPP 细分仍待补**。
- [x] 复用 `compose-store-screenshots.swift` 生成暖纸白撞色 6.9" 宣传图 10 张，配置多语言元数据与隐私政策 URL，完成提审（App + IAP 同一提交单 `84cf3be9`，`WAITING_FOR_REVIEW`）。
- **Status:** rejected (2026-12-10，Guideline 2.1；待用户录屏后重提)

### Phase 7：1.1 商业化重塑、留存召回与增长闭环（1.0 过审后开新分支执行）
- [ ] **收紧免费限额与重塑 Pro 护城河**（解决 1.0 给 10 件过宽、转化动力不足问题）：
  - `PlanLimits.free` 活跃上限从 10 件收紧至 **3 件**（对 1.0 老用户已存数据做只读兼容，不删数据，新建第 4 件弹出付费墙 + 按需 3 天试用）。
  - 将 **进阶分享海报模板（锯齿小票 `Milestone Journey`、`Collection Snapshot`）、6 套进阶主题、PDF/CSV 导出** 明确划入 Pro 门禁（保留基础单品分享海报免费可用，保证拉新口不断）。
- [ ] **里程碑与保修本地通知召回（解决「录完就忘」留存漏洞）**：
  - 纯本地 `UNUserNotificationCenter` 排程：在物品即将跌破 `$1.00/day`、`Owned 365 days` 或保修到期前 30 天发一条克制通知，点击直达详情或分享海报页（既拉 D7/D30 留存，又触发分享）。
- [ ] **东南亚 PPP 阶梯定价（ASC API）**：下调 `ID` / `VN` / `TH` / `PH` / `MY` 等地区买断价格，提升新兴市场转化。
- [ ] **多币种汇总准确度修复**：同一列表存在多种货币时，区分主币种展示或按离线基准汇率/分币种提示，杜绝 `$` 与 `¥` 直接相加失真。
- [ ] **真机四项实测 + 1.1 `en-US` What's New 补全**。
- **Status:** pending
