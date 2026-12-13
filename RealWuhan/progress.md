# 进度日志：RealWuhan iOS App

## 会话：2026-12-07

### 阶段：1.0.1 体验与缺陷修复（按 docs/handoff-1.0.1-ux-fixes.md 执行）
- **状态：** 5 个任务全部编码完成，本地 `swiftc -parse` 全通过；本机无完整 Xcode（仅 CommandLineTools），`xcodegen generate` 成功，类型级编译留 CI 验证。未升 build 号（1.0 仍用已 VALID 的 build 22，本迭代属 1.0.1，暂不上传）。
- **修改的文件：**
  - `WuhanOfflineMapView.swift`：① `didSelect` 立即 `deselectAnnotation` 修复同一图钉二次点击失效；② 用 `LocationService.userLocation` 单次定位画白描边蓝点（不开 `showsUserLocation`，守住审核承诺）；③ `imageFor` 按分类着色（landmark/museum/temple/historic 砖红、food/market 琥珀、其余长江青），category 做 reuseIdentifier 防串色；④ 新增 `userLocation` / `recenterRequest` 参数。
  - `PlacesView.swift`：地图右下角 44pt「回到我的位置」浮层按钮，有坐标则 bump recenterRequest 居中，无坐标则 `requestOneShotFix()`；列表卡片顶部 120pt 随包封面图（有命中才显示）。
  - `SurvivalView.swift`：跨模块搜索。搜索时隐藏宫格与全部分区，改为按模块分组的命中结果（Metro/Phrases/Internet/Food/Emergency/Weather/Culture/Tips），无结果用 `ContentUnavailableView.search`；新增 `jumpToAnchor` 绑定供 Onboarding 导流；配套 4 个详情视图。
  - `OnboardingChecklistView.swift`：前两条清单改可点击按钮 + chevron，点击写 `hasSeenChecklist` 并回调 anchor 后 dismiss。
  - `ContentView.swift`：接 Onboarding 回调，切到 Survival tab 并传 anchor；`SurvivalView(jumpToAnchor:)`。
  - `PlaceDetailView.swift`：Copy name → Copy address，复制 `中文名\n地址`（与 TaxiCardView 一致）；顶部 180pt 随包封面图。
  - 新增 `Supporting/PlaceCoverResolver.swift`：按 `place.post` slug → 文章首图 path 建立映射，40/40 地点命中，零新增图片字节。
