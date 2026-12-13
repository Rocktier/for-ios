# Task Plan: Deeplog — 从 0 到可上架的 iOS 极简长期投入追踪应用

<!--
  WHAT: 整个项目的路线图，"磁盘上的工作记忆"。
  WHY: 多次工具调用后原始目标会被遗忘，此文件保持目标常驻。
  WHEN: 每个阶段完成后更新。
-->

## Goal

在 `/Users/danglei/Documents/vibe coding/iOS/Deeplog` 从零构建 Deeplog：一款面向海外市场、采用 Swift 6 + SwiftUI + SwiftData/CloudKit 的极简 iOS 长期投入追踪应用，第一阶段交付可直接提交 App Store 的 MVP。

## Current Phase

Phase 13 / 1.6 极致动效与审美精雕（2026-12-09）— **已合入 master、升号 1.6、build 9 `VALID`、ASC 已提审 `WAITING_FOR_REVIEW`**：
- 已落地：60 刻度 + 末端微光、`.numericText` 跳字 + 按压 0.97 + 触感、Deep Mode 入场/`PROMISE KEPT` 印章、海报 3D 微倾 + 高光、Insights 错落生长；`PROMISE KEPT` 8 语，目录 289 条
- 1.5 仍线上 `READY_FOR_SALE`（build 8）；`project.yml:85` 已升 `"1.6"`；build 9 `VALID`
- ASC：版本 `7881a02b` + 10 张带注释图 `COMPLETE` + 提交单 `6858a79f`，过审自动上线
- **剩余**：等审核；真机四项待验（转场手感、浅深零白闪、长词裁切、CloudKit/StoreKit 沙盒）；`ar` RTL 另立卡

## Governing Skills（本项目遵循的工作流）

| 技能 | 作用 | 状态 |
|------|------|------|
| **planning-with-files** | 用 `task_plan.md` / `findings.md` / `progress.md` 作为持久化工作记忆 | ✅ 已启用 |
| **superpowers-brainstorming** | 硬性门槛：写代码前必须完成设计并获用户批准 | ⏳ 本轮进行中 |
| superpowers-writing-plans | 设计批准后，产出详细实现计划 | ⏸ 待触发 |
| appforge-mobile-dev | iOS 原生开发专家角色（本会话 Expert） | ✅ 生效中 |

## Phases

### Phase 1: 需求整合 & 规划体系建立
- [x] 阅读 Grok 对话记录（31 轮）与 Gemini 纪要
- [x] 合并两份报告为唯一事实源 `docs/PROJECT_BRIEF.md`
- [x] 建立 planning 三件套（task_plan / findings / progress）
- [x] 解决命名决策（Deeplog）
- [ ] 用户审查并批准 `PROJECT_BRIEF.md` 基线
- **Status:** in_progress

### Phase 2: 设计（superpowers-brainstorming 门槛）
- [x] 探索项目上下文（当前代码为 0，已完成）
- [x] 逐条澄清待决问题（真机、账号、仓库、架构、MVP 范围）
- [x] 提出 2-3 个 MVP 实现方案与权衡（用户选 A）
- [x] 写设计规格文档到 `docs/superpowers/specs/2026-11-27-deeplog-design.md`
- [x] 规格自审（占位符/矛盾/模糊/范围）
- [x] 用户审查书面规格 → **已批准**（用户 2026-11-27 23:27「可以开始工作」）
- **Status:** complete

