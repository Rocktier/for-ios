# HANDOFF · Longown Agent 协作与交接协议

> **角色与用法**：本文件是规划 Agent 与执行 Agent 之间的现役接口，保留当前基线、下一棒精确派发指令与从 Deeplog 继承的工程红线。
> **更新于**：2026-12-10（**1.0 被拒：Guideline 2.1 – Information Needed**；需物理设备录屏 + 7 项说明，补齐后与 IAP 同单重提；面试内容见 Dispatch 6）

---

## 1. Live Baseline（现役基线）

| 维度 | 当前事实 |
|---|---|
| 产品定位 | `Longown - Cost Per Day Tracker`（海外全区上架，**剔除中国大陆**；无账号纯本地 + iCloud 私有库 + 一次性买断 Pro） |
| 需求基线 | `Longown/PROJECT_BRIEF.md`、`Longown/task_plan.md`、`Longown/findings.md` |
| 视觉风格 | 借鉴同级目录 `Deeplog/Packages/DeeplogUI/Sources/DeeplogUI/DesignTokens.swift`（默认 `Blue Hour` `#0E1116` + `#9ED4F2`，浅色 `Sage` `#F5F2EB` + `#8CAD8C`）；8 套完整主题已落入 `Packages/LongownUI/Sources/LongownUI/Theme.swift` |
| 原型图（v2） | `/Users/danglei/Downloads/longown-prototype-v2/`（`01-items-home.png`、`02-add-sheet.png`、`03-item-detail.png`、`04-widgets.png` + `.fig`），已核验存在 |
| 代码与仓库 | `/Users/danglei/Documents/vibe coding/iOS/Longown`；`origin` = `https://github.com/Rocktier/long-own.git`（**public**，已推送）。仓库不含任何凭证；4 个 `ASC_*` secrets 已写入 GitHub Actions（2026-12-09） |
| 本机环境边界 | Swift 6.1.2 / Command Line Tools，无完整 Xcode 与 Simulator；`swift build/run` 与 `xcodegen 2.46.0` 可用；iOS 构建与测试依赖 GitHub Actions（`macos-26`） |
| 本机验证状态 | `CoreTests` **51/51**、`DataTests` **26/26**（含 PDF 头自检）、`swift build --package-path Packages/LongownUI`、`xcodegen generate`、`sync_localizations.py --check`（10 语 / **113 条**）、Python/Shell 语法检查全部通过（2026-12-12 复跑） |
| Portal / ASC 状态 | 已注册 `com.rocktier.longown`、`com.rocktier.longown.widget`、`group.com.rocktier.longown`、`iCloud.com.rocktier.longown`，双 App ID 均已关联 App Group + CloudKit 并 Confirm；ASC App ID `6844368558`（174 国，剔除中国大陆）；IAP `com.rocktier.longown.pro` Apple ID `6844371362`、$6.99、10 语本地化、审核截图与 174 区可用性已配；**`1.0 (build 1)` `REJECTED`（Guideline 2.1），IAP `可供审核`，提交单 `84cf3be9` `问题未解决`** |
| 云端 CI 状态 | `dispatch-3.5` 5-job `48298378401` **5/5 全绿**（暗色文字修复 + Icon 编译 + 10 屏截图）；master push CI `48308534922` 3/3 ✅；`archive-check` `48301663407` 通过（appex profile 含 `iCloud.com.rocktier.longown`）；master 已合入 `dispatch-3.5` |

---

## 2. Active Dispatch（下一棒指令 · Agent 直接执行）

### Dispatch 6 · 1.0 拒审处理（最高优先级，先于 Dispatch 5）