- **验证数据：** places.json 40 个地点全部有 `post`，content-manifest.json 101 篇文章全部有 images，匹配 40/40。
- **红线复核：** `grep UITest Sources/` 6 处全部在 `#if DEBUG` 内，未新增裸测试分支；无新增网络请求；`xcodegen generate` 通过。
- **待办：** CI Build & Test + UI Screenshots 全绿；如类型错误按 CI 日志修。
- **CI 排错（2026-12-07 深夜）：** 首次 CI `47856691107` 与重跑 `47861406267` 均失败，失败文件锁定 `SurvivalView.swift` 与 `WuhanOfflineMapView.swift`（4 failures，exit 65），但 ci.yml 的 `tail` 管道吞掉编译器诊断；已给 ci.yml 加失败时 `grep error` 打印步骤（`6c054c1`）。已修两处疑似错误：① metro subtitle 强制解包改 `$0`；② MapLibre `MLNAnnotationImage` 用 ObjC 工厂 `annotationImage(with:reuseIdentifier:)` 而非构造器（`bb24844`）。当前 CI `47868137019` 排队中，等结果。本地无 iOS SDK，无法离线 typecheck。
- **CI 排错续（2026-12-08 凌晨，用户叫停）：** 多次 push 触发并发互相取消，`47868137019`/`47868265308` 均 `cancelled`；`47870625376` 排队 16 分钟未完成，用户指示「不盯 CI，明天再看」。关键修正：复查 `Frameworks/MapLibre.xcframework/.../Headers/MLNAnnotationImage.h`，`+annotationImageWithImage:reuseIdentifier:` 返回 `instancetype` 且无 `NS_SWIFT_NAME`，按 Swift 导入规则应桥接为构造器 `MLNAnnotationImage(image:reuseIdentifier:)`（Mapbox MGL 同类 API 即此写法）；故 `bb24844` 改为工厂调用 `.annotationImage(with:reuseIdentifier:)` 是错误判断，本地已改回构造器写法并 commit 到 `e5b9191` 之后（**仅本地，未推送**）。已逐字段核对 `SurvivalView.swift` 跨模块搜索的全部模型字段、helper 与 detail 方法签名，均匹配，未发现新的确定类型错误。
- **明天第一步：** 一次性 push 本地 commit（避免多次 push 并发取消），等 CI 失败时的 `grep error` 打印拿到确切 `.swift:行:列: error:` 诊断，再按行修 `SurvivalView.swift` / `WuhanOfflineMapView.swift`。CI 等待期间不要再改代码或 push。
- **CI 结果已出（2026-12-08 10:43，run `47870625376` failure）：** 错误打印步骤生效，拿到确切诊断。**全部 5 条错误都在 `WuhanOfflineMapView.swift`，`SurvivalView.swift` 零错误**（此前对跨模块搜索的怀疑是多余的）：① `194:43` / `201:39` `MLNAnnotationImage has no member 'annotationImage'`（`887dc67` 已改回构造器）；② `223:45` / `225:45` `cannot find 'Palette' in scope`（`Palette` 是 `DesignSystem` 嵌套枚举，本地改为 `DesignSystem.Palette`）；③ `234:17` `no exact matches in call to initializer`（`UIBezierPath(ellipseIn:)` 无效，改为 `ovalIn:`，两处）。本地 `swiftc -parse` 通过，提交 `d0bc768`。台账与 handoff 已在 `3fac5c7` 同步。下一步：一次性 push 这 3 个未推送 commit（`887dc67`/`3fac5c7`/`d0bc768`），重跑 CI 验证。

### 阶段：Guideline 5.6 拒审修复（build 21 → 22）
- **状态：** 代码与上传已完成；build 22 已 `VALID`；等 ASC web 端重提审核（API 无法直接重提）。
- **拒审原因：** Guideline 5.6 Developer Code of Conduct —— “features appear to have been intentionally hidden during the review process”。
- **根因：** 生产代码里保留了 CI 截图用的 `-UITest*` 启动参数分支；`-UITestSeedTrip` 会让 Plan 页预置行程，`-UITestTab` / `-UITestMap` / `-UITestSkipLocationPrompt` 也会改变界面行为。Release 包没有编译隔离，构成“特殊启动方式才出现的功能”。
- **执行的操作：**
  1. 用 ASC API 确认：版本 `1.0` 为 `REJECTED`，review submission `cc502d96-c57e-4b5d-ba0e-df3a4c570133` 为 `UNRESOLVED_ISSUES`，关联 build **21**（`7ed4062c-9653-467e-ba36-f4e9ea68198d`），不是此前台账误记的 build 9。
  2. commit `0601ece`：把 `ContentView.swift`、`TripViewModel.swift`、`PlacesView.swift` 中所有 `-UITest*` 分支包进 `#if DEBUG`；Release 二进制不再包含任何测试钩子。CI 截图 job 用 Debug 配置，仍能继续截图。
  3. `.github/workflows/release.yml` 新增 “Assert no debug hooks in release binary”：`grep -a` 检查编译后可执行文件，出现 `-UITest` 即失败。CI run `47846744261` 该步骤已通过。
  4. `docs/app-review-notes.md` 重写 5.6 答复：明确说明旧 build 的错误、已移除全部调试钩子、发布流水线有二进制断言、无 reviewer-only 路径；测试路径改为“正常启动，无需参数”。
  5. `project.yml` 升 build 22；用 CI release run `47846744261` 上传，日志显示 `Uploaded RealWuhan` / `** EXPORT SUCCEEDED **`。ASC API 已见 build 22（`f4dc23f7-a7b5-4b9c-8cb2-d695e0d1b5cb`），复核时状态 `VALID`，uploaded `2026-12-07T07:01:47-08:00`。
  6. 本地 `swiftc -parse` 三份 Swift 通过；`ruby -ryaml` 校验 release.yml 通过。
