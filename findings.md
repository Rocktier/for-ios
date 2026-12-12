# Findings & Decisions — Longown

<!-- Longown 项目的外部记忆库。记录需求决策、设计令牌与从 Deeplog 继承的防坑红线。 -->

## 0. 产品最高准则（盈利与严苛评审铁律）

1. **唯一目的**：所有功能、UI、文案与定价只服务一个目标——**在除中国大陆以外的海外市场实现持续盈利与最大化商业回报**。
2. **严苛评审角色**：绝不迎合、不报喜不报忧；优先暴露影响留存、转化率、ASO 获客与审核通过率的硬伤（例如：免费额度过大导致无人付费、缺少召回导致 D7 归零、多币种汇总失真、免费功能过多稀释 Pro 价值）。

## 1. 产品与商业化核心决策（2026-12-07 确认）

| 决策项 | 最终结论 | 原因与依据 |
|---|---|---|
| **应用名称** | `Longown`（副标题：`Longown - Cost Per Day Tracker`） | 第一性原理拆解为 `Cost ÷ Time` + 长期持有。美区 App Store 实测搜索结果 `0` 条，完全避开 `PerDay`/`OwnIt`/`CostPer`/`OwnDays` 等重名或金融巨头干扰。 |
| **目标市场** | 除中国大陆外的全部区域（美/欧/日/韩/港台） | 避开国内严格审核；切中海外 **Cost Per Wear / BIFL (Buy It For Life) / Home Inventory** 心智。 |
| **物品与状态模型** | 耐用品 + 重要消耗品通吃；三态流转（`Active` / `Retired` / `Sold`） | 解决消耗品停用后日均失真痛点，同时满足二手回血计算净成本（`max(0, 买入价 - 卖出价)`）。 |
| **商业化模式** | 免费限额（10 件 Active 物品）+ 一次性买断 Pro | 海外独立工具用户极度反感订阅制；已归档物品（`Retired`/`Sold`）不占用 10 件在役免费额度，形成正向激励。 |
| **隐私与同步** | 无后端账号（Privacy-first），纯本地 SwiftData + iCloud 私有库 | 照片、收据和消费数据不经第三方服务器，既降低运维成本又契合海外隐私诉求。 |
| **分享与自然裂变** | **MVP 1.0 核心获客引擎（`ShareStudioView`）** | 分享不是附属功能，而是最强的拉新来源：提供 3 套模板（含阶梯对比小票卡）、一键隐藏原价、3:4/9:16 切换、里程碑/退役结算瞬间温和触发，配克制 `Longown` 品牌角标。 |
| **视觉美学** | 借鉴 **Deeplog** 同源家族风格（默认 `Blue Hour` 深色 + `Sage` 浅色） | 告别刺眼荧光绿和廉价边框，用低饱和主题 + 单色透明度层级 + `monospacedDigit()` 建立独立精品质感。 |

---

## 2. 视觉设计令牌（对齐 DeeplogUI）

- **默认深色主题 `Blue Hour`**：
  - 背景 `#0E1116`（`rgb(0.055, 0.067, 0.086)`）
  - 卡片表面 `#161B22`（边框 `rgba(245, 245, 245, 0.08)`）
  - 强调色 `#9ED4F2`（低饱和冰蓝，高亮按钮文字统一近黑 `#141414`）
  - 文字层级：`#F5F5F5`（主）/ `60%`（次）/ `40%`（全大写追踪标签，如 `DAILY BURN`、`MILESTONE`）
- **默认浅色主题 `Sage`**：
  - 背景 `#F5F2EB`（暖米白）、强调色 `#8CAD8C` / `#5D7B5D`（鼠尾草绿）、文字 `#262626`。
- **OpenPencil 原型资产**：
  - `/Users/danglei/Downloads/longown-prototype-v2/`（`01-items-home.png`、`02-add-sheet.png`、`03-item-detail.png`、`04-widgets.png` 及对应 `.fig` 文件）。

---

## 3. 从 Deeplog 继承的硬架构与避坑指南

