# HANDOFF · Agent 协作与交接协议

> **角色与用法**：本文件是规划 Agent 与执行 Agent 之间的现役接口，只保留当前基线、待派发指令、硬约束与关键资源。已完成版本（1.0–1.3）的历史排障归档在 `progress.md` 与 git 历史，不再堆放于此。
> **更新于**：2026-12-09（1.6 已提交审核 `WAITING_FOR_REVIEW`（build 9，版本 id `7881a02b`，提交单 `6858a79f`）；1.5 仍线上 `READY_FOR_SALE`）

---

## 1. Live Baseline（现役基线）

| 维度 | 当前事实 |
|---|---|
| 线上版本 | **`1.5 (build 8)` `READY_FOR_SALE`**（`AFTER_APPROVAL`；版本 id `8826a04d`，提交单 `d9b737fd`；`asc-status.yml` `47972108049` 核验），公开 `itunes.apple.com/lookup` 美区返回 `version=1.5`、`currentVersionReleaseDate=2026-12-07T20:20:37Z`；中国区未上架（与 IAP 剔除中国大陆一致） |
| 审核中版本 | **`1.6 (build 9)` `WAITING_FOR_REVIEW`**（版本 id `7881a02b`，提交单 `6858a79f`，`AFTER_APPROVAL`；`asc-status.yml` `48288194049` 核验）；1.5 仍 `READY_FOR_SALE` |
| 内购 | `com.rocktier.deeplog.pro`（Non-Consumable，$6.99，`APPROVED`，174/175 区，剔除中国大陆） |
| 仓库主干 | `Rocktier/deeplog` `master` HEAD `e8c21b1`（1.6 提审台账）；1.5 合入路径 `#8`→`43dbccf`、`#12`（Card B 重建）→`ea6b4ef`、`#13`（Card E 重建）→`f3ff44d`，其后新增 ASC API 发版自动化 `3b14e35` |
| 最新实测 CI | **5-job 全绿** `48261620945`（分支 `1.6-motion-polish`，代码即当前 master 1.6）+ master push CI `48282960594` 3/3 ✅；1.5 基线 5-job `47863371462` 全绿 |
| 当前版本号 | `project.yml:85` 现为 `"1.6"`；`build 9` 已上传 `VALID`（`48286300881`，2026-12-09，release `48282977871` ✅）；下一个可用 build 号为 **`10`**（同版本重传才需要） |
| 多语言现状 | App 内 **9 语**（289 词条/语，1.6 新增 `PROMISE KEPT`）；商店 **11 个 ASC 槽位**（9 语 + `es-MX` + 线上遗留的 `pl`） |
| 1.6 交付状态 | 已合入 `master`（`41838ba`）+ 升号 `a82989b`；`build 9 | VALID`；ASC 版本 `7881a02b` 已建、10 张带注释宣传图 `COMPLETE`、已提交审核 `WAITING_FOR_REVIEW` |
| 发版入口 | **`gh workflow run asc-release.yml -f mode=inspect\|prepare\|screenshots\|submit`**；文案源 `docs/asc/appstore-copy-i18n.md`；宣传图源 `docs/asc/screenshots/aso-v3-2026-12/` |

---

## 2. Active Dispatch（下一棒指令 · Agent 直接执行）

### Dispatch A · 1.5 收口发版（2026-12-07 · 已完成，等 Apple 审核）

> 结果：**`1.5 (build 8)` 已提交审核，状态 `WAITING_FOR_REVIEW`**（`asc-status.yml` `47832629652`）。
> 五步全部留证；第 4 步没有走网页登录，改用 ASC API 脚本（见 §6）。

1. ✅ **合入 1.5 PR 栈**：`#8`→`43dbccf`、Card B 重建 `#12`→`ea6b4ef`、Card E 重建 `#13`→`f3ff44d`
2. ✅ **升版本号 + 1.5 清单**：`project.yml` → `"1.5"`；`docs/asc/release-1.5-checklist.md`；九语 What's New 进 `appstore-copy-i18n.md`
3. ✅ **build 8 上传**：`release.yml` `47821813077` 全绿 → `build 8 | VALID | expired=False`
4. ✅ **建版本页 + 11 语 + 十张图 + 提审**（API 路径）
   - `prepare` `47831062452`：版本 `8826a04d`（`AFTER_APPROVAL`，挂 build 8），
     6 语更新 + `es-ES`/`es-MX`/`pt-BR`/`fr-FR` 新建 + `pl` 兜底；
     appInfo（`PREPARE_FOR_SUBMISSION` 那份）补四个新语种的名称与副标题
   - `screenshots` `47831976535`：6.9" 槽位（`APP_IPHONE_67`）10 张全 `COMPLETE`
   - `submit` `47832458329`：复制审核备注 → 提交单 `d9b737fd` → `submitted: true`