### Phase 6: 上架 & 交付
- [x] App Store Connect：App 记录（Deeplog - Practice Timer）+ IAP $6.99 + 剔除中国大陆
- [x] Release 管线：GitHub Actions archive→export→TestFlight（destination=upload 直传）
- [x] build 1.0 (1) 交付成功（ASC 送达确认邮件）；build 1.0 (2) 带 `ITSAppUsesNonExemptEncryption=false` 已上传（自动合规）
- [x] TestFlight：Internal Testers 群组 + 测试员（danglei328@163.com）+ 自动分发开启
- [x] build 1.0 (3)（最终代码：隐私专用页链接）上传成功并挂载到版本 1.0（run 46249364987）
- [x] ASC 元数据定稿：文案五字段（Grok 终稿）+ 审核备注/联系信息 + 类别（效率+生活）+ 年龄分级 4+（问卷 7 步修复 13 处错答）+ 隐私标签「未收集数据」+ 隐私政策专用页 URL + 截图 6 张（1206×2622 正确顺序）+ IAP 审核截图与备注
- [ ] **ASC 剩余 4 必填项（人工清单已交用户）**：定价免费 / App 信息内容版权问卷 / 版本页版权字段 / App 隐私「发布」→ 「添加以供审核」向导 What's New=`Initial release.` → 提交审核（App + IAP 一起）
- [ ] TestFlight 装包真机验证（清单见 README）
- **Status:** in_progress

### Phase 7: 1.1 素材（Phase 2 首批，CI 全绿 b10e6ed）
- [x] 分享海报：PosterView + SharePosterSheet（ShareLink/存相册），详情页工具栏入口
- [x] Shortcuts/App Intents：StartPractice/FinishSession/PracticeToday + 项目实体 + Siri 短语
- [x] Widget extension 正式进构建（app-extension target）+ Deep Mode Live Activity（锁屏/灵动岛）
- [ ] 分享海报第二入口（End sheet Save 后）
- [ ] Live Activity 深化：结束时刻展示回顾卡
- [ ] 洞察图表深化（brief 第二阶段）
- **Status:** in_progress

### Phase 8: 1.2「在场感」（规划见 `docs/plans/2026-12-01-deeplog-v1.2-experience-plan.md`）
- [x] **P0 数据可信**：Deep Mode 到点自动结束（`TimerEngine.autoFinishDate` + ticker/前台/启动三处收尾，裁到承诺时刻）
- [x] **P0 数据可信**：`PracticeSession.leftAppAt` 落地，「离开即中断」文案与代码一致（老数据退化为「没练满」兜底）
- [x] **P0 付费可用（判定层已全绿）**：`DeeplogTests` + CI `storekit-test` job，**13 条通过 / 0 skip**（CI `46901780257`）。`SKTestSession.buyProduct` 在 iOS 26 模拟器抛 `notEntitled`（FB23566876），退到 UI 测试进程也报 `SKInternalErrorDomain Code=3`——整个模拟器 StoreKit 测试子系统不可用。改为把来源抽成 `EntitlementSource` 注入，购买解锁/重装恢复/退款撤销/撤销记录/遗留标记全部机器断言。**仍要真机验「StoreKit 真给不给」这一层**
- [x] **P0 付费可用（UI 点击）**：`PaywallTapUITests` 开屏直达付费墙（`-uiTestPaywall`）→ 点 `paywall-buy` → 15 秒内任一可观测反馈且不崩即通过；实测落点 `system-sign-in`，1 passed / 24.3s（CI `46602699276`）。**只证明点击链路，不证明买到**——`xcodebuild test` 走 TestAction，scheme 的 StoreKit 配置挂在 LaunchAction 上不传给 App，商品读不到
- [x] **P0 发布**：1.1 发布方式已核对 = 自动发布（`AFTER_APPROVAL`）+ 立即全量 + 保留评分，过审后无需手动操作
- [x] **P1 恢复 Widget Extension**：`com.rocktier.deeplog.widget` 已注册（portal id `46ZR6XDJ79`）+ App Group `group.com.rocktier.deeplog` 已分配 → `project.yml` 取消注释、App target 补 embed 依赖、scheme 补 widget → `archive-check` run `46611311999` 验通签名链路（扩展 profile 的 `application-groups` 对上）
- [x] **P1 CI appex 断言**：`scripts/verify-widget-compile.sh` 编 App scheme → 断言 `PlugIns/DeeplogWidget.appex`（target 放开后直接校验真实配置，不再改写 spec）
- [x] **P1 Live Activity**：修 `Date()...end` 倒序必崩（双向钳制）；minimal 补时间；compact 去掉 maxWidth:44；结束态 `.default` 留回顾卡
- [x] **P1 Widget 三尺寸**：小=今日 / 中=今日+7 天柱+Start 深链 / 大=进度环+最近三条+7 天条；组件跟随 App 主题
- [x] **P1 到点通知**：`DeepModeNotifier`，权限在 Deep Mode 配置 sheet 里问
- [x] **P1 完成态视觉**：对勾改 `CheckmarkShape`（Path，笔画 12 与环等宽，占内径约一半）+ 环画完后淡入；设计稿 1:1 复用同一组坐标
- [x] **P2 里程碑一行字**：`Milestone.crossed` 跨档判定（10/25/50/100/250/500/1000/2500/5000），手动收尾与自动收尾两条路径都判定；累计用「结束后 − 本次时长」反推，不另存历史数
- [x] **P2 洞察深化**：近 N 天练习天数（同日去重/不足 1 分钟不计/窗外不计）、本月至今 vs 上月**同期**、分布行补绝对小时数、空状态不再画零值仪表盘
- [x] **P2 分享第二入口**：完成态 `completion-share` → SharePosterSheet，Done 仍是唯一主行动；里程碑只作 sheet 内说明，不画进图片
- [x] **P3 Dynamic Type**：`ImmersiveRing` 直径随字号缩放并封顶 340；倒计时/时钟 `@ScaledMetric` + 封顶 + `minimumScaleFactor`；`LargeTextLayoutUITests` 断言控制区不出屏
- [x] **P3 一年数据性能**：2920 条会话跑齐一屏聚合 = 47 ms（阈值 1 s，防 O(n²)）
- [x] **P3 组件三尺寸出图**：widget 视图搬到 `Sources/DeeplogShared`（App 与扩展同编译），`WidgetLayoutRenderTests` 用 `ImageRenderer` 按 170×170 / 364×170 / 364×382 渲 PNG 并存 attachment，断言尺寸 / 非空白 / 明暗跨度；空数据态另测一条。图由 `scripts/export-widget-pngs.sh` 导出成 `widget-renders` artifact 并逐张看过（`docs/widget-renders/round2/`）。**验布局，不验桌面合成与灵动岛**
- [ ] **P3 触觉语义统一**：手感断言不了，留 1.3
- [ ] **P3 主题切换零闪烁**：要眼睛看，留 1.3
- [ ] 三个待拍板项见规划文档第 8 节（暂按「乙：继续走 + 标记中断」实现）
- **Status:** P0/P1/P2 全部完成，P3 三项能机器验的已做（Dynamic Type / 性能 / 三尺寸出图）；剩下的全是真机才能验的那一层