1. **本机无 Xcode 长期约束（全量构建/发包完全借鉴 Deeplog）**：
   - 本机（M1 MBP）仅安装 Command Line Tools，**没有完整 Xcode 与 iOS Simulator**。
   - **纯 Swift 包（`LongownCore`、`LongownData`、`LongownUI`）**：通过声明 `.macOS(.v14)` 在本机直接用 `swift build` / `swift run` 进行秒级本地验证。
   - **iOS 编译、XCUITest、StoreKit 测试与全部发包链路**：100% 交由 **GitHub Actions（`macos-26` runner）** 执行，完整复刻 `Deeplog` 验证过的工作流体系：
     - `ci.yml`：`test-and-build`、`widget-compile`、`storekit-test`、按需 `workflow_dispatch` 跑 `screenshots` 与 `storekit-live`。
     - `archive-check.yml`：无上传签名与扩展 provisioning profile 体检。
     - `release.yml`：云端 `xcodebuild archive` → `export` → 自动上传 App Store Connect / TestFlight（复用 `prune_api_dev_certs.py` 自动清理孤儿 API 开发证）。
     - `asc-status.yml`：只读查询 ASC 版本、构建有效性、内购状态与证书余量。
     - ASC 网页端建版、多语言配置与提审全部通过 `ego-browser` + API 核验完成。
2. **SwiftData + CloudKit 硬约束**：
   - `@Model` 类内所有存储属性必须提供默认值或设为可选；**严禁使用 `@Attribute(.unique)`**（CloudKit 不支持唯一索引）。
   - 照片数据严禁直接内联为普通 `Data` 大字段，须采用 `@Attribute(.externalStorage)` 并写入前压缩（例如最长边 `1200px` JPEG `0.75`），首页列表显示缓存缩略图。
   - App 与 Widget 共享数据优先走 App Group `UserDefaults` 快照（`WidgetSnapshot`），避免在 Widget 扩展进程首次冷启构建沉重的 CloudKit 容器引起超时。
3. **StoreKit 2 权益防漏洞**：
   - `StoreManager.state` 唯一真值来源是 `EntitlementSource`（`Transaction.currentEntitlements`），严禁把「已购状态」缓存进 `UserDefaults` 导致退款后仍放行。
   - 获取商品与交易必须使用非结构化硬超时（`TimeoutResumeGate`），禁止用 `withTaskGroup`（会在 XPC 卡死时永远等待）。
4. **本地化防漏红线**：
   - `Resources/Localizable.xcstrings` 为唯一真值源，新增/修改文案后必跑 `sync_localizations.py --check`。
   - **严禁翻译** `accessibilityIdentifier`、CSV/JSON 导出的英文字段名、`longown://` URL Scheme。
   - 所有 SwiftUI `String(localized:)` 或 `LocalizedStringKey` 必须通过 `LocalizationCoverageTests` 自动化校验（覆盖率 100%、占位符匹配、译文不得等于英文 key）。
5. **Stacked PR 与 Git 推送避坑**：
   - 严禁在下游 PR 还开着时删除上游 PR 分支（会导致下游 PR 永久 `CLOSED`）；先改下游 base 再删上游分支。
   - 所有 UI 测试用动画（如有呼吸动效）必须受 `AmbientMotion.isUITesting` 守卫，防止 `repeatForever` 让 XCUITest 等空闲卡死。

## 4. 全球目标区域用户习惯审视与长期适配（2026-12-07 补充）

| 区域 | 核心用户心智与痛点 | 已采取的规划对策 |
|---|---|---|
| **欧美（US/EU/UK/AU）** | ① **Cost Per Wear/Use**（大衣/装备按天算不准，按次才准）；② **Home Inventory**（租房保险理赔与自由职业报税需留图/发票/序列号）；③ **反感订阅**。 | ① Phase 1 数据模型一次预留 `trackingMode`、`usageCount`、`receiptPhotoFilename`、`serialNumber`；② 1.1 开放 Per-Use 计次与带图 PDF 保险报告；③ 坚持一次性买断。 |
| **日韩（JP/KR）** | ① 「コスパ / 가성비」（性价比回本感）+ 断舍离；② **日元/韩元大面额数字无小数**（`¥198,000` / `₩2,500,000`）；③ 热衷在 X/INS 晒高审美极简图。 | ① `CurrencyFormat` 对 JPY/KRW/VND 强制 0 小数位 + UI `minimumScaleFactor` 防大数字溢出；② 1.1 复用 Deeplog 海报组件上线「回本分享卡」。 |
| **东南亚（SG/MY/TH/ID/VN）** | ① 购买力平价敏感（对 $6.99+ 一次性支付门槛高）；② 线下小票易褪色，拍照存保修凭证据强需求；③ 老机型存储偏紧。 | ① ASC 上架启用分区 PPP 阶梯定价；② 模型预留收据照片与保修期字段；③ 图片严格压缩 + 缩略图缓存。 |
| **中东（AE/SA 等阿语区）** | ① **RTL 从右到左布局**；② 贵重物品（名表/奢品/数码）序列号与资产盘点；③ 多语言下数字/币符隔离。 | ① Phase 2 UI 强制 `.leading`/`.trailing` 语义布局（禁写死左右），为 1.1 `ar` 上线零返工铺路；② 禁止手动拼货币字符串。 |