> **拒审结论（2026-12-10 读取 Resolution Center 原文）**
>
> - 状态：`iOS App 1.0 | REJECTED`；提交单 `84cf3be9 | 问题未解决`；IAP `Longown Pro | 可供审核`
> - 指引：**Guideline 2.1 – Information Needed – New App Submission**
> - Apple 原文要点：
>   - “We need additional information to better understand the app and complete the review.”
>   - “Before submitting, run the submitted build through your own testing and quality assurance process on supported physical devices. App Review is intended for apps and metadata that are complete and ready for App Store customers.”
>   - 要求回复 Resolution Center，并把同样内容写入 App Review Information → Notes：
>     1. **物理设备屏幕录制**（最新系统；从启动开始展示典型流程；涉及付费内容需拍购买流程）
>     2. App 目的、目标受众、解决的问题与价值
>     3. 主要功能的使用/设置说明（含任何登录凭据或示例文件）
>     4. 交付核心功能所用的外部服务/工具/平台（数据源、认证、支付、AI 等）
>     5. 各区域功能差异说明，或确认全球一致
>     6. 若属强监管行业或含受保护第三方素材，提供授权文件
>     7. IAP 可购买的具体内容
>   - 另列常见问题：2.1 崩溃/无法访问、2.3.3 截图必须是真实使用界面、3.1.1 IAP 需随 App 一起配置提交、3.2 仅面向特定组织时改用其他分发方式。
>
> **处理步骤（按序）**
>
> 1. **用户录制物理设备视频**（Agent 无法代录）：iPhone 最新系统 → 从桌面启动 Longown → 空状态 `Load Sample Gear` 或 `+` 新建物品（拍照/价格/日期）→ 详情页看日均与衰减曲线 → 分享海报（隐藏价格、3:4/9:16）→ Settings → Pro → 触发付费墙（无需真实付款，展示可购买内容即可）。时长 1–2 分钟。
> 2. **回复 Resolution Center** + 写 Notes：使用下方英文草稿；把视频链接/附件一并提供（ASC 消息可附件，或先上传可访问链接）。
> 3. **App Review Information → Notes** 更新为同一文本（当前 Notes 已有账号/数据/IAP 段落，可合并）。
> 4. **重新提交**：版本回到 `PREPARE_FOR_SUBMISSION` 后，与 IAP 同一提交单（`appStoreVersion` + `inAppPurchaseVersion`）重提；IAP 当前 `可供审核`。
>
> **回复草稿（英文，可直接发）**
>
> ```
> Thank you for the guidance. Longown is a cost-per-day tracker for things people own. It helps users see how the cost of an item falls over time, decide when to retire or sell it, and share clean cards that hide the purchase price.
>
> Target audience: people who keep durable goods (electronics, clothing, gear) and want a calm, private record of their long-term value. The problem it solves: ordinary expense apps record a purchase once, but Longown shows the ongoing cost per day and the moment an item becomes "worth it".
>
> Main features and how to access them:
> 1. Launch the app. No account or sign-up is required.
> 2. Tap "Load Sample Gear" on the empty state (or "+") to add an item: name, price, purchase date, optional photo, category, and warranty.
> 3. Open the item to see its cost per day, holding days, the cost-decay chart, and milestones.
> 4. Tap Share to create a poster; "Hide purchase price" removes the price, and 3:4 / 9:16 switches the aspect ratio.
> 5. Settings → Unlock Pro opens the one-time purchase paywall.
>
> External services: none beyond Apple frameworks. Data is stored locally with SwiftData and, when the user enables iCloud, in the user's own private CloudKit container (iCloud.com.rocktier.longown). Purchases use Apple StoreKit. There are no third-party SDKs, analytics, ads, or Rocktier servers.
>
> Regional differences: none. The app behaves the same in all offered regions. It is not offered in mainland China.
>
> Regulated industry / third-party material: not applicable.
>
> In-App Purchase: one non-consumable item, "Longown Pro" ($6.99 US base). It raises the active-item limit from 10 to unlimited. CSV / JSON / PDF export and iCloud sync are available to every user in version 1.0; there is no subscription and no account. The app itself is free.
>
> The attached screen recording was captured on a physical iPhone running the latest iOS, starting from app launch and covering adding an item, viewing its cost decay, sharing a poster, and opening the Pro paywall.
> ```
>
> **阻断项与到货排期**：物理设备录屏只能由用户提供；用户已购 **iPhone SE 2（预计后天到货）**，到货后升级至最新 iOS 26.x 走 TestFlight 安装 `build 1` 录屏即可解除阻断（并可顺带验收 4.7 寸小屏布局）。

> **重提前必须处理（2026-12-12 审计）**：原 `PaywallView` 与 10 语商店描述把 iCloud/导出写成 Pro 权益；已按方案①修正（`fix/1.0-copy`，`e8ff4a2`）：付费墙只保留「Unlimited active items / One-time purchase」，商店描述改为 Pro 仅解除活跃上限、导出与 iCloud 对所有人开放。build 2 为此版本。IAP 本地化描述仍被 ASC 锁在旧文案，重提前需修正。

### Dispatch 5 · 1.1 商业化重塑、留存召回与盈利深化（⚠️ 等 1.0 过审 `READY_FOR_SALE` 后再开 `feature/v1.1-monetization` 分支）

> **最高工作准则（严苛评审 & 盈利唯一）**：你就是 App Store 最严苛的评审与海外商业化操盘手。绝不迎合、不报喜不报忧；唯一目标是找真问题，让产品在非中国大陆海外市场赚到更多钱。

**1.0 审视找出的核心盈利与留存漏洞（必须在 1.1 解决）**：
1. **收紧免费限额 & 重建 Pro 付费墙（最致命转化漏洞）**
   - **现状问题**：`PlanLimits.free` 给到 **10 件 Active 物品** + 全模板分享 + 全部主题，普通用户凑齐 10 件大件后几乎无购买动力。
   - **1.1 改造**：将免费版 Active 上限从 10 件收紧至 **3 件**（**必须兼容 1.0 老用户**：已超出 3 件的允许查看/编辑/归档，但新增第 4 件必弹付费墙），并引入 **按需开启 3 天免费试用**（复用 Deeplog 已验证转化逻辑）。同时将 `Milestone Journey` 锯齿小票模板、`Collection Snapshot` 模板、6 套进阶主题与 PDF/CSV 导出划入 Pro 门禁（保留基础单品海报免费以维持拉新裂变）。
2. **补齐克制本地通知召回（解决「填完就忘」留存漏洞）**
   - 在物品即将跌破 `$1.00/day`、`Owned 365 days` 整数周年或保修到期前 30 天时，排程纯本地 `UNUserNotificationCenter` 通知（不搞每日骚扰），点击直达物品详情或海报分享页，直接拉高 D7/D30 留存与晒单率。
3. **东南亚 PPP 阶梯定价（ASC API）**
   - 在 `com.rocktier.longown.pro` 保持美/欧/日/韩 \$6.99 基准价的前提下，用 API 下调 `ID`/`VN`/`TH`/`PH`/`MY` 等东南亚市场价格档位，提升新兴市场付费转化。
