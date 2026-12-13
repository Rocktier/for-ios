# Progress Log

## Session: 2026-12-07（1.5 收口发版：合栈 → 升号 → build 8 → ASC 提审）

1.4 `build 7` 于本日 `READY_FOR_SALE`（`asc-status` run `47777642443`），转入 1.5 收口。全程按
`HANDOFF.md` Dispatch A 五步执行，每步留证据。

### 步骤 1 · 合入 1.5 PR 栈（#8 → #9 → #10）

- **PR #8（Card A 扩语 + Card D 宣传图）**：`gh pr merge 8 --squash --delete-branch` → master `43dbccf`。
- **坑：删基分支会连带关掉 stacked PR。** #9 的 base 是指向 Card A 的 feature 分支，分支删除后
  GitHub 直接 `CLOSED`，且闭着状态不能改 base、不能 reopen（`Cannot change the base branch of a
  closed pull request`）。在 Card B 分支上重建 PR #11，仍 `CONFLICTING`。
- **冲突根因**：`Localizations/{es,fr,pt-BR}.lproj/Localizable.strings` 与 `Resources/Localizable.xcstrings`
  在 master（Card A squash）与 Card B 分支两侧都是「新增」，Git 走 add/add 与 content 冲突；
  逐 key 核对确认 Card B 侧是 **Card A + Card B 超集**（275 → 287 词条，0 行删减）。
- **解法（本机无网络 push 时的通用手法）**：`git fetch` 走代理稳定 502（`CONNECT tunnel failed`），
  `codeload.github.com` 可下 tar、`api.github.com` 可通 → 用 codeload 快照在本机复原 master 树
  （比对 `^{tree}` 与远端一致后），`git merge` 解冲突，再用 **Git Data API**（blob → tree → commit → 建分支）
  把合并结果推成单父提交，PR 干净可 squash。
  - 教训 1：`git checkout --theirs` 的方向取决于「谁被合进来」——我把 master 合进 feature 分支时，
    `--theirs` 给的是 master 版，结果丢了 Card B 的 12 条词条；正确是 `--ours`（或反过来切分支再合）。
  - 教训 2：合并后必须用 `sync_localizations.py --check` 与「key 集合差」双验，不能只看 CI 绿。
- **PR #12**（Card B 重建）：`47795732635` 3/3 ✅（`storekit-test` 首轮 `Create iOS simulator` 抖动、
  rerun 后 15m19s 绿），squash 合入 master `ea6b4ef`，树与本地解冲突结果一致（`995737f`）。
- **PR #13**（Card E 重建）：`47795732635` 之后的新 run 3/3 ✅，squash 合入 master `f3ff44d`。
  冲突取 Card E 侧：`HANDOFF.md`（1.5 收口计划）、7 个时长 key 的重命名、`compose-store-screenshots.swift`
  （405 行 vs 368 行，Card D + ASO v3 超集）。
- 旧 PR #10 / #11 已关闭并注明由 #12 / #13 接替，无改动丢失。

### 步骤 2 · 升版本号与发版清单

- `project.yml:85` `CFBundleShortVersionString` `1.4` → `1.5`，build 号注释补到「1.5 用 8」。
- 新增 `docs/asc/release-1.5-checklist.md`：五步流程 + 1.5 内容清单 + 提交前提醒（德语 Sie、宣传红线、
  槽位上限、真机待验）。
- `docs/asc/appstore-copy-i18n.md` 补 `## What's New — 1.5` 九语段（en / zh-Hans / zh-Hant / ja / ko / de /
  es-ES / es-MX / pt-BR / fr-FR），并把截图条目更新为 ASO v3 暖纸白 10 张；字符上限校验 0 项超限，
  What's New 长度 156–442 字符（Far below 4000）。
- 提交 `17d8157` 推送 master（Git Data API，同因 push 502）。

### 步骤 3 · 5-job 复验与 build 8

- 升号 push CI `47802662891`：`test-and-build` / `widget-compile` / `storekit-test` 3/3 ✅。
- `workflow_dispatch` 5-job `47805463256`：`test-and-build` ✅ / `widget-compile` ✅ / `screenshots` ✅
  （18 屏，抽查 `02-home` 显示 `2h 15m`、`09-insights` 显示 `24h 56m` 与「You log most of your time in
  the evening.」，无裁切）/ `storekit-test` 首轮挂 `Create iOS simulator`，重跑后 ✅。
- `storekit-live` 本轮反复抖动（见下），属模拟器基建：
  - attempt 1：`testClearedTransactionsStopUnlocking` 断言 `free != purchased`（冷启 storekitd 未在 90s 轮询窗内交付记录）；
  - attempt 2：`Boot iOS 18.6 simulator` → `still not visible in xcodebuild destinations`；
  - attempt 3：两条购买用例均 90s 内未拿到 entitlement；
  - attempt 4：再次卡在 boot。
  基线 1.4 同代码同样靠 rerun 才绿，判定为当日 macOS runner 容量紧张（30 分钟排队 + 三条 sim job 并发）。
- `release.yml -f build_number=8` run `47821813077` 3m 余 ✅：证书清理 → `ARCHIVE SUCCEEDED` →
  `EXPORT SUCCEEDED` → 上传成功；`asc-status` `47823269196` 确认 **`build 8 | VALID | expired=False`**。
  - 附带 warning：`build/*.ipa` 路径未命中（artifact 上传为空），但不影响 ASC 上传本身。

### 步骤 4 · ASC 建 1.5 版本页 + 11 语 + ASO v3 提审（改用 ASC API，已完成）

- 原计划走 `ego-browser` 网页，登录态 `/login?authResult=FAILED`，已 `handOff` 给用户；
  但网页这条路每天都要人守 2FA，且建版本页/填本地化/传图/提审本身是确定的动作。
- **改为 ASC API 自动化**（仓库早有 `ASC_KEY_ID` / `ASC_ISSUER_ID` / `ASC_PRIVATE_KEY`，
  `release.yml` 与 `asc-status.yml` 在用）：
  - 新增 `scripts/asc_release.py`：`selfcheck` / `inspect` / `prepare` / `screenshots` / `submit` / `all`；
    文案解析自 `docs/asc/appstore-copy-i18n.md`（英文 description/keywords 取 `appstore-copy.md`）。
  - 新增 `.github/workflows/asc-release.yml`：`workflow_dispatch` + `mode` 输入。
  - 十张 ASO v3 图入库 `docs/asc/screenshots/aso-v3-2026-12/`，CI 直接读。
- **inspect 发现两件事**：① 1.4 线上其实有 **7 个本地化槽位**，多出一个 `pl`（内容是英文模板），
  九语清单会漏掉它 → 补进目标列表并用英文兜底；② `build 8` = `76fed651` `VALID`。
- **prepare** `47831062452`：建版本 `8826a04d`（`AFTER_APPROVAL`，挂 build 8），
  `en-US`/`zh-Hans`/`zh-Hant`/`ja`/`ko`/`de-DE`/`pl` 更新 + `es-ES`/`es-MX`/`pt-BR`/`fr-FR` 新建；
  appInfo 选 `PREPARE_FOR_SUBMISSION` 那份（新建版本后才出现），补四个新语种的名称/副标题。
- **screenshots** `47831976535`：10 张全部 `COMPLETE`，截图集 `b64fe7e1`。
- **submit** `47832458329`：挂 build → 复制上一版审核备注 → 提交单 `d9b737fd` → `submitted: true`。
- **核验** `asc-status.yml` `47832629652`：**`1.5 | IOS | WAITING_FOR_REVIEW | AFTER_APPROVAL`**，
  `1.4 | READY_FOR_SALE`，`build 8 | VALID`。

#### ASC API 当天踩的四个坑（已固化进脚本）

1. `APP_IPHONE_69` **不在**合法枚举里（报错列出 33 个值）：2026-12 起 6.9 与 6.7 合并为
   `APP_IPHONE_67`，同槽位接受 1320×2868 → 改 `SHOT_TYPES` 按序试。
2. 分片 PUT 到预签名 URL **不能带 `Authorization`**，多一个 header 就 `400 Invalid request`
   → 单独 `upload_put()` 只带 `requestHeaders`。
3. 新建版本页会**继承上一版截图集**（inspect 看到「已有 10 张」），换图必须先 DELETE 旧集。
4. 审核备注 `appStoreReviewDetail` 是版本级的，新版页为空，不复制就提交会被拒。
   另：`appStoreVersionSubmissions` 已弃用，要走 `reviewSubmissions` 三步。

#### 过程性事故

- 对 master 连续 push（脚本修正 4 次）会用并发组把跑着的 5-job **掐掉**：`47805463256` 的
  `storekit-live` 最终 `cancelled` 而非 `failure`。收尾阶段应停止 push 再跑全量。
- Git Data API 上传 blob 偶发 `HTTP 400`（8MB 图批里一次），加 5 次重试后全通。

### 步骤 5 · CI 收口：5-job 干净全绿（2026-12-08 00:52 · run `47863371462`）

原派单里唯一没收口的是 `storekit-live` 缺一次干净全绿。当晚它反复挂模拟器基建
（boot 后设备不可见 / 90s 内 entitlement 未交付），修完闸门与 allowance 后仍被排队取消反复打乱，
最后用「停手 → 单点触发 → 只补被取消的那个 job」走通：

- `47850742268`（attempt 2）：`storekit-live` 首次真绿——3 例 0 失败，**30.3s** 跑完
  （`testClearedTransactionsStopUnlocking` 27.4s / `testLivePurchaseUnlocks` 2.7s /
  `testPurchaseSurvivesFreshInstall` 0.14s），证明 180s 轮询 + 240/300 allowance 的修法有效；
  同 run 的 `screenshots` / `widget-compile` 也 ✅，但 `test-and-build` 与 `storekit-test` 被取消。
- `47863371462`（`5631063`，attempt 2）**五 job 全 ✅**：

  | job | 结果 | 证据 |
  |---|---|---|
  | `test-and-build` | ✅ 2m52s | macOS 上 `swift run CoreTests/DataTests` 全过 |
  | `widget-compile` | ✅ 2m31s | 扩展 target 编译通过 |
  | `storekit-test` | ✅ 14m | UI 4 例 0 失败，`153.758s`；`PaywallTapUITests` 56.2s、`SimulatorCoverageUITests` 97.6s |
  | `storekit-live` | ✅ 14m8s | 3 例 0 失败 `43.167s`，无 rerun |
  | `screenshots` | ✅ 13m20s | 18 屏入库 `appstore-screenshots`（3.1MB），含 `12/13/14-large-text-*`、`09b-insights-bottom` |

- `screenshots` 在第一次排队 25 分钟后被判 `cancelled`，单 job `gh run rerun --job` 后 13m20s 绿。
- `asc-status` `47870219222` 复核：`1.5 | WAITING_FOR_REVIEW`、`1.4 | READY_FOR_SALE`、`build 8 | VALID`、
  `com.rocktier.deeplog.pro | APPROVED`——**状态没退，不需要重新提交**。

#### 新增坑：排队取消会伪装成失败

GitHub 的 macOS runner 队列在 24–25 分钟后会把仍是 `queued` 的 job 判 `cancelled`，
`steps` 数组为空、没有任何日志。看起来像产品挂了，其实是没抢到机器。
同一天里 `47850683280` / `47850742268` / `47863371462` 各被取消过一个 job。
判据：`gh api .../jobs` 里该 job `steps` 为空 + `conclusion=cancelled` → 直接 `--job` 补跑，不要改代码。

#### 清理与本地缓存（2026-12-08 01:00）

- 删 `Packages/DeeplogCore/.build`（254M）与 `Packages/DeeplogData/.build`（258M），仓库体积 551M → 39M。
  两者是被 `.gitignore` 忽略的 SPM 缓冲，来自 12-06 / 12-07 本机手动 `swift run`，删掉不影响 CI 任何环节。
- 顺带清掉 `/tmp` 六份台账底稿（`handoff-master/new.md`、`progress-master/new.md`、`h2.md`、`p2.md`）。
- **包级构建本来就在 GitHub 上跑**，不是本地专属：`test-and-build` 依次执行
  `sync_localizations.py --check` → `swift run --package-path Packages/DeeplogCore CoreTests` →
  `swift run --package-path Packages/DeeplogData DataTests` → `xcodegen generate` → `xcodebuild build`。
  `47863371462` 实测：`CoreTests: 107 passed, 0 failed`、`DataTests: 84 passed, 0 failed`，
  CoreTests 全量编译 13.36s，job 总时长 2m52s，末行 `** BUILD SUCCEEDED **`。
- **决定：不给 `test-and-build` 加 SPM 缓存**。该 job 的耗时大头是 `xcodebuild` 而不是 SPM 解析/编译；
  macOS runner 的 cache 跨 Xcode 版本容易失效、命中率不稳，省 10–15 秒不值得多一层维护面。
  等 job 时长真涨起来（或 `xcodebuild` 拆成独立 job 后）再议。
- 本机若仍要跑包级单测，用 `--scratch-path` 把产物丢到 `/tmp`，仓库里不再落 `.build`。

### 步骤 6 · 过审上线（2026-12-08 10:36 · run `47972108049`）

- 用户收到 Apple 的「通过」通知后，跑 `asc-status.yml` 复核：
  **`1.5 | IOS | READY_FOR_SALE | releaseType=AFTER_APPROVAL`**，`1.4` 仍是 `READY_FOR_SALE`
  （ASC 保留历史版本记录，不表示它还在商店前台）。`build 8 | VALID`，内购 `APPROVED`。
- 再用公开接口确认「真的上架」，不能只看 ASC 状态：
  `https://itunes.apple.com/lookup?id=6840284722&country=us` →
  `version=1.5`、`currentVersionReleaseDate=2026-12-07T20:20:37Z`（北京时间 12-08 04:20）、
  `trackName=Deeplog - Practice Timer`，Release Notes 已是 1.5 文案（`2h 12m` 等）。
  `country=cn` 查无结果，与中国区未上架一致。
- **教训**：ASC 的 `READY_FOR_SALE` 只说明版本在可发布状态；是否真的推到商店前台，
  必须用 `itunes.apple.com/lookup` 交叉验证版本与时间，两个源都留证才算收口。
- `HANDOFF.md` Dispatch A 五步至此全绿；下一次 ASC 动作等 1.6：`project.yml` 升号 →
  `release.yml -f build_number=9` → `asc-release.yml` 的 `prepare` / `screenshots` / `submit`。

---

## Session: 2026-12-06（深夜 · 1.5 Card A 扩语 + Card D 多语言宣传图 + Card B 补录微调）

按 `/Users/danglei/Downloads/deeplog-v1.5-task-cards.md` 派单，A+D 先做，随后接 Card B。全部在 feature 分支
开发，**1.4 审核期间不合并 master、不动 `CFBundleShortVersionString`（保持 "1.4"）**。
Stack：`feature/card-a-localization-es-ptbr-fr`（A + D）← `feature/card-b-manual-session-edit`（B）。

### Card A · 扩语 es / pt-BR / fr（9 语齐备）
- `Resources/Localizable.xcstrings` 补齐三语全量翻译：275 条 × 3 = **825 条**，原五语零改动（逐 key 比对确认）。
  - 翻译数据表逐条校验占位符种类/个数、混用位置参数、换行数、译文==key；抓出并修正 16 条罗曼语族同形词
    （`min`/`Total`/`OK`/`Pause`/`Version`/`SESSIONS` 等，闸门会判漏翻）。
- `project.yml` 两 target 的 `CFBundleLocalizations` 扩到 9 语；`sync_localizations.py` 生成 es/fr/pt-BR 三份 `.lproj`。
- `LocalizationCoverageTests` 新增 `testSpanishPortugueseFrenchAreComplete`，运行时解析测试扩到 9 语
  （es/pt-BR/fr 的 "Start" 期望值 `Iniciar`/`Iniciar`/`Démarrer`）。
- `docs/asc/appstore-copy-i18n.md` 补 es-ES/es-MX/pt-BR/fr-FR 六字段 + 1.4 What's New，字符校验全过
  （App Name ≤22/30、Subtitle ≤29/30、Promotional ≤145/170、Keywords ≤91/100、Description ≤1788/4000）。
  顺手修了文档自带校验脚本里 `limits` 键名 bug（`Design` 对不上 `App Name`）。
- **验证**：PR #8；CI `47657977355` 3/3 全绿、`sync_localizations --check` 9 语 275 条、日志 **53 条单测 0 失败**
  （基线 52 + 新闸门 1），明确列出两条九语闸门执行。
- **三语截图走查逐张看过**（dispatch 到 feature 分支）：
  - 西语 `47659524900` screenshots ✅：home/settings/projects/insights/completion + 3 张大字号全完整，
    `Iniciar`/`Esta semana`/`Última: Hoy · 1 h y 35 min`/`MAPA DE CALOR`+`1 año`/德语式长句均不裁切；
  - 葡语 `47661449468` **5/5 全绿**：`Iniciar`/`Não conectado`/`Compartilhar mês`/`Faça seu` 全完整；
  - 法语 `47663319145`：首轮 screenshots 挂 `Unable to find a device`（模拟器基建抖动），rerun 后 **5/5 全绿**，
    8 张逐张看过：`Démarrer`/`Aujourd'hui`/`Cette semaine`/`CARTE DE CHALEUR`+`1 an`/
    `12 DERNIERS MOIS`+`Partager le mois`/12 个月份缩写/`Partager cette session`/`Terminé` 全完整。
  - 已知抖动：西语 `storekit-live` 两次挂在 `Boot iOS 18.6 simulator`；同代码葡语全绿 → 非代码问题，rerun 即可。