### Phase 9: 1.3 设计与体验优化（Ive 减法 + Jobs 零摩擦，2026-12-03 启动）
- [x] **暂停态直接结束 + 精度修复**：`AppModel.activeSession` 统一运行/暂停未结束会话；解除 `TimerView` / `DeepModeView` 的 `.disabled(isPaused)` 限制；`EndSheetView` 用 `TimerEngine.totalSeconds` 计算当前总时长（含运行段）
- [x] **消除视觉噪音**：删 `DeepModeView` 假 Home indicator `Capsule` 与 `TimerView` `(immersive · no tab bar)`
- [x] **取消进入计时页自动弹键盘**：`TimerView` 移除自动聚焦，改为点击焦点框弹起；`DeeplogScreenshotUITests` 同步先 `tap()`
- [x] **Home 原地切换项目**：`HomeView` 顶栏在多活跃项目且未计时状态提供 `Menu` 切换（`AppModel.preferredProjectId`）
- [x] **Projects 列表去重补时长**：去掉常驻 `EditButton()`，`ProjectRow` 右侧补齐 `monospacedDigit` 小时数。
  复核发现：`List` 的 `onMove` 在 iOS 上只认编辑态拖拽，删掉唯一的编辑入口等于关掉 R1Q8 排序；
  已改为「长按任意项目 0.45s 进编辑态 + 右上角 Done」（commit `0ca6364`，手势命中待真机）