- **创建/修改的文件：** `Sources/RealWuhan/Views/ContentView.swift`、`Sources/RealWuhan/ViewModels/TripViewModel.swift`、`Sources/RealWuhan/Views/PlacesView.swift`、`.github/workflows/release.yml`、`docs/app-review-notes.md`、`project.yml`。
- **验证：** Release run `47846744261` success；CI run `47846690141` 排队中（非阻塞，Release 已独立编译成功）。ASC build 22 已 `VALID`。
- **下一步：** build 22 已 `VALID`，把 1.0 版本的 build 选为 22，更新审核备注为 `docs/app-review-notes.md` 的新文本，用 ASC web 的 “Update Review” / “Resubmit to App Review” 重提。旧 submission 处于 `UNRESOLVED_ISSUES`，API 无法直接重提。若有空，可同时上传 6.9" 标注截图。
- **二次审查补充（2026-12-07 23:22）：** 复查 P0/P1/P2 落地代码与 5.6 修复后，识别出地图蓝点定位与重复点击图钉 bug、`SurvivalView` 搜索仅过滤底部 Tips、Onboarding 静态不可跳转、Places 缺封面图及 Copy 语义分裂等问题，已生成详细交接文档 `docs/handoff-1.0.1-ux-fixes.md` 供下一轮执行。

## 会话：2026-12-04

### 阶段：修复 Release 签名与图标，build 21 已提交审核
- **状态：** complete
- **执行的操作：**
  1. 查 build 11（`47158171470`）：队列中被取消，重跑后 Archive 报 `conflicting provisioning settings`；根因是账号证书名额已满，临时 runner 无法新建开发证书。
  2. 用户批准后导出本机 `Apple Distribution: Lei Dang (7384875SK5)`（有效期到 2027-11-06）为随机密码加密的 .p12，写入仓库 secrets `ASC_CERT_P12` / `ASC_CERT_PASSWORD`；`release.yml` 新增临时 keychain 导入步骤。
  3. 逐个排除签名路径：自动签名要开发证书（名额满）→ 失败；手动签名无 profile → 失败；ad-hoc 被 iOS 26.5 SDK 拒绝；**无签名 archive 不生成 `Assets.car`**，导致 ASC 90022/90713 缺图标。
  4. 最终方案：`xcodebuild build`（不带签名，已验证会产出 `Assets.car` 与 `AppIcon60x60@2x.png`）→ 手工组装 `.xcarchive`（Info.plist 写 `ApplicationProperties`）→ `-exportArchive` 自动签名并上传。
  5. 同时修 `TARGETED_DEVICE_FAMILY` 只在项目级不生效的问题：在 target settings 显式钉 `1`，iPad 152 图标与方向报错消失。
  6. build 21 上传成功（ASC id `7ed4062c-9653-467e-ba36-f4e9ea68198d`，`VALID`），已挂到 1.0 版本；补写审核备注 1818 字符；把描述里的 “downloadable map” 改成 “map bundled inside the app”。
  7. 提交审核：新 API 创建 submission 触发 concurrency 上限（5 个旧草稿）；按 Apple 流程在旧被拒 submission 上 `resolved: true` → `submitted: true`，状态 `WAITING_FOR_REVIEW`（2026-12-04 02:55Z）。
  8. 修 `scripts/asc_api.py`：base 已含 `/v1`，再传 `/v1/...` 会让单资源与 POST 端点 404。
- **创建/修改的文件：** `.github/workflows/release.yml`、`project.yml`、`scripts/asc_api.py`、`progress.md`、`task_plan.md`、`findings.md`
- **未决：** Apple 审核结果；旧截图（1206×2622）未换成 6 张标注图。

