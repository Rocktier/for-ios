# Handoff：RealWuhan 1.0.1 体验与核心缺陷修复清单

> **生成时间**：2026-12-07
> **前置状态**：Build 22 已修复 Guideline 5.6 拒审隐患并上传 ASC（状态 `VALID`）。本清单面向 **Build 22 提交审核之后** 的下一个迭代（或 1.0.1 热修版本），请勿在 1.0 重提期间擅自改动已验证包体，除非用户明确指令合入。
> **工程红线**：
> 1. 任何测试/截图启动参数必须严格包裹在 `#if DEBUG` 内，严禁破坏 `.github/workflows/release.yml` 中的 `grep -a '-UITest'` 二进制断言。
> 2. 保持 100% 离线架构，不新增任何网络请求。
> 3. 修改完成后需同步更新 `task_plan.md`、`findings.md`、`progress.md` 与 `PLAN.md`。

---

## 执行状态（2026-12-08 更新）

**5 个任务已全部编码完成，本地 `swiftc -parse` 全过；CI 类型检查尚未通过，未升 build 号、未上传、未重提审核。**

| 任务 | 状态 | 落地文件 |
|------|------|---------|
| 1 地图定位与图钉交互 | 已编码 | `WuhanOfflineMapView.swift`、`PlacesView.swift` |
| 2 Survival 跨模块搜索 | 已编码 | `SurvivalView.swift` |
| 3 Onboarding 可点击导流 | 已编码 | `OnboardingChecklistView.swift`、`ContentView.swift` |
| 4 Places 配图 + Copy 语义 | 已编码 | `PlacesView.swift`、`PlaceDetailView.swift`、新增 `PlaceCoverResolver.swift` |
| 5 图钉分类配色 | 已编码 | `WuhanOfflineMapView.swift` |

**与原始修改建议的差异（实际实现偏离，验收时按实际为准）：**
- 任务 1/5 的蓝点与图钉均用 `imageFor` 返回的 `MLNAnnotationImage`（`annotationImage` 图片），不是自定义 `viewFor` 视图；`MLNAnnotationImage` 构造用 `init(image:reuseIdentifier:)`，**不是** `.annotationImage(with:reuseIdentifier:)` 工厂方法（头文件无 `NS_SWIFT_NAME`，ObjC `instancetype` 方法桥接为 Swift 构造器）。
- 任务 1 的 recenter 状态名为 `recenterRequest: UUID?`（非 `recenterToken`）。
- 任务 3 用 `jumpToAnchor: Binding<String?>` 传锚点（非 `onSelectShortcut` 回调枚举）。
- 任务 4 配图走 `PlaceCoverResolver`（`ContentClient` 是 actor，需 async 预加载），不是 `ArticleRepository` 同步调用。

**阻塞与下一步（用户已叫停盯 CI）：**
- CI 失败集中在 `SurvivalView.swift` 与 `WuhanOfflineMapView.swift`；ci.yml 已加失败时 `grep error` 打印，但连续 push 触发 `concurrency` 互相取消，run 始终跑不出确切诊断。
- 本地修复 `887dc67`（MapLibre 构造器写法回正 + 台账）已提交，**未推送**（`origin/main` 停在 `e5b9191`）。
- 明天第一步：一次性 push `887dc67`，等 CI 打印 `.swift:行:列: error:` 后按行修；等待期间不改代码、不 push。
- 红线复核：`-UITest*` 全部在 `#if DEBUG` 内，无新增网络请求。

---

## 任务 1：修复离线地图定位与图钉交互 Bug（最高优先级）

