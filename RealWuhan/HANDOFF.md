# HANDOFF · RealWuhan

> **角色与用法**：规划 Agent 与执行 Agent 之间的现役接口。只保留当前基线、下一棒指令、硬约束与资源；历史细节在 `PLAN.md`、git 历史与 ASC Resolution Center。
> **更新于**：2026-12-11（build 24 已上传、ASC 处理中；1.0 仍 `REJECTED`；**当前处于 HOLD，禁止重提**）

---

## 1. Live Baseline（现役基线）

| 维度 | 当前事实 |
|---|---|
| 产品 | `RealWuhan`：武汉全离线旅行指南（文章 / 地点 / 生存技巧 / 行程 / 离线地图），无账号、无 IAP、无网络请求 |
| 仓库 | `/Users/danglei/Documents/vibe coding/iOS/realwuhan-app`（2026-12-11 由 `RealWuhan/` 移入）；`origin` = `Rocktier/realwuhan-app`，`main` |
| Bundle / ASC | `app.realwuhan.offline`；ASC App ID `6835152760`；Team `7384875SK5` |
| 1.0 状态 | **`REJECTED`**（Guideline 5.6）；提交单 `cc502d96-c57e-4b5d-ba0e-df3a4c570133` `UNRESOLVED_ISSUES` |
| Builds | build 23 `18e1dd06` `VALID`；**build 24 `VALID`**（release run `48813448761`，上传 2026-12-11 07:31 PT；仅记录，未挂包） |
| 审核沟通 | Resolution Center 已回复（2026-12-11，消息 9）；App Review Notes 已更新（3938/4000 字符） |
| 代码修复 | `b2c444d`：MapLibre logo 不再隐藏 + 5.6 专项审核说明 + 文档路径修正 |
| CI | `main` push CI 正常；release 内置断言：release 二进制不得包含 `-UITest` 字符串 |

### 当前指令：HOLD

**不要挂包、不要重新提交、不要新增 ASC 沟通。** 用户将把三款应用（Deeplog / Longown / RealWuhan）交给 Gemini 做整体复盘，待结论回来后再决定改什么、何时重提。build 24 只作为已就绪候选，可先核验 `VALID`。

---

## 2. 拒审历史与根因（Guideline 5.6）

Apple 在 2025-11-17、11-23、12-01、12-07、12-11 多次给出同一模板：

> "We've identified a pattern of unusual behavior with the app that is commonly associated with fraudulent activity. Specifically, the app contains features that appear to have been intentionally hidden during the review process."

- 从未指明具体页面或操作；开发者多次回复请求细节/电话，Apple 未给具体项。
- 全代码审计结论：唯一被隐藏的 UI 元素是 `WuhanOfflineMapView` 的 **MapLibre logo**（`logoView.isHidden = true`），已在 `b2c444d` 改为可见，ODbL 要求的 OSM attribution 保留。
- 无 reviewer/environment 检测、无 receipt 判断、无远程开关、无解锁码；`-UITest*` 全部在 `#if DEBUG` 内，release 流水线断言二进制无该字符串。
- 当前残余风险：修复点只是「唯一可指认的隐藏元素」，Apple 的具体触发点仍未知；重提后仍可能重复 5.6，届时需考虑申诉（App Review Board）或电话沟通。

---

## 3. 下一棒待办（按优先级）

1. **等 Gemini 三应用复盘**：拿到结论后再动代码/商店素材，避免边改边被打回。
2. **核验 build 24**：`VALID` 后只记录，不挂包。
3. **真机验收（iPhone SE / 最新 iOS）**：离线走完 5 个 Tab；确认 PMTiles 底图从扁平 bundle 路径渲染；地图 logo 与 OSM attribution 可见；位置权限拒绝后 Places 仍可用。
4. **MVP 对照**：逐条核对 `REALWUHAN_MVP_REQUIREMENTS.md`。
5. **截图**：当前 6.9" 带注释套图可保留；若 Gemini 建议调整卖点，再用 `scripts/upload_screenshots.py` 替换。
6. **重提（等用户明确指令）**：确认 Notes 已是最新 → 版本挂 build 24（或新 build）→ `重新提交至 App 审核`。若代码再改，build 号递增。

---

## 3.5 行业最高标准升级规划（代码 × UI × 独特壁垒，待 HOLD 解除 / 5.6 过审后分步落地）

> **真机到货前置（iPhone SE 2，预计后天到）**：全离线飞行模式走完 5 个 Tab，重点检查 4.7 寸小屏（`375×667pt`）下 `Places` 密集卡片是否溢出或截断，并录制完整操作视频备用于 5.6 申诉或复审。