### 阶段：6.9" 标注截图准备（2026-12-04）
- **状态：** blocked（等审核结束解锁 ASC）
- **执行的操作：**
  1. 核对 6 张标注图均为 1320×2868，复制到 `docs/app-store/shots-6.9/` 并加 README。
  2. 新增 `scripts/upload_screenshots.py`：按 `APP_IPHONE_67` 建截图集、逐张走 uploadOperations、`uploaded:true`，可选 `--delete-old` 删除旧 6.1" 集；重复运行会跳过已传文件。
  3. 实测流程走到 `POST /appScreenshotSets` 被拒：`Can't Create Screenshot Set while In Review`。版本 `WAITING_FOR_REVIEW` 期间 ASC 锁定截图。
- **未决：** 用户选择等审核结果再换图；到时一条命令即可：`python3 scripts/upload_screenshots.py --dir docs/app-store/shots-6.9 --version 1.0 --delete-old`。


### 阶段：接手 Google 分析结论与修复 build 9 上传失败
- **状态：** in_progress
- **执行的操作：**
  1. 读取 Google/Antigravity 在 2026-12-03 23:21—23:27 产出的产品对标分析（对话 `0c4e8205-2f0b-41a8-8cce-798f6b81fe95`，结论与 `docs/product-benchmark-audit.md` 一致）：亮点是真离线架构、编辑部视觉、本地化字段；差距是站内跳转断链、缺打车大字卡/复制中文地址、Survival 过载、Places 分类与距离粗糙、地图无底部浮层、Plan 无模板。
  2. 查 release run `47140969446`（build 9）：`failure`，Archive 阶段报 `"RealWuhan" requires a provisioning profile. Select a provisioning profile in the Signing & Capabilities editor.` 根因是 runner 上空无 profile，手工指定的 UUID `916648bf-7e7b-4a8f-98ab-650834663bbf` 在临时机器上不存在，`PROVISIONING_PROFILE=<uuid>` 无法命中。
  3. 修复：`release.yml` 改为 `CODE_SIGN_STYLE=Automatic` + `CODE_SIGN_IDENTITY="Apple Distribution"` + `DEVELOPMENT_TEAM=7384875SK5`，由 `-allowProvisioningUpdates` 用 ASC API key 自动取证书与描述文件；exportOptions 加 `signingStyle=automatic`。`project.yml` 升 build 10。
  4. commit `4d4b602` 已推 main，触发 release run `47154509672`（build 10），等待结果。
- **创建/修改的文件：** `.github/workflows/release.yml`、`project.yml`、`progress.md`、`task_plan.md`、`findings.md`
- **未决：** build 10 是否能自动创建/命中 App Store 分发证书；若报证书数量上限，改走预置 p12 secret 方案。

### 阶段：P0 核心闭环与现场交互（2026-12-04）
- **状态：** in_progress（代码完成，等 CI）
- **执行的操作：**
  1. `HomeView`：`featuredCard` 外包 `NavigationLink` 到 `ArticleDetailView`；卡片底部外链 `Link` 改为不可点的 “Read the story ›”；收藏行按类型解析后跳文章/地点/贴士详情；搜索 Tips 改为 `TipDetailView` sheet。
  2. 新增 `TipDetailView`（贴士全文 + 收藏）、`TaxiCardView`（黑底全屏中文大字、中文语音、复制）、`AddToTripSheet`（按行程与日期添加）、`PlaceOnOfflineMapView`（单点离线地图，地图新增 `focus` 参数）。
  3. `PlaceDetailView`：新增 “Show to driver” 主按钮 + Copy name / Add to Trip / Offline map 三个次级按钮，复制带触觉反馈与 1.6s 状态回显。
  4. 新增 `PlaceCategory` 映射，`PlacesView` 分类 chips、地点卡片、搜索与详情统一显示 `Food Streets` 这类可读标签；`BookmarksListView` 行也可跳转。
