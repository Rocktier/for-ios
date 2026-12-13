# 发现与决策：RealWuhan iOS App

## 需求与约束
- **产品定位**：面向海外游客的武汉全离线 iOS 旅行伴侣，所有文章、地点、贴士与地图随包内置，不依赖运行时网络下载。
- **技术栈与基线**：SwiftUI + MapLibre（PMTiles 本地矢量底图），支持 iOS 17.0+，明暗双模式与 Dynamic Type。
- **海外用户核心场景**：无本地网络/无 Google 服务环境下的离线查路、现场打车/问路出示中文、移动支付与预约指南、多日行程编排。

## 1.0.1 修复发现（2026-12-07 晚）
- `Place.post` slug 与文章封面可 100% 关联：places.json 40/40 有 post，manifest 101/101 文章有 images，映射后 40/40 命中；因此 Places 配图无需新增任何图片字节，运行时建 `[slug: imagePath]` 索引即可（`PlaceCoverResolver`）。
- MapLibre 图钉二次点击失效的根因是 `didSelect` 后 annotation 保持 selected；`deselectAnnotation(_:animated:)` 立即清除即可，无需重建标注。
- MapLibre `imageFor` 按 `reuseIdentifier` 复用图片：不同分类必须给不同 identifier，否则先加载的分类颜色会串到后续图钉。
- 用户位置蓝点不能用 `showsUserLocation = true`（MapLibre 内部开连续定位，违反给 Apple 的「single fix」承诺）；复用 `LocationService.userLocation` 单次坐标画自定义 annotation 才合规。
- `ContentUnavailableView.search(text:)` 是 iOS 17 API；因为工程有 macOS fallback 分支，需 `#if os(iOS)` + `available` 保护，否则 swift test 在 macOS 上编译失败。
- 本机只有 CommandLineTools、无完整 Xcode，`xcodebuild build` 不可用；类型级验证只能推 CI。`xcodegen generate` 与 `swiftc -parse` 可作本地前置检查。
- MapLibre 头文件 `+annotationImageWithImage:reuseIdentifier:` 返回 `instancetype` 且无 `NS_SWIFT_NAME`，Swift 桥接为**构造器** `MLNAnnotationImage(image:reuseIdentifier:)`，不是工厂 `.annotationImage(with:reuseIdentifier:)`。该误判一度写进 `bb24844`，`887dc67` 已回正。framework 无 swiftinterface（纯 ObjC module map），命名只能按 ObjC 桥接规则推断。
- CI 日志诊断被 `.github/workflows/ci.yml` 的 `2>&1 | tee ... | tail` 管道截断；已加 `if: failure()` 的 `grep -E 'error:|warning:'` 打印步骤。GitHub Actions 日志保留期短，run 跑完后数小时内 `gh run view --log` 会返回空，诊断要当场抓。
- push 触发的 CI 配 `concurrency: cancel-in-progress: true`；连续多次 push（代码/台账/修复各自一次）会把前一次 run 全部 `cancelled`，导致始终拿不到编译结果。**收敛所有改动后一次性 push**，等待期间不要再改代码或 push。
- macOS runner 凌晨排队可达 16 分钟以上（`47870625376`），属容量问题非代码失败。

## 5.6 拒审根因（2026-12-07）
- build 21 被 Guideline 5.6 拒审，Apple 原文指向“features that appear to have been intentionally hidden during the review process”。
- 真正原因不是内容后门，而是 CI 截图用的 `-UITest*` 启动参数写进了生产代码：`-UITestTab` 切页、`-UITestMap` 直接开地图、`-UITestSkipLocationPrompt` 跳过定位弹窗、`-UITestSeedTrip` 给 Plan 页预置行程。最后一项尤其像“审查模式下才有内容”。
- 修法：全部包进 `#if DEBUG`。release 流水线用 `grep -a` 检查编译后的可执行文件，出现 `-UITest` 即失败。审核备注也直答：旧包确有调试参数，已移除，无 reviewer-only 路径。
- ASC API 能查状态但不能返回拒审理由；`reviewSubmissionItems` 只有 `state`，单实例 GET 被禁。具体理由必须来自 Resolution Center / 邮件。
- 被拒版本关联的是 build **21**，不是 12-03 台账里误记的 build 9。后续以 build 21/22 为准。

## 研究发现（2026-12-03 源码与产品对标审计）

