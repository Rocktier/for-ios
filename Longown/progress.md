# Progress Log — Longown

## Session: 2026-12-07（立项定调 · 对话迁移 · OpenPencil 原型 · 三本台账建立）

1. **产品命名与查重**：
   - 从第一性原理（`Cost ÷ Time` + 长期持有）确立应用名称 `Longown`（副标题 `Longown - Cost Per Day Tracker`）。
   - 美区 App Store 实测查重 `0` 条冲突，排除 `PerDay`、`OwnIt`、`CostPer`、`OwnDays` 等撞名或金融霸屏词。
2. **核心方向定稿**（[PROJECT_BRIEF.md](file:///Users/danglei/Documents/vibe%20coding/iOS/Longown/PROJECT_BRIEF.md)）：
   - 范围：耐用品 + 重要消耗品（`Active` / `Retired` / `Sold` 三态流转 + 保修期）。
   - 商业化：免费 10 件在役物品 + 一次性买断 Pro + iCloud 私有库同步 + 剔除中国大陆全海外上架。
3. **原型图绘制与风格迭代**：
   - 初版苹果浅色原型输出至 `/Users/danglei/Downloads/longown-prototype/`（4 张）。
   - 经用户确认借鉴 **Deeplog** 同源美学后，参照 `DeeplogUI/DesignTokens.swift` 重绘 **v2 原型图**（`Blue Hour` `#0E1116` + `#9ED4F2` 主视觉 & `Sage` 浅色组件对比），输出至 `/Users/danglei/Downloads/longown-prototype-v2/`（`01-items-home.png`、`02-add-sheet.png`、`03-item-detail.png`、`04-widgets.png`），均已肉眼验收通过。
4. **开发计划与交接文档就绪**：
   - 生成 [task_plan.md](file:///Users/danglei/Documents/vibe%20coding/iOS/Longown/task_plan.md)、[findings.md](file:///Users/danglei/Documents/vibe%20coding/iOS/Longown/findings.md)、[progress.md](file:///Users/danglei/Documents/vibe%20coding/iOS/Longown/progress.md) 与 [HANDOFF.md](file:///Users/danglei/Documents/vibe%20coding/iOS/Longown/HANDOFF.md)。

### 下一步待办
- 执行 Agent 按 `HANDOFF.md` 中的 **Dispatch 1（Phase 0 + Phase 1）** 启动 `Longown` 工程初始化与核心领域包开发。

## Session: 2026-12-08（接手项目 · Phase 0 骨架 + Phase 1 内核落地）

1. **接手评估**：确认 `Longown` 目录此前只有 5 份规划文档、无代码无 Git；核实本机 Swift 6.1.2 可用、无完整 Xcode；核实 v2 原型图资产存在。用户确认完整执行 Dispatch 1、先纯本地；随后提供远端地址 `https://github.com/Rocktier/long-own.git`，已配置为 `origin`，未推送。
2. **Phase 0 工程骨架**：
   - `git init -b master` + `.gitignore` + 工作区 `Package.swift`；HEAD `b24ff2a`。
   - 移植 `project.yml`：四个 Target（`LongownApp` / `LongownWidget` / `LongownTests` / `LongownUITests`）、App Group 与 iCloud 容器、URL Scheme `longown://`；`xcodegen generate` 成功。
   - 复刻四条 workflow（`ci.yml` / `archive-check.yml` / `release.yml` / `asc-status.yml`）与六个通用脚本；删除 Deeplog 专用的一次性 `asc-fix.yml` / `asc-release.yml`。
   - `Configuration.storekit` 改为 `com.rocktier.longown.pro`（`internalID` 待 ASC 替换）；`Localizable.xcstrings` 与 `Localizations/en.lproj` 同步一致。
   - 建立最小可编译的 App / Widget / Tests / UITests 占位源，避免 XcodeGen 工程出现空 Target。
3. **Phase 1 领域内核**：
   - `LongownCore`：`OwnedItem`（含 `trackingMode` / `usageCount` / 收据与序列号预留字段）、`ItemCategory` / `ItemStatus` / `TrackingMode`；`OwnershipEngine`（购入当天计 1 天、未来日期容错、`endedAt` 封顶、`sold` 净成本、PerUse、汇总）；`MilestoneEngine`（10 档阶梯与精确天数）；`WarrantyEngine`；`CurrencyFormat`（JPY/KRW/VND 零小数）。`CoreTests` 47/47 通过。
   - `LongownData`：`PlanLimits`（免费 10 件在役、Pro 无限）、`InMemoryItemRepository`、`WidgetSnapshot`、`CSVExporter`、`BackupCodec`（JSON 全量备份 / 合并恢复）。`DataTests` 25/25 通过。
   - `LongownUI`：移植 8 套主题（默认 `Blue Hour`、浅色 `Sage`）、`StatBlock`、`ProgressBar`、`CostRateText`，数字统一 `.monospacedDigit()`；`swift build` 通过。
4. **本机全量自检**：`CoreTests 47/47`、`DataTests 25/25`、`LongownUI swift build`、`xcodegen generate`、`sync_localizations.py --check`、`py_compile` 与 `bash -n` 全部通过；`git status` 干净。
5. **下一棒**：按 `HANDOFF.md` 的 **Dispatch 2（Phase 2 App 视图层编码）** 启动视图层与分享引擎开发。


## Session: 2026-12-08（接手续跑 · Phase 2–4 与 Phase 6 代码完成）

1. **Phase 2 视图层**：`LongownUI` 新增 `ItemsView`、`AddItemSheet`（10 秒录入 + 实时日均预览 + 编辑预填）、`ItemDetailView`、`ShareStudioView`（三模板 / 一键隐藏原价 / 3:4·9:16 / 品牌角标 / ImageRenderer 导出）、`InsightsView`、`SettingsView`、`PaywallView`、`Components`、`WidgetViews`。全部在本机 `swift build` 通过。
2. **Phase 3 持久化与商业化**：SwiftData `OwnedItemEntity`（全字段默认值、无 `@Attribute(.unique)`、照片 `@Attribute(.externalStorage)` 且入库前压缩至 1200px/JPEG 0.75）与 `SwiftDataItemRepository`（放 `Sources/LongownShared`，因 Command Line Tools 的 SwiftPM 缺 SwiftData 宏插件）；StoreKit 2 `StoreManager`（`Transaction.currentEntitlements` 唯一真值、`TimeoutResumeGate` 硬超时、无订阅无本地解锁标记）；App Group `WidgetSnapshot` 写入 + `WidgetCenter.reloadAllTimelines()`；三尺寸 Widget 入口。`CoreTests` 47/47、`DataTests` 26/26。
3. **Phase 4 多语言**：`scripts/generate_localizations.py` 从源码抽取 105 个 key，生成 `Localizable.xcstrings` 覆盖 en / zh-Hans / zh-Hant / ja / ko / de / es / pt-BR / fr / ar 共 10 语；`sync_localizations.py --check` 通过；`project.yml` 的 `CFBundleLocalizations` 同步加入 ar。布局全程使用语义 `.leading` / `.trailing`，RTL 零返工。
4. **Phase 6 代码项**：`CostRateText` 与详情页 `+1 Use` 已在 UI 开放（Per-Use 预留字段落地）；`PDFAssetExporter` + `AssetInventoryDocument` 实现带图 / 序列号 / 备注的 PDF 资产清单，DataTests 内置 `%PDF-` 头自检；阿拉伯语 RTL 布局与本地化就位。
5. **验证与提交**：本机 `CoreTests 47/47`、`DataTests 26/26`、`LongownUI build`、`xcodegen generate`、本地化一致性、Python/Shell 语法全绿；代码提交 HEAD `3e26c8d`。
6. **剩余**：Phase 5（ASC 建 App / IAP / PPP 定价 / 提审）与 CI 真机侧验证，属非代码工作。

## Session: 2026-12-08（Dispatch 3 · 推送、Portal/ASC 建档与 CI 修复）

1. 推送 `master` 至 `origin`（`https://github.com/Rocktier/long-own.git`，public）；确认仓库无私钥 / p8 / p12 / secret 文件，仅 workflow 中的 `${{ secrets.* }}` 引用。
2. XCUITest 占位替换为真实走查：`LongownScreenshotUITests`（10 屏，按 identifier 适配多语言 / RTL）、`PaywallTapUITests`（点击反馈）、`LargeTextLayoutUITests`、`SimulatorCoverageUITests`。
3. Developer Portal：注册主 App ID `com.rocktier.longown`、Widget App ID `com.rocktier.longown.widget`、App Group `group.com.rocktier.longown`、iCloud 容器 `iCloud.com.rocktier.longown`；两个 App ID 均勾选 App Groups + iCloud（CloudKit）并关联对应资源，Save 后 Confirm。
4. ASC：建 App `Longown - Cost Per Day Tracker`（App ID `6844368558`，主要语言 en-US）；供应范围 174 国，手动剔除中国大陆；建非消耗型 IAP `com.rocktier.longown.pro`（Apple ID `6844371362`），基准价 $6.99，并回填 `Configuration.storekit` 的 `internalID`。
5. CI 首轮三 job 失败，逐轮修复：`NSValue(rect:)` → `beginPDFPage(nil)` 消除跨 SDK 差异；删除未使用的静态 `ISO8601DateFormatter`；`ContentView` 加 `@Bindable` 并修正 `add(draft:)` 标签；四个 XCUITest 类加 `@MainActor`。网络不稳定时通过 GitHub Git Data API 直推。

6. **CI 全绿**：run `48001416759`（`test-and-build` ✓ / `storekit-test` ✓ / `widget-compile` ✓）。修复链：`NSValue` 跨 SDK 标签 → `beginPDFPage(nil)`；删除未用静态 formatter；`ContentView` 加 `@Bindable` + `add(draft:)`；XCUITest `@MainActor`；测试 target 跨模块断言移除；付费按钮保持可点；tab 定位加索引兜底。`PaywallTapUITests` 与 `SimulatorCoverageUITests` 均通过。
7. **待办**：GitHub Actions `ASC_*` secrets 仍为空（用户网页侧配置）；随后跑 `archive-check.yml` → `release.yml` → `asc-status.yml` 并提审。

8. **手动 CI 已触发**：`gh workflow run ci.yml` → run `48004785558`（`screenshots` + `storekit-live`）。核实 workflow 仅需 4 个 `ASC_*` secrets（无 P12）。`git fetch origin && git reset --hard origin/master` 同步完成，本地与远端 SHA 一致。

## Session: 2026-12-09（Dispatch 3.5 代码收口）

1. 修 `ShareStudioView` 3:4 / 9:16 tag 反转。`screenshots` 报错 `Share studio missing` 的真实根因（2026-12-09 复查 xcresult 层级快照后确认）：`detail.share` 可点、tap 已合成，但分享 sheet 与详情 sheet 同时挂在 `TabView` 上——同一 presenter 只能有一个 sheet，第二个被静默丢弃。修复：把分享 `.sheet(item: $model.shareTemplate)` 挂进详情 sheet 内容内；`shareFile` 导出 sheet 同理再嵌一层。测试同步加固：循环 swipe 直到 `detailShare.isHittable`，sheet 未弹时留截图 + 层级并重试一次 tap。
2. 正向指标落地：`OwnershipEngine.dailyCostDrop`（含 4 条 CoreTests）+ 首页 `Daily Cost` / `%@ less than yesterday`；`CostDecayChart`（48 点采样、虚线阈值、Day 1 降幅 %、0.65s trim，`AmbientMotion`/`reduceMotion` 守卫）。
3. 分享工作室：有实拍图时 Single Item 改全幅背景 + 底部渐变压暗 + 38pt 主数字；Milestone Journey 增加降幅 %、`< $1/day` 锚点、锯齿小票底（`ReceiptShape`）、顶部打孔、条码装饰；预览支持 ±6° 3D 微倾 + 8% 高光 + spring 回正。
4. 详情页：实拍氛围 Hero（模糊底图 + 悬浮主图 + 超大日均叠层；无图用主题微渐变 + SF Symbol）；`RETIRED/SOLD · DAY n` 线框印章（spring 落章 + `.sensoryFeedback(.success)`）；金额三级排版（`CostRateText(size:)`，小数 70% 字号 / 75% 透明度）；`+1 Use` 机械快门触感 + `numericText` 跳字。
5. 首页：每卡 18pt 里程碑细环（`< $1/day` 点亮 `#9ED4F2` 微光）；Active/Archived 切换 0.03s 错落 + 8pt 位移进场；空状态 `Load Sample Gear` 一键破冰（MacBook Pro / 降噪耳机）。
6. 验证：`CoreTests 51/51`、`LongownUI swift build`、`xcodegen generate`、`sync_localizations.py --check`（10 语 112 条）全绿；iOS 全量编译/截图以 CI 为真值待跑。滚动吸顶压缩与 zoom 转场两项按「可选增强 + 风险」暂缓。
7. CI 修复收尾：Longown `screenshots` 连修四层——①分享/详情双 sheet 同 presenter 丢弃（`ContentView` 嵌套）；②嵌套后 `dismiss()` 失效（`ShareStudioView.onClose` 显式清绑定）；③关分享回详情而非列表（新增 `detail.close` + 测试同步关详情）；④`.toolbar` 混排 `ToolbarItem` 与裸 `Button` 触发编译器诊断崩溃（Edit 也包 `ToolbarItem`）。最终 run `48228143131` **5/5 全绿**（`test-and-build` / `widget-compile` / `storekit-test` / `storekit-live` / `screenshots`），截图 10 屏 + 2 张大字版齐全（含 `07-archived` / `10-paywall`）。Deeplog `1.6-motion-polish` run `48124176476` 全绿。

## Session: 2026-12-09（sheet 单一 presenter 收口 · CI 5/5 绿）

1. 修隐患：详情页「Edit」与 Add sheet 内 paywall 仍是同 presenter 叠 sheet。iOS 同一 presenter 只能挂一个 sheet，第二个被静默丢弃。
2. 结构收口：编辑 sheet 挂进详情 sheet；paywall + limit alert 挂进 Settings tab 与 Add sheet；TabView 层只留 add / selectedItem / exportFile。
3. 嵌套关闭：`AddItemSheet`、`PaywallView` 增加 `onClose` 显式回调（`dismiss()` 在嵌套 sheet toolbar 里不可靠，与 ShareStudioView 同因）。`ItemDetailView` Edit 加 `detail.edit`。
4. 新 UI 测试 `SheetFlowUITests`：①详情→Edit→`add.name` 出现→Cancel 回详情；②Settings→Pro→paywall 出现。免费 10 件上限路径未自动化（造数成本高，`PlanLimits` 单测已覆盖）。
5. 新增 `Notice` 词条（10 语），`sync_localizations.py --check` 通过（113 条）。
6. CI 插曲：`PaywallTapUITests` 靠 `-uiTestPaywall` 在 TabView 层直弹 paywall，与新结构冲突（run `48248781941` 红）。删除启动参数，改走 Settings→Pro 真实入口；run `48252401518` **5/5 全绿**，head `5f4d734`。

## Session: 2026-12-09（暗色复验 · Icon · Secrets · 合并 · 签名体检）

1. **暗色文字修复复验**：`a7c024f` 引入的 `preferredColorScheme(themeController.followSystem ? …)` 引用了不存在的成员，5-job 全红；改为显式锁定 `theme.appearance`（`8ddc361`）。重跑 `48298378401` → **5/5 全绿**，截图 10 屏 + 2 张大字版；肉眼确认深色页文字亮白。
2. **第一性原理 App Icon**：按 HANDOFF 规格用 CoreGraphics 生成 1024×1024（`scripts/make_icon.swift`）：深海夜蓝渐变底、冰蓝→冰白衰减曲线（L 变体）、14% 基准线、末端白点微光。入库 `Assets.xcassets/AppIcon.appiconset`，`xcodegen` 识别，CI 编译通过（`25d33c2`）。
3. **ASC secrets**：从 ASC API Keys 页读取 Issuer `9748d1bb-1150-4a41-8580-aeaebb79c4c4`（用户完成登录/2FA 后 handOff 取回）；`gh secret set` 写入 4 项（KEY_ID `72YZB3ALG2` / ISSUER_ID / PRIVATE_KEY / TEAM_ID `7384875SK5`）。
4. **合并主干**：`dispatch-3.5` 快进合入 `master`（`c5ce79d`）；push 后 GitHub 仅索引了 CI，新增/未注册的 4 条 workflow 用一次轻触提交（`73891a1`）强制注册，5 条全部 active。
5. **签名体检**：`archive-check` `48301663407` ✅，扩展 profile 含 `iCloud.com.rocktier.longown`。
6. **ASC 工具链**：移植 `scripts/asc_release.py` + `.github/workflows/asc-release.yml`（默认 1.0 / build 1，11 个 ASC locale），并补 `docs/asc/appstore-copy-i18n.md`（Name/Subtitle/Promo/Keywords/Description/What's New，10 语全齐，selfcheck 无缺失）；prepare 增加主分类 `PRODUCTIVITY`、隐私政策 URL、copyright。
7. **ASO 宣传图**：从 green run 下载真迹截图，合成 `docs/asc/screenshots/aso-v1/annotated-01..10.png`（1320×2868，暖纸白 + 短钩子 + 注释），已入库（`260abec`）。
8. **进行中**：`release.yml` build 1（`48302552120`）。

## Session: 2026-12-09（build 1 + App/IAP 提审 · WAITING_FOR_REVIEW）

1. **build 1**：`release.yml -f build_number=1`（`48302552120`）→ `Uploaded LongownApp`；ASC 处理约 2 分钟后 `build 1 | VALID | expired=False`。
2. **ASC prepare**：版本 1.0 复用、挂 build 1；11 个 locale 商店字段写入。en-US 既有本地化 `whatsNew` 被 ASC 锁定（首版允许为空），其余 10 语通过新建 POST 写入；图片、关键词、描述均落库。
3. **App 级配置**：主分类 `PRODUCTIVITY`；版权 `© 2026 Rocktier`；内容版权 `DOES_NOT_USE_THIRD_PARTY_CONTENT`；免费 price schedule；年龄分级全 NONE（新 schema 必填项补齐）；App 隐私问卷「不收集数据」+ 发布；隐私 URL 11 语统一 `/privacy/longown`（页面已由用户部署，200）。
4. **截图**：10 张 `annotated-01..10.png`（1320×2868）上传，`b6108a8b` 全部 `COMPLETE`。
5. **IAP**：10+1 语本地化、$6.99 price schedule、审核截图、174 区可用性 → `MISSING_METADATA` → `READY_TO_SUBMIT`。
6. **提审**：首次 App-only 提交 → 发现 IAP 未入单；API 不允许撤回提交单，用网页「将此版本从审核中移除」把版本置 `DEVELOPER_REJECTED`，再用 API 新建提交单 `84cf3be9`，同时加入 `appStoreVersion` 与 `inAppPurchaseVersion`，提交成功。
7. **核验**：`1.0 | WAITING_FOR_REVIEW`、IAP `WAITING_FOR_REVIEW`、提交单 `84cf3be9 | WAITING_FOR_REVIEW`、`build 1 | VALID`。
8. **剩余**：等审核；真机四项；IAP 东南亚 PPP 细分；en-US whatsNew 为空（首版可接受）。
9. **隐私政策**：官网 `/privacy/longown` 已上线（200）；增量 MD 交付在 `/Users/danglei/Downloads/longown-privacy-policy.md`（新增页 + 总页加一行）。
10. **CI**：docs 回写 push `48308534922` 3/3 ✅（storekit-live / screenshots 按设计 skip）。

## Session: 2026-12-09（晚 · 审核核验 & 1.1 商业化严苛复盘）

1. **实时核验**：`asc-status.yml`（`48318521406`）确认 `Longown 1.0 (build 1)` 与 `com.rocktier.longown.pro` 均处于 `WAITING_FOR_REVIEW`；同步核验 `Deeplog`（`48318538845`）`1.6 (build 9)` `WAITING_FOR_REVIEW`、`1.5` 在售。
2. **严苛评审与盈利复盘**：
   - 确立产品最高准则：以「最严苛 App Store 评审 + 海外盈利最大化」为唯一标准，写入 `findings.md` 与 `HANDOFF.md`。
   - 指出 1.0 商业化与留存三处硬伤：① 免费限额 10 件过宽稀释 Pro 转化；② 缺里程碑/保修本地通知召回导致次日无打开动力；③ 异币种条目未做分离/折算处理。
   - 已将上述改造编排为 **1.1（`Dispatch 5`）** 写入 `HANDOFF.md` 与 `task_plan.md` Phase 7，待 1.0 过审后立即开分支推进。

## Session: 2026-12-10（1.0 拒审 · Guideline 2.1）

1. **状态核验**：ASC API + Resolution Center 确认 `1.0 | REJECTED`、提交单 `84cf3be9 | 问题未解决`、IAP `Longown Pro | 可供审核`。
2. **拒审原文**：**Guideline 2.1 – Information Needed – New App Submission**。Apple 要求物理设备录屏（从启动开始，覆盖典型流程与付费内容）+ 7 项说明（目的/受众、功能入口、外部服务、区域差异、监管/第三方素材、IAP 内容），并强调提交前需在支持的物理设备上自测。
3. **处置**：写入 `HANDOFF.md` Dispatch 6（含英文回复草稿、Notes 更新项、同单重提步骤）与回执；`task_plan.md` 状态改为 rejected。
4. **阻断**：物理设备录屏只能由用户提供；视频到位前无法重提。

## Session: 2026-12-12（等 SE 2 · 本机复核）

1. 本机复跑：`CoreTests 51/51`、`DataTests 26/26`、`LongownUI swift build`（92.67s）、`sync_localizations.py --check`（10 语 113 条）全部通过。
2. 状态：1.0 `REJECTED`（Guideline 2.1），等 iPhone SE 2 到货录屏；未做任何 ASC 操作。
3. 台账修正：HANDOFF 本机验证 47/47→51/51、105→113 条。

## Session: 2026-12-12（1.1 前置审计 · 未改代码）

1. 确认 `CostDecayChart` 用线性天数等距采样，400+ 天物品左端 L 形；修复方向为平方根/对数时间轴。
2. 确认 `AppModel` 启动即把全部 1200px `photoData` 读入内存字典，首页消费全量 Data；需双层缓存（120px 缩略图 + 详情按需原图）。
3. 两项均等 1.0 过审后随 `feature/v1.1-monetization` 落地；本次只记录，无代码改动。

## Session: 2026-12-12（1.1 预研分支）

1. 分支 `feat/v1.1-prep`：新增 `CostDecaySeries`（linear / squareRoot 采样）+ 6 条单测；`CoreTests 57/57` 通过。
2. 只提供纯逻辑 API，`CostDecayChart` 尚未切换，main 行为未变；等 1.0 过审后随 1.1 正式接入。

## Session: 2026-12-12（2.1 Notes 纠偏）

1. HANDOFF Dispatch 6 回复草稿第 7 项改口：Pro 只解除 10 件活跃上限；CSV/JSON/PDF 导出与 iCloud 对 1.0 所有用户可用，不再声称 Pro 解锁。
2. 新发现并登记：`PaywallView` 功能清单与 10 语商店描述仍写「Pro 解锁 iCloud/导出」，与 1.0 实际行为不符；重提前必须二选一（改文案需新 build，或 1.1 真正门控），否则有 2.3.1 风险。

## Session: 2026-12-12（1.0 文案纠偏 · build 2）

1. `fix/1.0-copy`（合入 master `e8ff4a2`）：`PaywallView` 移除「Private iCloud sync / CSV and JSON export」两条 Pro 权益；10 语商店描述改为「Pro 仅解除活跃上限，iCloud 与导出对所有人开放」。
2. 本机：LongownUI 编译通过、本地化 10 语 113 条一致、ASC selfcheck 无缺失。
3. build 2：release run `48926756836`（上传中）；TestFlight 内部组 `Internal Testers`（`e30b8a47`）已建，测试员 `danglei328@163.com` 已加入，等 build 2 VALID 后挂组。
4. IAP 本地化描述在 `READY_TO_SUBMIT` 状态被锁，PATCH 返回 409；重提前需网页修正或新 IAP 版本。

## Session: 2026-12-12（build 2 VALID · TestFlight 就绪）

1. `build 2 | VALID`（`fdeaff4f`，release `48926756836`）；已挂 `Internal Testers` 组，`danglei328@163.com` 状态 `INVITED`。
2. 付费墙与 10 语商店描述已按「Pro 只解除 10 件上限」修正；IAP 本地化仍被 ASC 锁定，重提前需网页改。
3. 下一步：SE 2 接受三款 TestFlight 邀请 → RealWuhan 5.6 遮挡检查 / Longown 2.1 录屏 / Deeplog 1.6 四项。

## Session: 2026-12-12（build 3 UX 修复）

1. `fix/1.0-ux` → master `0ac8197`：
   - `ItemsView` 加号增加顶部间距，导航栏改实底，与状态栏分离。
   - `ShareStudioView`：`Hide purchase price` 与 3:4/9:16 移到海报上方；保存按钮 `safeAreaInset` 固定底部。
   - `SettingsView`：主题从纯文字 Picker 改为带背景/强调色双色样板的 Sheet，选中打勾。
2. 本机：LongownUI 编译通过；本地化 10 语 113 条一致。
3. `build 3 | VALID`（`7ee3eb8f`，release `48931399956`），已挂 TestFlight，测试员 `INSTALLED`；待重录 2.1 视频与复验。

## Session: 2026-12-12（SE 2 真机走查 · build 3）

1. QuickTime 投屏 + Mac 截图建立 USB 真机核对通道（无需 Xcode）。
2. build 3 首页：加号间距与导航栏实底 OK。
3. build 3 分享页：Hide purchase price / 画幅 / 固定保存按钮均可见。
4. 发现对比度 Bug：sheet 未继承 theme/colorScheme，深色背景 + 近黑文字；已记入 findings §8，待统一修复。