## 5. ASC API 实操记录（Longown 1.0，2026-12-09）

- **IAP v2 资源**：列表 `/apps/{id}/inAppPurchasesV2`；本地化 POST `/inAppPurchaseLocalizations`，关系名是 `inAppPurchaseV2`（不是 `inAppPurchase`）；价格表 POST `/inAppPurchasePriceSchedules`（不带 `/v2`），关系 `inAppPurchase` + `baseTerritory` + `manualPrices`（inline `inAppPurchasePrices`）。
- **IAP 可用性**：POST `/inAppPurchaseAvailabilities`，关系 `inAppPurchase` + `availableTerritories`（必须显式列出 174 个 territory，剔除 `CHN`）。
- **IAP 提审必须与 App 版本同单**：`reviewSubmissionItems` 支持 `appStoreVersion` 与 `inAppPurchaseVersion`；提交单进入 `WAITING_FOR_REVIEW` 后不能再加 item，API 也不能撤回（DELETE/PATCH false 均 403/409）。只能网页点「将此版本从审核中移除」，再从 API 重建提交单。
- **首版 en-US whatsNew 被锁**：既有 primary localization PATCH `whatsNew` 返回 409 `cannot be edited at this time`，且不可删除；其余语种新建时写入成功。首版允许为空。
- **年龄分级新 schema**：`ageRatingDeclarations` 只允许 UPDATE；必填布尔项：`unrestrictedWebAccess`、`lootBox`、`socialMedia`、`parentalControls`、`userGeneratedContent`、`messagingAndChat`、`advertising`、`gambling`、`ageAssurance`、`healthOrWellnessTopics`；枚举项用 `NONE`（含 `gunsOrOtherWeapons`）。`gamblingAndContests`、`augmentedReality`、`news`、`blockchain`、`casinoGambling` 已不存在。
- **App 价格免费**：`/appPricePoints?filter[territory]=USA` 找 `customerPrice=0.0`，POST `/appPriceSchedules`，inline id 用 `${...}` 形式。
- **提交前置**：copyright、`contentRightsDeclaration`、免费价格 schedule、App 隐私发布缺一都会在 `reviewSubmissionItems` 返回关联错误。

## 6. 1.1 本机审计（2026-12-12，未改代码）

- **CostDecayChart 线性时间轴已确认**：`Packages/LongownUI/Sources/LongownUI/CostDecayChart.swift` 的 `curvePath` 用 `day = 1 + t * (days - 1)` 等距采样。400+ 天物品在 `t≈0.05` 处就跌到今日价，左端呈 L 形；1.1 应改平方根/对数时间刻度。
- **照片内存尖峰已确认**：`AppModel` 启动时把所有物品的 `photoData`（1200px 原图，`@Attribute(.externalStorage)`）读入 `photos: [UUID: Data]`，`ItemsView` 首页直接消费全量 Data。百件带图物品在 3GB RAM 设备上存在 OOM 风险；1.1 需拆 `thumbData`（120px 列表缩略图）+ 详情页按需读原图。
- 两项均属 Dispatch 5，**等 1.0 过审后开 `feature/v1.1-monetization` 再动代码**；本次只做审计确认。

## 7. 1.1 预研产物（分支，未合 main）

- **`feat/v1.1-prep`（`8de343c`）**：`LongownCore/CostDecaySeries.swift`
  - `CostDecayScale.linear / .squareRoot` 与 `CostDecaySeries.points(netCost:daysHeld:samples:scale:)`。
  - 平方根轴把 400 天物品的中点从 Day 201 拉到 Day 101，早期下跌不再挤在横轴 5%。
  - `CoreTests` 新增 6 条，**57/57** 本机通过；未接 UI、未改 main 行为。

## 8. SE 2 真机复验（build 3，2026-12-12）

- ✅ 首页加号与状态栏已有间距；导航栏实底生效。
- ✅ 分享页首屏可见 `Hide purchase price` 与 3:4/9:16；保存按钮固定在底部。
- ❌ **对比度 Bug**：分享 sheet 控件区为深色背景，但「分享卡」「隐藏买入价」等默认文字呈近黑色（低对比）。根因是 sheet 未继承 `ContentView` 的 `colorScheme`/`theme` 环境：`ShareStudioView` 的 `@Environment(\.theme)` 回落到默认深色主题，而系统文字仍按浅色解析。修复方向：所有通过 `.sheet` 呈现的页面在根视图显式注入 `theme` 与 `.environment(\.colorScheme, …)`（分享、Add、Paywall、Edit 等），并加截图回归。