- PR #8 `47667867284` 最终 **3/3 全绿**（`storekit-test` 17m22s 含 UI 测试）。

### Card D · 多语言 App Store 带注释宣传图
- `scripts/compose-store-screenshots.swift` 改造：
  - 新增第 3 参数语言码（9 语），顶部内嵌 `copy` 表（11 图 × 9 语文案，缺失回落 en）；
  - CJK 按语言分字体（简繁 PingFang / 日 Hiragino Sans / 韩 Apple SD Gothic Neo / 拉丁 Helvetica Neue），
    本机 CoreText 验证 8 个字体名全部精确命中无回退；
  - 自动识别带语言前缀的截图文件名（`es-02-home.png` 等）；
  - 新增 `--walkthrough` 模式：CI 本地化走查只产 5 张关键页（命名体系与正式 11 张不同），映射后复用正式图文案；
  - **标题条宽度自适应**：`fittedFont` 按 1100px 可用宽度缩字号（保底 46 / 26pt）。
    起因是法语完成页标题 `Une session, clôturée honnêtement` **直接溢出画布被切**——
    只有真正跑一遍法语图才会暴露，光看脚本看不出来。
- 同时缩短 6 条过长文案（es / fr / pt-BR 的完成页与 paywall）：改后 99 条文案预检只剩 1 条 76→73pt。
- 三语各 5 张 1320×2868 示范图落在 `docs/asc/screenshots/{es,fr,pt-BR}/`，逐张肉眼确认：
  标题条盖住状态栏、法/西/葡标题满字号不裁切、下方真迹界面未被遮挡。
- **范围说明**：完整 11 张套图需英文全量截图（CI 多语言 dispatch 按设计只产 5 张走查图）；
  HANDOFF Dispatch C 的 OpenPencil 版式重构是另一条线，需用户评审定调，本轮未动。

### Card B · 补录加焦点 + 历史会话微调与删除（PR #9，stacked 在 A 上）
- **一半已在 1.4 做过**：补录 sheet、`AppModel.addManualSession`、`updateSession` 后端都在。真正缺三块：
  焦点字段、未来时间校验、微调/删除的 UI 入口。
- 新增 `DeeplogCore/SessionEditing.swift`（纯函数，可单测）：
  `validate(start:end:now:)` → `endNotAfterStart` / `endInFuture`（60 秒时钟容差）/
  `durationTooLong(24h)`；`end(start:minutes:)` 按分钟推 end（0 分钟夹到 1，不出零长度）。
- `AppModel`：`addManualSession` 加 `focus` 参数 + **显式 `deepMode = false`**（补录不能冒充专注模式）+
  返回 issue；新增 `editSession`（改起止后**清 `leftAppAt` / `lastResumedAt`**，否则中断判定会凭空生效）、
  `deleteSession`（库 + 内存数组 + 小组件快照）。
- UI：`ManualSessionSheet` 加焦点 + 实时校验 + `DatePicker` 上限 `...Date()`；
  新增 `EditSessionSheet`（改起止 / 看时长 / 删整条 + 确认框）；
  会话行 `onTapGesture` 进编辑 + `swipeActions`（Edit / Delete）。
- 12 条新词条 × 8 非英语语种 = 96 条译文，占位符多重集逐条校验（`Note` 在法语与英文同形，
  按闸门改成 `Remarque`）；`sync_localizations --check` 9 语 **287 条**一致。
- **验证**：`CoreTests` **107 passed / 0 failed**（新增 11 条）；PR #9 `47671673008` **3/3 全绿**，
  `testManualSessionEntryReachesFormAndSubmits` 实测 passed（41s）、53 条单测 0 失败。
- **踩的坑**：首轮 UI 测试挂「找不到 Piano」——项目行是 `Button(label: ProjectRow)`，
  可访问性标签被拼成「Piano, 25.3 h」，按纯标题找 button 必然落空。
  修法：`ProjectsView` 项目行加 `.accessibilityIdentifier("project-row-\(title)")`，与既有
  `projects-reorder-toggle` 同一约定。

### Card C · macOS 兼容前置 —— **无需改动，已满足**
两个 `Package.swift` 早已含 `.macOS(.v14)`、源码零 UIKit 引用，`ci.yml` 的 `test-and-build`
本来就在 macos-26 runner 上跑 `swift run CoreTests/DataTests`。派单写作时信息过时，本轮只做核实不做改动。

### 推送与 SHA 对齐
- 代理 502 / HTTP2 framing 期间用 Git Data API 推送（blob → tree → commit → ref），远端 SHA 与本地不同但树一致。
- 代理恢复后 `git fetch` + 先比对 `^{tree}` 再 `git checkout -B <br> origin/<br>`，两个分支都已对齐，无残留分叉。
- 记一笔 API 坑：`gh api` 不给 `--input -` 时默认 GET，`git/blobs` 这类只能 POST 的端点会直接 404。

---

## Session: 2026-12-06（晚 · 补充 ASO 局部特写规范与 OpenPencil 样张派单）
- 在 `HANDOFF.md` 新增 `Dispatch C · ASO 宣传图重构与局部特写（OpenPencil 视觉方案）`：确立「独立组件直出 / 按容器 `accessibilityIdentifier` 边界框裁切 / 四边 `24px` 零残影自检」三条硬规则与三种版式分工（整机悬浮 / 局部完整卡片特写 / 焦点放大镜），并附上可直接执行的 OpenPencil 3 张样张完整 Prompt。

---

## Session: 2026-12-06（晚 · Dispatch A · 1.4 提审收口完成）

按 `HANDOFF.md` Dispatch A 五步执行完毕，每步留证：

1. **升号与清单**：`project.yml:85` `1.3` → `1.4`，提交 `487f027` 并推送；新建 `docs/asc/release-1.4-checklist.md`。
2. **升号后 CI**：push `47630000057` 三 job 全绿；dispatch `47631081198` 首轮 `storekit-test` 挂 `Create iOS simulator`（基建抖动），`gh run rerun` 后 attempt 2 **5/5 全绿**（test-and-build / widget-compile / screenshots / storekit-test / storekit-live）。
3. **build 7**：`gh workflow run release.yml -f build_number=7` → `47633462518`（3m50s）`ARCHIVE` / `EXPORT` / `Upload` 全成功；Card 0 的证书清理删掉 2 张 `Created via API` 开发孤儿证，个人证书未动；上传后约 1 分钟 `build 7 | VALID`。附带 warning：SDK 26.5 构建，2027 年 4 月起须换 iOS 27 SDK。
4. **ASC 五语提审**（ego lite）：新建 `1.4` 版本页 → en-US What's New 替换成 1.4 文本（491 字符）→ 挂 build 7 → `AFTER_APPROVAL` → 新增 `zh-Hans`/`zh-Hant`/`ja`/`ko`/`de` 六字段 → 17:41 点「提交以供审核」。
5. **API 核验与回写**：`asc-status` `47634485043` 确认 `1.4 | IOS | WAITING_FOR_REVIEW | AFTER_APPROVAL`、`build 7 | VALID`、`com.rocktier.deeplog.pro | APPROVED`；1.3 仍 `READY_FOR_SALE` 至新版本过审。

**本轮新坑（已写回 HANDOFF）**：ASC 新版本页自动继承 1.3 全部元数据，What's New 必须主动替换；语言菜单是虚拟列表，按坐标点会点错语种（误建波兰语），改用 `role:menuitem[name*="德语"]`；误删本地化后必须回 App 信息页再点一次「保存」，否则提交抽屉仍列出旧语种；截图区「0/10」是上传区计数，已有 10 张缩略图代表继承成功。

**剩余**：等审核结果（48h 内）；真机五项视觉/手感确认（转场开合、浅深零白闪、德语裁切、CloudKit 双设备、StoreKit 沙盒）；1.5 队列（es/pt-BR 扩语、ar RTL 专项）等 1.4 过审后再开。

---

## Session: 2026-12-06（下午 · 复核 1.4 六卡合入 + `HANDOFF.md` 瘦身转 Agent 协作协议）
- 复核 `master` HEAD `9884eae`：`Card 0`–`Card 5` + PR #7（`52b89e5`）全部落码；实查 CI `47625349327`（`de` 5/5 ✅）、`47625358139`（`ja` 5/5 ✅）、`47627917420`（push 3/3 ✅）均绿；同时纠正旧记录中将 PR #7 前失败 run `47620308900` 误标全绿的笔误。
- 重构 `HANDOFF.md`（367 行 → 约 125 行）：清除 1.0–1.3 已完成历史排障流水账（归档留存 `progress.md`），改版为 Agent 间现役交互协议，内置 `Live Baseline`、`Active Dispatch`（含 1.4 收口发版 5 步精确指令与 1.5 预备队列）、`Execution Receipt` 回填模板与全部架构/CI/ASC 硬约束。
- 同步更新 `task_plan.md` 现役阶段与 `1.4` 收口状态。

---

## Session: 2026-12-06（1.4 · Card 3 交互式 Widget + ControlWidget 合入）

### 前置：Portal 侧（ego lite，用户登录后我操作）
`com.rocktier.deeplog.widget`（Portal id `46ZR6XDJ79`）开 iCloud capability：
- `ICLOUD` ✅、`XCODE_6`（Include CloudKit support）✅、`APP_GROUPS` ✅（原有）、`IN_APP_PURCHASE` ✅（原有）
- Enabled iCloud Containers = **1**，选的是 App 那个 `iCloud.com.rocktier.deeplog`（**没有新建容器**）
- Save 后的二次 **Confirm**（"Modify App Capabilities" 对话框）✅
- 复核方式：重新进入编辑页读 `input[type=checkbox]` 的 checked 状态 + `Enabled iCloud Containers (1)`
- 坑：列表页的行不是 `<tr>`/`table_row` 语义，用 `document.querySelectorAll("tr")` 抓不到；能力表 8000px 长，改用搜索框（`aria-label="Show search"`）过滤到 2 行再点

### Card 3 落码（PR #4 → `c5ec91e`）
| 内容 | 证据 |
|---|---|
| `Persistence` / `Formatters` / `AppIntents` 从 `Sources/DeeplogApp` 挪到 `Sources/DeeplogShared` | 扩展与 App 编译同一份；`widget-compile` 1m54s ✅ |
| 中号/大号的 `Link(deeplog://start)` → `Button(intent:)`，运行态 Pause / 空闲态 Start，抽 `ActionChip` 两个尺寸共用 | 渲染图 `widget-medium` / `widget-large` 逐张看过：按钮在右上、无裁切 |
| 新增 `PauseSessionIntent`（只暂停，不新开） | 与 Start 语义分开，避免「暂停旧的又开新的」 |
| 新增 `ControlWidget`（`StaticControlConfiguration` + `ControlWidgetButton`，`@available(iOS 18)`） | 首轮 CI 即编译通过，API 用法正确 |
| 扩展 entitlements 补 iCloud/CloudKit（同容器） | `WidgetEntitlementsTests` 2 条静态闸门 |
| `archive-check.yml` 加断言 | run `47612796827` ✅：widget profile 里打出 `iCloud.com.rocktier.deeplog` |
| `WidgetLayoutRenderTests` 加「动作按钮在右上角」闸门（判据用与背景的对比，深浅主题都成立） | 首轮 CI 绿——证明 `Button(intent:)` 在 `ImageRenderer` 里确实画得出来 |

### 顺手挖出并修掉的功能缺口（关键）
`AppModel.handleForeground()` 原来只重算 `now` + 收尾 Deep Mode，**不重读库**。
intent 在扩展进程里写同一个 store，App 挂起期间内存数组不会自己更新——典型失败是
「桌面点了 Start，切回 App 界面还在原地」，用户以为没生效再点一次就有了两条。
- 抽出 `reloadFromStore()`，`load()` 与 `handleForeground()` 共用；后者改 `async`
- `DeeplogApp` 的 `.active` 回调包 `Task`
- `ForegroundReloadTests` 2 条：绕过 AppModel 直接写库 → 回前台必须看得见；已结束的会话重读后不会又被当成运行中

### CI
- 首轮 `47610393465`：`widget-compile` 1m54s / `storekit-test` 11m44s / `test-and-build` 2m13s，日志 **Executed 45 tests, 0 failures**。
- 第二轮 `47611531240`：`widget-compile` 1m57s / `storekit-test` 11m44s / `test-and-build` 1m52s，全绿（+2 条前台重读用例）。
- `archive-check` `47612796827`：完整 archive 通过，`Verify appex + provisioning inside archive` 打印出扩展 profile 的 iCloud 容器。

### 顺带
- 目录 271 → **275**：`Pause practice`、其描述、控制中心描述（`Start a practice session from Control Center.`）。
  `IntentDescription` 与 `.result(dialog:)` 仍刻意不进目录（dialog 是 String 直出，新 key 会静默回落英文，不如报个数）。
- **Git Data API 推送脚本的第二个坑**：只取 `--name-only` 会把「移动/删除」当纯新增，远端树同时留着旧路径与新路径，树 SHA 永远对不上。必须用 `--name-status` 并对 `D`/`R` 的旧路径发 `sha: null`。

### 待办
1. Card 2（日/韩/德 + ASC 五语商店文案）
2. Card 4（`matchedGeometryEffect` 转场；动效观感只能真眼看）
3. 1.4 收口：5-job 全绿 → `project.yml` 升 1.4 → `release.yml build_number=7` → ASC 多语言 What's New 提审
4. 真机待验（Card 3 相关）：扩展里首次建 CloudKit container 的耗时（30s 预算内是否有偶发失败）、控制中心排版与 `.accented` 着色、桌面点 Start 后 App 前台的即时同步手感

## Session: 2026-12-06（1.4 · Card 5 StandBy 合入）

### Card 5 落码（PR #3，squash 为 `44c6b67`）
| 提交 | 内容 | 证据 |
|---|---|---|
| `77439f1`（分支首提交） | `SessionGlance` / `GlanceLayout` / `SessionGlanceView` 抽成纯值；`WidgetEntryView` 加 `showsContainerBackgroundOverride` / `renderingModeOverride`；`StandByView` 不画底色；Live Activity 按 `activityFamily` 切排布 | CI `47605362337` 三 job 全绿 |
| `f64b276` | StandBy 数字独占一行（单位与 running 降到下一行） | 同上 |

- **两次 CI 都全绿**：`test-and-build` 1m37s / `widget-compile` 2m22s / `storekit-test` 18m3s（首轮，34 → 38 条单测）；
  修排版后第二轮 `test-and-build` 1m37s / `widget-compile` 1m35s / `storekit-test` 14m30s。
- **渲染图真的看了**（`widget-renders` artifact 拉本地逐张看）：
  - `widget-standby` 第一版：数字 `1.5` 被 `h today` 挤到中线左侧约 40pt。**断言全过**（整组是居中的），
    是把图拉下来看才发现的 → 改成数字独占一行，`h today · running` 降到下一行，与锁屏/床头卡片同一种读法。
  - `widget-lockscreen`：左侧「脑图标 + Piano / Scales in C major / Deep Mode · 50 min」，右侧 `12:34` 未裁切。
  - `widget-glance-standby`：`12:34` 64pt 居中，标题与状态上下两行。
  - `widget-standby-accented`：与全彩图几乎一致——`ImageRenderer` 画不出 vibrancy，这张只能证明分支跑得通。

### 这卡真正解决的事
`ActivityViewContext` 只有扩展进程造得出来，锁屏/床头卡片过去是「写完没人看得见」的黑盒。
把要显示的事抽成 `SessionGlance` 纯值之后，App target 也能构造它来 `ImageRenderer` 出图，
于是 StandBy 排布第一次有了非真机证据。

### 新增闸门（4 条，都在 `WidgetLayoutRenderTests`）
1. `testStandByWidgetLeavesBackdropToHost`：尺寸/非空白/跨度 >0.25；**四角墨迹 <2%**（画了底色就露馅）；墨迹重心 0.5±0.06。
2. `testStandByAccentedModeStillRenders`：`.accented` 路径不塌。
3. `testLockScreenGlanceKeepsTimerOnTrailingEdge`：左半有墨 + **右侧 0.68–0.98 有墨**（计时被挤出画布是锁屏最现实的翻车）。
4. `testStandByGlanceCentersTheBigNumber`：64pt 数字居中。
- 附：亮度采样从「只算跨度」升级成整张亮度图（`LuminanceMap`），`spread` / `inkRatio` / `inkCentroidX` 共用一次采样。

### 顺带
- 补 `"h today"` 简繁中（Card 5 新引入的 key，缺了运行时会静默回落英文）；目录 271 → 272 条。
- 渲染测试用 `Theme.midnight` 写死，不再走 `WidgetTheme.resolved`：后者读 App Group 用户选择，测试会随上次手点的主题飘。
- **`git push` 又被代理掐断**（`HTTP2 framing` / `CONNECT 502`）。Git Data API 推送脚本第一版把 `scripts/*.sh`
  一律写成 `100644`，远端树与本地树 SHA 对不上；改成照抄 `git ls-tree` 的 mode 后一致（`100755`）。