5. ✅ **过审上线（2026-12-08）**：`AFTER_APPROVAL` 自动发布，`asc-status` `47972108049` 显示
   `1.5 | READY_FOR_SALE`；公开查询接口确认美区已在售（`currentVersionReleaseDate=2026-12-07T20:20:37Z`）。

> **CI 已收口（2026-12-08 00:52）**：`storekit-live` 的干净全绿记录已拿到——5-job `47863371462`
> （`5631063`）五 job 全 ✅，`storekit-live` 3 例 0 失败 43.2s，未依赖 rerun。
> 前一晚 `47805463256` / `47850742268` 的失败是 iOS 18.6 模拟器基建抖动与排队取消，非产品缺陷。
> **`1.5` 已过审上线（`asc-status` `47972108049`），Dispatch A 全部五步收口**；
> 下一次 ASC 动作只在开 1.6 时发生：`project.yml` 升号 → `release.yml -f build_number=9` →
> `asc-release.yml` 的 `prepare` → `screenshots` → `submit`。

### Dispatch B · 1.6 极致动效与审美精雕 + 后续预备队列（分支 `1.6-motion-polish`，勿在审核期污染 master）

> **状态（2026-12-09）**：代码已合入 master、升号 1.6、build 9 `VALID`、ASC 已提审 `WAITING_FOR_REVIEW`；剩余真机四项待验。

#### 1. 极致动效与审美升级专项（与 Longown 对齐同一工作室 Apple Design Award 级质感）
> **铁律**：全部新增动效必须受 `AmbientMotion.isUITesting` 与 `accessibilityReduceMotion` 守卫；严禁使用 `repeatForever` 导致 XCUITest 等空闲卡死；坚守「无焦虑、无彩带、低饱和克制」产品红线。

1. **计时大圆环「机械表盘刻度 + 末端微光」（`HomeView` / `TimerView`）**
   - 在运行中的进度圆环外沿增加极淡 60 刻度线（机械腕表走时质感），进度末端点附加极微弱径向微光（10% `theme.accent`），不破坏单色极简氛围。
2. **滚轮跳字 + 按键物理压感（`TimerView` / `DeepModeView`）**
   - 计时器、Deep Mode 倒计时及结算累计数字启用 `.contentTransition(.numericText())`（平滑滚轮跳字）。
   - `Start` / `Pause` / `End` 主按钮套用自定义按压微缩样式（按下 `scaleEffect(0.97)`）+ `.sensoryFeedback(.impact(weight: .light), trigger: ...)` 机械快门反馈。
3. **Deep Mode 闭关入场 & 静谧结案仪式（`DeepModeView`）**
   - 进入 Deep Mode 时底部 TabBar 与非关键元素提前 `0.22s` 柔和淡出，形成「关门专注」的沉静心理切换。
   - 练满承诺时长时，圆环完整闭合 + `.sensoryFeedback(.success)` + 极简线框印章 `PROMISE KEPT` 轻落定格，顺势浮出分享海报入口（严禁彩带/烟花）。
4. **分享海报 3D 微倾高光 + 编辑级排版精雕（`SharePosterView` / 全页统一）**
   - 预览海报时支持手指拖动 ±6° `rotation3DEffect` 微倾 + 8% 斜向相纸高光掠过 + spring 弹性回正，赋予实体典藏明信片质感。
   - 统一 `Home` / `Insights` / `ProjectDetail` 的同心圆角（`innerRadius = outerRadius - padding`）与主指标小数阶梯排版（整数大号 Semibold、小数位缩至 70% 且降透明度）。
5. **洞察图表逐帧生长（`InsightsView`）**
   - 进入 `Insights` 时，365 天热力图按列极轻错落淡入（每列 `0.015s`），近 12 个月柱状图从底平滑生长到位（`0.45s` spring）。

#### 2. 其余 1.7 / 长期高标准升级队列
- **代码架构升级**：
  - **Session 冷热分区归档与 iCloud 状态透明化**：随着老用户累计上万条 Session，引入按年分区聚合缓存，并在 Settings 显示明确的 iCloud 同步状态指示（消除换机同步焦虑）。
  - **Live Activity 端到端状态机压测**：补全跨进程杀进程/超时边界测试。