- [x] **纯累计环语义区分**：`ProgressRing` 在 `targetHours == nil` 时改用虚线刻度环，不与 100% 目标完成混淆
- [x] **ponytail 减法 & UI/HIG 修复（第二批）**：
  - `ProjectDetailView` 删重复标题与重复总时长，`ProgressRing` 统一随 `theme.accent`（项目色保留作列表圆点与分布条区分标签）
  - `SettingsView` CSV 导出改 `UIActivityViewController` 直弹，省掉空白中间 sheet；无记录时禁用导出
  - `PaywallView` / `StoreManager` 合并购买按钮并消除「无商品误走 restore」错位；补齐 `xmark` / `chevron.left` 44×44pt 热区与 `accessibilityLabel`
  - `NewProjectSheet` 补全主题背景与 `Target hours` 输入校验
  - `TimerView` / `DeepModeView` / `ProgressRing` 接入 `accessibilityReduceMotion`；提升低对比度次级文案至 `.secondary`
- [x] **触觉语义统一**：`Haptics`（开始=刚性 / 暂停=软阻尼 / 完成=成功脉冲 / 里程碑=重击+轻震 / 选择=刻度），
  AppModel 四处状态转移与 Projects 排序接入；遵循系统触感开关。**手感只有编译级证据，待真机**
- [ ] **主题切换零闪烁**（主题已在 init 同步读取，无启动闪烁；切换过程需真机眼看）
- [ ] **物理连续性与在场感深化（1.3 收口 → 建议转 1.4）**：Home→Timer `matchedGeometryEffect`（跨不过 `fullScreenCover`）、自由计时轨道微呼吸、交互式 Widget（`AppIntent` 原地 Start/Pause + widget iCloud entitlement + `DeeplogShared` 迁移）、StandBy 横屏适配
- **Status:** in_progress（CI `47481653577` 五 job 全绿：Core 96 / Data 84 / StoreKit 23 / UI 3 / Live 3 / Widget 编译 / 截图走查全部通过；仅剩真机 4 项硬验证与 1.3 发版升号）
- [x] **App Group store 迁移工具 + 开关（P2）**：`StoreMigrator` + `Persistence` 优先共享容器、
  失败退回旧库、`-legacyStore` 可回滚；`StoreMigrationTests` 3 条实跑通过，**真机容器写入与 CloudKit 承接行为待验**
- [x] **CI 阻塞根因修复 + 模拟器自动化补全（2026-12-04 晚 ~ 2026-12-05 午）**：
  - `EntitlementSource` + `StoreManager.fetchProduct` 改为 `TimeoutResumeGate` 非结构化硬超时，隔离单元测试宿主抢 `storekitd`；`StoreKitLiveTests` 扩 90s 冷启轮询；`HomeView` 补 `initial: true` 修冷启深链
  - 新增 `SimulatorCoverageUITests`（杀进程计时恢复 + `Reorder` 排序态开关）挂入 `ci.yml`
  - 新增 `scripts/prepare-ci-simulator.sh`（复用预装设备 + `no-boot` 先编后启 + `CoreSimulatorService` 自愈重启），run `47481653577` 全量 5 job 全部转绿
- **两轮修改复核结论（2026-12-03 夜）**：Google 两轮落码中 1 处真回归（排序）、1 处决策反转（取消自动聚焦）需登记、
  其余 44 个 hunk 与设计意图一致；UI/手势类改动仍只有编译级证据，没有真机证据

### Phase 10: 1.4+ 留存、本地化与生态演进（详见 `docs/plans/2026-12-03-deeplog-v1.3-benchmark-roadmap.md`）
- [x] **1.4 留存与转化**：
  - 时段画像 `Aggregation.hoursByTimeOfDay` / `dominantTimeOfDay`（按 `startedAt` 四时段，并列取固定顺序）
  - Deep Mode 承诺质量比 `deepModeCommitment`（沿用 `isInterrupted` 口径，无数据返回 nil）
  - 月度回顾 `monthlyReview`（当月时长 / 活跃天数 / 最多项目 / 高光焦点）+ Insights「Share month」海报入口
  - 以上 CoreTests 从 61 加到 96；Insights RHYTHM 两行
  - [ ] 可选到点清响（`SettingsView` 开关 + 单声低频，需真机听）