### 待办
1. **Card 3 阻塞在用户**：登录 Developer Portal 给 `com.rocktier.deeplog.widget` 开 iCloud/CloudKit capability（点 Save 后还要点二次 Confirm）。
2. Card 2（日/韩/德 + ASC 五语文案）→ Card 4（`matchedGeometryEffect` 转场，需真眼看动效）。
3. 1.4 收口：5-job 全绿 → `project.yml` 升 1.4 → `release.yml build_number=7` → ASC 多语言 What's New 提审。

## Session: 2026-12-06（早 · 1.3 正式上线 READY_FOR_SALE）
- `asc-status.yml`（run `47593863306`）：**`1.3 | IOS | READY_FOR_SALE | releaseType=AFTER_APPROVAL`**、`build 6 | VALID`、`com.rocktier.deeplog.pro | APPROVED`；账号现有证书仅 4 张（含 `BG329XD677` API 开发证 1 张，配额充足）。
- 美区 `itunes lookup`：已返回 `version 1.3`，`currentVersionReleaseDate 2026-12-05T18:09:48Z`（北京 `12-06 02:09`），`releaseNotes` 与提审稿一致。

## Session: 2026-12-05（下午 · 1.3 打包上传与 ASC 提审收口 · WAITING_FOR_REVIEW）
- 版本号改动 `3087d78`（`project.yml` → `1.3` + `appstore-copy.md` 1.3 What's New + `release-1.3-checklist.md`）通过 `ci.yml` run `47498947346`（`test-and-build` 3m30s / `widget-compile` 1m37s / `storekit-test` 15m56s）。
- 首次 `release.yml`（`47500418222`）因账号 `Created via API` `DEVELOPMENT` 证书达上限（10 张孤儿证书）失败；通过 `ego-browser` 在 Apple Developer Portal 逐一吊销全部 10 张旧 API 开发证书（保留个人 3 张与托管分发证），重跑 `release.yml`（`47501956420`）成功上传 `build 6`。
- 通过 `ego-browser` 在 ASC 建 `1.3` 版本页、填写 `en-US` 1.3 What's New（650 字）、选 `build 6` 并提交审核（沿用 `AFTER_APPROVAL` 与现有 6.9" 截图）。
- `asc-status.yml`（`47502735125`）复核：**`1.3 | IOS | WAITING_FOR_REVIEW | releaseType=AFTER_APPROVAL`**、`build 6 | VALID`、`com.rocktier.deeplog.pro | APPROVED`。

---

## Session: 2026-12-05（上午 · 根治 storekit-live 超时 + 全量 5-job CI 全绿收口）

### 最终全量验证（`93b6c4e` · CI run `47481653577` · 5/5 ✅）
- **`test-and-build`**（3m2s ✅）：`CoreTests` 96/96 passed、`DataTests` 84/84 passed、`DeeplogApp` 模拟器编译 `BUILD SUCCEEDED`。
- **`widget-compile`**（1m35s ✅）：`DeeplogWidget.appex` 编译并嵌入通过。
- **`storekit-test`**（16m7s ✅）：
  - `DeeplogTests`（跳过 `StoreKitLiveTests`）：23/23 passed（`StoreKitEntitlementTests` 12、`StoreMigrationTests` 3、`TimerFlowTests` 6、`WidgetLayoutRenderTests` 2）。
  - `DeeplogUITests`：3/3 passed（`PaywallTapUITests.testTapBuyButtonProducesFeedback` `38.522s` `PAYWALL_TAP_OUTCOME=system-sign-in`、`SimulatorCoverageUITests.testKillAndRelaunchPreservesRunningTimer` `58.784s`、`SimulatorCoverageUITests.testReorderModeToggleWorks` `27.509s`）。
- **`storekit-live`**（12m52s ✅）：iOS 18.6 `SKTestSession` `StoreKitLiveTests` 3/3 passed（`testClearedTransactionsStopUnlocking` `19.437s`、`testLivePurchaseUnlocks` `7.048s`、`testPurchaseSurvivesFreshInstall` `0.305s`）。
- **`screenshots`**（9m56s ✅）：`DeeplogScreenshotUITests` + `LargeTextLayoutUITests`（`30.772s`）通过，产图 15 张（注：`05-deepmode.png` 与 `06-endsheet.png` 在该次偶发软超时跳过，上一轮 `47476742249` 产出完整 18 张）。

### 模拟器就绪自愈修复（`93b6c4e` / `88ae38b` / `ea716a6`）
- 定位 `macos-26-arm64`（`Xcode 26.6`）新创模拟器开机 Data Migration 拖住 `CoreSimulatorService`，导致 `xcodebuild` 查设备 120s 超时仅返回 placeholder（`exit 70`）：
  1. 新增 `scripts/prepare-ci-simulator.sh`：`latest` 版本优先复用 runner 预装设备跳过冷迁；`storekit-live` 拆分为 `no-boot` 先编测试、`boot` 再开机跑测；用 `xcodebuild -showdestinations` 校验 `$UDID` 可见性，丢失时自动重置 `CoreSimulatorService` 自愈（已在 `storekit-live` attempt 2 实测救回）。
  2. `ea716a6` 修复 `HomeView` `onChange(of: app.wantsTimerPresented, initial: true)`、`SimulatorCoverageUITests.testReorderModeToggleWorks` 及 `StoreKitLiveTests` 90s 冷启轮询窗口。

### 前序复测与根因定位（`47472961500` / `72bb9cf` / `8c36b74`）
- **定位 `47366287661` 与 `47471498771` 根因**：
  1. `withTaskGroup` 结构化并发会死等所有子任务退出，导致对 StoreKit XPC 的超时包装形同虚设；改为非结构化 `Task` + `TimeoutResumeGate` 硬超时（`EntitlementSource.swift` 15s、`StoreManager.fetchProduct` 6s），并解耦 `DeeplogApp` 首屏弹窗对 StoreKit 的阻塞。
  2. `PaywallTapUITests` 日志实锤 `Skip` 在 `-uiTestSkipOnboarding` 下仍首次弹出（紧接 `DeeplogTests` `TEST_HOST` 后首启未带入参数）：改用先 `terminate()` 再冷启，若首启仍见 `Skip` 则重拉一次确保带参启动。
  3. `SimulatorCoverageUITests` 中杀进程计时恢复已通过（`testKillAndRelaunchPreservesRunningTimer` 35.7s 绿）；长按排序在 `List` `.onMove` 下被系统 `UICollectionView` 拖拽手势拦截——改为原生 `.contextMenu`（「Reorder projects」）+ `ACTIVE` section header 克制 `Reorder` 按钮，既可靠触发编辑排序态又保留 `ProjectDetailView` 导航标题兼容走查锚点。
- **`.github/workflows/ci.yml`**：`storekit-live` 拆分 `build-for-testing` 与 `test-without-building`（各自 25 分钟预算）。

---

## Session: 2026-12-04（晚 · 修两处 StoreKit CI 阻塞 + 模拟器替代真机测试补全）

### 根因定位与修复（`47283917517` / `47283920615` 两处红灯）
1. **共享根因**：`StoreManager.configure()` 内 `Product.products(for:)` 无超时保护，且测试宿主 `DeeplogApp` 在单元测试期间同时冷启动抢占 `storekitd`：
   - **`PaywallTapUITests` 报 `PAYWALL MISSING`**：`DeeplogApp` 把 `uiTestPaywall` 放在 `await store.configure()` 之后，无账号模拟器拉商品超时 >45s 导致付费墙根本没弹出（UI 树停在 `TabBar`）。
   - **`StoreKitLiveTests` 卡死超时 25 分钟**：`testClearedTransactionsStopUnlocking` 首跑 `manager.configure()` 撞上宿主 App 后台抢 `storekitd` 挂超 5 分钟。
2. **修复**：
   - `StoreManager.swift`：新增 `fetchProduct(timeoutSeconds: 8)` TaskGroup 竞态超时；`configure(loadProduct: Bool = true)` 先执行本地状态清理与 `refreshEntitlement()`，再按需超时拉商品；`purchase()` 补齐同一超时保护。
   - `DeeplogApp.swift`：通过 `XCTestConfigurationFilePath` 跳过单元测试宿主的自动加载与 StoreKit 预热；正常/UI 测试路径先 `configure(loadProduct: false)` 再后台拉商品，不阻塞 `-uiTestPaywall` 弹窗。
   - `StoreKitLiveTests.swift`：三处 `configure()` 改传 `loadProduct: false`。

### 真机清单拆解与模拟器自动化补全
- 剥离「假真机项」，将真机不可替代项收窄为 4 项（Apple 生产/沙盒服务端对账、CloudKit 双设备真实同步、Taptic/音频/Guided Access 物理硬件、真机 Widget 刷新预算）。
- 新增 `Sources/DeeplogUITests/SimulatorCoverageUITests.swift` 并挂入 `.github/workflows/ci.yml`（复用 `ci-storekit`）：
  - `testKillAndRelaunchPreservesRunningTimer`：开练 → 退桌面 4s → `terminate()` 强杀 → 重启断言恢复运行态且时钟 ≥ 5s（`TimerView` 时钟增 `timer-clock` 标识）。
  - `testLongPressEntersReorderMode`：Projects 页长按 `Piano` 0.7s 断言进入编辑态出现 `projects-reorder-done`。

---

## Session: 2026-12-04（1.2 上线 · 迁移工具 · paywall 用例排障）

### 1.2 已上线（2026-12-04 02:30 北京）
- ASC API（run `47243142270`）：`1.2 | IOS | READY_FOR_SALE | AFTER_APPROVAL`，build 5 VALID，IAP APPROVED
- 美区商店（`itunes lookup`）：`version 1.2`，`currentVersionReleaseDate 2026-12-03T18:30:37Z`，
  What's New 与提交稿一致，截图 10 张 1320×2868
- Ego Lite 后台复核（用户已登录）：版本页左侧 **1.2 可分发**；价格与销售范围 **175 个国家或地区 / 1 个未供应**
  （即剔除中国大陆）；评价 0 条（刚上线）
- 后台两条**中国大陆合规横幅**（安全评估 / AIGC 声明）：因中国大陆不在销售范围，**不需处理**；
  若将来上架大陆，注意「现有 App 2027-01-31 前补齐」的期限
- 内购列表页在浏览器里是 canvas 空壳（ASC 老毛病），改用 ASC API 确认 `APPROVED`

### paywall UI 用例排障（已收口）
- **根因（run `47248482211` 的可访问性树实锤）**：付费墙没出现，是 **onboarding 引导页压在上面**。
  `-uiTestSkipOnboarding` 原来只在 `.task` 里补写 `onboardingDone`，sheet 已经弹出、
  退场动画还在跑时再关，UIKit 会忽略这次 dismiss。
- 修法：sheet 的 `isPresented` 直接带 `&& !uiTestSkipOnboarding`，第一帧就不弹（`21ccc65`）；
  用例里再加「引导页若仍出现就先 Skip」的兜底（`46e04bf`），并把 launchArguments 打进日志。
- **CI `47254352439` 三 job 全绿**（`test-and-build` / `widget-compile` / `storekit-test`）。
- 期间还吃到一次基础设施 flake：`Unable to find a device matching the provided destination specifier`
  （模拟器没建起来），重跑单 job 即过。

### App Group store 迁移（P2，代码已落、编译已验）
- `Persistence.makeContainer()` 改为：优先 App Group `.identifier("group.com.rocktier.deeplog")`，
  启动前跑 `StoreMigrator`（幂等），失败则**退回旧位置而不是空库**；`-legacyStore` 参数可强制旧位置。
- 编译已随 `9cfbb03`/`21ccc65` 通过；**真机行为未验**（沙盒写入、CloudKit 承接、老数据条数）。
- CI 日志里能看到 App Group 路径下的 `Sandbox access to file-write-create denied`：
  模拟器无签名构建拿不到 App Group 写权限，属测试环境限制，**但必须在真机确认不是产品问题**。

### paywall UI 用例排障（历史记录，已被上面收口）
- 现象：`storekit-test` 的 paywall 点击用例连红 5 次；产品侧无问题（1.2 已过审，付费墙代码未变）
- 第一次尝试：等待窗 25s → 45s（launch 慢是真的，但不解决根因）
- 第二次尝试（错）：把 `-uiTestPaywall` 弹窗提前到 `store.configure()` 之前 → run `47161115796` 跑 73s、
  `47161461029` 跑 112s 仍然空等。根因是 **onboarding 退场动画与第二个 sheet 抢同一帧**，付费墙被 UIKit 丢弃
- 已改回「`store.configure()` 之后弹」+ 45s 窗口（`3d7db21`），验证 run `47243288731`
- 教训：ASC 的两个 sheet 不能在同一帧交接；慢机器会把「足够长的等待」变成唯一可靠手段

### App Group 迁移工具（交互式 Widget 前置）
- 方案文档 `docs/plans/2026-12-04-app-group-store-migration.md`
- `StoreMigrator`（`e447186`）：并行改名保留旧库、幂等、失败清临时文件且源库零改动
- DataTests 69 → 84；**切换开关待真机**

---

## Session: 2026-12-03（1.2 提审成功 · WAITING_FOR_REVIEW）

### 1.2 全量提审收口（15:55）
- 前置：11 张带注释宣传图 commit `430eabe` 推送成功；CI `47056908489` 全绿；
  build 5 经 release run `47058006162` 上传，ASC 确认 `VALID`
- ASC 网页操作（ego-browser 空间 1，用户完成登录+2FA）：新建 1.2 版本页 → 选 build 5 →
  What's New 换 1.2 en-US（700 字符）→ 推广文本换组件主打 → 审核备注补组件说明 →
  发布方式 AFTER_APPROVAL → 10 张截图（1320×2868，6.9" 大屏槽位）→ 点「添加以供审核」
  再「提交以供审核」
- **截图两处坑**：① 1320×2868 必须传「带灵动岛的 iPhone（大显示屏）」槽位，
  传中等屏槽位报「文件尺寸无效」；② Apple 每槽位硬限 10 张，用户拍板砍 `11-paywall`
  （已单独做 IAP 审核截图），其余 10 张上传成功
- 结果：对话框「已提交 1 个项目」，草稿归零。ASC API run `47061887253` 复核：
  **`1.2 | IOS | WAITING_FOR_REVIEW | AFTER_APPROVAL`**，build 5 VALID，IAP APPROVED。
  过审即自动上线，无需手动发布
- 剩余：真机四项沙盒（购买解锁/重装恢复/试用到期/退款撤销）+ 灵动岛与桌面合成未验；
  1.3 触觉语义与主题零闪烁

## Session: 2026-12-02（1.1 过审上线 · IAP APPROVED）

### 1.1 已上架，IAP 已 APPROVED（P0 商业风险解除）
- ASC API（run `46797204400`）：
  - `1.1 | IOS | READY_FOR_SALE | releaseType=AFTER_APPROVAL`
  - `com.rocktier.deeplog.pro | NON_CONSUMABLE | APPROVED`
  - build 4 为 1.1 所用，`VALID`
- 公开商店核对（`itunes.apple.com/lookup?bundleId=com.rocktier.deeplog&country=us`）：
  `version 1.1`，`currentVersionReleaseDate 2026-12-01T17:38:30Z`（北京时间 12-02 01:38 上线）。
  美区免费下载，`minimumOsVersion 17.0`。
- 结论：1.0 存量用户「能用、付钱无效」的状态结束；付费墙的购买路径在线上首次真正可用。
  `AFTER_APPROVAL` 确认生效——过审即上架，中间没有人需要点发布。

### 新增 `scripts/asc_status.py` + `asc-status.yml`（查状态不用登 ASC）
- 动因：ASC 网页登录态一天就掉（当天再开直接 `authResult=FAILED`），查一次结果要重登 + 2FA。
- 实现：用已有 `.p8` 签 ES256 JWT → 只读查版本 / 构建 / 内购。openssl 只负责签名，
  DER（`SEQUENCE{r,s}`）转 JOSE 的 raw `R||S` 自己转，**已用 `openssl dgst -verify` 回验 `Verified OK`**。
- 坑：私钥实际在 `~/.appstoreconnect/private_keys/`（`xcrun altool` 约定），
  不是之前记的 `~/private_keys`（那目录已不存在）。脚本按三个候选目录依次找。
- 坑：workflow 的 `run: |` 里写 heredoc，收尾符只要带缩进就永远不闭合（bash 要求行内只有 `PY`）。
  改成独立脚本文件，顺带本地可跑。

## Session: 2026-12-01（1.1 + IAP 提审 → 1.2 首批落码 → 对勾返工）

### 1.1 + IAP 提审成功（10:47，提交记录 2 个项目）
- ASC：`iOS 1.1 / 党磊 / 2 个项目 / 等待审核`，`Deeplog Pro` 同步「正在等待审核」。
  组成 = 版本 1.1（build 4，run `46559817520`）+ 非消耗 IAP `com.rocktier.deeplog.pro`。
- **破局关键：卡了两天的「协议更新」空弹窗根本不是协议问题**（详见 HANDOFF 三-A 提审顺序陷阱）
  - 诱因一：草稿提交里**先放了 App 版本**，IAP 的「添加以供审核」就点不动 → 只弹空壳
  - 诱因二：**中文界面缺字符串**，那个框正文渲染成空 `<p>`（`htmlLen: 921`）
  - 解法：移除版本清空草稿 → 切 `en-US` 先加 IAP（创建新提交） → 再加版本（选**已有**草稿） → 提交
  - 外部佐证：Apple 开发者论坛 thread 841767（App Store Connect Engineer 同构步骤）
  - 教训：ASC 中文界面弹空白框，先切 en-US 重载，别浪费轮次查协议