4. **多币种汇总失真修复 + ASO 转化强化**
   - 当用户记录不同币种物品时，首页 `Daily Cost` 按主币种过滤或分组提示（避免 `$` 与 `¥` 直接相加）。
   - 补全 1.1 `en-US` `whatsNew` 完整文案；替换 1 张 6.9" 宣传图主视觉，放大展示 **物理锯齿小票海报 + 成本衰减曲线** 差异化卖点。
5. **真机全链路四项验收**
   - 用即将到货的 **iPhone SE 2** 实测：实拍氛围 Hero、3D 微倾海报保存、Widget 实时刷新、iCloud 同步与 StoreKit 沙盒购买/恢复，以及 `375×667pt` 小屏适配（`ShareStudioView` / `ItemDetailView`）。
6. **行业最高标准深度升级（1.1 / 1.2 演进）**
   - **代码架构（双层照片缓存防 OOM）**：首页列表改用 `120px` 轻缩略图（`thumbData`），`1200px` 原图仅在进详情页/分享页按需异步读取，彻底消除百件带图物品在 SE 2（3GB RAM）下的内存尖峰。
   - **UI 曲线审美修复（`CostDecayChart`）**：截图实测显示 400+ 天物品的线性 X 轴曲线在左侧 5% 垂直砸底变成 L 形折线；改用 **平方根/对数时间刻度**，让 Day 1 → Day 30 → Day 365 的衰减弧线饱满舒展，与 `AppIcon` 视觉符号一脉相承。
   - **独特产品亮点**：① **「年度持有报告（Longown Wrapped）」与性价比之王排行**（年底自动总结最省钱的冠军装备与陪你最久的老伙计，专供年底社交病毒转发）；② **纯离线 `VisionKit` 小票 OCR 建档**（1.2/2.0，拍购物小票自动本地识别价格与购入日期填表，0 网络请求、建档缩至 2 秒）。

---

### Dispatch 3.5 & 4 · 1.0 首版开发与提审（✅ 已全部完成收口，`WAITING_FOR_REVIEW`）

> 实时核验（2026-12-09 22:00 `asc-status.yml` `48318521406`）：`1.0 | IOS | WAITING_FOR_REVIEW | AFTER_APPROVAL`、`build 1 | VALID`、`com.rocktier.longown.pro | WAITING_FOR_REVIEW`。具体执行记录归档于 `progress.md` 与下方 `Execution Receipt`。

> **极简人工原则（最高红线，持续有效）**：能不让用户操作就不让用户操作！网页建档、GitHub Secrets 配置、PPP 定价、元数据填写、上传截图与提审**一律由 Agent 通过 `ego-browser` 或 `gh`/API 脚本全权执行**；**用户仅负责账号登录与二次验证（2FA）**。

---

## 3. Execution Receipt（执行 Agent 完成任务后必填）

### 2026-12-12 · build 3 UX 修复（加号/隐私开关/主题预览）

- `fix/1.0-ux` → master `0ac8197`：加号顶部间距 + 导航栏实底；`Hide purchase price` 与画幅移到海报上方、保存按钮固定底部；主题下拉改为带背景/强调色样板的 Sheet。
- build 3：release `48931399956` ✅，`build 3 | VALID`（`7ee3eb8f`），已挂 `Internal Testers`；测试员 `INSTALLED`，TestFlight 会推送更新。
- 待用户用 build 3 重录 2.1 视频并复验三处。

### 2026-12-12 · build 2 文案纠偏与 TestFlight

- `fix/1.0-copy` → master `e8ff4a2`：付费墙只保留「Unlimited active items / One-time purchase」；10 语商店描述改为 Pro 仅解除活跃上限，iCloud/导出对所有人开放。
- build 2：release `48926756836` ✅，`build 2 | VALID`（`fdeaff4f`）；已挂 TestFlight 内部组 `Internal Testers`（`e30b8a47`），测试员 `danglei328@163.com` `INVITED`。
- 待办：IAP 本地化描述在 ASC 被锁，重提前需网页修正。

### 2026-12-10 · 1.0 拒审（Guideline 2.1 – Information Needed）

- Last Task: 读取 Resolution Center 原文并回写拒审原因、处理步骤与英文回复草稿
- Verified: ASC 版本 `1.0 | REJECTED`；提交单 `84cf3be9 | UNRESOLVED_ISSUES`；IAP `Longown Pro | 可供审核`；拒审消息时间 2026-12-09 09:07（America/Los_Angeles）
- Root Cause: Guideline 2.1 信息不足——Apple 要求物理设备录屏 + 7 项说明（目的/受众、功能入口、外部服务、区域差异、监管/第三方素材、IAP 内容），并强调提交前需在支持的物理设备上完成自测
- Blocker: 物理设备录屏只能由用户录制；视频是重提前置
- Next: 用户录屏 → 回复 Resolution Center + 更新 Notes → 版本与 IAP 同单重提

### 2026-12-09 · build 1 上传 + App + IAP 提审（WAITING_FOR_REVIEW）