- **UI 与跨端体验**：
  - **iPad / Apple Silicon Mac 双栏原生适配** + **Deep Mode OLED 纯黑沉浸省电模式**。
  - **真机待验（含即将到货的 iPhone SE 2）**：Card 4 转场开合手感、浅↔深主题零白闪、1.6 新动效流畅度、4.7 寸小屏防裁切、德/西/法长词、CloudKit 双设备与 StoreKit 沙盒。
- **产品独特亮点挖掘**：
  - **「专注年轮 / 声波指纹」年度海报**：除热力图格子外，将全年专注时长映射成同心年轮或声波纹，打造年度级高审美晒单传播物。
  - **Apple Watch 极简伴侣端（1.8/2.0）**：针对练琴、绘画、阅读等手机远离双手的场景，实现抬腕一键 Start / Pause。
- **RTL 专项（单独立卡）**：`ar`。必须前置全界面 RTL 镜像审计（不可只靠静态断言）。
- **ASO v3 批处理已落地**：局部特写硬规则（零半截文字、零 TabBar/滚动条残影）已固化至 `scripts/compose-store-screenshots.swift`。

---

## 3. Execution Receipt（执行 Agent 完成任务后必填）

### 2026-12-09 · 1.6 ASC 提审（WAITING_FOR_REVIEW）

- Last Task: ASC API 三步——`prepare`（建 1.6 版本页 + 9 语商店字段）→ `screenshots`（10 张带注释 ASO v3）→ `submit`
- Runs: `48287588746`（prepare，建版本 `7881a02b`，挂 build 9）/ `48287772774`（screenshots，10 张 `COMPLETE`）/ `48288057261`（submit，提交单 `6858a79f`）
- Verified: `asc-status.yml` `48288194049` → **`1.6 | IOS | WAITING_FOR_REVIEW | AFTER_APPROVAL`**；1.5 `READY_FOR_SALE`；`build 9 | VALID`；IAP `APPROVED`
- Notes: 全程 API 脚本，无网页登录；配图为库里 10 张带注释图（1320×2868，6.9" 槽位）；旧截图集由脚本先清空再传

### 2026-12-09 · 1.6 合并 / 升号 / build 9 上传（build VALID）

- Last Task: 合并 `1.6-motion-polish` → master；`project.yml` 升 `"1.6"`；补 9 语 `What's New — 1.6`；`release.yml -f build_number=9` 上传 ASC
- Commits: `41838ba`（1.6 代码 + 台账）→ `a82989b`（升号 + 文案 + ASC 脚本默认 1.6/9）→ `6464900`（台账漂移清理）→ 本次台账提交
- Verified: release `48282977871` ✅；master push CI `48282960594` ✅；`asc-status` `48286300881` → **`build 9 | VALID | expired=False`**（上传 2026-12-09T02:42:20-08:00）；1.6 版本页尚未创建（等待 `prepare`）
- 文案: `asc_release.py selfcheck` 通过，10 个 locale 无缺失；en What's New 425 字符
- Notes: 无 1.5 线上改动；1.5 仍 `READY_FOR_SALE`

### 2026-12-09 · Dispatch B / 1.6 代码层（CI 5/5 全绿）

- Last Task: 1.6 极致动效与审美精雕 1–5 全部落地（60 刻度 + 末端微光、numericText + 按压微缩 + 触感、Deep Mode 入场/结案印章、海报 3D 微倾 + 高光、Insights 错落生长）
- Head Commit: `8275ef6`（`1.6-motion-polish`，基于 `origin/master` `615bceb`；1.6 代码）+ 台账 `1b796d6`
- Verified CI: `48261620945`（`1.6-motion-polish`）**5-job 全绿**：`test-and-build` 191s / `widget-compile` 144s / `storekit-test` 928s / `storekit-live` 915s / `screenshots` 816s；artifact `appstore-screenshots` 4.0MB + `widget-renders`
- 本机验证: `swift build --package-path Packages/DeeplogUI` ✅；`sync_localizations.py --check` ✅（9 语 289 条）；`check_localization.py` PASS
- Files Touched: `Packages/DeeplogUI/.../{ProgressRing,HeatmapView}.swift`、`Sources/DeeplogApp/{Components,HomeView,TimerView,DeepModeView,SharePosterView,InsightsView,ProjectDetailView}.swift`、`Sources/DeeplogUITests/LargeTextLayoutUITests.swift`、`Resources/Localizable.xcstrings`、`Localizations/*`
- Notes: 新增动效全部受 `AmbientMotion.isUITesting` + `reduceMotion` 守卫；无 `repeatForever`；未动 1.5 线上基线