1. **代码架构升级（看齐 Deeplog / Longown 工程标准）**
   - **SwiftPM 模块化拆分**：抽离 `RealWuhanCore`（纯 Swift：JSON 解码、搜索排序、汇率/单位换算、行程推导），声明 `.macOS(.v14)` 实现无 Xcode 本机秒级 `swift run CoreTests` 验证。
   - **统一缓存与生命周期管理**：合并分散在 8 个 ViewModel 的 JSON 解码，引入统一 `ContentStore` 预加载与内存告警清理。
   - **UI 截图自动化回归**：将 `Tests/RealWuhanUITests/SmokeTests.swift` 扩展为多 Tab + 大字号 + 深浅色截图走查（同步校验 MapLibre logo 可见性）。

2. **UI 视觉降噪与呼吸感重塑（一线独立旅行指南质感）**
   - **卡片信息减法**：`Places` 卡片目前同时堆叠标题、星标、绿标、长地址、营业时间、3 个支付胶囊与 Tips（7 项信息过载），需精简为「标题 + 1 个核心标签 + 1 句地道亮点 + 收藏」，把地址、营业时间与支付细节折叠进详情页。
   - **Tab 瘦身考量**：评估将 5 个 Tab（`Home`/`Stories`/`Places`/`Survival`/`Plan`）整合为更清晰的 4 个入口，减少“网页目录套壳”感。

3. **产品独特亮点与壁垒挖掘（超越攻略网页）**
   - **随身「离线救急锦囊」+ 本地中文语音播报**：将 `TaxiCardView`（超大中英文对照司机卡）、点餐/砍价短语与汇率转换升级为全局一键悬浮入口，调用 iOS 原生 `AVSpeechSynthesizer` 实现 **0 网络中文语音朗读**给本地司机/摊主听。
   - **City Walk 离线轨迹导览**：把 3 日路线直接绘制在 `wuhan-core.pmtiles` 离线地图图层上，并展示当前坐标/地点到最近地铁站的步行距离。
   - **品牌矩阵与长期变现**：设置页低调接入 Rocktier 同源精品矩阵（Deeplog / Longown）；后续可探索「免费基础指南 + Pro 离线深度语音导览包」或保持纯免费作为海外高口碑引流入口。

---

## 4. 工程不变量（勿破）

- **完全离线**：App 不做 HTTP 请求；内容全部打包在 bundle，`ContentClient` 只读本地文件；`canonicalURL` 仅用于 Safari 外链。
- **无账号 / 无 IAP / 无订阅 / 无广告 SDK**。
- **调试钩子只能存在于 `#if DEBUG`**；release workflow 必须保留「二进制无 `-UITest`」断言。
- **地图归属可见**：MapLibre logo 与 OSM attribution 必须同时可见（ODbL）。
- **内容契约**：正文按 typed blocks（heading/paragraph/list/quote/table/image/code/divider）渲染，禁止回退成单个 `text` 大块。
- **审核说明真值源**：`docs/app-review-notes.md`；每次提交前把「Notes for the reviewer」+ 5.6 回应同步到 ASC Notes（≤4000 字符）。
- **路径**：项目已迁至 `iOS/realwuhan-app`；内容生成器仍从 `/Users/danglei/Documents/vibe coding/RealWuhan/武汉对外/src/content/posts/` 读取。

---

## 5. 常用命令

```bash
# 打包上传（build 号必须递增；当前最高 24）
gh workflow run release.yml --repo Rocktier/realwuhan-app -f build_number=25

# 只读查询 ASC（脚本在仓库内）
python3 scripts/asc_api.py GET "/v1/apps/6835152760/appStoreVersions?limit=5"
python3 scripts/asc_api.py GET "/v1/builds?filter[app]=6835152760&limit=5"

# 6.9" 截图上传
python3 scripts/upload_screenshots.py --help

# 重新生成离线内容包
cd "/Users/danglei/Documents/vibe coding/iOS/realwuhan-app"
npx tsx scripts/generate-content-package.ts
```

---

## 6. 固定资源

| 资源 | 值 |
|---|---|
| ASC App | `6835152760`（`app.realwuhan.offline`） |
| 当前版本 | `1.0`（版本 id `b100f4b6-14a0-4b63-86b0-804452451e5c`） |
| 当前提交单 | `cc502d96-c57e-4b5d-ba0e-df3a4c570133` |
| Build 23 | `18e1dd06-127c-4ef1-9667-a7a60f080db2`（VALID） |
| Secrets | `ASC_KEY_ID` / `ASC_ISSUER_ID` / `ASC_PRIVATE_KEY` / `ASC_TEAM_ID`（已配置） |
| Review notes | `docs/app-review-notes.md` |
| 内容包 | `content/v2026.08.08/`（内部 `contentVersion 20261202`） |