- Last Task: `release.yml` build 1 → ASC `prepare` / `screenshots` / `submit`；撤回首次仅 App 的提交，改为 App + IAP 同单重提
- Verified: release `48302552120` ✅；**`build 1 | VALID | expired=False`**；`asc-release` 本地脚本 prepare/screenshots/submit 全成功
- ASC 关键 ID: 版本 `1d0407d4`；截图集 `b6108a8b`（10 张 `COMPLETE`）；IAP `6844371362`（`MISSING_METADATA` → `WAITING_FOR_REVIEW`）；合并提交单 `84cf3be9`；首次提交单 `bae8ccb3` 已 `COMPLETE`（撤回）
- 配置: 主分类 `PRODUCTIVITY`；版权 `© 2026 Rocktier`；内容版权 `DOES_NOT_USE_THIRD_PARTY_CONTENT`；免费价格 schedule；年龄分级全 NONE；App 隐私「不收集数据」已发布；隐私 URL `/privacy/longown`（11 语）；IAP $6.99 + 11 语本地化 + 174 区可用性
- 已知遗留: en-US `whatsNew` 被 ASC 锁定为 0（首版允许）；IAP 东南亚 PPP 未细分（当前美区基准自动换算）；`/privacy/longown` 页面已由用户在官网部署（200）；IAP 本地化在 `READY_TO_SUBMIT` 状态被 ASC 锁定，描述暂时仍是旧文案，重提前需在网页或新 IAP 版本修正
- 隐私政策交付: 官网 agent 用 `/Users/danglei/Downloads/longown-privacy-policy.md`；口径是「新增页 + 在总页加一行」，不改写 `/privacy`

### 2026-12-09 · 暗色修复复验 + App Icon + Secrets + 合并 + 签名体检

- Last Task: 修 `preferredColorScheme` 编译错误（移除不存在的 `followSystem`）→ 5-job 复验；生成第一性原理 App Icon 并入库；配置 4 个 ASC secrets；`dispatch-3.5` 合入 master；跑通 archive-check
- Verified CI: `48298378401` **5/5 全绿**（test-and-build / widget-compile / storekit-test / storekit-live / screenshots，截图 10 屏 + 2 张大字版）；肉眼确认暗色页文字已恢复亮白
- Verified Signing: `archive-check` `48301663407` ✅；扩展 profile 含 `iCloud.com.rocktier.longown`
- Commits: `8ddc361`（colorScheme 修复）→ `25d33c2`（Icon + Assets）→ `ee4ba52`（ASC 脚本/工作流 + 10 语文案）→ `c5ce79d`（分类）→ `73891a1`（workflow 索引刷新）→ `260abec`（ASO 图入库）
- Secrets: `ASC_KEY_ID` / `ASC_ISSUER_ID` / `ASC_PRIVATE_KEY` / `ASC_TEAM_ID` 已写入 `Rocktier/long-own`（Issuer `9748d1bb-1150-4a41-8580-aeaebb79c4c4`）
- ASO: `docs/asc/screenshots/aso-v1/annotated-01..10.png` 全 1320×2868，暖纸白带注释
- Notes: 5 条 workflow 全部注册（CI / Archive Check / Release / ASC Status / ASC Release）

### 2026-12-09 · sheet 单一 presenter 收口（CI 5/5 全绿）

- Last Task: 修既有隐患——详情页内「Edit」与 Add sheet 内付费墙仍是同 presenter 叠 sheet，会被 iOS 静默丢弃。改为每个 sheet 恰好一个 presenter：编辑 sheet 嵌套进详情 sheet；paywall + limit alert 嵌套进 Settings tab 与 Add sheet。
- Head Commit: `5f4d734`（`dispatch-3.5`）；CI run `48252401518` **5/5 全绿**（test-and-build / widget-compile / storekit-test / storekit-live / screenshots）
- Changes:
  - `ContentView`: `tabContent(showingPaywall:limitMessage:)`、`addSheetContent(editing:showingPaywall:limitMessage:)`、`paywallSheet(showingPaywall:limitMessage:)`；TabView 层删除 paywall / limit alert。
  - `AddItemSheet` / `PaywallView`: 新增 `onClose` 回调（嵌套 sheet 里 `dismiss()` 不可靠），Cancel / Close 优先走回调。
  - `ItemDetailView`: Edit 按钮加 `detail.edit`。
  - 新增 `SheetFlowUITests`：编辑 sheet 从详情打开→Cancel 返回详情；Settings→Pro→paywall 出现。
  - 新增 `Notice` 词条（10 语），`sync_localizations.py --check` 通过（113 条）。
- CI 修复插曲：`PaywallTapUITests` 依赖 `-uiTestPaywall` 在 TabView 层直弹 paywall（与单 presenter 冲突，run `48248781941` 红）。删除该启动参数，测试改走 Settings→Pro 真实路径。
- Pending: 免费 10 件上限→paywall 的 UI 路径未加自动化（造 10 件成本高，逻辑已由 `PlanLimits` 单测覆盖）。

### 2026-12-09 · CI 全绿（screenshots 修复完成）

- Last Task: 修 `screenshots` 唯一报错 `Share studio missing` 并连续修掉暴露出的三层后续问题
- Root Cause: ①详情 sheet 弹出时分享 `.sheet` 挂在 `TabView` 同 presenter → iOS 静默丢弃第二个 sheet（旧诊断已订正）；②嵌套后 `dismiss()` 在 toolbar 点击下不生效 → 显式 `onClose` 清绑定；③关分享回详情而非列表 → 新增 `detail.close`；④`.toolbar` 混排 `ToolbarItem` + 裸 `Button` 触发编译器诊断崩溃 → Edit 也包 `ToolbarItem`
- Verified: CI run `48228143131` **5/5 全绿**；截图 10 屏 + 2 张大字版齐全（01–10，含 `07-archived`、`10-paywall`）
- Head Commit: `f3e3fc9`（`dispatch-3.5`）
- Pending: 详情页内 `onEdit` 编辑 sheet、增表内 paywall 仍是同 presenter 叠 sheet 的同类隐患（未覆盖未修）；ASC secrets / release 流水线待用户侧配置