- 小坑：草稿面板「删除」按钮零尺寸（hover 才显形）→ 先 `page.hover("text=iOS App 1.1")` 再点

### 1.2 分批落码（规划见 `docs/plans/2026-12-01-deeplog-v1.2-experience-plan.md`，第 10 节实施记录）
**P0 数据可信（让记录说真话）**
- `PracticeSession.leftAppAt` 事实字段（SwiftData 轻量迁移）；`TimerEngine.deepModeDeadline / autoFinishDate / isInterrupted`
- `AppModel.autoFinishDeepModeIfNeeded` 在 ticker / 回前台 / 冷启动三处收尾，**按承诺时刻裁掉超时部分**
- `handleBackground()` 写 `leftAppAt`：「离开 App 即中断」从「累计 × 0.98 倒推」变成读事实字段，文案与代码终于一致
- 连带问题：会话结束会让 `runningSession` 变 nil、TimerView 把人踢回 Home，完成态来不及看 →
  新增 `DeepModeCompletionView`，由 `justCompletedDeepMode` 驱动（数据已落盘，界面只负责展示）

**P1 在场感**
- `DeepModeNotifier`：到点本地通知，权限在 Deep Mode 配置 sheet 里问（不在启动时弹）
- Live Activity：修 `Date()...end` **倒序必崩**（实测 `Fatal error: Range requires lowerBound <= upperBound`，
  挂的是扩展进程 → 灵动岛当场消失）；minimal 态补时间；compact 去掉 `maxWidth: 44`；结束态 `.default` 留回顾卡
- 桌面组件三尺寸：小=项目+今日 / 中=今日+7 天柱+**Start 一键开练**（四步压成一步）/ 大=进度环+最近三条+7 天条
- 组件跟随 App 主题（`ThemeController` 把主题镜像到 App Group）；`deeplog://start` 深链
- 偏差：中尺寸 Start 用**深链**而非 `Button(intent:)` —— AppIntents 定义在 App target（依赖 SwiftData 仓库），
  widget 拿不到；要共享得先把持久化层下沉成 package。深链体验等价，intent 版延后

**CI widget-compile job（三次踩坑后成型）**
- ① `xcodegen --project` 目标目录须先存在
- ② 只编 `-target DeeplogWidget` **不构建 SwiftPM 包依赖**（`unable to resolve module dependency: DeeplogCore`）→ 改编 App scheme
- ③ `info.path` 相对 spec 所在目录解析，工程输出到别处会找不到 Info.plist →
  改在**仓库根**生成 `DeeplogWidgetPreview.xcodeproj`（另起工程名，不覆盖正式工程）
- 终态：`scripts/patch_widget_spec.py` 还原注释 → 编 App scheme → **断言 `PlugIns/DeeplogWidget.appex` 存在**
  → 打印 `com.rocktier.deeplog.widget` / `com.apple.widgetkit-extension`

**设计稿 + 对勾返工**
- OpenPencil 出图 `docs/design/2026-12-01-v1.2-widget-completion.{png,fig,html}`（可重渲染）
- 用户指出完成态对勾偏小 → 44pt SF Symbol 在 160 环里只占内径两成、笔画细于环一半
- 改法：**不放字号**（symbol 笔画宽度固定，放大后仍只有环一半粗）→ 改 Path 画，笔画 12 与环等宽，占内径约一半；
  设计稿 SVG 与代码 `CheckmarkShape` **同一组坐标 1:1**（`M48 82 L69 103 L114 53`，160 画布）
- 时序：环 0.6s trim 画完 → 对勾 delay 0.42s 淡入（原来是与环同时硬出现）
- 对比图 `docs/design/2026-12-01-checkmark-before-after.png`

**OpenPencil 三条经验**：`--no-icon-names` 跳过 iconify 索引（否则 60s 超时）；
渲染器无 CJK 字形（中文全方块，稿子文案一律英文）；导出按内容包围盒取景（须用固定尺寸 `#canvas` + `overflow:hidden`）

**环境限制**：本机只有 Command Line Tools（`xcode-select` 指向 CLT，无 iOS SDK / 无模拟器）→
iOS 编译只能靠 CI；Core/Data 包可 `swift run` 本地跑；语法用 `swiftc -parse` 逐文件过

### 付费链路：先单元测状态机，再 UI 点按钮（run `46592824448` → `46602699276`）
- **单元测试**（`DeeplogTests/StoreKitEntitlementTests`，host = App）：用 `SKTestSession` 加载本地
  `Configuration.storekit`，不需要 ASC 沙盒账号。`Executed 8 tests, with 3 skipped and 0 failures`。
  5 条通过：产品加载 + $6.99 + NonConsumable、新装 trialing、第 3 天边界、4 天 expired、无交易+过期锁定。
  3 条 skip：购买后解锁 / 重启保持 / 重装恢复——卡在 `SKTestSession.buyProduct` 抛 `notEntitled`
  （Apple FB23566876，iOS 26 模拟器 bug，26.6 真机已修）。**没为迁就 bug 改期望值**，标「未验」。
- **UI 测试**（`DeeplogUITests/PaywallTapUITests`，本轮新增）：开屏直达付费墙（`-uiTestPaywall`）
  → 点 `paywall-buy` → 15 秒内出现**任一**可观测反馈且 App 未崩即通过。三选一：StoreKit 确认框 /
  购买失败 alert / 墙自动关闭（购买成功会 dismiss）。实测落点 `system-sign-in`（点了弹系统登录框），
  1 passed / 24.3s。
- **两条环境事实**（都是实测得出，不是推断）：
  1. `xcodebuild test` 走 TestAction，scheme 的 `storeKitConfiguration` 挂在 LaunchAction 上，
     **不传给被测 App** → app 进程里 `Product.products(for:)` 拿不到商品，付费墙落到 restore 分支。
     单元测试能读到商品，是因为它自己用 `SKTestSession` 显式加载了配置。
  2. 所以 UI 那条只能证明「点击链路通」，**不证明买到**。真购买仍归真机沙盒。
- 定位靠 id 不靠文案：按钮文案会随 `store.product` 在 "Unlock for $6.99" / "Unlock Deeplog Pro" 之间跳，
  `PaywallView` 两个分支都挂了 `accessibilityIdentifier("paywall-buy")`。

### 后台三件事：发布方式核对 + widget App ID 注册 + archive 验签（ego lite）
- **1.1 发布方式**（只读）：ASC 版本页读到 `App Store 版本发布` = 自动发布此版本（`AFTER_APPROVAL`）、
  分阶段 = 立即向所有用户发布更新（`UNAVAILABLE`）、评分 = 保留现有评分（`KEEP`）。
  **1.1 过审后自动上架，不用手动点发布**。核对方法是读 radio 的 `value` 与 `checked`，
  别靠截图猜——三项文案都长得像。
- **widget App ID**：`com.rocktier.deeplog.widget`（显式），portal 内部 id `46ZR6XDJ79`；
  App Groups 已分配到 `group.com.rocktier.deeplog`（显示名 Deeplog Widget Data）。
  同账号还有个 `group.com.rileytestut.AltStore.7384875SK5`，勾错就废。
- **踩坑：App Group 保存要两次确认**。主表单 `Save` 后会弹 `Modify App Capabilities`，
  必须再点 `Confirm` 才发 `PATCH /services-account/v1/bundleIds/{id}`。只点 Save 就刷新，
  会看到 `Enabled App Groups (0)`，误以为没保存。诊断靠注入 fetch/XHR 拦截看请求。
- **代码侧**：`project.yml` 取消全部 `# [1.1 disabled]` 注释，App target 补
  `- target: DeeplogWidget / embed: true`（不加不会嵌入 PlugIns），scheme build targets 补 widget；
  `verify-widget-compile.sh` 改为直接校验真实配置，`patch_widget_spec.py` 删除。
- **验签**：新增 `archive-check.yml`（workflow_dispatch，只 archive 不导出，build 号 99）。
  run `46611311999` 通过：`ARCHIVE SUCCEEDED`、archive 内有 `DeeplogWidget.appex`、
  扩展 `application-identifier` = `7384875SK5.com.rocktier.deeplog.widget`、
  profile 的 `application-groups` = `[group.com.rocktier.deeplog]`。
  这条补的是 `widget-compile` 的盲区——那边 `CODE_SIGNING_ALLOWED=NO`，验不到 profile。

### 1.2 第二批（P2 全部 + P3 两项）落码，CI 全绿
规划取舍：P2（里程碑、洞察长期视角、完成态分享）全进 1.2，能靠单测与截图验；
P3 只进能验的两项（大字号、性能），触觉语义与主题切换零闪烁留 1.3——
验不了的东西放进发版等于埋雷。

- **里程碑一句话**（`Packages/DeeplogCore/Sources/DeeplogCore/Milestone.swift`）
  - 阈值 10/25/50/100/250/500/1000/2500/5000，`crossed(previousHours:currentHours:)`
    只在**跨过**时报一次；一次跨两档取较高那档；时长为 0 或累计被改小一律 nil。
  - `AppModel.detectMilestone` 用「结束后的项目累计 − 本次时长」反推结束前累计，
    不另存历史累计数——独立存储的累计迟早和会话表对不上，而「记录说真话」是产品前提。
  - 手动收尾与 Deep Mode 自动收尾**两条路径都判定**（任何一条漏掉都会让里程碑时有时无）。
- **洞察长期视角**：`Aggregation.practicedDays`（同日去重、<1 分钟不计、窗外不计）、
  `monthToDate`（本月至今 vs 上月**同期**，同样的已过时长，不是同号日期）、
  `hoursByProject`（分布行补绝对小时数）。
  **为什么坚持同期**：拿半个月比整月会得出「在退步」的假结论。
- **完成态分享入口**：复用 `SharePosterSheet`，Done 仍是唯一主行动。
- **大字号**：新增 `ImmersiveRing`（直径 `@ScaledMetric` 并封顶 340），
  倒计时/时钟 `@ScaledMetric` + 封顶 + `minimumScaleFactor`，不再写死 280/56/48。
- **性能**：2920 条会话（一年 × 每天 8 段）跑齐 Insights 一屏的全部聚合，本机 47 ms，
  阈值 1 s。不是为了测极限，是防有人写出 O(n²)。
- **新增两条 CI 走查**
  - `LargeTextLayoutUITests`：`-uiTestDynamicType accessibility3` 驱动（不用
    `-UIPreferredContentSizeCategoryName` 这类未文档化启动参数），断言控制区没被顶出屏幕。
  - `testCaptureCompletionScreen`：`-uiTestCompletion` → 造一次已到点的 Deep Mode →
    走**真实**收尾路径 → 完成态与海报各出一张图。断言 `milestone-line` 出现
    （证明真跨过 25 h，不是渲染了行空文案），以及海报 sheet 里也有这行字。
- **CoreTests 61 passed / 0 failed**（本轮新增 24 条：跨档边界、同日去重、同期对比、性能）

### 加了截图才发现的问题（15/16 两张图直接看出来的）
- **海报日期永远印 "TODAY"**：三个调用点都传 `dayStamp(Date(), now: Date())`，
  对刚生成的海报必然返回 "Today"。海报会脱离当天传播，一周后别人无从知道是哪天。
  新增 `Format.posterStamp` → `DEC 2, 2026`。时间线要相对时间，沉淀记录要绝对时间。
- **"0.4 h"**：25 分钟折成小时再四舍五入。数字精确、意思含糊，看的人还得心算。
  不足 1 小时改按分钟显示，单位字号同时降下来（否则 "25 min" 在 120pt 下顶到右边）。
- **进度条与引文撞在一起**：`VStack(spacing: 0)`，14pt 胶囊底边直接贴上引文字头。
  补上边距 10 / 30。0.4% 的填充保持原样——那是诚实的比例。
- **会话海报拿单次时长比项目总目标**：25 min 对着 "of 100 h"，进度条永远 0.4%，
  看着像坏了。根子是同一个 `PosterView` 被两种语义共用——项目详情页传的是**累计**
  时长（比目标有意义），结束/完成态传的是**这一次**的时长（比项目总目标毫无意义）。
  会话海报改为不传目标，不画进度条；`EndedPosterData` 去掉该字段。
- **大字号截图根本不是大字号（本轮最值钱的一条）**：「14-large-text-timer 里环和倒计时
  不会崩」此前是**假绿**。像素量出来的证据：`00:04` 的字形高度在普通版与"大字号"版
  里都是 104px（48pt），而 Home 那两版标题是 23px → 29px。也就是说根的
  `.dynamicTypeSize` 在 tab 内容里生效、却穿不过 `fullScreenCover` 的呈现边界。
  连试三个位置才对：WindowGroup 根（穿不过边界）→ TimerView 自己的 body
  （`.modifier()` 只作用于 body 内容，`@Environment`/`@ScaledMetric` 读父链，读不到）
  → **挂在呈现侧**（HomeView 的 `fullScreenCover` 里、TimerView 外面）。
- **AX3 下真的跑起来之后又两处**：环里 "running · since 6:5…" 被环内径挤成省略号
  （这行全部信息就是那个时间，改成允许折行）；"End session" 在胶囊里折成两行，
  把 Pause / End 拉成一高一低（改单行 + `minimumScaleFactor(0.7)`）。
- **大字号自动弹键盘**：AX 档键盘吃掉半屏，环与控制区被压到上半屏。自动聚焦是默认
  字号下的规则，AX 档跳过，并给 `LargeTextLayoutUITests` 加断言（等 2 秒后键盘
  不应存在，截图挪到断言之后拍稳定态）。
- **一个被证据否掉的「问题」**：09 图里分布末行像是被浮动 tab 栏压住，
  但那根本没滚到底。新增 09b（滚到底）后确认末行完整可见，**不需要改 padding**。
  先取证再动手，省掉一次错误修复。

### 待办（外部条件卡住）
- ~~1.1 手动/自动发布核对~~：自动发布，且已于 2026-12-02 01:38 上线（`READY_FOR_SALE`）
- ~~IAP 进审~~：`com.rocktier.deeplog.pro` 已 `APPROVED`
- 真机沙盒必验：① 购买成功并解锁 ② 卸载重装「恢复购买」 ③ 试用 3 天到期重新拦住 ④ 退款后 entitlement 变化
- 真机装包后验灵动岛与三尺寸桌面组件的实际渲染（编译与嵌入已在 CI 验过，渲染没有）
- **无真机期间怎么推进**：把「真机验收清单」里可判定的条目翻成机器断言
  （纯函数已测 → 补 `AppModel` 落盘裁剪、限制文案与 `PlanLimits` 一致），
  渲染类只能等设备；详见 `Deeplog-Next-Steps-Audit.md` 与 HANDOFF 的待验清单

## Session: 2026-11-29/30（收尾 · 🎉 1.0 已提交审核）

### ASC 四个必填项全部清零
- **版权字段** ✅ ASC API：PATCH appStoreVersions copyright = © 2026 Rocktier（v2 尝试
  appInfoLocalizations/appStoreVersionLocalizations 均报 unknown attribute → 真身在版本资源上）
- **定价** ✅ ASC API：POST appPriceSchedules 201 —— 免费 price point（USA，customerPrice 0.0，
  path = /apps/{id}/appPricePoints?filter[territory]=USA）；compound document 的 inline id
  必须 `${local-id}` 格式；included appPrices 只带 appPricePoint + territory
- **内容版权** ✅ UI 对话框（react radio 需原生 setter + click 双保险）→ 页面级保存
- **隐私标签** ✅ 发布按钮已点
- **提交审核** ✅ 「已提交 1 个项目审核，最多 48h」→ **iOS App 1.0（build 1.0 (3)）+ IAP Deeplog Pro
  状态 = 等待审核**
- 工具沉淀：asc-fix.yml 一次性运维工作流入仓（JWT ES256 生成 + REST 修正，可复用）
- Ego 排障认知修正：Ego Lite 是后台进程，用户不需要开窗口；页面"自动关闭"实为 ASC 重页崩溃；
  evaluate 返回文本偶发丢字母 s（序列化 bug）→ 匹配逻辑要做 s 缺失兼容

### Phase 2 第二批（commit 3fd3170，CI 全绿 46285268992）
- End sheet 保存后弹海报分享（onSaved 回调链：EndSheetView → TimerView → SharePosterSheet）
- Insights 新增 LAST 12 MONTHS 月度投入柱状图（MonthlyTrendChart）
- Configuration.storekit（com.rocktier.deeplog.pro $6.99）+ scheme 接线——模拟器可测完整购买流

### 剩余事项（见 HANDOFF）
- 1.0 审核结果（48h 内，邮件通知）
- 真机验证路径拍板：TestFlight 外部测试组（朋友 iPhone）vs 二手真机
- 1.1 build 4：1.0 过审后 bump 版本号 + release.yml 提交新版本

## Session: 2026-11-29/30（深夜跨零点 · ASC 提审攻防 + Phase 2 首批落码）