- [x] **1.4 数据主权**：
  - `BackupCodec` 版本化 JSON（格式名 + version，ISO 8601；高版本明确拒绝）
  - `BackupMerge` 只补缺失不覆盖；Settings「Export backup / Restore from backup」
  - `CSVImporter` 认 Toggl、通用 `Date/Project/Duration`、以及**自己导出的** `startedAt/hours` 三种表头
  - DataTests 从 26 加到 69
  - [ ] iCloud 同步透明度：SwiftData 不转发 Core Data 的同步事件，缺可信数据源，先不做
- [ ] **1.4 全球化**：日/韩/德/简繁中 `.xcstrings` 本地化（机械量大，截断需真机验）
- [ ] **2.0 生态扩张（商业化跑通后启动）**：macOS 菜单栏伴侣端（复用 Core/Data `.macOS(.v14)`）、Apple Watch 独立端与表盘复杂功能
- **Status:** pending（1.3 稳定且商业化验证后再依次排期）

### Phase 11: 1.4 任务卡（2026-12-06 开工，派单文档 `deeplog-v1.4-task-cards.md`）

> 派单文档说第一批 4 卡「几乎零冲突」，实测 Card 1 / 3 / 5 都改 `Sources/DeeplogShared/WidgetViews.swift`，
> 已重排为 `Card 0 →（Card 1 ∥）→ Card 5 → Card 3 → Card 2 → Card 4`。

- [x] **Card 0 工程底座**（PR #1 → `d4beecf`，CI `47596270801` 三 job 全绿，单测 34 条 0 失败）：
  - `PersistenceOptions` / `StoreLocation` 抽出，`-legacyStore` 回滚分支 6 条用例（含真开库验「不在共享位置建库、不搬旧库」）
  - `CompletionChime` 缓冲 4 条用例（默认关、约 600ms、峰值非零不削波）
  - `scripts/prune_api_dev_certs.py` + `release.yml` 打包前清理 `Created via API` 的孤儿开发证（只认 DEVELOPMENT + 精确 displayName）
- [x] **Card 1 本地化底座 + 简繁中**（PR #2 → `b106dd3`，CI `47600627717` / `47601919675` 全绿，单测 34 → 38 条）：
  - `Resources/Localizable.xcstrings` 为唯一可编辑源，`scripts/sync_localizations.py` 摊平成 `.lproj`（xcodegen 只认普通目录下的 `.lproj`）
  - 两个 target 补 `CFBundleLocalizations`（缺了文件在包里也不切中文），`knownRegions` / `DEVELOPMENT_LANGUAGE: en`
  - 4 条闸门：全条目简繁中 translated、占位符多重集一致、App/扩展各自 shipment、运行时开子 bundle 查得到
  - 覆盖 249 → 271 条（含 `AppModel` 18 处错误上下文、`Backup` / `CSVImporter` 4 条 `LocalizedError`）
- [x] **Card 5 StandBy 横屏适配**（PR #3 → `44c6b67`，CI `47605362337` 三 job 全绿，单测 34 → 38 条 0 失败）：
  - `SessionGlance` / `GlanceLayout` / `SessionGlanceView` 抽成纯值，锁屏/床头卡片第一次有非真机证据
  - `WidgetEntryView` 认 `showsWidgetContainerBackground == false` 即 StandBy：不画底色、白+强调色、数字独占一行居中
  - Live Activity 按 `activityFamily`（iOS 18）在 `.medium` 切床头排布，iOS 17 保持锁屏排布
  - 4 条渲染闸门（四角干净 / 重心居中 / accented 不塌 / 锁屏计时不被挤出）+ PNG 进 artifact；**图逐张看过**
  - 补 `"h today"` 简繁中（目录 271 → 272 条）