### 现有亮点
1. **真·零网络架构**：101 篇文章、345 张 WebP 压缩图片、40 个结构化地点、6MB `wuhan-core.pmtiles` 与 Protomaps 71 层英文样式（`scripts/map/wuhan-light.json` / `wuhan-dark.json`）全量内置。
2. **编辑部视觉体系**：`DesignSystem.swift` 定义暖纸色底（`#F7F4EE`）、楚汉砖红（`#A83A28`）与长江青（`#0C6B63`），明暗对比度符合 WCAG 标准。
3. **本地化字段精准**：`PlaceDetailView.swift` 提供 `English OK` 徽章、支付标签、地铁出口、建议耗时、`lastChecked` 核验日期与中文原名 `nameZh`。
4. **实用工具基础**：`PhrasebookViewModel.swift` 已集成 `AVSpeechSynthesizer` 离线语音播报；`TripDetailView.swift` 支持多日行程管理与 Markdown/纯文本分享。

### 核心差距（对标 Wanderlog / Tripsy / Organic Maps / Culture Trip）
1. **交互链路断裂**：
   - `HomeView.swift` 的 `featuredCard` 中 `Read the guide` 使用外部 `Link` 跳 Safari，无网时失效；
   - `Bookmarks` 列表项与搜索结果中的 `Tips` 无法点击进入详情；
   - `PlaceDetailView.swift` 只有外部 Apple Maps 跳转，无法定位到内置 `WuhanOfflineMapView`，也无法在详情页一键加入行程。
2. **现场最后一米交互缺失**：
   - 缺少打车/问路全屏大字卡（Taxi Card）及一键复制中文地址功能。
   - 缺少行前/落地高焦虑场景前置引导（Alipay/WeChat 绑外卡、eSIM/VPN、博物馆预约）。
3. **信息架构与展示粗糙**：
   - `SurvivalView.swift` 垂直平铺 12 个 section，过长难找；
   - `PlacesView.swift` 卡片缺少缩略图与距离数值，且分类名直接 `capitalized` 出现 `Food-Street` 原始连字符；
   - `PlanTabView.swift` 缺少预置经典行程模板，冷启动空白页成本高。
4. **地图交互偏薄**：
   - `WuhanOfflineMapView.swift` 缺少点击图钉后的底部预览浮层（Bottom Sheet）、定位蓝点与分类筛选联动。

### 当日追加发现（2026-12-03 晚，上架准备）
1. **Protomaps 路径只能替换一次协议**：官方 `wuhan-light.json` / `wuhan-dark.json` 模板已写 `pmtiles://file://PLACEHOLDER_PMTILES_PATH`，Swift 侧若再拼 `file://` 会得到 `pmtiles://file://file:///var/...` 并导致地图空白。正确做法是只把占位符替换成 Bundle 内绝对路径。
2. **CI runner 容量会伪装成代码失败**：UI Screenshots job 报 "The job was not acquired by Runner" 时是 macOS arm64 容量问题，Build/Archive/单测仍可能全绿；处理方式是重跑，不要改代码。
3. **裸模拟器截图不适合 App Store**：按用户要求，CI 截图只作为素材；最终提交 `compose-store-screenshots.py` 合成 6 张 1320×2868 带标题、编号 callout、引线与底部说明的宣传图。
4. **Vercel 不是当前可用发布通道**：token 过期且 API 不可达；App 隐私页改在 app 仓库 `docs/` + `pages.yml` 发布到 GitHub Pages，已验证 200。`realwuhan.com/app-privacy.html` 是长期归宿，但当前 ASC URL 必须用线上可用的 Pages 地址。
5. **ASC export 硬性要求**：需要完整 AppIcon（120/152/167/180/1024）与 iPhone-only 设备族；否则出现 90713/90022/90023/90474。上传链路还要复用已有 development profile UUID，避免自动新建证书/profile。
6. **ASC 已有 build 1/2/3**：用 `scripts/asc_api.py` 查询确认；新上传必须高于 3，最终 `project.yml` 与 release 输入均为 build 9。Release run `47140969446` 已触发，结果未确认，用户要求暂停。

### 2026-12-04 发现（build 9 上传失败）
1. **`PROVISIONING_PROFILE=<uuid>` 在 CI 上不可用**：runner 是干净的 macOS 机器，`~/Library/MobileDevice/Provisioning Profiles` 为空，手工 UUID 无法被解析，Archive 直接报 `requires a provisioning profile`。本机也没有该 UUID 的 profile（本机仅有两个 Rocktier Mac App Store profile）。
2. **正确做法是自动签名**：`CODE_SIGN_STYLE=Automatic` + `CODE_SIGN_IDENTITY="Apple Distribution"` + `DEVELOPMENT_TEAM` + `-allowProvisioningUpdates`，由 ASC API key 在归档时创建/下载分发证书与 profile；export 侧 `signingStyle=automatic`。
3. **上传通道的失败模式要分开看**：签名失败在 Archive 阶段，export/upload 失败在导出阶段；先读 `gh run view <id> --log-failed` 的报错行，不要直接重跑。