- **创建/修改的文件：** `HomeView.swift`、`PlaceDetailView.swift`、`BookmarksListView.swift`、`PlacesView.swift`、`WuhanOfflineMapView.swift`、`FavoritesViewModel.swift`、`TipDetailView.swift`、`TaxiCardView.swift`、`AddToTripSheet.swift`、`PlaceCategory.swift`
- **结果：** CI run `47157566449`（commit `17ab79a`）的 Build & Test 与 Build (Release + IPA) 均通过；UI Screenshots 仍在排队。

### 会话收尾（2026-12-04 01:20）
- 用户要求明天再看 CI。build 11 `47158171470` 已排队；本地最后一条 commit `573191b` 未推送，明天直接看远端状态即可。
- 明天第一步见 `task_plan.md` 的「下一步」。

### 阶段：P1 场景入口与行程模板（2026-12-04）
- **状态：** in_progress（等 CI 编译）
- **执行的操作：**
  1. `SurvivalView` 顶部加 2×2 场景宫格（Arrival & SIM / Pay & Money / Metro & Taxi / Emergency & SOS），用 `ScrollViewReader` 跳到对应区块，区块加 `.id()` 锚点。
  2. 新增 `TripTemplate`（`Classic Wuhan · 3 Days`、`48-Hour Layover`），`TripViewModel.createTrip(from:)` 按今天起生成多日行程；`PlanTabView` 在空状态与列表顶部展示模板卡片。
  3. 新增 `TripTemplateTests`，校验模板结构、id 唯一、地点不重复。
- **结果：** CI run `47258537202`（`d7a6759`）Build & Test、Build (Release + IPA) 均通过；UI Screenshots 仍在跑。P1-2 地图图钉浮层未做。

### 阶段：P1-2 与 P2 全量（2026-12-04）
- **状态：** in_progress（等 CI）
- **执行的操作：**
  1. P1-2：地图点图钉改为弹 `PlacePreviewSheet` 底部浮层（名称、中文名、地址、营业时间、Open details），不再直接压栈；蓝点定位未做。
  2. P2-1：`ArticleDetailView` 按 `place.post == article.slug` 在文末列出 “Places in this story”，可进地点详情。
  3. P2-2：新增 `OnboardingChecklistView`（绑外卡 / 数据与 VPN / 离线无需下载），`ContentView` 首次启动弹出，`-UITestTab` 下不弹，写 `hasSeenArrivalChecklist`。
  4. P2-3：新增 `UnitFormatter`，距离按 `Locale.measurementSystem` 走 km/mi，天气温度区间按 locale 调换 °C/°F 顺序；`PlacesView` 与 `WeatherGuideView` 接入。
  5. 新增 `UnitFormatterTests`（公制/英制距离、温度区间、异常文本回退）。
- **结果：** CI run `47283978340`（`dd29ba2`）三个 job 全绿；首轮曾因首次启动检查清单挡住 UI 测试（Stories 断言失败），改为任何 `-UITest*` 启动参数都不弹。地图当前位置蓝点仍未做。

## 会话：2026-12-03