- [x] **Card 3 交互式 Widget + ControlWidget**（PR #4 → `c5ec91e`，CI `47610393465` / `47611531240` 全绿 + `archive-check` `47612796827` ✅）：
  - Portal：`com.rocktier.deeplog.widget` 开 iCloud/CloudKit，容器复用 `iCloud.com.rocktier.deeplog`（未新建），二次 Confirm 已点
  - `Persistence` / `Formatters` / `AppIntents` 挪进 `Sources/DeeplogShared`；Siri 短语留 App（`DeeplogShortcuts.swift`）
  - 中/大号 `Button(intent:)` 原地开练/暂停，`ActionChip` 两尺寸共用；`ControlWidget`（iOS 18+）控制中心一键启动
  - 扩展 entitlements 补 iCloud/CloudKit，`archive-check` 断言 profile 里必须有；`WidgetEntitlementsTests` 2 条静态闸门
  - **顺手修掉真缺口**：`handleForeground()` 不重读库 → 桌面开的会话切回 App 看不见；抽 `reloadFromStore()` + `ForegroundReloadTests` 2 条
  - 目录 271 → 275
- [x] **Card 2 日/韩/德 + ASC 多语言文案**（PR #5 → `7d7463f`，CI `47616397413` / `47617366457` 全绿，单测 47 → 49 条）：
  - `ja` / `ko` / `de` 各 275 条译文（825 条）全部 `translated`，`sync_localizations.py --check` 无漂移
  - 两处位置参数文案在译文侧整条改写成 `%1$lld` / `%2$@`（英语 key 仍用隐式），闸门按「种类 + 个数」多重集放行
  - 两个 target 的 `CFBundleLocalizations` 扩到六语；`testJapaneseKoreanGermanAreComplete` + `testAllSixLanguagesResolveAtRuntime` 入闸
  - 德语长词：洞察分节标题 / Widget 小号卡 9pt 行加 `lineLimit(1)` + `minimumScaleFactor(0.75)`；付费墙 CTA 与 Tab 实测放得下未动
  - `docs/asc/appstore-copy-i18n.md` 五语 × 六字段全表（实测 Name 14–24 / Subtitle 9–30 / Promotional 49–127 / Keywords 31–80 / Description 602–1699，全部未超限）
  - 裁切走查改成语言无关：新增 `testCaptureLocalizedScreens`（按 identifier + tab 索引定位）+ workflow 输入 `screenshot_language`，与英文 18 屏走查用 `XCTSkipIf` 互斥
  - 补丁（PR #7 → `52b89e5`）：`dismissPendingSystemAlert(in:)` 每张走查图前清掉相册权限弹窗——第一次跑绿的 artifact 里 `de-01` / `de-02` 整块被弹窗盖住，CI 绿不等于图对
- [x] **Card 4 `matchedGeometryEffect` 转场 + 微呼吸 + 零闪烁**（PR #6 → `258e715`，CI `47617090032` 三 job 全绿，单测 47 → 50 条）：
  - `fullScreenCover` 拆成 `ContentView` 根级 `ZStack` overlay，大环与核心数字走 `@Namespace` + `matchedGeometryEffect`（ReduceMotion 下传 `nil` 直接退化成不动）
  - 覆盖层底色用 `.identity` 瞬时铺满，只有环位移——否则动画前半程底下的 Home 还看得见，同屏两只环
  - `ImmersiveRing(breathes:)` 4.2s 16% 轨道微呼吸，`onChange(breathes/reduceMotion)` 归零再起，`AmbientMotion.isUITesting` 在 UI 测试下整段关掉
  - `dismiss` 空操作三处改回调（返回箭头 / 无会话 / 完成页 `onDone`），覆盖层补 `.accessibilityAddTraits(.isModal)`、底层 `.accessibilityHidden`
  - 主题切换用 `Transaction().disablesAnimations` 包，窗口根垫 `rootTheme.background` 抹掉 `preferredColorScheme` 变更那一帧系统底色
  - `AmbientMotionTests` 3 条（含 `-uiTestingDisable` 不被误判为 UI 测试）