| 决策 | 理由 |
|------|------|
| 将对标分析细分为 P0/P1/P2 三档写入 `docs/product-benchmark-audit.md` | 既保留完整审计依据，又方便在 `task_plan.md` 中按阶段推进 |
| P0 优先修补站内跳转与 `PlaceDetailView` 现场能力 | 改动局部可控、零网络依赖，直接解决离线断链与打车问路刚需 |
| Release 归档改用自动签名，不再指定 profile UUID | 临时 runner 没有本地 profile 库，UUID 一定命中不了；自动签名可由 ASC API key 现取证书和描述文件 |

## 遇到的问题
| 问题 | 解决方案 |
|------|---------|
| `realwuhan-app` 根目录此前仅有 `PLAN.md`，缺少 `planning-with-files` 三本台账 | 按 `planning-with-files-zh` 规范在根目录建立 `task_plan.md`、`findings.md`、`progress.md` |
| 官方 Protomaps 样式地图空白 | 只替换 `PLACEHOLDER_PMTILES_PATH` 为绝对路径，不重复拼 `file://` |
| UI Screenshots job 被 runner 容量拒绝 | 重跑 CI，不当作代码失败 |
| Vercel 无法发布隐私页 | 改 GitHub Pages，ASC URL 用 `https://rocktier.github.io/realwuhan-app/privacy.html` |
| ASC export 缺图标/设备族 | 补齐 5 个 AppIcon，`TARGETED_DEVICE_FAMILY: "1"` |
| Release archive 可能新建证书/profile | ~~指定已存在 profile UUID~~ 已证伪：临时 runner 无 profile 库，UUID 命中不了；改自动签名 |

## 资源
- 审计报告：[docs/product-benchmark-audit.md](file:///Users/danglei/Documents/vibe%20coding/RealWuhan/realwuhan-app/docs/product-benchmark-audit.md)
- 主工程路线：[PLAN.md](file:///Users/danglei/Documents/vibe%20coding/RealWuhan/realwuhan-app/PLAN.md)
- 上架文案与清单：[docs/app-store/listing.md](file:///Users/danglei/Documents/vibe%20coding/RealWuhan/realwuhan-app/docs/app-store/listing.md)

## 视觉/浏览器发现
- `docs/screenshots/home.png`：早期截图保留了顶部大图 Hero（现代码中 `HomeView.swift` 已改为精简 `brandLine` + `featuredCard` 内嵌封面图，避免了首屏连续两张大图挤占内容）。
- `docs/screenshots/places.png`：验证了暖纸底卡片与 `English OK` 徽章视觉清晰，但横向分类胶囊出现 `Food-Street` 原始命名，且开启定位排序后卡片缺少距离数值提示。

## 2026-12-08 上架流程发现
- CI 失败诊断必须独立打印 `grep -E "error:"`；`tail -N` 会截掉真正的 Swift 错误行。
- 连续 push 会因 workflow `concurrency` 互相取消，导致没有可用诊断；修完再一次性 push。
- `MLNAnnotationImage` 在 Swift 中是构造器 `init(image:reuseIdentifier:)`，不是工厂方法；`UIBezierPath` 用 `ovalIn:` 而非 `ellipseIn:`。
- Apple 上传接口可能瞬时返回 HTTP 429；不要改脚本，冷却后重跑 release workflow 即可。
- ASC 重提审核若提示已有较新构建版本，须先在版本页删除旧 build，再从「添加构建版本」选最新 build，否则会误提旧包。
- 新版审核备注必须明说 `-UITest*` 已包在 `#if DEBUG`、release 二进制有 grep 断言、无网络/账号/隐藏功能，直接回应 Guideline 5.6。

## 2026-12-08 等待审核期间的 ASC 上架前体检（只读，不改动已提交版本）
- 版本 `b100f4b6`（1.0）状态 `WAITING_FOR_REVIEW`，`releaseType = AFTER_APPROVAL`，未设最早发布日期，审核通过即自动发布。
- App 合规：中国大陆「安全评估」与「人工智能生成或合成内容」两项均为**有效**（2026-11-24 更新）；ICP 备案号未设置（App 无 ICP 需求）。
- App 隐私：隐私政策 URL `https://realwuhan.com/privacy-policy.html`（200），数据类型声明为**未从此 App 中收集数据**，与 5.6 备注口径一致。
- 价格与销售范围：174 个国家或地区可用，1 个未供应；税务类别为 App Store 软件。
- 截屏：「带灵动岛的 iPhone」槽位已有 5 张（mas-1..5.png）；iPhone Duo 与 iPad 槽位为空（可上架，非必需）。
- 所有 ASC 引用外链（隐私政策、support、marketing、GitHub Pages 隐私页）均返回 200。
- 地图截图复核：CI 产物 `places-map-light.png` 显示英文地名（Wuchang / Hongshan / Qingshan）+ 中文双行标注、分类彩色图钉、attribution 按钮可见，浅色模式无黑顶。