### 当日工程执行记录（15:40-23:38，按时间）
- **状态：** 主体工作已完成；Release run `47140969446` 已触发但结果未确认，用户要求暂停后台轮询，停在此处。
- **用户约束：** 不做 Xcode，全部走 CI；ASC 已注册过；上传前先按台账核对；截图不要裸 App 截图，要做带标注/注释的主流说明类宣传图；今天到此暂停，不继续上传或重跑 CI。
- **执行的操作：**
  1. 15:40 收口官方 Protomaps 样式 CI：run `46912652777`（commit `d7370c0`）Build Release+IPA 与 Build & Test 通过，UI Screenshots 因 macOS arm64 runner 容量失败（"job was not acquired by Runner"），非代码问题；IPA artifact `15624256934` 落地为 `~/Downloads/RealWuhan-1.0-8.ipa`（1.0 / build 8 / app.realwuhan.offline，27MB）。核验 bundle 内 `map/wuhan-light.json`、`wuhan-dark.json` 各 71 层，glyphs/sprite 均走本地 `asset://map/...`，11 层使用 `name:en`，ODbL attribution 按钮恢复。
  2. 16:06 commit `5b866f3`：修复 PMTiles 路径重复拼接。官方模板已含 `pmtiles://file://PLACEHOLDER`，Swift 侧原来又补 `file://`，拼成 `pmtiles://file://file:///var/...`，导致地图空白；改为只替换绝对路径。CI run `47063553177` 全绿，浅色/深色英文标注截图确认道路、长江、街区、Jiang'an / Jianghan / Wuhan / Wuchang / Qingshan / Hongshan / G107 与本地名双行标注全部渲染，© OpenStreetMap 可见。产物 `~/Downloads/RealWuhan-map-light-en.png`、`~/Downloads/RealWuhan-map-dark-en.png`。
  3. 22:19 commit `3a1afc7`：补齐上传前工程链路。CI 截图统一 Pro Max 1320×2868（6.9"），新增 `-UITestMap` 与 `-UITestSeedTrip`，截图目标扩为 `home / stories / places / places-map / survival / plan`；`TripViewModel` 注入预置行程让 Plan 页非空；新增 `scripts/compose-store-screenshots.py`（Pillow 合成标题、编号 callout、引线、底部说明）生成 6 张带标注宣传图 `~/Downloads/RealWuhan-AppStore-Screenshots/01-home.png` … `06-plan.png`；新增 `scripts/asc_api.py`（ASC API JWT 查询 builds）；新增 `.github/workflows/release.yml`（CI archive/export/upload 到 ASC）；`project.yml` 升 build 9；更新 `docs/app-store/listing.md`。
  4. 22:31-22:56 commits `c7f2263` / `697d716` / `6503c69`：Vercel token 过期且 API 不可达，改走 GitHub Pages 发布 App 隐私页。新增 `docs/privacy.html`、`docs/index.html`、`.github/workflows/pages.yml`；Listing 的 Privacy URL 改成线上可访问的 `https://rocktier.github.io/realwuhan-app/privacy.html`，已验证 200。明确 `/privacy-policy.html` 是网站隐私政策，不能用于 App。
  5. 22:56 commit `65926fe`：微调宣传图 payment callout，使其与卡片徽章对齐。
  6. 23:07 commit `283abce`：修复 ASC export 90713/90022/90023/90474。重写 `AppIcon.appiconset/Contents.json`，生成 `icon-120/152/167/180/1024.png`；`project.yml` 设置 `TARGETED_DEVICE_FAMILY: "1"`，限定 iPhone、移除 iPad 方向要求。
  7. 23:21-23:38 commit `547742c`：按台账核对 ASC，确认 App ID `6835152760`、team `7384875SK5`、Key `72YZB3ALG2`、已有 build 1/2/3；对 `release.yml` 改为复用已有 development provisioning profile UUID `916648bf-7e7b-4a8f-98ab-650834663bbf`，避免自动新建证书。触发 release run `47140969446`（build 9），随后用户叫停后台轮询，结果留待下次先查。
  8. 23:21-23:38 同步完成只读产品对标审计：审查 `PLAN.md`、`README.md`、`REALWUHAN_MVP_REQUIREMENTS.md`、`docs/app-store/listing.md` 与核心 SwiftUI 源码/截图，产出 `docs/product-benchmark-audit.md`，并建立 `task_plan.md`、`findings.md`、`progress.md` 三本台账，更新 `PLAN.md`。