- [x] **1.4 收口发版**：`project.yml` 升 1.4 → 升号后 CI 复验 → `release.yml` build 7 → ASC 五语 What's New 提审（完整派单见 `HANDOFF.md` Dispatch A）— 已完成并上线，后续 1.5 / 1.6 见 Current Phase
  - 走查已过：de `47625349327`（5/5 ✅）、ja `47625358139`（5/5 ✅），截图逐张看过无裁切；注：`47620308900` 为 PR #7 修复弹窗前的旧 run（已由补丁后两轮全绿覆盖）
  - 剩：升 1.4 + build 7 + 五语 What's New 提审（等用户点头）；真机还欠转场手感与主题一帧白的肉眼确认

### Phase 3: 实现计划（superpowers-writing-plans）
- [x] 调用 writing-plans 生成分步实现计划 → `docs/plans/2026-11-27-deeplog-implementation.md`（13 个 Task）
- [ ] 用户选择执行方式（本会话 subagent-driven / 新会话 executing-plans）
- **Status:** in_progress

### Phase 4: 工程搭建 & 核心功能实现
- [x] Task 1-3: 工程骨架 / 领域模型 / 计时引擎（commit 5c8d1f0-999d1e7）
- [x] Task 4-7: 聚合 / PlanLimits+Repository / CSV / UI Token+组件（25+26 测试绿）
- [x] Task 8a: Persistence + AppModel（focus/deepMode/plannedMinutes 字段）
- [x] 设计打磨：OpenPencil v0.1-v0.8 + grilling 19 题 + best-minds 复核（决策树闭合）
- [x] Task 8b: 页面 UI 全部落码（16 个视图文件，commit 75915a8）
- [x] Task 9: StoreKit 2（StoreManager）
- [x] Task 10: Widget（快照 + Provider）
- [x] Task 11: entitlements（iCloud 容器 + App Group）
- [x] Task 12: GitHub Actions CI
- [x] Task 13: README + CI 全量编译验证 ✅ **run 46120368374 全绿（53s，16 视图 + StoreKit + Widget 全部在真实 Xcode 下编译通过）**
- **Status:** complete

### Phase 5: 测试 & 真机验证
- [ ] 模拟器验证（等用户安装完整 Xcode → ios-simulator 插件可用：装进模拟器截图/UI 走查）
- [ ] 真机验证（后台计时恢复 / Widget / CloudKit 双设备 / StoreKit 沙盒 / Guided Access）
- [ ] TestFlight 分发
- **Status:** pending（依赖 Xcode 安装与真机）

### Phase 5: 测试 & 真机验证
- [ ] 单元测试（计时引擎、聚合逻辑）
- [ ] UI 测试 / 快照
- [ ] 真机验证（后台计时、小组件、CloudKit、StoreKit）
- [ ] TestFlight 分发
- **Status:** pending

### Phase 6: 上架 & 交付（1.3 已上线；1.4 审核中）
- [x] App Store Connect 素材（名称占名测试、副标题、关键词、10 张 6.9" 截图）
- [x] 隐私政策 / Support URL（挂靠母站）
- [x] 1.4 五语元数据 + build 7 提交审核（2026-12-06 17:41，`WAITING_FOR_REVIEW`）
- [ ] 审核通过 → 自动上线（1.4 过审后替换 1.3）
- **Status:** in_progress（等待审核）

## Key Questions

1. ~~真机验证怎么做？~~ ✅ **已定：先用模拟器开发，晚点再买真机**
2. ~~开发者账号是否就绪？~~ ✅ **已定：账号已有**；bundle id 待定
3. ~~GitHub 仓库是否已建？~~ ✅ **已定：已建好且为空** — `https://github.com/Rocktier/deeplog`
4. 是否复用此前那套 GitHub Actions 构建工作流？（推测复用，待确认）
5. ~~第一阶段 MVP 范围？~~ ✅ **已定：全都要，一次做到位**（PROJECT_BRIEF 第 8 节全部 + 小组件/Onboarding/CSV/iCloud/付费墙）
6. 命名 Deeplog 是否需要在 App Store Connect 先做占名测试？

## Decisions Made