每次交付完成，直接覆盖下方模板并同步追加 `progress.md`：

```markdown
- Last Task: Dispatch A · 1.5 收口发版（**已过审上线，五步全收口**；5-job CI 全绿）
- Head Commit: `fb3511b` + 本次上线回写提交（master；含 ASC API 发版自动化与 CI 冷启动修复）
- Verified CI: `47821813077`（release build 8 ✅）、`47831062452`（prepare）、`47831976535`
  （screenshots 10/10 COMPLETE）、`47832458329`（submit）、`47832629652` / `47870219222`
  （审核中复核）、**`47972108049`（asc-status：1.5 `READY_FOR_SALE`，公开接口确认美区在售）**、
  **`47863371462` 5-job 全绿**（`test-and-build`、`widget-compile`、`storekit-test`、`screenshots`、`storekit-live`）
- Files Touched: scripts/asc_release.py（新）、.github/workflows/asc-release.yml（新）、
  docs/asc/screenshots/aso-v3-2026-12/（10 张入库）、docs/asc/release-1.5-checklist.md、
  docs/asc/appstore-copy-i18n.md、HANDOFF.md、progress.md
- Visual / Artifact Check: 十张 ASO v3 全 1320×2868，ASC 侧 `assetDeliveryState=COMPLETE`；
  1.5 页面 11 语本地化字段长度与文档一致（desc 604–1788 / kw 31–91 / whatsnew 154–438）
- New Pitfalls / Remaining Risks: ① `APP_IPHONE_69` 已从 API 枚举移除，6.9 与 6.7 合并为
  `APP_IPHONE_67`；② 分片 PUT 不能带 `Authorization`，否则 400；③ 新版本页会继承上一版截图集，
  换图必须先删；④ 审核备注是版本级的，不复制会被拒；⑤ 线上有 `pl` 槽位不在九语清单里；
  ⑥ 对 master 频繁 push 会用并发组把跑着的 5-job 掐掉，收尾阶段要停止 push；⑦ macOS runner
  排队约 24–25 分钟后会把仍是 `queued` 的 job 判 `cancelled`（`steps` 为空，不是失败）——
  收尾只单点触发一次、只 `--job` 补跑被取消的那个，不要整跑重开

```

---

## 4. Invariants & Hard Pitfalls（架构不变量与硬坑）

### 代码与视图不变量
- **Card 4 根层转场**：`HomeView` → `TimerView` 已拆掉 `fullScreenCover` 改为 `ContentView` 根级 `ZStack` overlay + `@Namespace` + `matchedGeometryEffect`（跨 `fullScreenCover` 配不上）。覆盖层无呈现事务，`@Environment(\.dismiss)` 为空操作，收起走回调；覆盖层必须保持 `.accessibilityAddTraits(.isModal)`、底层 `.accessibilityHidden`；底色用 `.identity` 瞬时铺满避免双环重影。
- **循环动效与 UI 测试**：`repeatForever` 会导致 XCUITest 等空闲永不返回，所有环境呼吸动效必须受 `AmbientMotion.isUITesting` 与 `accessibilityReduceMotion` 守卫。
- **Card 3 共享存储与前台重读**：`Persistence` / `Formatters` / `AppIntents` 已在 `Sources/DeeplogShared`（App 与 Widget 共编）。扩展进程写同一个 App Group 库后，App 内存态不会自更新，`AppModel.handleForeground()` 必须保持 `reloadFromStore()`。
- **本地化红线**：`Resources/Localizable.xcstrings` 为真值源，改文案后必跑 `sync_localizations.py --check`；**严禁翻译** `accessibilityIdentifier`、CSV 表头（`startedAt`/`hours`）、JSON 备份键名、`deeplog://`；多参数译文用显式位置参数 `%1$lld` / `%2$@`；SwiftUI 缺 key 会静默回落英文且 CI 绿，必须靠单测覆盖率闸门兜底。
- **StoreKit 权益真值**：`StoreManager.state` 只信 `EntitlementSource`（`Transaction.currentEntitlements`），`UserDefaults["proUnlocked"]` 仅为 1.0 只读遗留标记，严禁在 `purchase()` 回写；StoreKit XPC 超时必须用 `TimeoutResumeGate` 非结构化硬超时，不能用 `withTaskGroup`（会死等阻塞子任务）。