---

## 7. Execution Receipt

### 2026-12-11 · 5.6 拒审处置（HOLD 前）

- Last Task: 读 Resolution Center 原文；审计隐藏 UI；修 MapLibre logo；更新 Notes；回复 Apple；上传 build 24
- Verified: 版本 `1.0 | REJECTED`；提交单 `cc502d96 | UNRESOLVED_ISSUES`；build 24 release `48813448761` ✅（`Uploaded RealWuhan`）
- Commits: `b2c444d`（logo 可见 + 5.6 回复 + 文档路径）
- ASC: Notes 3938 字符；Resolution Center 消息 9 已发送；**未挂包、未重提**
- Hold: 等 Gemini 三应用复盘；之后再决定 build 24 是否直接重提
- Local verify (2026-12-12): `xcodegen generate` OK；`swiftc -parse` 全部 `Sources/` + `Tests/` 无错误；未做 ASC 操作


---

## 8. 代码级深度准备包（差异化功能亮点 & 地图/抽屉极致动效 · 2026-12-12 源码审计）

> **红线声明**：当前 `1.0` 处于 **HOLD（禁止挂包、禁止重提）** 等整体复盘与 SE 2 离线验证。以下方案作为 **4.3 去套壳 / 1.1 质感跃升** 的代码级预案，待确认 build 24 提审策略后再决定合入时机。

### A. 严苛审核（5.6 & 4.3 去套壳）与现存结构短板

1. **避免「文章目录 + 通用 POI 地图」套壳感**：
   - 当前 `PlacesView`（`MLNPointAnnotation` 纯圆点 + `.sheet` 看地址营业时间）叠加 `PlaceDetailView` 底部 `Open in Apple Maps`、`ArticleDetailView` 底部 `Open on realwuhan.com`，容易被严格审核视为网站搬运或通用地图列表。
   - `TripTemplate.all`（`classic-3-days` / `layover-48h`）与 `metro.json` 目前纯文本/纯列表展示，**未绑定到 `WuhanOfflineMapView` 地图图层**。

### B. 竞品空白功能亮点（直接基于 `wuhan-core.pmtiles` / `TripTemplate` / `metro.json` / `AVSpeechSynthesizer`）

1. **City Walk 离线轨迹图层 + 最近地铁步行接驳（空间化路线）**
   - **代码方案**：
     - 在 `WuhanOfflineMapView.swift` 引入 `MLNShapeSource` + `MLNPolylineStyleLayer` 与编号站点图层（`1, 2, 3...`），直接把 `TripTemplate` 的分日步行路线与过江轮渡/长江大桥连线渲染在 `wuhan-core.pmtiles` 离线底图上。
     - 新增纯离线距离计算器：在 `PlaceDetailView` 基于 `metro.json` 坐标实时算出距离最近地铁站（如步行几百米/约几分钟），彻底替代依赖外部在线地图的体感。
2. **「街头文化故事点 & 一键救急语音卡」闭环**
   - **代码方案**：
     - 利用 `Place.post`（`ContentManifest.swift:167`）已关联 `ArticleSummary` slug 的既有结构，在地图上用差异化图钉标注「有街头故事的地点」（如过早摊点、老租界建筑），点击即可在地图边走边读故事，将 `Stories` 从独立博客列表变成地图上的空间叙事。
     - 统一封装 `TaxiCardView.swift` 与 `PhrasebookViewModel.speak(_:)`（`AVSpeechSynthesizer` `zh-CN`）为全局可唤起的 `VoiceCardSheet`，在 `PlaceDetailView` 与路线站点卡提供「给司机看 + 现场播报中文点单/问路」一键入口。
3. **三镇离线手账打卡印章（零账号本地状态）**
   - **代码方案**：扩展 `FavoritesStore.swift` 增加本地 `VisitedStampStore`（`UserDefaults`），用户到达或手动打卡盖下「汉口 / 武昌 / 汉阳」专属印章，生成「My Wuhan Walk」纯本地离线手账卡片（可导出图片分享），把纯只读指南变成有参与感的探索工具。

### C. 极致动效与地图手势规格