### ASC 提审（进行到一步之遥，卡在四个必填项）
- 版本页必填全补：文案五字段（Grok 定稿）✅ 审核备注/联系信息 ✅ 类别（效率主+生活副）✅
  **年龄分级 4+**（向导 7 步×65 radio，第一轮盲点全错触发「无法提供此 App」→ 逐题解析列头
  + DOM 直改修复 13 处错答）✅ 需要登录取消勾选 ✅ 隐私政策 URL 切专用页 ✅ 隐私标签「发布」⚠️（按钮没点）
- 截图上传：ASC 只收 6.9"/6.5"？实测必填槽 = 中等显示屏（6.1"/6.3"，1206×2622）；6.9" 槽是
  shadow DOM 里的懒加载 input 不可达 → **离线缩放 1320×2868→1206×2622**（cover-scale 微裁）→
  必填槽逐张单传成功（多文件一次传被静默拒绝），6 张顺序修正（删光重传而非拖拽，新版媒体管理器不响应合成拖拽）
- IAP 审核截图 + 备注上传（chooser/CDP 均失效 → **base64→DataTransfer 注入**成功）✅ 已保存
- build 3 挂到版本 1.0 ✅（今早 release run 46249364987 = BUILD_NUMBER 3）
- 「添加以供审核」点击后弹红块：**定价未设 + 内容版权未答 + 版权字段必填 + 隐私未发布**（用户先一步
  看到并提醒）；定价向导原子化脚本反复失败（ASC 页面崩溃 / Ego 页面预算 8/8 打满 / 标签被关）
- **人工清单已交用户**（5 步：定价免费/内容版权/版权字段/隐私发布/提审向导 What's New）
- Ego 经验新增：shadow DOM、radio 列头解析、toast 遮罩、页数预算、ASC 重页崩溃

### Phase 2 首批落码（1.1 素材，commit b2dd409 + 70f652d + b10e6ed，CI 全绿）
- **分享海报**（T1）：PosterView 600×800@3x 主题化渲染 + SharePosterSheet（ShareLink +
  存相册 + NSPhotoLibraryAddUsageDescription）；入口 = 详情页工具栏
- **AppIntents**（T2）：StartPractice/FinishSession/PracticeToday + DeeplogProjectEntity/Query
  + AppShortcutsProvider Siri 短语；IntentStore 自建仓库实例（独立于 AppModel 生命周期）
- **Widget extension 进构建 + Live Activity**（T3）：
  - project.yml app-extension target（**类型名是 app-extension 连字符**，第一版 app_extension
    被 xcodegen 拒）+ DeeplogShared 共享 attributes + app 依赖嵌入 + NSSupportsLiveActivities
  - @main WidgetBundle（桌面 widget + ActivityConfiguration）；锁屏/灵动岛视图，Text(timerInterval:)
    自走秒，Deep Mode 承诺倒计时 + 中断态
  - AppModel 五处状态转移挂钩 LiveActivityController（resume 时重建，失败静默）
- CI 验证：run 46281276145 全绿（1m20s）——Swift 6 严格并发下 app+extension+ActivityKit 全部编译通过

### 结论
- 1.0 提审只差用户 5 步人工操作（见 HANDOFF 三-A）；1.1 素材（海报/Shortcuts/Live Activity/Widget）
  已在 master，等 1.0 过审后可随 build 4 发布


## Session: 2026-11-29（续 2 · 走查封版 run9 + 按钮尺寸 + 热力图幽灵格）

### 截图链封版（run 46221514624 / 5258d74，10 图全出 + 08 零残留 + 按钮合规）
- run6/7 断链真根因：**Discard 确认后异步删除未落盘就 terminate() → 会话复活** →
  launch3 恢复运行态 → Home 无 Start → 全链塌方（两次断链同一原因）
- 走查 v3 规则化（DeeplogScreenshotUITests 重写）：
  1. 破坏性操作后等状态锚点（Home 出现 Start = 删除已落盘）
  2. 键盘浮层封装 dismissKeyboardClutter()（Continue 教学浮层每次键盘唤起都可能重弹）
  3. 03-06 回到 run5 实证的连续链（中间 restart 是变量，去掉）
  4. Deep Mode 链软失败，保 07-10 tab 走查
- 按钮 HIG 尺寸：主 CTA 50pt 满宽减边距（24pt 与全 App 节奏一致）/ 双联行 44pt /
  分段胶囊 36pt Capsule / 色点视觉 32pt+命中区 44×44（三处）
- 热力图幽灵格（对标 GitHub 贡献图）：尾列补齐当前周，未来日 primary.opacity(0.05)
  （=全 App 未选中填充 token），今天落最右列；run8 的 09 图验证右缘齐整 ✓
- ProgressRing 副标 minimumScaleFactor(0.6)：详情页迷你环 "of 100 h" 不再截断 ✓
- **合规隐患**：iPhone 17（6.3" 1179×2556）不在 ASC 收录尺寸 → ci.yml 改
  iPhone 17 Pro Max（6.9" 1320×2868），重跑出上架可用套装

### 隐私政策与文案（桌面交付）
- 评判：rocktier.com/privacy 是桌面工具家族政策（"联网需你主动"叙述与 iCloud 自动同步
  冲突），**不直接复用**；按 PROJECT_BRIEF 母站定位新增子页 /privacy/deeplog
- 生成 `~/Desktop/deeplog-privacy-policy.md`（贴站全文）+ `deeplog-appstore-copy.md`
  （版本 B 意志力主线定稿）；上线后 SettingsView:17 privacyURL + ASC 字段同步切

## Session: 2026-11-29（续 · 配色还原度复核 + 界面样式对齐修复）

### 用户反馈：昨天首发截图配色对比度有问题 → 复核属实，且比交接卡认知严重
- 下载 run 46165504075 artifact 逐张目检（本机无 gh：REST API + git credential 令牌下载，
  匿名 artifact 下载 401）
- **01/02 图**：主题底色/强调色对，但所有未显式着色文字（.primary 系）按系统浅色模式
  解析成近黑，压在深色主题底上几乎不可读；Start 等浅蓝底按钮系统自动挑了白字
  （Token 规定 buttonText=近黑）→ 界面样式(colorScheme)从未对齐主题外观
- **01-onboarding-value.png 实为 Home 冷启动**：种子参数连带跳过了 onboarding
  （DeeplogApp `uiTestSeed || uiTestSkipOnboarding`）
- **03/10 = 纯黑屏**（坐实 TimerView 无会话自我 dismiss 根因）；07/09 同类
- 主图环只走 2.6%：currentProject=最近有动态（Language 20:00 场），应落 Piano

### 修复（commit 44fbd8d，9 文件）
1. ContentView + DeeplogApp(onboarding sheet)：`environment(\.colorScheme)` = 主题外观；
   followSystem 时 preferredColorScheme 保持 nil（系统切换实时生效），自选主题锁定窗口外观
2. 全部 14 处 borderedProminent 标签显式 `theme.buttonText`（规格 Token 既有约定）
3. 种子：钢琴场 9:30→20:00、语言 20:00→9:30（时长不变）→ 主图=钢琴 19.7/100h 弧
4. 种子不再连带跳 onboarding → 走查 01 图拍真价值页（与重写脚本预期一致）

### 环境插曲
- 本机 GitHub 直连间歇性断（clone/推送/API 一度全通，中途 443 不通、1080 未开代理）
- **匿名 REST API 限流 60 次/小时会被打满**（轮询 CI 很快耗尽）→ watcher 一律带
  git credential 令牌认证（5000/h）
- 用户问额度：公开仓库 Actions 免费无限，无额度问题；当时连不上是本机网络间歇断

### run 实证（2026-11-29）
- run 46215710971（01656ea 旧样式+新脚本）：✅ 全绿但只出 3 图——脚本在 03 后断：
  **iOS 模拟器首启键盘带「滑词输入」教学浮层**（"Speed up your typing… Continue"）
  盖住键盘与 deepmode-entry → guard 中断。typeText 本身成功（03 图可见文字已入框）
- run 46216498626（0f24500 新样式+旧脚本）：✅ 出 01/02/03——**配色修复全部验证通过**：
  标题/数字/时钟白字、Start/End session 浅蓝底近黑字、状态栏白、01 拍到真 onboarding
  价值页（"See your practice compound."）、主图=Piano 19.7/100h ~20% 弧
- run 46216918409（078a21f 新样式+浮层修复）：目标 10 图全出，watcher 盯跑中

## Session: 2026-11-29（Windows D:\党\iOS\Deeplog 接手会话 · 走查黑屏根因定位 + 脚本重写）

### 环境
- 新机器：`D:\党\iOS\Deeplog`（区别于上一台 F:\iOS\DeepLog）；克隆直连成功，**不需要**旧机的 socks5 代理
- 本机无 gh / Swift / xcodegen：查 CI 用 GitHub REST API（curl 仓库公开可匿名读），构建全靠 Actions

### 截图走查黑屏根因（推翻交接卡「转场未完成」的猜测）
- **真因 1**：脚本点 `home-ring-button` 进计时页，但 TimerView 在无运行/暂停会话时
  （TimerView.swift:33-36）onAppear **立即自我 dismiss** → 03 抓到转场黑帧；
  `deepmode-entry` 在 Home 上不存在 → 04-06 连锁跳过。修法：走查改点 **Start 按钮**
  （启动会话 + 进页一次完成）
- **真因 2**：`End early` 是 Button，旧脚本找 `staticTexts` 找不到
- **真因 3**：07/09/10 是 tab 切换/齿轮 push 转场未稳就 snap（裸 sleep(2)）
- 标识符复核：`home-ring-button` / `deepmode-entry` / `settings-gear` 在源码中都存在且可达 ✅

### DeeplogScreenshotUITests.swift 重写
- 规则：tap 后一律 `waitForExistence` 目标屏锚点（导航栏标题 / 关键按钮），禁裸 sleep
- 03-timer：Start → 等键盘 → focus 行填 "Chopin Nocturnes"（截图更真实）→ 等 deepmode-entry
- 05/06：等 "End early" / "Great session"；收尾 Save session 干净退回 Home 再切 tab
- typeText 前先确认键盘在屏（无键盘 typeText 会抛异常中断整个走查）
- 产物文件名统一 01-10 编号（08 改为 08-project-detail，对齐交接卡命名）

### 待办
- push 后跑 ci.yml screenshots job 验证 10 图全出（本机无法验证，全靠 CI）

## Session: 2026-11-28（深夜 · Windows 接手会话 · TestFlight 组装 + ASC 元数据 + 截图链 8 连修）

### ASC 接管（Ego Lite，用户登录后）
- 出口合规：build 1 卡「缺少出口合规证明」→ 手动问卷走到「法国分发=是」出现**文书上传要求**（太重）
  → 取消；改 Info.plist `ITSAppUsesNonExemptEncryption=false`（7c6ba66），build 2 上传即自动合规
- TestFlight：Internal Testers 群组建好（自动分发开启），测试员 danglei328@163.com（账户持有人）已加；
  build 2 处理中，处理完自动进组
- 元数据全部先传（提交前可改）：副标题 `Willpower. Practice. Progress.` / 推广文本 / 描述 /
  关键词（含 willpower,discipline）= 版本 B 意志力主线；版权 © 2026 Rocktier（占位）；
  隐私政策 URL https://www.rocktier.com/privacy（**占位待确认**）；隐私标签 = 未收集数据 ✅
- What's New 字段：新 ASC 里要**挂 build 后才出现**；审核联系信息/支持网址/年龄分级未填
- ASC 页面经验：canvas 空壳 reload 即愈；Ego ref 易失效（每次点击前重新 snapshot）；
  无 aria-label 按钮用多行正则；SPA 别等 load
- 用户要求文案强调意志力（mentality/will）→ 版本 B 改稿 + `C:\Users\Dang\Desktop\deeplog-appstore-copy.md`
  （A/B 双版 + Grok 任务卡 + 红线），待 Grok 优化后替换

### CI 截图链 8 连修（全部真实踩坑，run 序：46160400849 → 46161050431 → 46161526528 → 46162526484 → 46163311556 → 46163786444 → 46165504075）
1. ci.yml 没声明 `workflow_dispatch`，截图 job 根本无法手动触发 → 补上
2. `| tail` 吞退出码假绿 → pipefail（与 release.yml 同款坑）
3. destination `iPhone 16` 在 iOS 26 runtime 不存在 → iPhone 17
4. `-only-testing:DeeplogScreenshotUITests` 是类名不是 target → `DeeplogUITests/DeeplogScreenshotUITests`
5. macos-26 runner 有 runtime 无设备 → 步骤里 `simctl create`
6. grep 抓整行传 simctl → `sed 's/.*(//; s/)//'` 提取 identifier
7. jq `sort_by(.version)` 混排全平台，选中 visionOS → 加 `select(.identifier | test("SimRuntime[.]iOS-"))`
8. DeeplogUITests 无 Info.plist 签名失败 → `GENERATE_INFOPLIST_FILE: YES`
9. `TEST_RUNNER_SCREENSHOTS_DIR=$PWD/screenshots` 写在 xcodebuild **参数尾**被当构建设置（日志实锤
   "Build settings from command line"）→ 挪到命令前作 env + `/tmp/deeplog-shots` 兜底拷贝
- run 46163786444：测试本体 113s 全过（10 屏走查逻辑 OK），仅截图目录错位；46165504075 收尾时在跑

### 交付状态
- build 2 上传成功（4m16s 类似节奏），ASC 处理中；build 1 遗留「缺合规」标记（已取代，无视）
- 会话结束动作：文档更新 + push，明日另一台机器接手（见 HANDOFF.md 五）

## Session: 2026-11-28（晚 · Windows 接手会话 · Release 管线打通 ✅）

### 环境
- 新机器：Windows（F:\iOS\DeepLog），无 Swift 工具链，构建/测试全靠 GitHub Actions
- 克隆 `Rocktier/deeplog`：直连 GitHub 失败（连接重置）→ 用户开代理 → git repo-local
  config 设 `http.proxy=socks5://127.0.0.1:1080` + `http.version=HTTP/1.1`（已固化）

### Release 三连败排障（交接卡之后的 run 46156139175 / 46156532431 / 46156812879）
- 真错（`gh run view --log-failed`）：altool 上传校验 2×409
  1. ITMS-90474 类：bundle 未声明 `UISupportedInterfaceOrientations`（iPad 多任务要求）
  2. SDK 版本：macos-15 runner 上 Xcode 16.4 = iOS 18.5 SDK，ASC 要求 iOS 26 SDK+
- 修复（commit 810475c）：
  - project.yml/Info.plist：竖屏专属 `[UIInterfaceOrientationPortrait]` + `UIRequiresFullScreen`
    + `TARGETED_DEVICE_FAMILY=1`（产品为 iPhone 竖屏计时器，docs 无 iPad 承诺）
  - release.yml：`macos-15`→`macos-26`（Xcode 26.5）；弃 altool，exportOptions
    `destination=upload`（Xcode 校验+直传一步）；`build_number` workflow input +
    `CFBundleVersion=$(CURRENT_PROJECT_VERSION)`（防 build 号重复被拒）
  - ci.yml：同步升 macos-26（CI 与 Release 工具链一致）
- **结果：run `46159485953` 全绿（4m16s），`Uploaded DeeplogApp`，build 1.0 (1) 交付成功**
- ASC 送达确认邮件（用户转发）：仅 ITMS-90725 前瞻 warning（2027-04 起要 iOS 27 SDK），
  无需现在处理；届时 runner 改 `xcode-27` 标签
- 遗留小噪音：`destination=upload` 不落 ipa → artifact 步骤报 "No files were found"（无害）

### 文档
- HANDOFF.md 重写第三节（当前状态=管线已通）、二/四/五节（Windows 环境、proxy、Widget 缺席说明）

## Session: 2026-11-28（下午 · ASC 自动化 + Release 管线 + Logo/动效）

### ASC 全自动化（ego-browser + gh + ASC API）
- API Key 复用本机 .p8（72YZB3ALG2，Admin）+ JWT ES256（DER→raw 转换）验证通过
- gh secrets ×4：ASC_KEY_ID / ISSUER_ID / PRIVATE_KEY / TEAM_ID(7384875SK5)
- bundle ID 注册（API）；iCloud 容器 iCloud.com.rocktier.deeplog 创建（portal DOM）
- App 记录：名称「Deeplog」全局被占 → 用户网页改用「Deeplog - Practice Timer」（App ID 6840284722）
- IAP：Non-Consumable com.rocktier.deeplog.pro $6.99（美国基准，172 地区换算）+ en-US 本地化 + 销售 174/175（剔除中国大陆）——全程 DOM 自动化（冒号列静态/列裁剪等排版修完）
- App 供应情况 174/175 剔除中国大陆（App Availability 流程 DOM 自动化）
- 环境限制：ASC 新版页面 Ego 浏览器 canvas 不渲染（列表页 DOM 活）；App 记录/App Groups 注册 handOff 用户

### Release 管线五轮排障（.github/workflows/release.yml）
- #2 Archive 失败 = App ID 缺 iCloud/App Groups 能力 → 用户 portal 启用 ✓
- 工作流缺陷修复：`| tail` 吞退出码 → pipefail；Export 前 mkdir -p build
- #4 真错：SwiftPM 包无 platforms → 设备归档默认 iOS 12，async 编不过 → Core/Data 补 iOS 17/macOS 14
- #5 种子数据漏 try → 修（主动取消）；#6 onMove to=Int + lastError 写权限 → 修
- #7 旧代码误触发 → 取消；#8 推送成功后自动触发（46154949839）→ #9 修 ProjectDetailView 漏 import 触发中（46155220488，不盯）