- **创建/修改的文件：** `Sources/RealWuhan/Views/WuhanOfflineMapView.swift`、`Sources/RealWuhan/ViewModels/TripViewModel.swift`、`.github/workflows/ci.yml`、`.github/workflows/release.yml`、`.github/workflows/pages.yml`、`project.yml`、`scripts/asc_api.py`、`scripts/compose-store-screenshots.py`、`docs/app-store/listing.md`、`docs/privacy.html`、`docs/index.html`、`RealWuhan/Assets.xcassets/AppIcon.appiconset/*`、`docs/product-benchmark-audit.md`、`PLAN.md`、`task_plan.md`、`findings.md`、`progress.md`。
- **关键交付：** build 8 IPA、浅/深色英文标注地图截图、6 张带标注 App Store 宣传图、线上隐私页、CI release 上传链路、ASC API 查询脚本、产品对标审计与三本台账。
- **未决：** `47140969446` 的 build 9 是否成功上传 ASC；如失败，先看日志中的签名/profile/export 报错，不要重启旧轮询。上传成功后才填 `docs/app-review-notes.md` 并提交审核。

### 阶段 1 & 2：App Store 头部产品对标审计与台账建立
- **状态：** complete
- **开始时间：** 2026-12-03 23:21
- **执行的操作：**
  - 读取 `PLAN.md`、`README.md`、`REALWUHAN_MVP_REQUIREMENTS.md`、`docs/app-store/listing.md`。
  - 审查核心 SwiftUI 源码：`ContentView.swift`、`DesignSystem.swift`、`HomeView.swift`、`PlacesView.swift`、`PlaceDetailView.swift`、`SurvivalView.swift`、`PlanTabView.swift`、`TripDetailView.swift`、`ArticleListView.swift`、`ArticleDetailView.swift`、`WuhanOfflineMapView.swift`、`PhrasebookViewModel.swift`。
  - 核查渲染截图：`docs/screenshots/home.png`、`docs/screenshots/places.png`。
  - 完成对标 App Store 最优旅行产品（Wanderlog / Tripsy / Organic Maps / Culture Trip / Rick Steves）的 UI/UX 与海外用户习惯分析，拆解 P0/P1/P2 优化路线。
  - 按 `planning-with-files-zh` 规范建立项目级三本台账（`task_plan.md`、`findings.md`、`progress.md`）。
- **创建/修改的文件：**
  - 创建：`docs/product-benchmark-audit.md`
  - 更新：`PLAN.md`
  - 创建：`task_plan.md`
  - 创建：`findings.md`
  - 创建：`progress.md`

### 阶段 3：P0 核心闭环与现场交互补齐
- **状态：** pending
- **执行的操作：**
  - 待开始（等待 Build 8 上传确认或用户指令启动 P0 改造）。

## 测试结果
| 测试 | 输入 | 预期结果 | 实际结果 | 状态 |
|------|------|---------|---------|------|
| CI 官方 Protomaps 样式 | run `46912652777` / `d7370c0` | IPA、单测、截图全绿 | IPA 与单测绿；UI Screenshots 因 runner 容量失败，非代码 | 部分通过 |
| PMTiles 路径修复 | run `47063553177` / `5b866f3` | 地图浅/深色英文标注可见 | 三个 job 全绿，截图确认英文与本地名双行标注、attribution 可见 | 通过 |
| App Store 宣传图合成 | CI 1320×2868 截图 + `compose-store-screenshots.py` | 6 张带标题/callout 的说明图 | 输出 `01-home.png` … `06-plan.png` | 通过 |
| GitHub Pages 隐私页 | `/privacy.html` | ASC 可访问 | 线上 200；Listing 已改该 URL | 通过 |
| Release 上传 | run `47140969446` / build 9 | build 9 出现在 ASC | 已触发，用户叫停轮询，结果待确认 | 未完成 |
| 本次为只读架构审计与台账建立 | - | 未修改 Swift 源码 | 仅新增/更新 Markdown 台账文件 | 通过 |