### 2026-12-09 · Dispatch 3.5 代码收口（待 CI 真值）

- Last Task: Dispatch 3.5 全部 0–6 代码项（截图测试修复、Daily Cost + Today's Drop、CostDecayChart、分享工作室升级、样本破冰、UI 质感与动效）；滚动吸顶压缩 / zoom 转场按可选增强暂缓
- 本机验证: `CoreTests 51/51`、`LongownUI swift build`、`xcodegen generate`、`sync_localizations.py --check`（10 语 112 条）
- Files Touched: `Packages/LongownCore/.../OwnershipEngine.swift`、`CoreTests/main.swift`、`Packages/LongownUI/.../{AmbientMotion,CostDecayChart,CostRateText,Components,ItemsView,ItemDetailView,ShareStudioView}.swift`、`Sources/LongownApp/{AppModel,ContentView}.swift`、`Sources/LongownUITests/LongownScreenshotUITests.swift`、`scripts/generate_localizations.py`、`Resources/Localizable.xcstrings`、`Localizations/*`
- Pending: 未配置 ASC secrets；`screenshots` / `storekit-live` / release 流水线待跑

- Last Task: 推送远端、Portal/ASC 建档、XCUITest 补全与 CI 修绿（跨 SDK / Swift 6 / 测试定位）
- Head Commit: `33284f4`（远端 `master`；本机因网络故障曾用 Git Data API 直推，SHA 同步待网络恢复）
- Verified Checks: 本机 `CoreTests 47/47` / `DataTests 26/26` / `LongownUI swift build` / `xcodegen generate` / `sync_localizations.py --check`（10 语 105 词条）；云端 `ci.yml` run `48001416759` success（`test-and-build` / `storekit-test` / `widget-compile` 全绿）
- Files Touched: `Package.swift`、`.gitignore`、`project.yml`、`Configuration.storekit`、`Packages/LongownCore/**`、`Packages/LongownData/**`、`Packages/LongownUI/**`、`Sources/{LongownApp,LongownShared,LongownWidget,LongownTests,LongownUITests}/**`、`Resources/Localizable.xcstrings`、`Localizations/en.lproj/Localizable.strings`、`.github/workflows/{ci,archive-check,release,asc-status}.yml`、`scripts/**`、`task_plan.md`
- Open Risks / Blockers:
  1. 远端仓库为 public：不得提交任何私钥、p8/p12、ASC 凭证或真实 secret；当前仓库仅含代码与占位/公开配置。
  2. GitHub Actions `ASC_*` secrets 仍由用户在网页侧配置，未落盘；未配置前 `archive-check` / `release` / `asc-status` 不可用。
  3. `ci.yml` 三个必跑 job 已全绿；`screenshots` / `storekit-live` 手动 run `48004785558` 已触发，待验收。
  4. 本机 git 曾因网络故障改用 Git Data API 推送；现已 `git fetch origin && git reset --hard origin/master` 同步，SHA 一致。
  5. IAP 的 PPP 分区定价尚未手工细化（当前沿用 Apple 自动换算）；提审前需复核东南亚价格。

---

## 4. Invariants & Hard Pitfalls（移植自 Deeplog 的不可破红线）

1. **SwiftData + CloudKit 硬规则**：所有 `@Model` 属性必须有默认值或为可选，严禁 `@Attribute(.unique)`；照片使用 `@Attribute(.externalStorage)` 压缩后存储，不可直接塞未压缩原图。
2. **StoreKit 2 真值规则**：`StoreManager` 必须通过 `EntitlementSource` 读取 `Transaction.currentEntitlements`，严禁写入本地 `UserDefaults` 解锁标记；XPC 拉取必须用非结构化硬超时（`TimeoutResumeGate`），不可用 `withTaskGroup`。
3. **Widget 与扩展隔离**：Widget Extension 不直接拉起沉重的 CloudKit 容器，主 App 每次变更物品状态后写 `WidgetSnapshot` 到 App Group `UserDefaults` 并触发 `WidgetCenter.shared.reloadAllTimelines()`。
4. **纯英文先行 + 多语言覆盖闸门**：所有 UI 英文文案需符合欧美 BIFL 习惯，进 `Resources/Localizable.xcstrings` 管理，绝不翻译 `accessibilityIdentifier` 与导出字段键名。
5. **无 Xcode 全托管发包红线（长期约束）**：本机没有 Xcode，禁止执行依赖本地 `xcodebuild` / `simctl` 的命令；iOS 编译、打包、签名、上传 ASC、状态查询全套流水线直接借鉴并复刻 `Deeplog/.github/workflows/`（`ci.yml`、`archive-check.yml`、`release.yml`、`asc-status.yml`）及 `Deeplog/scripts/prune_api_dev_certs.py`，在 GitHub Actions `macos-26` 上完成。
6. **分享即拉新红线（MVP 核心链路）**：分享海报系统（`ShareStudioView`）随 1.0 同步上线，必须精细打磨：支持多模板、一键隐私隐藏原价、3:4 / 9:16 切换、里程碑及退役结算时机触发，以高审美自然驱动社交传播。
7. **产品克制原则**：不出现消费焦虑文案、不推订阅制、不搞弹窗轰炸；把“越用越省、惜物长久”的正向反馈放在核心视觉层级。