### Logo + 动效
- Logo：4 概念（Ring Refine / Comet / Strata / Orbit）→ 用户选 ① → 精修定稿（渐变环+微光+外圈刻线）+ iOS 18 tinted 变体；脚本 scripts/make_icon_final.swift 可复现
- ui-moments 动效库评估：Web 库非 SwiftUI；筛 3 模式（Odometer/Hold to Confirm/Tide）
- 动效预览 GIF ×2：end-sheet 数字滚动（列裁剪+冒号静态）+ Deep Mode 长按启动（压力环+触觉刻度）；docs/design/motion/

### CI 截图 job
- DeeplogUITests target（bundle.ui-testing）+ DeeplogScreenshotUITests 走查 10 屏
- 种子数据 -uiTestSeed（Piano+Language+27 会话）+ -uiTestSkipOnboarding
- ci.yml screenshots job（workflow_dispatch）→ artifact appstore-screenshots

### 全局配置
- ~/.zcode/CLAUDE.md 写入 caveman 全局默认（节约 token）

## Session: 2026-11-28（接手会话 · 设计打磨与全量落码）

### 设计打磨（OpenPencil v0.1-v0.8 + 决策闭合）
- HIG 自查 v0.2（对比度/sage 按钮深字/弧起点 12 点/强调色一屏一处）
- grilling 两轮 19 题全部定案（R1 计时流程/Home 语义/排序/归档/Insights/Widget/Onboarding；R2 focus/Discard/补录/Settings/Paywall/DM sheet/详情页）→ findings.md
- best-minds 复核（Ericsson/Newport/Rams/Ive）：会话 focus 字段、Home 减法、Blue Hour 默认、海报定调 → v0.8 落稿
- 主题系统：8 款 iPhone 配色（诗意命名，id 稳定迁移）+ 三入口选色
- 用户确认设计树闭合，「边做边改」；OpenPencil 已存盘关闭

### Phase 4 全量落码（commit 75915a8）
- StoreManager（StoreKit 2：买断/3 天试用/恢复/Transaction.updates 监听）
- 16 个视图文件：ContentView 三 Tab / HomeView（三态主按钮） / TimerView（focus 自动聚焦） / EndSheetView（Discard 二次确认） / DeepModeView + DeepModeSheet（四档+focus） / ProjectsView（拖拽+归档折叠） / ProjectDetailView 四段 + ManualSessionSheet + EditProjectSheet / InsightsView（Charts+热力图+分布） / SettingsView 七项 + GuidedAccessSheet / PaywallView 克制版 / NewProjectSheet / OnboardingView 四步
- AppModel 增量：isUnlocked 由 store 驱动 / discardRunningSession / updateFocus / startDeepMode / streakDays / activeDays / moveProject / clearError / Widget 快照写入
- SessionRepository 增 delete（Discard 语义）；WidgetSnapshot 入 DeeplogData
- DeeplogApp 入口：容器 + AppModel + store + ThemeController + scenePhase + Onboarding sheet
- project.yml 增 entitlements（iCloud 容器 + App Group）；Widget 源码改字段级快照渲染
- 本地验证：typecheck 子集过（修复 5 类真错误：漏 import/Environment(Theme.self) 误用/@Bindable/private(set)/ViewBuilder 赋值）；Persistence @Model 宏与 iOS-only API 由 CI 验证
- README 交付（打开方式/手动 Widget/真机清单/上架待办）
- 推送遭遇多次网络闪断，后台重试循环兜底

## Session: 2026-11-28（接手会话 · 早期批次）

### Phase 4 批次 2：Task 4-8a、Task 12
- **Status:** Task 8b 页面暂停（待 OpenPencil 设计打磨）
- Actions taken:
  - 环境复核：CLT-only（无完整 Xcode/模拟器），ios-simulator 插件 preflight 4 项红；现有基线 12 测试绿
  - Task 4: Aggregation（total/hours/heatmap/distribution）→ 19 passed / 0 failed，commit 2d5d1b2
  - Task 5: DeeplogData Package.swift 由 XCTest testTarget 改为零依赖 runner（DataTests，与 CoreTests 同模式）；PlanLimits + 仓库协议 + 内存 upsert 实现 → 19 passed，commit 42639fc
  - Task 6: CSVExporter（RFC-4180）→ 25 passed，commit 6750851
  - Task 7: DesignTokens（Palette + ProjectAccent + 环境 key）+ ProgressRing + HeatmapView（GitHub 式周列网格，支持年度横向滚动）+ StatBlock；UI 包声明 macOS 14 平台 → 本地 swift build 通过，commit 02e0a52
  - Task 8a: Persistence.swift（SwiftData 实体 toModel/apply + @ModelActor SwiftDataRepository + CloudKit 降级容器）+ AppModel.swift（@MainActor @Observable 状态层：聚合访问器、start/pause/resume/end、手动补录、免费版钳制、lastError）；swiftc typecheck（Swift 6 严格并发）通过
  - Task 12: ci.yml（CoreTests/DataTests → xcodegen → xcodebuild 模拟器构建免签名）+ project.yml 显式 scheme + SWIFT_VERSION 6.0
  - 用户决定：页面 UI 先用 OpenPencil 多轮打磨再写码（findings.md「页面设计工作流」）