### CI、测试与 Git 坑
- **环境边界**：本机无完整 Xcode / iOS Simulator，所有 iOS 编译、单测、UI 测试以 GitHub Actions（`macos-26`）为唯一真值。
- **ITMS-90725（已知，不阻塞）**：Xcode 26.5 / iOS 26.5 SDK 打包会收到 Apple 前瞻警告；**2027-04 起必须 iOS 27 SDK**，届时把 runner 换到 Xcode 27 重打包即可，代码不改。build 9 已正常 `VALID`。
- **触发规则**：`screenshots` 与 `storekit-live` 仅在 `workflow_dispatch` 运行，push 时跳过；UI 走查已加 `dismissPendingSystemAlert` 清系统相册权限弹窗；**渲染断言绿 ≠ 视觉正确**（必须拉 `widget-renders` / `appstore-screenshots` artifact 肉眼看图）。
- **包级单测只信 CI**：`Packages/DeeplogCore` / `Packages/DeeplogData` 的 `swift run CoreTests` /
  `DataTests` 已固化在 `test-and-build` 里（`47863371462` 实测 107 / 84 例全过），本机不需要留 `.build`
  （曾累积 512M）。仍要本地跑时加 `--scratch-path /tmp/deeplog-build`。
  **不建议给该 job 加 SPM 缓存**：耗时大头是 `xcodebuild`，macOS cache 跨 Xcode 版本易失效。
- **macOS 排队取消**：`screenshots` / `storekit-test` 在队列里躺 24–25 分钟后会被判 `cancelled`
  （`steps` 为空、无失败日志，极易被误读成产品挂掉）。同一 SHA 同时存在 push run 与 dispatch run 时更易触发。
  收尾姿势：master 停手 → 单点 `gh workflow run ci.yml --ref master` → 哪个 job 被取消就 `gh run rerun <run> --job <id>` 单独补，别整跑重开。
- **Stacked PR 防坑**：合并上游 PR 时**先**把下游 PR 的 base 改到 `master`，**再** `--delete-branch`；
  基分支一删，下游 PR 直接 `CLOSED`，且闭态不能改 base、不能 reopen，只能重建 PR。
- **本机网络现状（2026-12-07）**：`git fetch/push` 走代理稳定 `CONNECT tunnel failed 502`；
  `codeload.github.com`（tar）与 `api.github.com`（gh）可通 → 用 codeload 快照复原树 + Git Data API 推送。
- **Git 推送防坑**：通过 Git Data API 推送时，文件 mode 必须照抄 `git ls-tree`（`scripts/*.sh` 为 `100755`），移动/删除文件必须按 `--name-status` 对旧路径发 `sha: null`；`git fetch` 失败时**严禁 `git reset --hard origin/master`**。

### Portal / ASC / Ego Lite 坑
- **极简人工红线**：能不让用户操作就不让用户操作；GitHub/Portal/ASC 网页配置、填表、上传、提交一律由 Agent 通过 `ego-browser` 或 ASC API 脚本完成，**用户只负责登录与二次验证（2FA）**。
- **Portal 能力现状（勿重复操作）**：`com.rocktier.deeplog.widget`（id `46ZR6XDJ79`）已开 `ICLOUD` + `XCODE_6`（复用 `iCloud.com.rocktier.deeplog`，勿新建容器）+ `APP_GROUPS`（`group.com.rocktier.deeplog`，勿误勾 `AltStore` group）。Portal 改任何 capability 点 Save 后必点二次 Confirm。
- **ASC 网页交互**：中文界面遇空白弹窗时用 `page.cdp("Emulation.setLocaleOverride", {locale:"en-US"})` + 重载；表格行非 `<tr>` 时用搜索框过滤；DOM ref 跨轮易失效，点击前现场重取 snapshot；页面仅出 canvas 空壳时 reload 一次；脚本末必须 `await task.finish({ keep: [] })`。
- **截图槽位**：1320×2868 仅能传 6.9"「带灵动岛的 iPhone（大显示屏）」槽位，单槽位硬上限 10 张。