1. **地图 × 底部水平卡片轮播联动 `flyTo`（替代生硬半屏 `.sheet` 遮挡）**：
   - 在 `PlacesView` / `Plan` 路线地图模式中，用底部横向分页卡片（`ScrollView(.horizontal)` + `.scrollTargetBehavior(.paging)`）替代 `.sheet(item: $previewPlace)`；
   - 左右滑动切换站点卡片时，同步触发 `mapView.setCamera(..., animated: true)` 平滑 `flyTo` 下一站（自动将目标点相机偏移到屏幕上半区，避开底部卡片高度），选中 pin 增加脉冲放大光环。
2. **全屏司机卡物理翻转/上推手势**：
   - `TaxiCardView`（64pt 黑底高对比中文卡）增加顺滑的卡片翻转/下拉手势阻尼关闭与亮度自动提亮（退出恢复），优化街头阳光下向司机展示的真实可用性。
3. **商业化预留（非大陆游客向）**：
   - 短期维持纯免费无账号口碑基线；中长期若引入 StoreKit 2，采用**一次性买断深度 City Walk 主题离线路线包（如汉口建筑线 / 过早江湖线 / 东湖骑行线 + 离线手账导出）**，避免低频游客对订阅制的抵触，也杜绝基础攻略收费引发的 4.3 风险。


### D. 真机到位前可执行队列（Pre-Device Sprint · 不等 SE 2）

> 当前 `1.0` 处于 **HOLD（禁止挂包、禁止重提）**，所有新代码严格在独立分支 `feat/1.1-citywalk` 推进，不污染当前 `main` 与 `build 24`。

1. **离线包与 `build 24` 合规预检（零真机依赖）**：
   - ✅ `build 24` 已 `VALID`（2026-12-11 07:31 PT）。
   - ✅ 内容完整性审计（2026-12-12）：101 篇文章 / 40 个地点；`Place.post` 断链 0；地点坐标越界 0；文章图片缺文件 0。
   - ⚠️ **metro.json 的 39 个站点没有坐标**（只有 id/name/nameZh/lines/landmarks），`Place.metro` 是自由文本。因此「最近地铁站步行距离」按现数据无法实现；需先补站点坐标或改为基于 Place.metro 文案展示。OSM/Nominatim 本机网络超时，坐标不能靠临时抓取补齐。
   - ✅ 2026-12-12（`feat/1.1-citywalk`，`8adf1e3`）：新增 `scripts/audit-content.py`，一条命令校验文章/地点/断链/坐标/图片与地铁坐标缺口；当前 `RESULT: PASS`（仅地铁坐标 WARN）。
2. **`4.3 去套壳 / City Walk` 独立分支预研与编译验证**：
   - 实现 `VisitedStampStore`（三镇本地打卡印章）、`metro.json` 最近地铁站纯离线步行距离计算器、`VoiceCardSheet`（合并 `TaxiCardView` + `AVSpeechSynthesizer`）、以及 `WuhanOfflineMapView` 的 `MLNShapeSource` + `MLNPolylineStyleLayer` 轨迹图层与水平卡片 `flyTo` 联动；本机跑 `xcodegen generate` + `swiftc -parse` 及 CI 编译验证。
3. **留待 SE 2 到货后拍板**：
   - 用 SE 2 飞行模式实测 `build 24`（71 层离线底图、`MapLibre logo` 可见性、TTS、4.7 寸小屏），再最终决定是直接挂 `build 24` 重提 `1.0`，还是合入 `feat/1.1-citywalk` 彻底升级后再提审。


### E. 全尺寸安全区与适配审计（2026-12-12 · SE 2 ↔ iPhone 16 Pro Max）

- **✅ SE 2 飞行模式实测结论（2026-12-12）**：底栏 **未遮挡** `MapLibre logoView`（可作为 `build 24` 保留底栏的实机依据）。但大屏（16 Pro Max 83pt TabBar）下 `.ignoresSafeArea(edges: .bottom)` 仍建议在 1.1 中清理，并将悬浮按钮底距收至 `DesignSystem.Space.md`。
- **P0/P1 裁切与热区清单**（可先在 `feat/1.1-citywalk` 落实）：
  - `PlanTabView.swift:112` `emptyState` 外层缺 `ScrollView`（SE 2 / AX 大字号必裁）。
  - `PlacesView.swift:184` `PlacePreviewSheet` 写死 `.height(280)` + 冗余 `NavigationStack`，大字号必裁 `Open details` 按钮。
  - `SurvivalView.swift:983` 电话按钮组、`PackingChecklistView.swift:242` 四季横排改用 `FlowLayout`；`SurvivalView:945` / `HomeView:368` 补足 `44×44` 点击热区；`TaxiCardView` 外层补 `ScrollView`；全列表 `Space.xxl + 56`（100pt）底部冗余收窄至 `Space.lg`（24pt）。