---

## 5. 代码级深度准备包（1.1 现存暗坑修复 + 差异化亮点 & 极致动效规格 · 2026-12-12 源码审计）

> **约束**：当前 `1.0 (build 1)` 处于 `REJECTED (2.1)` 等待 iPhone SE 2 真机录屏提审，**过审前严禁改动 1.0 基线源码**。以下全部纳入 `1.1` 开发包（与 `Dispatch 5` 合并推进）。

### A. 源码审计暴露的 3 个真缺陷（1.1 首周必修）

1. **`ShareStudioView.swift:390` 导出宽高比反转 Bug**：
   - `tall ? 1080 : 1080, height: tall ? 1440 : 1920` 导致 `tall == true` 时实际导出 `3:4 (1080×1440)`、`tall == false` 时导出 `9:16 (1080×1920)`，与 UI 按钮标签完全相反。
2. **`AddItemSheet.swift` 缺失 `trackingMode` 入口**：
   - `OwnedItem` 与 `OwnershipEngine` 已支持 `.perDay` / `.perUse`，但 `AddItemSheet` 未暴露切换器，导致 `perUse`（按次计价）物品在新建/编辑流中实际不可达；同时分类 Picker 为 `segmented`（6 项挤占小屏易截断，需改流式胶囊或菜单）。
3. **免费额度与 Pro 门控漏斗未闭环**：
   - `PlanLimits.free`（`PlanLimits.swift:17`）当前为 `10` 件，且 `ContentView.swift:115-117` 未对 CSV/JSON 导出拦截免费用户，与 `PaywallView.swift:73` 文案冲突；1.1 按计划收紧至 `3` 件并补齐导出/高阶小票模板门控。

### B. 竞品空白功能亮点（直接基于现有 `OwnershipEngine` / `ReceiptShape` / `WidgetSnapshot`）

1. **「回本雷达 & 二手残值滑块」（Break-even & Resale Simulator）**
   - **现状缺口**：`OwnedItem` 已有 `price` 与 `soldPrice`，`CostDecayChart` 仅画静态 `1/t` 曲线。
   - **代码方案**：在 `Packages/LongownCore/Sources/LongownCore/OwnershipEngine.swift` 新增 `simulatedNetDailyCost(item:estimatedResale:at:)`；在 `ItemDetailView` 的 `CostDecayChart` 下方增加「假设今天按 $X 二手出掉」实时滑块，拖拽时曲线叠加「真实净成本线」与「每日 1 杯咖啡基准线」，直观算出“现在卖出相当于每天仅花费 $0.38”。
2. **「善终/回本小票」单品直出（`ShareStudioView` 传入 `initialItemId`）**
   - **现状缺口**：`ShareStudioView.swift:62-65` 写死取持有最久的 `active` 物品，导致刚标记 `retired`/`sold` 的物品无法生成专属结算小票。
   - **代码方案**：给 `ShareStudioView` 增加 `initialItemId: UUID?`；在 `ItemDetailView` 触发 `retired`/`sold` 落章后立即浮出「生成善终小票」主按钮，`ReceiptShape` 自动展示 `购入价 - 售出回血 = 净成本`、`陪伴天数`、`最终日均`，强化情绪闭环与社交裂变。
3. **iOS 17 Interactive Widget「桌面无感记一次」**
   - **现状缺口**：`Sources/LongownWidget/LongownWidget.swift` 仅静态展示，且无独立 `UsageLog` 时手动进入详情点 `+1 Use` 路径偏深。
   - **代码方案**：复用现有 `AppModel.writeSnapshot()` App Group 通道，新增 `IncrementItemUseIntent: AppIntent`，在桌面中/大号 Widget 上直接提供 `+1` 按钮，给球鞋/相机/耳机等 `perUse` 物品零阻力记次。

### C. 极致动效与视觉升级规格

1. **`CostDecayChart` 触摸 Scrubbing**：支持手指在日均衰减曲线上左右滑动查看「第 N 天」精确成本，联动 `CostRateText`（`.numericText(countsDown: true)`）数字实时倒数 + `.selection` 触觉。
2. **`ItemsView` 画廊/列表双模切换 + 左滑快捷动作**：利用已存的压缩实拍图，新增 2 列 Bento 画廊视图，通过 `matchedGeometryEffect` 与列表模式切换；列表行增加 `.swipeActions` 一键 `+1 Use`（触发 `MilestoneMiniRing` 脉冲高亮）或快速归档。
3. **`InsightsView` 从静态堆叠升级为可交互资产盘点**：为 `By Category` 进度条增加点击下钻过滤，并新增「全屋日均燃耗趋势 / 已回血占比环形图」。
4. **`PaywallView` 价值锚点重塑**：动态读取用户已追踪物品的累计天数与平均日均降幅，替代当前单调文本列表（`PaywallView.swift:31-112`），在触顶或导出拦截时给出具体价值对比。


### D. 真机到位前可执行队列（Pre-Device Sprint · 不等 SE 2）

> 严格在独立分支 `feat/1.1-prep` 推进，**`master` 必须保持 `1.0 (build 1)` 原样等待 SE 2 到货录屏重提**。