### 产品与盈利不可破红线（勿再议）
- **最严苛评审 & 盈利唯一准则**：所有后续版本与新功能必须以 **最严苛 App Store 评审 + 非中国大陆市场盈利最大化** 为唯一衡量标准，绝不迎合、不报喜不报忧，优先修补影响转化、留存与 ASO 获客的真实短板。
- 商店名 `Deeplog - Practice Timer`（`Deeplog` 已被占）；App 内显示 `Deeplog`。
- 8 款主题 ID 稳定勿改（默认 Blue Hour）。
- Deep Mode 无暂停、离开即如实记中断；永远不做 streak 羞辱、徽章墙、排行榜、彩带、番茄钟。

---

## 5. Fixed Resources & Commands

| 资源 | 值 |
|---|---|
| Repo / Branch | `Rocktier/deeplog` (`master`) |
| Team ID | `7384875SK5`（个人账号 Lei Dang） |
| ASC App ID | `6840284722`（`com.rocktier.deeplog`，Widget `com.rocktier.deeplog.widget` / `46ZR6XDJ79`） |
| iCloud / App Group | `iCloud.com.rocktier.deeplog` / `group.com.rocktier.deeplog` |
| Secrets | `ASC_KEY_ID` (`72YZB3ALG2`) / `ASC_ISSUER_ID` / `ASC_PRIVATE_KEY` / `ASC_TEAM_ID` |
| 隐私 / 支持 URL | `https://www.rocktier.com/privacy/deeplog` / `https://www.rocktier.com` |

```bash
# 只读查 ASC 版本/构建/内购/证书（无需登录网页）
gh workflow run asc-status.yml --repo Rocktier/deeplog
# ASC 发版四步（免登录，mode=inspect/prepare/screenshots/submit）
gh workflow run asc-release.yml --repo Rocktier/deeplog -f mode=inspect
# 全量 5-job CI（支持 screenshot_language 输入：en / de / ja 等）
gh workflow run ci.yml --repo Rocktier/deeplog
# 签名与扩展 profile 体检（build 99，不上传）
gh workflow run archive-check.yml --repo Rocktier/deeplog
# 正式打包上传 ASC（递增 build_number）
gh workflow run release.yml --repo Rocktier/deeplog -f build_number=7
# 查失败日志
gh run view <run-id> --repo Rocktier/deeplog --log-failed
# 校验多语言同步无漂移
python3 scripts/sync_localizations.py --check
# 本机跑包级单测（产物丢 /tmp，仓库里不落 .build；CI 的 test-and-build 已覆盖同样两条）
swift run --package-path Packages/DeeplogCore --scratch-path /tmp/deeplog-build CoreTests
swift run --package-path Packages/DeeplogData --scratch-path /tmp/deeplog-build DataTests
```

---

## 6. ASC 发版自动化（2026-12-07 起 · 免网页登录）

ASC 网页登录态一两天就掉，每次发版都要人守着密码 + 2FA。建版本页、填本地化、传宣传图、
提审这套动作本身是确定的，且仓库已有 ASC 三件套密钥，所以全部脚本化：

| 文件 | 作用 |
|---|---|
| `scripts/asc_release.py` | 六个模式：`selfcheck`（本地只解析文案）/ `inspect`（只读体检）/ `prepare` / `screenshots` / `submit` / `all` |
| `.github/workflows/asc-release.yml` | `workflow_dispatch` + `mode` 输入，密钥同 `asc-status.yml` |
| `docs/asc/screenshots/aso-v3-2026-12/` | 6.9" 槽位的 10 张成品图，CI 直接从这里读 |

**输入只有一个**：`docs/asc/appstore-copy-i18n.md`（英文 description/keywords 在
`appstore-copy.md`）。改文案只改文档，脚本不用动。

**已验证跑通 1.5 全流程**：`prepare` `47831062452` → `screenshots` `47831976535` →
`submit` `47832458329` → `asc-status` `47832629652` 显示 `WAITING_FOR_REVIEW`。

### 下一版（1.6）发版只需