| Decision | Rationale |
|----------|-----------|
| 产品名 Deeplog | deep 挂接 Deep Work/Deliberate Practice 正向语义；可占名、品牌资产可积累；避开 Hourglass 重名与倒计时意象 |
| 两份报告以 Gemini 为准 + 最新命名决策 | Gemini 纪要是收敛后的工程级约束，Grok 是推演过程；冲突处已在 PROJECT_BRIEF 第 9 节裁决 |
| 本轮不写任何业务代码 | superpowers-brainstorming 硬性门槛：先设计获批准，再实现 |
| 规划文件放项目根目录 | planning-with-files 规范：模板在技能目录，规划文件在项目目录 |
| 工程架构选方案 A（SwiftPM 本地包） | 计时/聚合逻辑必须在 App 与 Widget 间共享同一份；可单元测试；单人可维护 |
| GitHub 仓库 `Rocktier/deeplog` 作为远程 | 用户已建好且为空，git ls-remote 验证可访问 |
| 页面代码前先 OpenPencil 设计稿多轮打磨 | 用户 2026-11-28 决定：避免全部写完后返工；数据/状态层不受影响先行 |
| 所有用户可见文案（含无障碍标签）用英文 | 面向海外市场；计划示例里的中文 a11y 标签视为占位 |
| App target 设 SWIFT_VERSION 6.0 | 与子包（tools 6.0）一致；让 CI 提前暴露并发问题 |
| UI 测试只断言付费墙点击链路，不断言买到 | `xcodebuild test` 走 TestAction，scheme 的 `storeKitConfiguration` 挂在 LaunchAction，不传给被测 App → app 进程读不到商品。要硬断言买到，得把 `.storekit` 塞进 app 进程（改产品代码）或上真机。三选一反馈判定（确认框 / 失败 alert / 墙关闭）在任何环境都能通过，且点击链路一断就会失败 |
| 付费墙按钮定位用 `accessibilityIdentifier`，不用文案 | 按钮文案随 `store.product` 是否加载在 "Unlock for $6.99" / "Unlock Deeplog Pro" 之间跳，用文案定位必然随环境飘 |

## Errors Encountered

| Error | Attempt | Resolution |
|-------|---------|------------|
| 目录名大小写不一致（deeplog vs Deeplog） | 1 | 以实际创建的 `Deeplog`（大写 D）为准 |
| `swift package describe` 报 `sandbox-exec: Operation not permitted` | 1 | 执行环境沙箱限制，加 `--disable-sandbox` 标志 |
| `xcodegen` 报 `Unknown Target type: app_extension` | 1-3 | 该 xcodegen 2.46 精简版只支持 application/framework/bundle；Widget 源码保留，README 写明在 Xcode 手动添加 Widget Extension |
| `swift test` 报 `no such module 'XCTest'` | 1 | 本机 Command Line Tools 无 XCTest；改用零依赖纯 Swift 测试 runner（`swift run CoreTests`） |
| Swift 6 报静态变量非并发安全 | 1 | 给 TestRunner 加 `@MainActor` |
| DataTests 找不到 PlanLimits 等符号 | 1 | 测试文件漏了 `import DeeplogData` |
| `TestRunner.check(await ...)` 报 autoclosure 不支持并发 | 1 | 先 `await` 取出结果再断言，不放 autoclosure |
| `swiftc -typecheck` 报 `@Model` 宏插件缺失（SwiftDataMacros） | 1 | CLT 无宏插件，Persistence.swift 无法本地展开宏；改由 CI 编译验证，AppModel 等无宏文件本地 typecheck |
| AppModel 调 `any ProjectRepository` 报 call can throw | 1 | 协议存在类型的调用需 try；加 do/catch + lastError 状态，不静默吞错 |
| project.yml 未设 SWIFT_VERSION（Xcode 默认 5.0） | 1 | 显式设 SWIFT_VERSION 6.0 与子包一致 |

## Notes

- 每次决策前重读本文件（注意力管理）。
- 每个阶段完成后更新状态：pending → in_progress → complete。
- 所有错误都要记录，避免重复踩坑。
- 2-Action Rule：每 2 次查看/浏览器/搜索操作后，立即把关键发现写入 `findings.md`。