1. **1.1 现存 Bug 与逻辑/单测先行（本机 `CoreTests` + `DataTests` + `sync_localizations.py --check`）**：
   - 修复 `ShareStudioView.swift:390` `tall` 宽高比反转；补齐 `AddItemSheet` `trackingMode` 切换与分类选择器优化；收紧 `PlanLimits.free`（10→3）并打通导出门控与 `ShareStudioView(initialItemId:)`。
   - 在 `OwnershipEngine.swift` 实现 `simulatedNetDailyCost`（二手残值滑块引擎）与对应单测；实现 `IncrementItemUseIntent`（Widget `+1`）与 `CostDecayChart` Scrubbing / `ItemsView` 画廊视图，跑通 CI `5-job`。
   - 为上述新增词条补齐 10 语本地化并通过 `sync_localizations.py --check`。
2. **2.1 录屏重提零阻力准备**：
   - 基于 `Dispatch 6` 固化一份按秒拆解的 SE 2 录屏分镜清单与 7 项英文回复终稿，确保 SE 2 到货后 10 分钟内完成录屏并重提。
3. **留待 SE 2 到货后**：
   - 实机安装 `1.0 (build 1)` 录制完整操作视频并提交审核；1.0 过审后再将 `feat/1.1-prep` 合入 `master` 发版，并联动 `ego-browser` 细化东南亚 PPP 定价。

---

## 8. 主题 / Sheet 环境审计（SE 2 真机，2026-12-12 · 待 Gemini 全局分析）

> **背景**：build 3 真机走查发现「浅色主题下，部分 sheet 变成深色且文字对比度极差」。这不是单页样式问题，而是**主题与配色环境在 presentation 边界丢失**；必须在三款应用里做同源审计，禁止只修 Longown 的某一个 sheet。

### 8.1 真机证据（本地截图，含个人数据，未入库）
目录：`/Users/danglei/Downloads/longown-theme-audit-2026-12-12/`

| 文件 | 场景 | 观察 |
|---|---|---|
| `01-home-light.png` | 首页（Tab 内） | Sage 浅色正常；加号与状态栏已有间距 |
| `02-share-dark-contrast.png` | 分享卡 sheet | 深色控件区 + 近黑文字（「分享卡 / 隐藏买入价」不可读） |
| `03-theme-picker-ok.png` | 主题选择 sheet | 浅色系统底正常；双色样板与 Sage 打勾可见 |
| `04-add-sheet-dark-contrast.png` | 新增物品 sheet | 深色底 + 黑字（标题 / 取消 / 保存 / 日期不可读）；输入框仍是白色系统样式 |
| `05-paywall-storekit-ok.png` | 付费墙 + StoreKit 确认 | Sage 浅色正常；系统确认框成功（测试价按账号地区显示 ¥48，基准 $6.99） |
| `06-detail-dark.png` | 物品详情 sheet | 深色底（与首页浅色不一致），但文字为白色可读；主题仍未继承 |

### 8.2 现象矩阵（Longown build 3）

| 界面表面 | 呈现方式 | 主题 | 文字对比度 | 结论 |
|---|---|---|---|---|
| Home / Insights / Settings | Tab 内 NavigationStack | 正确（Sage） | 正常 | OK |
| 主题选择页 | sheet（Settings 内） | 系统浅色 | 正常 | OK（但背景非 theme.background） |
| 付费墙 | sheet（TabView 层） | 正确（Sage） | 正常 | OK |
| 物品详情 | sheet（`selectedItem`） | **回落深色** | 白字可读 | 主题错误 |
| 新增物品 | sheet（`showingAdd`） | **回落深色** | **黑字不可读** | 失败 |
| 分享卡 | 嵌套 sheet（详情内） | **回落深色** | **黑字不可读** | 失败 |
| 详情内 Edit / 出售确认 / 导出分享 | 嵌套 sheet | 未测 | — | **高度疑似同因** |
| Widget / 系统分享面板 | 独立进程/系统 | 不适用 | — | 不在范围 |

### 8.3 根因判断

- `ContentView` 在 TabView 上注入 `.environment(\.theme, theme)` 与 `.environment(\.colorScheme, …)`；但多个 `.sheet` 内容（尤其嵌套 sheet）没有继承到自定义 `ThemeKey`。
- `@Environment(\.theme)` 在丢失时回落到 `ThemeKey` 默认值 **midnight（深色）**；而 `colorScheme` 仍按系统浅色解析，`Text` 的 `.primary` 变近黑 → 深底黑字。
- 付费墙/主题页之所以正常，是因为它们分别继承了 TabView 层环境，或根本不依赖 `theme.background`。这证明问题是**传播路径不一致**，不是某个视图写错颜色。

### 8.4 修复指令（必须一次性、同源）

1. 在 `ContentView` 建立统一包装（例如 `themedSheetContent`）：**每个 sheet / fullScreenCover 根**都显式注入 `theme` 与 `colorScheme`；覆盖 `showingAdd`、`selectedItem`、`editingItem`、`shareTemplate`、`showingPaywall`、`sellItem`、`exportFile` 及详情内嵌套 sheet。
2. 不要逐页改颜色；禁止在单个视图里硬编码 `Color.black/white` 补丁。
3. 给 `ShareStudioView`、`AddItemSheet`、`ItemDetailView`、`PaywallView` 增加**对比度/主题截图回归**（CI 或 UI 测试断言：背景亮度与文字亮度差 ≥ 阈值；深色主题也必须过）。
4. 检查 `preferredColorScheme` 与 `colorScheme` 是否双重设置导致 sheets 解析不一致；统一由一个地方决定外观。
5. 修完后在 SE 2 用浅色（Sage）与深色（Blue Hour）各走一遍：Home → 详情 → Add → 分享 → 付费墙 → 主题页。