### F. 下一步交接（2026-12-12）

- **现状**：`main` 保持 `build 24` HOLD（未出新包，故 TestFlight 仍停在旧版）。`feat/1.1-citywalk`（`6ab17c8`）已预修 `PlacesView:160` / `PlaceDetailView:271` 地图安全区遮挡 `logoView` P0、`PlacePreviewSheet` / `PlanTabView` 防裁切并过 `swiftc -parse`。
- **下一 Agent 执行动作**：
  1. 让用户在 SE 2 飞行模式实测当前 TestFlight `build 24` 5 Tab 与底部 TabBar 是否遮挡 `MapLibre logoView` / `attributionButton`。
  2. 若确认遮挡（或用户需先用 TestFlight 对比验证），可从 `feat/1.1-citywalk` 打一个 `build 25`（`gh workflow run release.yml --repo Rocktier/realwuhan-app --ref feat/1.1-citywalk -f build_number=25`）并确认分发给 Internal Testing Group。
  3. 严禁在用户明确拍板前挂包或重提 `1.0` 至 App Review。


### G. 外国游客离线体验与 UI 极致优化全量诊断（2026-12-12 · 源码审计）

1. **离线状态提示与死胡同（P0）**：
   - 无网络感知与外链降级：`ArticleDetailView`（`69-76, 123-134, 354-358`）直接 `openURL` 跳 `realwuhan.com`、`PlaceDetailView`（`101-108, 244-261`）直接跳 `maps.apple.com`；飞行模式下点击跳 Safari 报错且不降级到内置 `PlaceOnOfflineMapView`。错误态（`ArticleDetailView:345` / `PlacesView:406` / `SurvivalView:1068`）误用 `wifi.exclamationmark` 图标。
   - `LocationService`（`72-79`）定位失败静默吞错；`PlacesView:162` 无权限点定位按钮无反应；`"Nearest first"` 置灰不引导去系统设置。
   - 5 个 ViewModel（`Metro/Phrasebook/FoodGuide/InternetGuide/WeatherGuide`）硬编码 `subdirectory: "content/v2026.08.08"`，未走 `ContentClient` 动态版本探测。
   - 地图底图缺失时 `WuhanOfflineMapView:123` 降级为空白画布无提示。
2. **外国游客武汉实战断层（P0/P1）**：
   - `TaxiCardView`：未自动提亮屏幕（`UIScreen.main.brightness`）、`Speak` 只读地名未读完整中文地址、`Copy` 无「Copied ✓」状态与高德/滴滴提示、缺给司机看的常用短句（打表/不绕路/路边停/扫码付款）。
   - `SurvivalView` 地铁：`Metro.swift:21` 定义了 `landmarks` 但未渲染；站点不可点选播报/复制；缺买票/刷码/机场线指引。
   - `Phrasebook`：朗读藏在 `.swipeActions`（`618`）中不可见，缺全屏大字卡展示；`CultureTipsView` 中文短语不能点读。
   - 导航错误：`OnboardingChecklistView:27` 与 `SurvivalView:411` 的 `"Pay & Money"` 锚点误跳汇率换算器 `currency`，而非微信/支付宝绑卡教学；`EmergencyContactsView:18` 注明武汉美领馆暂停需打北京，但点击仍拨武汉旧号 `027-85557744`。
   - 重复死代码：`FoodGuideView.swift` / `InternetGuideView.swift` 零引用（功能被复制内联进 `SurvivalView`，且内联版漏了 `.modernListBackground()`）。
3. **UI 与动效极致升级（对标 Deeplog / Longown）**：
   - 修复 Bug：`PlanTabView:74` 在 `ScrollView` 内无效 `.swipeActions`；补齐 `SurvivalView:541, 628, 729, 849` 的 `.modernListBackground()`；接通 `CurrencyConverterView` 双向转换 UI；`PackingChecklistView:76` 移除“去下离线短语包”自相矛盾文案。
   - 质感与动效：`DesignSystem` 新增 `PressScaleButtonStyle(0.97)`、语义 `Haptic`、`.serif` 社论标题与 `.monospacedDigit()`；`WuhanOfflineMapView` 升级 `flyTo` 相机俯冲 + 选中 Pin 脉冲 + 底部横向滑动预览卡组 + `TripDetailView` 离线 Polyline 轨迹；`PlacesView` 列表卡片从 7 层减负为 3 层并做分类吸顶；`OnboardingChecklistView` 增步骤完成反馈与「离线就绪」微提示。