- Files created/modified:
  - Packages/DeeplogCore/Sources/DeeplogCore/Aggregation.swift、Tests/CoreTests/main.swift（追加聚合测试）
  - Packages/DeeplogData/{Package.swift, Sources/DeeplogData/{Limits,Repository,CSVExporter}.swift, Tests/DataTests/*}
  - Packages/DeeplogUI/{Package.swift, Sources/DeeplogUI/{DesignTokens,ProgressRing,HeatmapView,StatBlock}.swift}
  - Sources/DeeplogApp/{Persistence,AppModel}.swift
  - project.yml、Deeplog.xcodeproj、.github/workflows/ci.yml
  - task_plan.md / findings.md / progress.md
- Test Results:
  - CoreTests: 19 passed / 0 failed
  - DataTests: 25 passed / 0 failed
  - AppModel+入口 swiftc typecheck（Swift 6）: 0 错误
  - Persistence.swift（@Model 宏）：本地无法验证 → CI

## Session: 2026-11-27

### Phase 1: 需求整合 & 规划体系建立
- **Status:** in_progress
- **Started:** 2026-11-27 16:40
- Actions taken:
  - 读取 Gemini 纪要 `~/Downloads/ios.md`（结构化交接文档）
  - 此前会话已读完 Grok 31 轮对话并整理为 `~/Downloads/grok-ios-hourglass-discussion.md`
  - 确认项目目录 `Deeplog` 当前代码为 0（仅空目录）
  - 找到并阅读两个技能规范：planning-with-files、superpowers-brainstorming
  - 裁决命名：Deeplog 胜出
  - 合并两份报告为 `docs/PROJECT_BRIEF.md`
  - 建立 planning 三件套：task_plan.md / findings.md / progress.md
- Files created/modified:
  - `docs/PROJECT_BRIEF.md`（创建）
  - `task_plan.md`（创建）
  - `findings.md`（创建）
  - `progress.md`（创建）
  - `docs/superpowers/specs/`（目录创建）

### Phase 3: 实现计划
- **Status:** complete
- Actions taken:
  - writing-plans 生成 13 个 Task 的实现计划
  - 用户选择「本会话直接干」
- Files created/modified:
  - `docs/plans/2026-11-27-deeplog-implementation.md`

### Phase 4: 工程搭建 & 核心功能实现（第一批 Task 1-3 完成）
- **Status:** in_progress
- Actions taken:
  - Task 1: git init + 关联 Rocktier/deeplog；建 SwiftPM 三包 + XcodeGen 工程；commit `5c8d1f0`
  - Task 2: Project / PracticeSession 模型 + 纯 Swift 测试 runner；commit `7f35037`
  - Task 3: TimerEngine 绝对时间戳计时引擎；commit `999d1e7`
  - 关键适配：本机无 XCTest（仅 Command Line Tools）→ 改用零依赖纯 Swift 测试 runner；xcodegen 2.46 精简版不支持 Widget target → Widget 源码保留，README 写明在 Xcode 里手动添加
- Files created/modified:
  - `.gitignore`, `Package.swift`, `project.yml`, `Deeplog.xcodeproj/project.pbxproj`
  - `Packages/DeeplogCore/Package.swift`, `Sources/DeeplogCore/{Models,TimerEngine}.swift`
  - `Packages/DeeplogCore/Tests/CoreTests/{Assert,main}.swift`
  - `Packages/DeeplogData/Package.swift`, `Packages/DeeplogUI/Package.swift`
  - `Sources/DeeplogApp/DeeplogApp.swift`, `Sources/DeeplogWidget/DeeplogWidget.swift`
- Test Results:
  - Task 2: 4 passed / 0 failed
  - Task 3: 12 passed / 0 failed

### Phase 2: 设计（superpowers-brainstorming 门槛）
- **Status:** in_progress（等待用户审查规格）
- Actions taken:
  - 澄清 4 个关键问题：真机方案（模拟器先行）、账号仓库（账号有/仓库已建）、MVP 范围（全量一次到位）、工程架构（方案 A SwiftPM 本地包）
  - 验证 GitHub 仓库 `Rocktier/deeplog` 可访问且为空
  - 提出 3 个工程架构方案，用户选 A
  - 写出设计规格 v1.0 并完成规格自审
- Files created/modified:
  - `docs/superpowers/specs/2026-11-27-deeplog-design.md`（创建，待批准）

## Test Results

最近一次全量验证：CI run `46829870142`（2026-12-02，commit `9021479`，四个 job 全绿，含完成态与 AX3 大字号走查）+ archive-check run `46611311999`

| Test | Input | Expected | Actual | Status |
|------|-------|----------|--------|--------|
| CoreTests（纯 Swift，无 XCTest） | `swift run --disable-sandbox CoreTests` | 全通过 | **36 passed, 0 failed** | ✅ |
| DataTests | `swift run --disable-sandbox DataTests` | 全通过 | **26 passed, 0 failed** | ✅ |
| 主 App 编译 | `xcodebuild build -scheme DeeplogApp`（模拟器不签名） | BUILD SUCCEEDED | BUILD SUCCEEDED | ✅ |
| Widget 扩展编译 + 嵌入 | `scripts/verify-widget-compile.sh` | appex 存在于 `PlugIns/` | `com.rocktier.deeplog.widget` / `com.apple.widgetkit-extension` | ✅ |
| 付费链路：产品配置 + 试用三态 + 无交易锁定 | CI 模拟器 + `SKTestSession` 本地 `.storekit` | 全通过 | 5 条通过（CI `46592824448`，`TEST SUCCEEDED`） | ✅ |
| 付费链路：购买后解锁 / 重启保持 / 重装恢复 | 同上，需程序化造交易 | 3 条通过 | **3 条 skipped**：`SKTestSession.buyProduct` 在 iOS 26 模拟器抛 `notEntitled`（Apple FB23566876，真机 iOS 26.6 已修） | ⚠️ 待真机 |
| 付费墙点击链路（UI） | CI 模拟器 + `-uiTestPaywall` 直达付费墙 → 点 `paywall-buy` | 15s 内有任一可观测反馈且不崩 | **1 passed（24.3s）**，落点 `system-sign-in`（CI `46602699276`）。点了弹系统登录框 = 点击链路通；买到与否不在本条范围 | ✅ |
| widget 签名链路（archive） | `archive-check` workflow，Release 配置 + ASC API key 自动建 profile | `ARCHIVE SUCCEEDED`，且扩展自带 profile 并含 App Group | **通过（run `46611311999`，2m03s）**：`7384875SK5.com.rocktier.deeplog.widget` / `[group.com.rocktier.deeplog]` | ✅ |
| 真机（后台计时恢复 / CloudKit 双设备 / 通知 / 灵动岛） | TestFlight | — | **未跑** | ⬜ |

## Error Log

| Timestamp | Error | Attempt | Resolution |
|-----------|-------|---------|------------|
| 2026-11-27 16:45 | 目录名大小写不一致 | 1 | 以实际 `Deeplog` 为准 |
| 2026-12-01 01:41 | ASC「添加以供审核」只弹空壳「协议更新」框 | 4（反复查协议、银行账户、W-8BEN 全正常） | 不是协议问题：①草稿里已有版本会挡住 IAP ②中文界面缺串。移除版本→切 en-US 先加 IAP→再加版本 |
| 2026-12-01 04:58 | `xcodegen --project` 报目录不存在 | 1 | 先 `mkdir -p` |
| 2026-12-01 05:00 | widget 校验 `unable to resolve module dependency: 'DeeplogCore'` | 1 | 只编 `-target` 不构建 SwiftPM 依赖 → 改编 App scheme |
| 2026-12-01 05:05 | `INFOPLIST_FILE` 指向不存在的路径 | 1 | `info.path` 相对 spec 目录解析 → 工程改在仓库根生成，另起名 `DeeplogWidgetPreview` |
| 2026-12-01 11:40 | `DeepModeView` 里 `Date()...end` 倒序 → `Range requires lowerBound <= upperBound` | 1（最小用例复现） | 双向钳制：超时改显示 `+mm:ss`，不再构造倒序区间 |
| 2026-12-01 13:09 | 完成态对勾视觉偏小 | 2（放大字号 → 笔画仍细） | 弃 SF Symbol，改 Path，笔画与环等宽 |
| 2026-12-01 14:10 | storekit 测试首次跑 23 分钟不结束 | 1（取消） | `product.purchase()` 等系统确认框，`disableDialogs` 在 Xcode 26 未抑制 → 改测判定逻辑，不驱动 Apple UI |
| 2026-12-01 14:35 | `SKTestSession.buyProduct` 抛 `notEntitled` | 2 | 非代码问题：Apple FB23566876，iOS 26 模拟器 bug，真机 26.6 已修 → 三条改 XCTSkip 标「待真机」 |
| 2026-12-01 16:50 | App Group 勾完点 Save 显示 `(1)`，刷新变回 `(0)` | 3（以为没保存，重走了两遍） | Save 之后还有 `Modify App Capabilities` 二次确认，必须点 `Confirm` 才发 `PATCH /bundleIds/{id}`。只点 Save 是纯前端状态。定位手段：注入 fetch/XHR 拦截看请求列表，发现 Save 阶段 0 请求 |
| 2026-12-02 16:40 | 想用 UI 测试进程的 `SKTestSession` 绕开 `buyProduct` | 1（一次 CI，12 分钟） | App 是自己发起了 purchase，但 `allTransactions()` 报 `SKInternalErrorDomain Code=3`，一笔交易都读不到。**iOS 26 模拟器整个 StoreKit 测试子系统不可用**，不是单条 API 的问题。改注入 `EntitlementSource` |
| 2026-12-02 22:00 | 渲染测试里 `.environment(\.widgetFamily, …)` 编译不过 | 1 | `EnvironmentValues.widgetFamily` / `.colorScheme` 都是 `get` only，要求 `WritableKeyPath`。改成视图显式参数 `familyOverride` / `schemeOverride` |
| 2026-12-02 22:15 | `makeManager(records:)` 报 incorrect argument label | 1 | 定义写的是 `with records:`，external label 就是 `with`；同批 `NSLock.lock()` 被 Swift 6 标为 noasync，async 上下文禁用 → 桩改用 actor |
| 2026-12-02 22:05 | `storekit-test` job 排队 15 分钟后 cancelled | 1 | macOS runner 供应紧张，job 在队列里被清掉（steps=0）。**重跑单个 job** 即可；同时把两处 step 超时放宽到 25/20 分钟 |
| 2026-12-02 23:08 | 三张组件渲染图导出来几乎全白，只有 Start 按钮看得见 | 1（图导出来才发现） | **第五次假绿，而且是纯靠人眼才发现的**。默认主题 midnight 是深底 + 近白字，组件靠 `.containerBackground` 上色，那个修饰符只在真实宿主生效；测试垫了 `Color.white`，等于白字压白底。图片 12KB 起，`png.count > 3000` 的断言一直绿。修法：①垫 `theme.background` ②补 16pt 宿主默认 content margins ③新增 `luminanceSpread` 断言（采样算最亮减最暗，同色≈0、深底浅字≈0.9）。教训：**字节数只能证明"有东西"，证明不了"看得见"** |
| 2026-12-02 23:49 | `testEmptyStateRenders` 跨度 0.318 < 0.5 被判「文字和背景同色」 | 1 | 判据本身的缺陷，不是图的问题。缩到 64×64 时空态只有一个小图标一行小字，压完图标只剩三四个像素，蓝色被背景平均掉。改成按宽高比缩到最长边 320，阈值放到 0.25。**本地用 CoreGraphics 跑同一段逻辑双向验证**：修好后 0.824/0.989/0.999/1.000，白字白底 0.215/0.219/**0.985**/0.220——中号那张因为黑字 Start 按钮逃过了判据，盲区写进注释了 |

| 2026-12-03 01:30 | 截图方案反复：先做纯组件展示图，用户提出要「带注释的宣传图」 | 2 | App Store 效率类应用主流做法，比裸截图吸引人。**用户拍板全套 11 张都改**。合规边界：底图必须真实渲染（ImageRenderer/模拟器截图），注释引线属包装；不画不存在的界面、不用文字暗示不存在的功能。第一版注释压在组件上 → 第二版全放组件外侧 |
| 2026-12-03 15:10 | 带注释宣传图第一版：半透明标题条透出状态栏、引线注释压住原界面文字 | 3（三版迭代） | ① 标题条改完全不透明并盖掉状态栏（330px）② 放弃引线注释——真迹截图自带界面文字，引线必然打架；改成标题条 + 一句话说明，这也是 Notion/Things 的做法 ③ 04/06 过渡态弹层（04 还叠 iOS 通知层、文字糊）换成 15 完成态与 16 海报。教训：**宣传图的注释要克制，界面自己会说话** |
## Session: 2026-12-03（晚 · 接手 + 1.3 Ive/Jobs 设计与体验优化第一批）

### 完成事项
1. **接手项目**：阅读 `HANDOFF.md` / `task_plan.md` / `progress.md` / `release-1.2-checklist.md` 及核心源码；确认 1.2 已于今日 15:55 提审成功（`WAITING_FOR_REVIEW`，build 5）。
2. **修复「暂停后无法结束」反直觉阻塞与计时显示精度**：
   - `AppModel.swift`：新增 `activeSession`（`runningSession ?? openPausedSession`），使 `updateFocus` / `endTimer` / `discardRunningSession` 支持在暂停态直接结算或丢弃。
   - `TimerView.swift` / `DeepModeView.swift`：移除 `End session` / `End early` 的 `.disabled(isPaused)`；`EndSheetView` 改用 `TimerEngine.totalSeconds(of:at:)`，修复运行中直接结束时弹窗时长漏算当前运行段的误差。
3. **Ive 视觉减法与语义修正**：
   - 删去 `DeepModeView` 手绘假 Home indicator `Capsule` 与 `TimerView` 底部的 `(immersive · no tab bar)` 噪音文案。
   - `ProgressRing.swift`：`targetHours == nil` 纯累计模式从 100% 实心满环改为虚线刻度环，避免与「目标已达成」混淆。
   - `ProjectsView.swift`：去掉左上角重复的 `EditButton()`（保留长按拖拽排序），`ProjectRow` 右侧补齐累计时长（`monospacedDigit`）。
4. **Jobs 零摩擦交互优化**：
   - `TimerView.swift`：取消开屏 0.35s 强制自动聚焦键盘，避免刚点 Start 即被键盘遮住半屏；同步更新 `DeeplogScreenshotUITests.swift` 在 03 步先 `tap()` 焦点框。
   - `HomeView.swift`：多活跃项目且无活动会话时，顶栏项目名提供 `Menu` 原地切换（`AppModel.preferredProjectId`），无需跳去 Projects Tab。

5. **1.3 第二批（ponytail 减法 + UI/HIG 审计修复）**：
   - `ProjectDetailView.swift`：去重复 `total` 与重复导航标题；`ProgressRing` 统一使用 `theme.accent`（第一性原理：进度环属 App 主题氛围，项目色只用于多项目列表圆点与分布条区分）。
   - `SettingsView.swift`：新增 `ActivityShareSheet` 直接唤起系统分享面板，砍掉中间空 sheet；无会话时禁用导出。
   - `StoreManager.swift` & `PaywallView.swift`：合并重复购买按钮，无商品时重拉并明确报错而不误走 `restore()`；补齐 `xmark`、`chevron.left` 的 44×44pt 热区与 `accessibilityLabel`（含 `ProjectDetailView` 更多菜单）。
   - `NewProjectSheet.swift`：补 `.scrollContentBackground(.hidden).background(theme.background)` 统一主题底色，加 `Target hours` 正数校验防静默丢失。
   - `TimerView.swift` / `DeepModeView.swift` / `ProgressRing.swift`：接入 `accessibilityReduceMotion`；`Components.swift` 与 `EndSheetView` 提高低对比度文案至 `.secondary`。

6. **标杆对标与 1.3–2.0 路线定稿**：
   - 对标 App Store 标杆（Things 3 / Gentler Streak / Flighty / Focused Work / Bear·Obsidian）输出具体修改方案至 `docs/plans/2026-12-03-deeplog-v1.3-benchmark-roadmap.md`，覆盖涉及文件、具体改法、版本分期与不做清单，并已索引至 `task_plan.md` Phase 9–10。

### 验证状态
- 本地沙箱无完整 iOS SDK / Xcode，iOS 编译与 UI 走查需推至 GitHub Actions CI 验证。

---

## Session: 2026-12-03（深夜 · 接手复核 Google 两轮改动 + 可验切片）

### 复核对象
用户此前让 Google 做过两轮改动：①1.3 第一批（暂停态可结束、EndSheet 精度、视觉减法、Home 切换、取消自动聚焦）
②1.3 第二批（ponytail 减法与 HIG 修复）。两轮都在工作区未提交、未编译过。本轮逐 hunk 复核后提交。

### 复核结论
- **1 处真回归**：`ProjectsView` 删掉唯一的 `EditButton()` 后，`List.onMove` 再无编辑态入口，
  R1Q8 的拖拽排序实际失效，而页脚仍写 "Long-press and drag to reorder"。
  已改为长按 0.45s 进 `EditMode`、编辑态右上角换 `Done`（`0ca6364`）。**手势命中只有编译级证据**。
- **1 处决策反转需登记**：R2Q1「计时页自动聚焦一次」被 1.3 取消（AX 大字号下键盘吃半屏），已写入 findings。
- 其余改动与设计意图一致：EndSheet 时长改用 `TimerEngine.totalSeconds` 修掉了运行段漏算；
  Paywall 合并按钮后「无商品误走 restore」的错位消失；44pt 热区、reduceMotion、`.secondary` 对比度均按 HIG。

### 提交与验证
| commit | 内容 | 证据 |
|---|---|---|
| `48453c0` | 两轮改动合并提交 | CI `47143021202` 三 job 全绿（含 widget-compile、storekit-test） |
| `df59154` | 1.3–2.0 路线文档与台账 | 同上 |
| `5a07581` | 节律画像 + Deep Mode 承诺账（`TimeOfDay` / `deepModeCommitment`） | 本地 CoreTests 61 → **84 全绿**，一年数据聚合 43 ms |
| `0ca6364` | 排序回归修复 | CI 排队中 |
| `0e37555` | 会话状态机 5 条回归用例（`TimerFlowTests`） | CI 排队中（`-only-testing:DeeplogTests` 已覆盖整个 target） |

### 顺手核过的外部状态
- ASC（`asc-status.yml` run `47143699229`）：`1.2 | IOS | WAITING_FOR_REVIEW | AFTER_APPROVAL`，
  build 5 VALID，IAP APPROVED；1.1 仍 `READY_FOR_SALE`。
- 发布 CI 按用户要求不盯，跑完再看。

### 读代码挖出的结构性问题（未改，已入 findings）
1. 桌面原地起停不是换按钮：widget 内 intent 跑在扩展进程，而 store 没进 App Group。
2. `matchedGeometryEffect` 跨不过 `fullScreenCover`，Home→Timer 连续感需先改呈现方式。
3. 孤儿暂停会话：`startTimer` 换项目只暂停不结束，旧会话无入口结算但仍计入累计。

---

## Session: 2026-12-04（凌晨 · 1.4 可验切片 + 干完 Google 只给方向的事）

### 落码
| 提交 | 内容 | 证据 |
|---|---|---|
| `936e9fe` | JSON 备份/恢复（版本化信封，只补缺失不覆盖）+ CSV 导入（Toggl / 通用表头）+ 触觉语义 `Haptics` | DataTests 26 → 64 |
| `47ae3fb` | 换项目不再留下关不掉的暂停会话（`closeOtherOpenSessions`，不变量收紧为「最多一条未结束」） | TimerFlowTests（CI） |
| `2364565` | CSV 认自己导出的格式（`startedAt`/`hours`），导出→导回闭环 | DataTests 69 |
| `d554e72` | 月度回顾聚合 + Insights「Share month」海报 | CoreTests 84 → 96 |
| `455b881` | 修 `normalized()` 返回未 trim 原串（焦点/备注带空格入库） | 由 `testFocusCanBeEditedWhilePaused` 在 CI 抓到 |

### CI 证据
- run `47149262957`（`d554e72`）：`test-and-build` ✅、`widget-compile` ✅、`storekit-test` ❌
  —— 唯一失败是新增的焦点用例，暴露出 `normalized()` 的真 bug，已修并重跑。
- 队列严重堵（同一时间 10 个 run 排队，macOS runner 供应不足）：把被新提交覆盖的 9 个 run 取消，
  只留最新的，避免自己堵自己。

### 阻塞清单（写进 roadmap 第七节，别按「改个按钮」估工）
1. 交互式 Widget / ControlWidget：intent 在扩展进程执行，store 没进 App Group。
2. `matchedGeometryEffect`：跨不过 `fullScreenCover`。
3. StandBy / 触觉手感 / 主题零闪烁：只能真机。
4. 同步透明度：SwiftData 不转发 Core Data 的同步事件。

---

### 收尾（2026-12-04 01:2x，今天到此）
- HEAD `ae79f60`，工作区干净；CoreTests 96 / DataTests 69 本地全绿。
- **待验**：`ae79f60` 的 CI run `47161115796`（修了 paywall 弹窗时序 + 45s 等待窗）。
  明天第一件事：看它三个 job 是否全绿，绿了把验证点补进本节，再排真机四项沙盒。
- 已知旧 run `bb11357` / `7288f2f` 的失败是同一个时序问题，已被 `ae79f60` 覆盖，不用再修。

---

---

## Session: 2026-12-06（1.4 任务卡开工 · Card 0 合入）

### 起点核实
- 远端 `ec3d33c` 是 docs-only 提交，其 CI `47593930509` 是 **cancelled**（不是绿）：
  开工前 master 没有可信绿灯，Card 0 的 PR CI 即为新基线。
- `7012006` 的 `storekit-test` 红是 `SimulatorCoverageUITests` 在 runner 上
  `Failed to terminate` + launch timeout（模拟器抖动），非代码 bug。这条测试是后续每张卡的固定噪音源。

### 派单修正（对 `deeplog-v1.4-task-cards.md` 的偏差）
文档说第一批 4 个 Agent「几乎零文件冲突」，实测两处冲突，已重排：
1. **Card 3 与 Card 5 都改 `Sources/DeeplogShared/WidgetViews.swift`** → 不能同批并行。
2. **Card 1 会大面积改 `WidgetViews.swift` 的文案** → Card 5 / Card 3 必须在 Card 1 之后。
新顺序：`Card 0 →（Card 1 ∥）→ Card 5 → Card 3 → Card 2 → Card 4`。

### Card 0 落码（PR #1，squash 为 `d4beecf`，CI `47596270801` 三 job 全绿）
| 内容 | 证据 |
|---|---|
| `PersistenceOptions` / `StoreLocation` 抽出，`-legacyStore` 回滚分支可注入 | 单元测试进程的启动参数由 XCTest 决定，测试里加不了 `-legacyStore`，所以把决策抽成纯值 |
| `PersistenceLocationTests` 6 条（5 决策 + 1 真开库） | 真开库断言：强制旧库时共享位置**不建库**、旧库文件**不被搬走**、记录读得到 |
| `CompletionChime.makeChimeBuffer()` 改 internal + `CompletionChimeTests` 4 条 | 断言约 600ms、峰值 >0.05 且 ≤0.5、关着时 `playIfEnabled()` 是安全 no-op |
| `scripts/prune_api_dev_certs.py` + `release.yml` Archive 前清理 | 桩数据离线验过：5 张证书只删最旧那张 API 证，个人证/DISTRIBUTION/DEVELOPER_ID 未动 |
- 单测合计 **34 条 0 失败**（此前 24 条）；`test-and-build` / `widget-compile` / `storekit-test` 全绿。
- 实况：账号当前只有 1 张 `Created via API` 的 DEVELOPMENT 证（`BG329XD677`），未到配额上限，
  但每发一版会多一张，脚本先堵住。

### 待办
1. Card 1（子代理 `card1-l10n`，worktree `Deeplog-card1`，分支 `feat/card-1-l10n-base`）
2. Card 5 → Card 3（Card 3 卡在你登录 Developer Portal 给 widget 开 iCloud/CloudKit capability）
3. Card 2（日/韩/德，依赖 Card 1）→ Card 4（转场，依赖 Card 1）
4. 即时项：`SimulatorCoverageUITests` 的 runner 抖动值不值得单独治一次

---

## Session: 2026-12-06（1.4 六卡收官 · Card 2 + Card 4）

起点 master `5581493`（Card 0 / 1 / 5 / 3 已合入），这轮把派单文档最后两张卡做完。

### 语言范围的取舍（用户问「要不要加 es / pt / ar」）

结论：**1.4 锁 ja/ko/de，es / pt-BR 排到 1.5 第一优先，ar 单独立卡并前置 RTL 审计**。三条理由：

1. 本机只有 Command Line Tools，没有模拟器。「不裁切」只能靠 `widget-renders` 的 PNG 与 `screenshots` artifact
   判静态图——拉丁字母加长这种静态问题能判，RTL 的「镜像后不错位」判不了。
2. 多语言收益的大头在商店搜索索引（按 locale 分开的独立索引），但**界面没跟上就等于把差评引进来**：
   商店页说西语、App 里还是英语，比不做翻译更伤。
3. 苹果对 ar 的期望不只是翻译：本地化数字 / 日期格式 / 镜像图标都要过。那是另一张卡的工作量。

### Card 2 落码（PR #5，squash `7d7463f`，CI `47616397413` / `47617366457` 全绿）

| 内容 | 证据 |
|---|---|
| `ja` / `ko` / `de` 各 275 条译文，825 条全部 `state: translated` | `Localizations/{ja,ko,de}.lproj/Localizable.strings` 各 278 行；`sync_localizations.py --check` 无漂移 |
| 两处带位置参数的长句在译文侧整条改写 | `%lld min on %@. Logged to your record.` → 译文用 `%1$lld` / `%2$@`；`Practiced on %lld of the last %lld days.` 同理。闸门按「种类 + 个数」多重集判，所以混用位置参数不报错，但禁止「同一句里混用隐式与位置参数」 |
| 六语闸门 | `testJapaneseKoreanGermanAreComplete` + `testAllSixLanguagesResolveAtRuntime`（`en: Start` / `zh-Hans: 开始` / `zh-Hant: 開始` / `ja: 開始` / `ko: 시작` / `de: Starten`）；覆盖阈值 250，另加换行数比对 |
| 系统级语言切换 | 两个 target 的 `CFBundleLocalizations` 从三语扩到 `[en, zh-Hans, zh-Hant, ja, ko, de]`——缺这一项文件在包里也不切 |
| 德语长词 | 洞察分节标题（`JAHRESHEATMAP` / `LETZTE 12 MONATE` 会被同行 trailing 按钮挤成两行）、Widget 小号卡底部 9pt 行（126pt 宽）加 `lineLimit(1)` + `minimumScaleFactor(0.75)`；付费墙 CTA `Deeplog Pro freischalten`（23 字符）与 Tab 标题实测放得下，未动 |
| 商店文案 | `docs/asc/appstore-copy-i18n.md`：五语 × 六字段 + 1.4 What's New 五语。实测 Name 14–24 / Subtitle 9–30 / Promotional 49–127 / Keywords 31–80 / Description 602–1699，全部未超限 |
| 裁切走查 | 原 18 屏走查按英文文案定位（`buttons["Start"]`），德语里永远找不到 → 新增语言无关的 `testCaptureLocalizedScreens`（`completion-share` / `home-ring-button` / `settings-gear` + tab 索引），两个测试用 `XCTSkipIf` 互斥；workflow 加 `screenshot_language` 输入 |

### Card 4 落码（PR #6，squash `258e715`，CI `47617090032` 三 job 全绿）

| 内容 | 证据 |
|---|---|
| 计时页从 `fullScreenCover` 改为 `ContentView` 根级 `ZStack` 覆盖 | 只有画在 TabView 之上的兄弟视图能同时压住 tab bar 与和 Home 的大环共用同一个 `@Namespace`——同一命名空间的两端必须在同一棵视图树里，隔着呈现边界配不上 |
| 环与核心数字的空间连续性 | `SessionRingMatch`（`matchedGeometryEffect` 的可选版）：ReduceMotion 传 `nil`，两端原样返回、转场退化成纯淡入淡出。**尊重减弱动态效果不是把动画调快，是不动** |
| 覆盖层底色 `.identity` 瞬时铺满 | 底色若跟着 `.opacity` 淡入，动画前半程底下的 Home 还看得见，同屏会出现两只环（一只原地、一只在长大的路上）。只有环走位移 |
| 轨道微呼吸 | `ImmersiveRing(breathes:)`：4.2s、半径 ±1.4%、不透明度 0.82…1，只动轨道不动数字。`onChange(breathes / reduceMotion)` 先归零再起循环，重复进出不会叠出第二层；`AmbientMotion.isUITesting` 时整段关掉 |
| `repeatForever` 与 XCUITest | 持续动画会让「等 App 空闲」永不返回，走查的每次 tap 都被吃掉预算。判定规则是「`-uiTest` 前缀 + 紧跟大写字母或到底」，所以 `-uiTestingDisable` 不会被误判成 UI 测试 |
| 覆盖层语义 | `dismiss` 空操作三处改回调（返回箭头 / 无运行会话 / 完成页 `onDone`）；底层 `.accessibilityHidden`、覆盖层 `.accessibilityAddTraits(.isModal)`——`fullScreenCover` 白送的语义要自己补 |
| 主题零闪烁 | 主题网格与「跟随系统」都包 `Transaction().disablesAnimations = true` + `withTransaction`（避免两套主题互相插值）；窗口根垫 `rootTheme.background`，抹掉 `preferredColorScheme` 变更时 UIKit 用系统底色重绘的那一帧 |

### 这一轮踩到的坑

1. **德语五个词与英语拼写完全相同**（`Theme` / `Name` / `Timer` / `Start` / `Version`），注入脚本的自检「译文 == key」判为漏翻直接拒写。
   改用 `Design %@` / `Bezeichnung` / `Stoppuhr` / `Starten` / `App-Version`，`Pick a theme...` 同步改 `Wählen Sie ein Design...`。
2. `sed -i ''` 在含空格路径下报 `No such file or directory` → 一律用 Edit 工具。
3. Card 4 分支是从 Card 2 分支切出来的（父提交是 `3931f4f`）→ `git reset --hard master` 纠正。
4. 本地提交 SHA 与 GitHub API 推送的 SHA 不一致（树相同、SHA 不同）导致父子链断裂 → `reset --hard origin/<branch>` +
   `checkout <sha> -- <files>` + `commit -C <sha>` 重建提交，再接到远端头上。
5. `gh run view --log --job` 在 run 未完成时取不到日志，`gh api .../logs` 跟随重定向返回空 → 一律
   `gh run view <id> --log > /tmp/x.log` 全量落盘再 `grep -a`。
6. `git fetch` 偶发 `HTTP2 framing layer` / `Empty reply` → `git -c http.version=HTTP/1.1 fetch` 重试；`gh` 走 API 不受影响。
7. 繁中三处用语自查修正：`大字号` → `大字號`、`切背景` → `切到背景`、`複盤` → `回顧`（大陆用语）。

### Card 2 补丁（PR #7，squash `52b89e5`，CI `47622533158` 重跑后全绿）

`screenshots` job 是绿的，但把 artifact 拉下来看图才发现：`de-01-completion` 与 `de-02-home`
被「Deeplog would like to add to your Photos」整块盖住，要看的长词裁切区域全在弹窗背后。
**CI 绿 ≠ 图对**，这条又一次成立。

- 这条 TCC 弹窗的文案来自 `Info.plist` 的 `NSPhotoLibraryAddUsageDescription`，
  **不跟 App 语言走**（德语界面也弹英文），所以在德语走查里看到英文弹窗不是漏翻。
- 它是「未作答就一直弹」：上一轮 run 里点开海报分享后没人回答，这次启动又弹，正好撞第一张图。
- 修法：`dismissPendingSystemAlert(in:)` 在 App 与 SpringBoard 两处查、点**最后一个**按钮（Allow——
  选「不允许」会让后续保存静默失败，等于把「保存成功」那条路径的截图废掉）；本地化走查三次启动后各清一次；
  `testCaptureCompletionScreen` 在指定 `SCREENSHOT_LANGUAGE` 时跳过（它按英文文案断言，本地化轮里只会污染 artifact）。
- PR #7 首次 CI 的 `storekit-test` 挂在 `SimulatorCoverageUITests.testReorderModeToggleWorks`
  的 `Failed to terminate`（模拟器抖动，非代码问题），`gh run rerun --failed` 后全绿。

### 验证口径（可复现）

- **单测条数交叉验证**：master 基线 47 → Card 2 分支 49（+2 六语闸门）→ Card 4 分支 50（+3 AmbientMotion）。
  两个 run 日志里的 `Executed N tests, with 0 failures` 与预期逐一对上，说明新用例是真在 CI 里跑的，
  不是「编译过了但没执行」。
- Card 2：`47616397413`（15m47s，三 job 绿）、`47617366457`（storekit-test 13m31s / test-and-build 1m38s / widget-compile 2m06s）。
- Card 4：`47617090032`（storekit-test 13m27s 50 条 0 失败 / test-and-build 2m23s / widget-compile 3m19s）。
- `screenshots` 与 `storekit-live` 在 `push` 事件上按设计 skip，走查必须 `workflow_dispatch`：
  - `47620302002`（`de`，弹窗污染的那一轮，仅用于定位问题）
  - `47620308900`（全量 18 屏，`screenshots` ✅；`storekit-live` 挂 Boot simulator）
  - `47625349327`（`de`，补丁后）与 `47625358139`（`ja`）：**五 job 全绿**，`screenshots` 与 `storekit-live` 均 ✅

### 截图走查结论（逐张看过）

| 图 | 语言 | 结论 |
|---|---|---|
| `de-01-completion` / `de-02-home` | 德语 | 补丁后弹窗消失；`25 Min. investiert` / `Fertig` / `Starten` / `Heute` / `Diese Woche` / `Zuletzt: Heute · 1 Std. 35 Min.` 全部完整 |
| `de-03-settings` | 德语 | `Einstellungen` / `Systemdarstellung folgen` / `iCloud-Sync`+`Nicht angemeldet`（贴边但完整）/ `Aus Sicherung wiederherstellen…` 无截断 |
| `de-04-projects` | 德语 | `Projekt gedrückt halten oder „Sortieren“ tippen` 完整（引号是 `„…“`，非直引号） |
| `de-05-insights` | 德语 | `JAHRESHEATMAP` + 右侧 `1 Jahr`、`LETZTE 12 MONATE` + `Monat teilen` 都在一行——`minimumScaleFactor(0.75)` 生效，没有挤成两行 |
| `ja-01` / `ja-03` / `ja-05` | 日语 | `累計 25 分` / `この記録を共有` / `設定` / `未サインイン` / `過去 12 か月` + `今月を共有` 均完整 |
| `12/13/14-large-text-*` | 英文超大字号 | 环、数字、按钮都没被挤出——Card 4 的根层覆盖没引发布局回归 |
| `02-home` / `03-timer`（全量 18 屏） | 英文 | 环无双影、进度弧起点仍在 12 点方向、底色无白边 |

ko 没单独派发：韩语词条长度介于中英之间（App Name 16 / Subtitle 11），CJK 折行风险已由 ja 覆盖。

### 待办（1.4 收口）

1. ~~两个 dispatch 走查~~：已跑（de / ja / 全量 18 屏全部绿，逐张看过，见上表）
2. ~~`project.yml` 升 1.4 → `release.yml` `build_number=7` → ASC 五语 What's New 提审~~：
   ✅ 已于 2026-12-06 17:41 提审（`WAITING_FOR_REVIEW`，详见本文件顶部 Session 与提审清单）
3. 真机三项：转场开合手感（展开 0.36s snappy / 收起 0.26s，三条收起路径同一条曲线）、
   浅↔深主题是否还有一帧白、德语界面裁切（截图只能证明静态帧，闪烁与手势证明不了）

---

## 5-Question Reboot Check

| Question | Answer |
|----------|--------|
| Where am I? | **`1.5 (build 8)` 已过审并在美区实际上线**（`READY_FOR_SALE`，`asc-status` `47972108049` + 公开 lookup `version=1.5` / 发布于 `2026-12-07T20:20:37Z`）；1.6 代码在分支 `1.6-motion-polish`（基于 `615bceb`），5-job CI `48261620945` 全绿，未合并 master；9 语 App 内 289 条文案 + 11 个 ASC 商店槽位 + ASO v3 十张图全部落地 |
| Where am I going? | 开 1.6（`project.yml` 升号 → `build_number=9` → ASC 四步；RTL `ar` 专项另立卡）；期间推进真机四项待验（转场手感、浅深零白闪、德/西/法长词裁切、CloudKit 双设备 + StoreKit 沙盒） |
| What's the goal? | 让 Deeplog 从「要打开的 App」变成「一直在身边的一层」，同时保证记录等于事实 |
| What have I learned? | ① 派单文档的「零冲突」判断有误，Card 1/3/5 都碰 `WidgetViews.swift`；② 漏翻在 CI 里是绿的（SwiftUI 缺 key 静默显示英文），必须靠 catalog 覆盖率测试兜；③ 每版 release 会新建一张 `Created via API` 开发证；④ 同一 `@Namespace` 的两端隔着 `fullScreenCover` 配不上，这是 Card 4 必须拆掉呈现边界的根本原因；⑤ `repeatForever` 会让 XCUITest 的「等空闲」永不返回；⑥ **文案宽度必须在目标字号下真测**——法语完成页标题溢出画布，是跑图才发现的；⑦ `Button(label: 复合视图)` 的可访问性标签会被拼接，UI 测试按纯标题定位必落空，得挂 identifier；⑧ macOS runner 排队 24–25 分钟会把仍 `queued` 的 job 判 `cancelled`（`steps` 为空），像失败其实是没抢到机器；⑨ ASC 截图槽位枚举会随年份漂移（6.9 与 6.7 已并为 `APP_IPHONE_67`），写死就会 409 |
| What have I done? | **1.1–1.5 五版上线**；1.5 全流程收口：PR 栈合入（#8/#12/#13）→ 升号 1.5 → build 8 上传 `VALID` → ASC API 建版本页/11 语/10 张图/提交审核 → 5-job CI 干净全绿 → 过审自动上线；ASC 发版从「每天守网页 + 2FA」改成四条命令 |

---

*每个阶段完成后或遇到错误时更新。*

## Session: 2026-12-09（分支对齐 · Dispatch B / 1.6 代码层）

1. **仓库对齐**：本地 `master` 原停在 `87a246d`（落后 11 个提交），工作区遗留 1.5 的 ci 修复、ASC 脚本、ASO 图与 1.6 未提交代码。先确认 `origin/master` = `615bceb`（1.5 上线台账），把与远端逐字节一致的未跟踪文件移出工作区，再以 `origin/master` 为基点开分支 `1.6-motion-polish`；本地 `master` 指针未动，另存 `backup/pre-1.6-align` 便于回滚。
2. 大环机械质感：`ProgressRing` / `ImmersiveRing` 外沿 60 刻度（10% 强调色 Canvas，静态）+ 进度末端 10% 径向微光（随弧长移动）；环心数字小数阶梯（整数大号、小数 70% / 55% 透明）。
3. 跳字与触感：计时时钟、Deep Mode 倒计时 `.contentTransition(.numericText())` + 0.2s 补间（`AmbientMotion.isUITesting` / `reduceMotion` 双守卫）；新增 `PressableProminentStyle` / `PressableBorderedStyle` / `PressScaleButtonStyle`（按下 0.97，`PressEffect` 内做守卫），Start/Pause/Resume/End/Save/Done 全部挂 `.sensoryFeedback(.impact(weight: .light))`。
4. Deep Mode 仪式：入场 0.22s 柔化 + TimerView 分支 `.transition(.opacity)` 交叉淡入；练满承诺（未中断且达 planned）时圆环闭合 + `.sensoryFeedback(.success)` + `PROMISE KEPT` 线框印章 spring 落定，分享入口延时浮出；提前结束不盖章。
5. 海报：预览支持拖拽 ±6° 双轴 `rotation3DEffect` + 8% 斜向高光 + `spring(0.45, 0.72)` 回正，`reduceMotion` 下禁用。
6. 洞察：热力图按列 0.015s 错落淡入；近 12 个月柱状图固定 Y 域后 0.45s spring 生长；均受 `AmbientMotion.isUITesting` / `reduceMotion` 守卫。
7. 本地化：新增 `PROMISE KEPT`（8 语），目录 289 条；`sync_localizations.py --check` 与 `check_localization.py` 通过；`swift build --package-path Packages/DeeplogUI` 通过。
8. 附带 UI 测试加固：`LargeTextLayoutUITests` 切回 Home 后给 Start 更宽等待窗，重试点 Start 再等 `deepmode-entry`，降低大字号走查抖动。
9. CI 真值：`1.6-motion-polish` dispatch run `48261620945` **5-job 全绿**——`test-and-build` 191s / `widget-compile` 144s / `storekit-test` 928s / `storekit-live` 915s / `screenshots` 816s；artifact `appstore-screenshots`（4.0MB）与 `widget-renders` 已产出。push 分支不触发 CI（仅 `master`/`main`），故走 `workflow_dispatch`。

## Session: 2026-12-09（1.6 合并 · 升号 · build 9 上传）

1. **合并**：`1.6-motion-polish` 快进合入 `master`（`41838ba`）；分支基点即 `615bceb`，无冲突。
2. **升号**：`project.yml:85` `"1.5"` → `"1.6"`，build 号注释补「1.6 用 9」；`scripts/asc_release.py` 默认 `ASC_VERSION=1.6` / `ASC_BUILD=9`。
3. **商店文案**：`appstore-copy-i18n.md` 新增 `## What's New — 1.6`（en / zh-Hans / zh-Hant / ja / ko / de / es-ES / es-MX / pt-BR / fr-FR；`pl` 回落英文），`appstore-copy.md` 补 1.6 英文基线。`asc_release.py selfcheck`：10 个 locale 无缺失，en What's New 425 字符。
4. **提交与推送**：`a82989b`（升号 + 文案 + 脚本默认）、`6464900`（台账漂移清理：task_plan 旧阶段段、1.4 收口勾选、findings 1.6 条目）。
5. **build 9**：`release.yml -f build_number=9` run `48282977871` ✅（ARCHIVE/EXPORT/Upload 全过）；master push CI `48282960594` 3/3 ✅。
6. **ASC 核验**：`asc-status.yml` run `48286300881` → **`build 9 | VALID | expired=False`**（上传 `2026-12-09T02:42:20-08:00`）；1.5 仍 `READY_FOR_SALE`，IAP `APPROVED`；1.6 版本页尚未创建。
7. **Apple 邮件 ITMS-90725**：build 9 SDK 前瞻警告（Xcode 26.5 / iOS 26.5），`delivery was successful`，不阻塞；2027-04 起需 iOS 27 SDK，届时换 Xcode 27 runner 重打包。已记入 findings 与 HANDOFF 坑位。
8. **剩余**：`asc-release.yml` `prepare`（建 1.6 版本页）→ `screenshots`（10 张 ASO v3）→ `submit`；真机四项待验。

## Session: 2026-12-09（1.6 ASC 提审 · API 脚本 · WAITING_FOR_REVIEW）

1. **方案**：API 脚本（`asc-release.yml`），不碰网页登录，token 消耗最低。
2. **prepare** `48287588746`：创建 1.6 版本 `7881a02b-67c7-4863-b237-2f546e84a445`，挂 build 9（`c24c8d56`）；9 语商店字段 + What's New 写入。
3. **screenshots** `48287772774`：旧截图集先清空，10 张带注释 ASO v3（1320×2868，6.9"）全部 `COMPLETE`。
4. **submit** `48288057261`：审核备注已存在 → 新建提交单 `6858a79f-78f8-4b47-ac5f-dde3f14a56a2` → 1.6 已提交审核。
5. **核验** `asc-status.yml` `48288194049`：**`1.6 | IOS | WAITING_FOR_REVIEW | AFTER_APPROVAL`**；1.5 `READY_FOR_SALE`；`build 9 | VALID`；IAP `APPROVED`。
6. **下一步**：等审核（过审自动上线）；真机四项（转场手感、浅深零白闪、长词裁切、CloudKit/StoreKit 沙盒）；`ar` RTL 另立卡。

## Session: 2026-12-12（1.6 等待审核 · 本机复核）

1. 本机复跑：`CoreTests 107/107`、`DataTests 84/84`、`DeeplogUI swift build` 通过（scratch `/tmp/deeplog-verify`）。
2. 状态：1.6 (build 9) `WAITING_FOR_REVIEW`；1.5 线上 `READY_FOR_SALE`；未做任何 ASC 操作。
3. 台账修正：HANDOFF 主干 HEAD `6464900` → `e8c21b1`。

## Session: 2026-12-12（1.7 真机前纯逻辑 Sprint）

1. 分支 `feat/1.7-prep`（`65f2e65`，master 未动）：新增 `DeeplogCore/FocusInsights.swift`
   - `focusSeries(for:)`：focus 去空白/忽略大小写聚类，输出会话数、累计小时、最近练习时间与最近非空反思。
   - `annualRings(year:)`：全年逐日小时数（含闰年），无练习日为 0，供极坐标年轮渲染。
   - `timeOfDayDepth(days:)`：四时段平均单次分钟数与 Deep Mode 兑现/中断计数，无数据 ratio = nil。
2. 单测新增 15 条；`CoreTests 122 passed / 0 failed`（本机 scratch `/tmp/deeplog-verify`）。
3. 未做 UI 接线（AnnualRingCanvas / Scrubbing / Paywall 预览），按 HANDOFF §7 C.2 留在下一步。

## Session: 2026-12-12（1.7 UI 组件预研）

1. 分支 `feat/1.7-prep`（`b789f3d`）：新增 `DeeplogUI/AnnualRingCanvas.swift`
   - `AnnualRingCanvas`：全年逐日极坐标年轮，含 25/50/75/100% 参考环；空白天保留淡刻痕；受 `reduceMotion` 控制，无 `repeatForever`。
   - `AnnualRingPoster`：640×800 分享卡（年份、年轮、总小时、活跃天数）。
2. `swift build --package-path Packages/DeeplogUI` 本机通过；未接入 App 页面，未动 1.6 基线。