### 问题根因
1. [WuhanOfflineMapView.swift](file:///Users/danglei/Documents/vibe%20coding/RealWuhan/realwuhan-app/Sources/RealWuhan/Views/WuhanOfflineMapView.swift#L25-L37) 未展示用户当前位置，也无「回到我的位置」按钮，海外用户在街头打开离线地图无法判断自身方位。
2. [WuhanOfflineMapView.swift](file:///Users/danglei/Documents/vibe%20coding/RealWuhan/realwuhan-app/Sources/RealWuhan/Views/WuhanOfflineMapView.swift#L154-L158) 的 `mapView(_:didSelect:)` 未清除选中态。用户点击图钉弹出 `PlacePreviewSheet` 后关闭弹窗，再次点击同一个图钉时 MapLibre 因该标注仍处于 selected 状态而不再触发 `didSelect`。

### 修改建议
1. **解决二次点击图钉失效**：
   在 `Coordinator.mapView(_:didSelect:)` 中匹配到 `Place` 后，立即取消选中：
   ```swift
   func mapView(_ mapView: MLNMapView, didSelect annotation: MLNAnnotation) {
       mapView.deselectAnnotation(annotation, animated: false)
       guard let id = annotation.subtitle,
             let place = places.first(where: { $0.id == id }) else { return }
       onTapPlace(place)
   }
   ```
2. **显示用户当前位置（注意审核备注合规）**：
   - **重要约束**：[docs/app-review-notes.md](file:///Users/danglei/Documents/vibe%20coding/RealWuhan/realwuhan-app/docs/app-review-notes.md#L35-L39) 向 Apple 承诺 *“reads a single location fix to compute distances; it never requests continuous location”*。如果直接开启 `MLNMapView.showsUserLocation = true`，MapLibre 内部会启动连续定位流。
   - **推荐方案**：复用 `LocationService.shared.userLocation` 的单次定位坐标，在 `WuhanOfflineMapView` 中单独维护一个可识别的 `userLocationAnnotation`（如 `subtitle = "__user_location__"`），通过 `mapView(_:viewFor:)` 渲染为一个带白色描边的蓝色圆点视图，且仅在 `LocationService.shared.isAuthorized` 时触发 `requestOneShotFix()`。这样既显示了当前位置，又严格遵守「仅单次定位」的审核承诺。
3. **增加「回到我的位置」浮动按钮**：
   - 在 [PlacesView.swift](file:///Users/danglei/Documents/vibe%20coding/RealWuhan/realwuhan-app/Sources/RealWuhan/Views/PlacesView.swift#L148-L158) 的 `placesMap` 视图右下角叠加一个 44×44pt 的圆角浮层按钮（`location.fill` 图标，使用 `DesignSystem.surface` + `DesignSystem.hairline`）。
   - 通过 `@State private var recenterToken = UUID()` 传入 `WuhanOfflineMapView`：点击按钮时若 `LocationService.shared.userLocation` 存在则居中到用户坐标（`zoomLevel: 14.5`），否则先请求一次定位或居中回武汉中心 `(30.55, 114.32)`（`zoomLevel: 11`）。

### 验收标准
- 同一图钉连续点击 → 关闭 Sheet → 再点击，每次都能正常弹出 `PlacePreviewSheet`。
- 授予「使用期间定位」后，地图显示当前位置蓝点，点击右下角按钮平滑居中到用户位置。

---

## 任务 2：修复 Survival 顶部搜索框「仅搜索底部 Tips」的断层（最高优先级）

### 问题根因
[SurvivalView.swift](file:///Users/danglei/Documents/vibe%20coding/RealWuhan/realwuhan-app/Sources/RealWuhan/Views/SurvivalView.swift#L82-L84) 挂载了 `.searchable(text: $viewModel.searchQuery)`，但该 `searchQuery` 仅过滤了最底部的 [tipsSection](file:///Users/danglei/Documents/vibe%20coding/RealWuhan/realwuhan-app/Sources/RealWuhan/Views/SurvivalView.swift#L611-L618)。前面 11 个核心区块（地铁线路、短语、网络/VPN、美食、预算、天气、紧急电话、汇率、清单、节庆、文化）完全不响应搜索，且搜索时仍全量占据顶部屏幕。

### 修改建议
1. 当 `viewModel.hasSearchText` 为 `false` 时，保持现有 2×2 宫格与 12 个区块的完整布局不变。
2. 当 `viewModel.hasSearchText` 为 `true` 时，隐藏顶部 2×2 宫格和未命中区块，仅渲染跨模块搜索结果（按模块分组）：
   - **Metro**：过滤 `metroVM.lines`（匹配线路名或任一站点中英文名）。
   - **Phrases**：过滤 `phraseVM` 中的短语（匹配英文、拼音、中文）。
   - **Internet / Food / Weather / Emergency / Culture**：匹配各自标题与正文内容。
   - **Tips**：复用现有的 `viewModel.filteredTips`。
3. 若所有模块均无匹配结果，使用 iOS 原生 `ContentUnavailableView.search(text: viewModel.searchQuery)` 提示无结果。

### 验收标准
- 在 Survival 页输入 `"Alipay"`、`"VPN"`、`"Line 2"` 或 `"Hospital"`，首屏立即只展示命中的对应模块条目，不再需要滑动到底部。

---

## 任务 3：OnboardingChecklistView 改为可点击导流（P1）

### 问题根因
[ContentView.swift](file:///Users/danglei/Documents/vibe%20coding/RealWuhan/realwuhan-app/Sources/RealWuhan/Views/ContentView.swift#L55) 首次启动弹出 [OnboardingChecklistView.swift](file:///Users/danglei/Documents/vibe%20coding/RealWuhan/realwuhan-app/Sources/RealWuhan/Views/OnboardingChecklistView.swift)，其中的 3 条行前准备卡片为纯静态 `HStack`，用户看完 `"Link a foreign card"` 或 `"Sort out data"` 后无法直接跳去对应攻略，只能点关闭。

### 修改建议
1. 给 `OnboardingChecklistView` 增加可选回调 `onSelectShortcut: ((SurvivalShortcut) -> Void)?`（或通过 `Binding<ContentView.Tab>` + 目标 anchor）。
2. 为前两条清单增加右侧 `chevron.right` 提示并改为可点击：
   - `"Link a foreign card"` → 关闭 Sheet，自动切到 `.survival` Tab 并滚动到 `pay` 区块。
   - `"Sort out data"` → 关闭 Sheet，自动切到 `.survival` Tab 并滚动到 `arrival`（或 `InternetGuideView`）。
3. 将 `hasSeenChecklist = true` 统一在点击任意快捷入口、`"Start exploring"` 或 `"Skip"` 时写入。

### 验收标准
- 首次启动点击清单条目，能直接关闭弹窗并落到 Survival 对应指南区块；`#if DEBUG` 下 `-UITest*` 依然不触发弹窗（保证 UI 测试不挂）。

---

## 任务 4：复用随包摄影图补齐 Places 视觉，并统一 Copy 语义（P1）

### 问题根因
1. 包内已有 345 张压缩 WebP 摄影图，但 [PlacesView.swift](file:///Users/danglei/Documents/vibe%20coding/RealWuhan/realwuhan-app/Sources/RealWuhan/Views/PlacesView.swift) 列表卡片与 [PlaceDetailView.swift](file:///Users/danglei/Documents/vibe%20coding/RealWuhan/realwuhan-app/Sources/RealWuhan/Views/PlaceDetailView.swift) 均为纯文字，信息密度单调。
2. [PlaceDetailView.swift](file:///Users/danglei/Documents/vibe%20coding/RealWuhan/realwuhan-app/Sources/RealWuhan/Views/PlaceDetailView.swift#L151-L156) 按钮写 `Copy name`（仅复制 `chineseName`），而 [TaxiCardView.swift](file:///Users/danglei/Documents/vibe%20coding/RealWuhan/realwuhan-app/Sources/RealWuhan/Views/TaxiCardView.swift#L16-L20) 复制的是 `"\(chineseName)\n\(place.address)"`，两者语义不一致；外国用户在 DiDi/高德粘贴时更需要完整中文地址。

### 修改建议
1. **零体积增加地点配图**：
   - 在 `PlacesViewModel`（或新建轻量 `PlaceCoverResolver`）加载时，通过 `ArticleRepository` 读取文章列表，建立 `[slug: ArticleImage]` 映射（取每篇文章 `images?.first`）。
   - 对于有 `place.post` 且命中封面的 `Place`：
     - 在 `PlaceDetailView` 顶部（分类标签下方或标题上方）展示 180pt 高的 `BundledArticleImage` 头图。
     - 在 `PlacesView` 列表卡片顶部展示 120pt 高的缩略封面图（无封面图时保持原样，不留空占位）。
2. **统一复制按钮行为**：
   - 将 `PlaceDetailView` 中的 `copyChineseName()` 改为复制 `"\(chineseName)\n\(place.address)"`（若 `address` 为空则仅复制 `chineseName`），按钮文案从 `"Copy name"` 改为 `"Copy address"`，与状态变量 `copiedAddress` 及 `TaxiCardView` 保持一致。

### 验收标准
- 关联了文章的地点（如黄鹤楼、湖北省博等）在列表与详情页均显示对应实景封面图，且无新图片资源进包。
- 在 `PlaceDetailView` 点击 `Copy address`，剪贴板内容包含中文名与完整中文地址。

---

## 任务 5：地图图钉按分类区分颜色（P2 加分项）

### 修改建议
在 [WuhanOfflineMapView.swift](file:///Users/danglei/Documents/vibe%20coding/RealWuhan/realwuhan-app/Sources/RealWuhan/Views/WuhanOfflineMapView.swift) 中为自定义 `PlaceAnnotation`（继承 `MLNPointAnnotation`）携带 `category: String` 属性，并在 `Coordinator.mapView(_:viewFor:)` 中返回按 `PlaceCategory` 区分底色的圆形气泡视图（如 `landmarks` 用 `DesignSystem.uiAccent`、`food` 用暖琥珀色、其余用长江青），降低市中心密集图钉的视觉同质化。

---

## 验证清单（交付前必跑）

1. **单元测试与 UI 测试**：
   - 为 `SurvivalViewModel` 跨模块搜索、地图取消选中/坐标逻辑（可测试部分）补齐单元测试。
   - 运行 `xcodebuild test`（或推送分支跑 CI `Build & Test` + `UI Screenshots`）全绿。
2. **Release 安全断言**：
   - 确认 `WuhanOfflineMapView`、`OnboardingChecklistView` 等改动未引入任何无 `#if DEBUG` 保护的测试分支。
3. **台账更新**：
   - 完成后更新 `task_plan.md`、`progress.md`、`findings.md` 与 `PLAN.md`。


---

## 最终执行结果（2026-12-08）

- 一次性 push `e5b9191..db5794c` 后 CI run `47973819634` 三 job 全绿，1.0.1 五个任务的编译错误全部消除。
- Release run `47984080640` 首跑上传遇 Apple HTTP 429，冷却后重跑成功；build 23 在 ASC 为 VALID，已包含全部 1.0.1 修复。
- ASC web 已更新审核备注、删除旧 build 21、挂载 build 23，并通过 Update Review → Resubmit 重提。
- 提交 `cc502d96-c57e-4b5d-ba0e-df3a4c570133` 状态 `WAITING_FOR_REVIEW`，项目为 `1.0 (23)`。
- 剩余：等待 Apple 审核结果；审核期间不要再改代码或 push。