### 8.5 请 Gemini 做全局分析（三款应用）

请把本文件、`findings.md` §8 与截图目录一起交给 Gemini，要求输出：

1. **传播审计**：Deeplog / Longown / RealWuhan 中每个 `sheet`、`fullScreenCover`、`NavigationStack`、Widget 容器是否显式携带 theme/colorScheme；列出所有缺失点。
2. **对比度矩阵**：浅色 / 深色 × 每个呈现面（含系统表单控件、Toggle、Segmented、TextField、NavigationBar）是否满足 WCAG AA。
3. **统一修复方案**：一个可复用的环境注入层，避免三款各修各的；给出代码级落点与回归测试建议。
4. **回归清单**：三款应用需补的截图/断言，确保「只修局部」不会再次发生。

> 当前状态：**已完成跨应用同源修复（2026-12-12）**：
> - **Longown (`master`)**：`LongownUI/Theme.swift` 新增 `View.applyTheme(_:followSystem:)`；`LongownApp.swift` 窗口根层垫底色并注入 `applyTheme(rootTheme)`；`ContentView.swift` 所有 7 个 `.sheet` 根及 `SettingsView.swift` `ThemePickerSheet` 均显式套用 `.applyTheme(theme)`（`ThemePickerSheet` 补充 `.scrollContentBackground(.hidden).background(theme.background.ignoresSafeArea())`）。
> - **Deeplog (`feat/1.7-prep`)**：`DeeplogUI/DesignTokens.swift` 同步新增 `View.applyTheme(_:followSystem:)`，修复 `ContentView.swift` `.sheet($app.paywallContext)` 位于 `.environment` 外层及 `DeeplogApp.swift` `OnboardingView` 漏注 `theme` 的同源缺陷，并覆盖全 App 14 处 `.sheet`（严守不改 `1.6` 审中 `master`）。
> - **RealWuhan (`main`)**：全仓审计通过——无自定义 `ThemeKey`，`DesignSystem` 全动态 `UIUserInterfaceStyle` 颜色，`TaxiCardView` 为刻意高对比设计，免疫此类问题。
> - **待真机验证**：打 `Longown build 4` 在 SE 2 用浅色（Sage）与深色（Blue Hour）复测 Home → 详情 → Add → 分享 → 付费墙 → 主题页。


---

## 9. TestFlight 分发与 SE 2 复测交接（2026-12-12）

- **现状**：`build 4`（来源 `fix/1.0-theme-layout` `c4a9749`，Run `48936909689`）已于 `2026-12-11T21:39:04-08:00` 在 ASC 成为 **`VALID`**（`expired=False`，`ITSAppUsesNonExemptEncryption=false` 已就绪）。
- **TestFlight 未收到更新原因**：`release.yml` 仅将构建上传至 `All Builds`，未加入内部测试组（Internal Testing Group）且未开启自动分发（Automatic Distribution）。
- **下一 Agent 执行动作（尽量免人工，用户仅负责登录/2FA）**：
  1. 用 `ego-browser`（或 ASC API `/v1/betaGroups`）将 **`build 4`** 分发给 `Longown`（`6844368558`）Internal Testing Group，并开启「Enable automatic distribution」。
  2. 通知用户在 SE 2 TestFlight 安装 `build 4`，分别用浅色（Sage）与深色（Blue Hour）复测：Home → 详情 → Add → 分享 → 付费墙 → 主题选择（确认无深底黑字、Settings 表单背景色正常、Add/Share 下拉菜单无截断、`.decimalPad` `Done` 可收起）。
  3. 同步修正 `2.1` 回复第 7 项（只写免费限 10 件、Pro 解锁无限数量），在 SE 2 按补齐后的脚本（相册选图 + 真实点击 `Buy Once` 弹 StoreKit 确认框 + `Mark Retired`）录屏并连同 `com.rocktier.longown.pro` 重提 `1.0`。
  4. `feat/v1.1-prep`（`8d282a6`）已接好二手残值滑块、单品善终小票直出及多币种显示修复（`CoreTests 59/59`），留待 1.0 过审后再合并发 `1.1`。


### 2026-12-12 · 1.0 (build 5) + IAP 重提完成（WAITING_FOR_REVIEW）

- **构建与附件**：`1.0` 已通过 `attach-build` 换绑为最新 **`build 5`**（含同源主题修复、全尺寸适配、分享卡防溢出、原生分享面板、`Language` 入口与 `10s` StoreKit 超时）；已上传真机录屏 `ScreenRecording_12-12-2026 20-54-34_1.MP4`（以小写 `.mp4` 挂入 Review Notes 附件与 Resolution Center 回复）。
- **Notes 与回复**：已将 Review Notes 与 2.1.0 回复同步更新为 100% 如实 7 项英文说明（Pro 仅解除 10 件活跃上限，导出/iCloud 对 1.0 全员开放）。
- **核验真值**（`asc-status.yml` `48981961885`）：`1.0 | IOS | WAITING_FOR_REVIEW | releaseType=AFTER_APPROVAL`，`com.rocktier.longown.pro | WAITING_FOR_REVIEW`（同提交单 `84cf3be9`）。