```bash
# 1) 升 project.yml 版本号 + 在 appstore-copy-i18n.md 加 `## What's New — 1.6`
# 2) 打包上传（build 号递增）
gh workflow run release.yml --repo Rocktier/deeplog -f build_number=9
# 3) 四条命令走完 ASC
gh workflow run asc-release.yml --repo Rocktier/deeplog -f mode=prepare
gh workflow run asc-release.yml --repo Rocktier/deeplog -f mode=screenshots
gh workflow run asc-release.yml --repo Rocktier/deeplog -f mode=submit
gh workflow run asc-status.yml --repo Rocktier/deeplog
```

> `prepare` / `screenshots` 都是幂等的：重复跑只会把已有版本页重写一遍、截图集清空重传。
> `ASC_VERSION` / `ASC_BUILD` 可用环境变量覆盖（默认 `1.5` / `8`）。


---

## 7. 代码级深度准备包（1.7+ 差异化功能亮点 & 极致动效规格 · 2026-12-12 源码审计）

> **约束**：当前 `1.6 (build 9)` 正在 `WAITING_FOR_REVIEW`，以下全部落于 `1.7+` 分支，**勿在过审前改写 1.6 基线代码**。所有设计以「最严苛评审 + 非大陆盈利最大化」为唯一标准，且严守「无番茄钟、无 streak 羞辱、无徽章墙、无排行榜」红线。

### A. 竞品空白功能亮点（直接基于现有 `PracticeSession` / `Aggregation` / `AVAudioEngine`）

1. **「练习档案本 & 专注年轮」（Focus Series + Annual Rings）**
   - **现状缺口**：`PracticeSession`（`Packages/DeeplogCore/Sources/DeeplogCore/Models.swift`）已记录 `focus`（练前意图）与 `note`（练后反思），但目前仅在明细行与 `MonthlyReview.highlightFocus` 零散展示，未形成纵向复盘价值。
   - **代码方案**：
     - `DeeplogCore/Aggregation.swift` 新增 `focusSeries(for projectId:)`：对标准化后的 `focus` 聚类，按时间线串联「同一曲目 / 同一技能点」的历次时长走势与反思笔记，形成**刻意练习复盘流**。
     - `DeeplogCore/Aggregation.swift` 新增 `annualRings(year:sessions:)`：将全年 365 天每日时长映射为极坐标同心年轮数据；`DeeplogUI` 新增 `AnnualRingCanvas`，并在 `SharePosterView` 增加「年轮指纹」高审美导出卡。
   - **盈利锚点**：作为 Pro 高客单价核心权益（可打印 PDF 年度/项目练习档案册 + 年轮海报），支撑海外音乐人/语言学习者/独立开发者群体从 `$6.99` 向 `$9.99–$12.99` 溢价。

2. **「诚实深度矩阵」（Best-Hour Depth Matrix）**
   - **现状缺口**：`Aggregation.dominantTimeOfDay` 当前仅输出单一标签，未利用 `startedAt` + `accumulatedSeconds` + `leftAppAt`。
   - **代码方案**：在 `Aggregation.swift` 新增 `timeOfDayDepth(sessions:)`，按 `morning / afternoon / evening / lateNight` 四时段统计**平均单次持续时长**与 **Deep Mode 兑现率**（无数据时为 `nil`）。只呈现实证，不说教，帮助用户找出“一天中自己最能坐得住的时段”。

3. **零体积合成声景 & 触觉节拍（`AmbientSoundEngine`）**
   - **现状缺口**：`CompletionChime.swift` 已搭好 `AVAudioEngine` + `.ambient` + `.mixWithOthers` 管线，但仅用于结束提示音。
   - **代码方案**：扩展 `Sources/DeeplogApp/CompletionChime.swift`（或拆 `AmbientSoundEngine.swift`），纯算法实时合成可选粉噪/轻雨白噪或 60BPM 低频机械节拍（0 音频文件体积、不抢用户音乐声道），配合 `Haptics.swift` 提供可选「整 15 分钟轻脉冲」物理感知。

4. **灵动岛与多项目桌面小组件交互纵深**
   - **现状缺口**：`DeeplogLiveActivity.swift` 灵动岛展开态尚无交互按钮；`WidgetSnapshot` 仅绑定单一 `currentProject`。
   - **代码方案**：在 `DeeplogLiveActivity.swift` 展开态接入 `Button(intent: PauseSessionIntent())` / `FinishSessionIntent()`；Pro 开放 `SelectProjectWidgetIntent`（`AppIntents.swift`），允许用户为不同项目钉选独立桌面小组件。

### B. 极致动效与视觉升级规格（精确到视图与手势）

1. **Home → Timer 蓄力启动（Hold-to-Start）**：
   - 将 `HomeView` 普通点击升级为可选/默认 `0.45s` 长按蓄力启动（外圈 `ImmersiveRing` `trim` 随按压填充 + `Haptics` 渐强脉冲），满格触发 `SessionRingMatch`（`Components.swift:224-237`）弹簧展开进入 `TimerView`，把“坐下来开始练习”做成物理快门仪式。
2. **TimerView 运行态时间物理感**：
   - 解决自由计时仅靠 1.4% 轨道呼吸的空洞感：在 `ImmersiveRing`（`Components.swift:30-135`）60 枚 `Canvas` 刻度上加入 `TimelineView(.animation(minimumInterval: 1/30))` 驱动的秒级微光游标（`reduceMotion` 下关闭，主计时数字保持 `monospacedDigit` 静止）。
3. **Insights 图表可探索化（Scrubbing）**：
   - `HeatmapView.swift`（目前 `.accessibilityElement(children: .ignore)` 无点击交互）支持点击/拖拽查看单日时长浮层气泡；`MonthlyTrendChart` / `WeekTrendChart` 支持长按十字准星 Scrub 游标 + `Haptics.selectionTick()`。
4. **PaywallView 真实数据预览锚点**：
   - 替代当前静态文字列表（`PaywallView.swift:36-69`），用用户已有历史数据实时渲染「模糊→清晰」365 天热力图缩略预览，直观展示“解锁后你的数据长什么样”。


### C. 真机到位前可执行队列（Pre-Device Sprint · 不等 SE 2）

> 严格在独立分支 `feat/1.7-prep` 推进，**绝不改动/覆盖正在审核的 `1.6 (build 9)` 主干**。

1. **纯逻辑与单测先行（本机 `CoreTests` + `DataTests` 即可全验证）**：
   - ✅ 2026-12-12 已落地（分支 `feat/1.7-prep`，`65f2e65`）：`DeeplogCore/FocusInsights.swift` 新增 `focusSeries(for:)`、`annualRings(year:sessions:)`、`timeOfDayDepth(sessions:)`，覆盖聚类归一、全年 365 格、四时段平均时长与 Deep Mode 兑现率；`CoreTests` **122/122** 本机全绿。master 未动。
2. **纯 UI/动效与 CI 截图验证（GitHub Actions `ci.yml` 5-job）**：
   - ✅ 2026-12-12（`b789f3d`）：`DeeplogUI/AnnualRingCanvas.swift` 已提供 `AnnualRingCanvas` 与 `AnnualRingPoster`，本机 `swift build --package-path Packages/DeeplogUI` 通过；尚未接入 App 页面。
   - 剩余：分享海报接入年轮模板、`HeatmapView` / 趋势图 Scrubbing、`PaywallView` 真实热力图预览；接线后跑 `ci.yml` 验证截图。
3. **1.6 审核追踪**：
   - 定时或手动跑 `gh workflow run asc-status.yml --repo Rocktier/deeplog` 关注 `1.6` 过审自动发布状态。
4. **留待 SE 2 到货后实测（不可提前盲改手感参数）**：
   - 1.6 真机四项（Card 4 转场、浅↔深零白闪、4.7 寸长词防裁切、CloudKit/StoreKit 沙盒）及 1.7 `Hold-to-Start` 触觉强度、`AVAudioEngine` 锁屏/后台声景混音。


### D. 1.7 同源修复与 TestFlight 说明（2026-12-12）

- **TestFlight 未更新说明**：`1.6 (build 9)` 仍在 `WAITING_FOR_REVIEW`，严守红线未在 `master` 打新包，故 TestFlight 仍停在旧版（如需让 SE 2 用 TestFlight 测 `1.6 build 9`，先在 ASC 检查 `build 9` 是否已分配给 Internal Testing Group）。
- **分支 `feat/1.7-prep` 最新落盘**：
  - `51f22bb`：同源 `applyTheme(_:followSystem:)` 覆盖根窗及全 App 14 处 `.sheet`（修复 `ContentView` `paywallContext` 与 `OnboardingView` 边界漏洞）；修 `AnnualRingCanvas` 防裁切、`DeepModeSheet` `[.medium, .large]` + `ScrollView`、`PaywallView` `ScrollView`。
  - `0f8432b`：`PaywallView` 接入用户真实 30 天清晰 → 365 天模糊热力图预览；`InsightsView` 补齐 30 天截断点击弹墙与「专注年轮」卡片/海报预览（`CoreTests 122/122`、`DataTests 84/84`、`DeeplogUI`、`9 语 289 条`全绿）。
- **下一 Agent 执行动作**：等待 `1.6` 过审后，在 `feat/1.7-prep` 补齐新增英文词条的 9 语翻译、完成图表 Scrubbing 与 SE 2 真机四项复测，再合并 `master` 发 `1.7`。