## 错误日志
| 时间戳 | 错误 | 尝试次数 | 解决方案 |
|--------|------|---------|---------|
| 12-03 15:40 | UI Screenshots job "The job was not acquired by Runner" | 1 | 判定为 macOS arm64 容量问题，重跑；不是代码错误 |
| 12-03 16:06 | 地图空白：`pmtiles://file://file:///var/...` | 2 | 模板已含 `file://`，Swift 只替换绝对路径，不再重复拼前缀 |
| 12-03 22:30 | Vercel token 过期且 API 不可达 | 1 | 改走仓库 GitHub Pages，`docs/privacy.html` 已 200 |
| 12-03 23:07 | ASC export 90713 / 90022 / 90023 / 90474 | 2 | 补齐 AppIcon 5 个尺寸、`TARGETED_DEVICE_FAMILY: "1"` 限定 iPhone |
| 12-03 23:38 | Archive 阶段自动新建证书/profile 风险 | 1 | `release.yml` 复用已存在 profile UUID，不再让 `-allowProvisioningUpdates` 扩容 |
| - | 无 | - | - |

### 阶段 4：1.0.1 修复上线与 5.6 拒审重提（2026-12-08 完成）
- **状态：** done（等待 Apple 审核结果）
- **执行的操作：**
  - 一次性 push `e5b9191..db5794c`，CI run `47973819634` 三个 job 全绿。
  - Release 触发 build 23；首次上传遭 Apple 429，冷却 90 秒后重跑成功；build 23 在 ASC 转 VALID。
  - ASC Web 更新审核备注为 `docs/app-review-notes.md` 新版、删除旧 build 21、挂 build 23，点「更新审核」→「重新提交至 App 审核」。
  - 提交 `cc502d96-c57e-4b5d-ba0e-df3a4c570133` 状态 `WAITING_FOR_REVIEW`。

## 测试结果新增
| 测试 | 输入 | 预期 | 实际 | 状态 |
|------|------|------|------|------|
| 1.0.1 CI 全绿 | run `47973819634` / `db5794c` | 三 job 全过 | Build+IPA / UI Screenshots / Build&Test 全 success | 通过 |
| Release build 23 上传 | run `47984080640` | ASC 出现 build 23 | 首跑 429 失败，重跑 Upload succeeded，build 23 VALID | 通过（重试后） |
| 5.6 拒审重提 | ASC web build 23 + 新备注 | 提交转等待审核 | `WAITING_FOR_REVIEW`，项目显示 1.0 (23) | 通过 |

## 错误日志新增
| 时间戳 | 错误 | 尝试次数 | 解决方案 |
|--------|------|---------|---------|
| 12-08 12:10 | ASC 上传 HTTP 429（Failed to upload part number 1） | 2 | 冷却后重跑 release workflow，上传成功 |
| 12-08 12:20 | 点「更新审核」提示存在较新构建版本 | 1 | 删除版本页旧 build 21，添加 build 23 后重提 |

### 阶段 5：等待审核期间的 ASC 只读体检（2026-12-08）
- **状态：** done（只读检查，未改动任何已提交字段）
- **执行的操作：**
  - 版本状态、App 合规、App 隐私、价格与销售范围、截屏槽位、全部外链 200 校验。
  - 复核 CI 截图产物：地图英文标注、分类图钉、浅色主题正常。
- **结论：** 无阻塞项，等待 Apple 审核。

## 五问重启检查
| 问题 | 答案 |
|------|------|
| 我在哪里？ | 阶段 4 完成：build 23 已重提审核，状态 WAITING_FOR_REVIEW；等待 Apple 结果 |
| 我要去哪里？ | 下次查 ASC 审核结果；若通过则做 iPhone SE 离线走查与 MVP 需求核对；若再拒则按新回复处理 |
| 目标是什么？ | 将 RealWuhan 打造为无网零摩擦的武汉随身现场工具并完成 App Store 上架 |
| 我学到了什么？ | 1.0.1 编译错误靠一次性 push + CI grep 才拿到诊断；ASC 上传可能瞬时 429，重跑即可；重提新版必须先删旧 build 再挂新 build |
| 我做了什么？ | 修完 1.0.1 编译错误、CI 全绿、release build 23 上传、ASC 备注更新/换 build/重提审核；浏览器任务已 finish |
