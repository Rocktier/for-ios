# 任务计划：RealWuhan iOS App 上架与体验优化

> 项目路径：`/Users/danglei/Documents/vibe coding/RealWuhan/realwuhan-app/`
> 关联技术路线：`PLAN.md`、`REALWUHAN_MVP_REQUIREMENTS.md`
> 建立日期：2026-12-03

## 目标

将 RealWuhan iOS App 从「全离线可阅读的城市指南」升级为「无网状态下零摩擦的随身现场工具」，在完成 App Store 首个版本上架的同时，按 P0/P1/P2 路线打通查地点、看离线地图、现场出示给本地人/司机与行程规划的核心闭环。

## 下一步

**并行两条线：**
1. **1.0 重提（用户 web 操作）**：build 22 已 `VALID`，在 ASC web 把版本 1.0 的 build 改为 22，贴 `docs/app-review-notes.md` 的新 5.6 答复，用 “Update Review” / “Resubmit to App Review” 重提。旧 submission `cc502d96...` 处于 `UNRESOLVED_ISSUES`，API 无法直接重提。
2. **1.0.1 迭代（编码完成，CI 未过）**：5 个任务已落地；本地修复 `887dc67` 已提交但未推送。用户已叫停盯 CI。明天第一步：一次性 push `887dc67`（避免多次 push 触发并发取消），等 CI 失败打印 `.swift:行:列: error:` 后按行修 `SurvivalView.swift` / `WuhanOfflineMapView.swift`；等待期间不改代码、不 push。全绿后再决定升 build 号。详见 `docs/handoff-1.0.1-ux-fixes.md` 执行状态段。

## 当前阶段

阶段 2（上架准备与真机验证）

## 各阶段

### 阶段 1：全离线基线与提审阻塞清理
- [x] 全量内容离线打包（101 篇文章、345 张 WebP 图片、40 处地点、6MB `wuhan-core.pmtiles` + Protomaps 英文底图）
- [x] 修复 `CFBundleVersion`、`PrivacyInfo.xcprivacy`、`pmtiles://file://` 路径与 Pro Max 截图规格
- [x] 建立基于 `DesignSystem.swift` 的明暗双模式编辑部视觉体系与 Dynamic Type 适配
- **状态：** complete

### 阶段 6：1.0.1 体验与缺陷修复（handoff 5 任务）
- [x] 地图：修复图钉二次点击、单次定位蓝点、回到我的位置按钮、分类配色
- [x] Survival：跨模块搜索（8 模块分组）+ 无结果态
- [x] Onboarding：前两条清单可点击导流到 Survival 锚点
- [x] Places：复用随包文章封面（列表 120pt / 详情 180pt）+ Copy address 语义统一
- [x] 新增 `PlaceCoverResolver`，40/40 地点命中封面，零新增图片字节
- [ ] CI Build & Test + UI Screenshots 全绿（本机无完整 Xcode，类型检查留 CI；失败锁定 SurvivalView.swift / WuhanOfflineMapView.swift）
- [x] ci.yml 加失败时错误打印步骤（`6c054c1`）
- [x] 本地修复 `887dc67`：MapLibre `MLNAnnotationImage` 构造写法回正（构造非工厂），metro subtitle 去强制解包
- **状态：** in_progress（编码完成，CI 未过；本地领先 origin 1 commit 未推送；用户叫停盯 CI，明天再验证）

### 阶段 2：App Store 上架与真机验收
- [x] 确认 CI 生成的 6.9"（1320×2868）明暗双模式与地图截图，并合成 6 张带标题/callout 的 App Store 宣传图
- [x] build 21 提审后被 Guideline 5.6 拒审；根因是 Release 包保留了 `-UITest*` 截图钩子
- [x] build 22 已移除全部 `-UITest*` 分支（`#if DEBUG`），release 流水线加二进制断言，审核备注改为直答 5.6
- [x] build 22 已上传 ASC（`47846744261`，`VALID`）
- [ ] 在 ASC web 重提审核并贴新备注（build 22 已就绪）
- [ ] iPhone SE 真机离线走查 5 个 Tab 与 PMTiles 底图渲染，核对 `REALWUHAN_MVP_REQUIREMENTS.md`
- [ ] 重提前把 6 张 6.9" 标注图换上（脚本 `scripts/upload_screenshots.py`，素材 `docs/app-store/shots-6.9/`）
- **状态：** in_progress（build 21 被拒，build 22 待重提）

### 阶段 3：P0 核心闭环与现场交互补齐
- [x] `HomeView` 的 `featuredCard` 改为 `NavigationLink` 跳转 `ArticleDetailView`（消除离线跳 Safari 断链）
- [x] `HomeView` 的 `Bookmarks` 列表项与全局搜索 `Tips` 结果支持点击直达详情
- [x] `PlaceDetailView` 补齐：Taxi Card（全屏大字中文名 + 中文地址 + 朗读）、一键复制中文名、`Add to Trip`、`Show on Offline Map`
- [x] `PlacesView` 清洗分类显示名称（如 `Food-Street` → `Food Streets`）；距离数值此前已实现，保留
- **状态：** complete（CI `47157566449` 的 Build & Test 与 Build (Release + IPA) 均通过；UI 截图 job 排队中）

### 阶段 4：P1 高频使用场景重构
- [x] `SurvivalView` 顶部提炼 4 个高频应急场景宫格入口（`Arrival & SIM` / `Pay & Money` / `Metro & Taxi` / `Emergency & SOS`），点击滚动到对应区块
- [x] `WuhanOfflineMapView` 点击图钉弹出底部摘要浮层（`PlacePreviewSheet`），可进详情；当前位置蓝点未做
- [x] `PlanTabView` 增加预置经典路线模板（`Classic Wuhan · 3 Days`、`48-Hour Layover` 一键导入）
- **状态：** in_progress（P1-1 与 P1-3 已完成并通过 CI，P1-2 地图浮层待做）

### 阶段 5：P2 差异化壁垒与海外习惯适配
- [x] 文章与地点双向关联（按 `Place.post` slug 在文末列出相关地点）
- [x] 首次启动「行前 3 分钟检查清单」（`OnboardingChecklistView`，跳过/完成后写 `hasSeenArrivalChecklist`）
- [x] 根据系统 `Locale` 自动切换距离（`km` / `mi`）与温度（`°C` / `°F`）单位（`UnitFormatter`）
- **状态：** complete（地图蓝点定位未做）

## 关键问题

1. 首页 `featuredCard` 目前外链至 `realwuhan.com` 违背全离线第一原则，需在 P0 改为应用内跳转。
2. `SurvivalView` 12 个模块垂直堆叠过长，需在 P1 通过场景宫格降低首屏查找成本。

## 已做决策

| 决策 | 理由 |
|------|------|
| 保持 100% 离线随包架构，不引入运行时下载或账号体系 | 外国游客落地中国常面临无本地 SIM、漫游受限问题，零网络可用是核心竞争力 |
| 先完成 Build 8 提审与真机验证，再分批落地 P0/P1/P2 | 避免已清理的提审基线被大范围交互重构阻塞上线节奏 |
| 对标重心放在 Wanderlog / Organic Maps / Culture Trip 的交互闭环 | 弥补当前「内容质量高但工具联动弱」的短板 |
| 上传全程走 CI，不用 Xcode GUI/Transporter | 用户明确不做 Xcode；`release.yml` 用 ASC API key + xcodebuild archive/export/upload |
| 宣传图必须带标注/注释，不直接提交裸 App 截图 | 用户判断裸截图低端；CI 原始截图作为素材，由 `compose-store-screenshots.py` 合成 6 张说明图 |
| 隐私页先用 GitHub Pages 作为 ASC URL | Vercel token 过期且 API 不可达；`https://rocktier.github.io/realwuhan-app/privacy.html` 已验证 200 |
| release 复用已有 development profile UUID | 避免 `-allowProvisioningUpdates` 自动新建证书/profile 触发限制或扩容错误 |
| 截图钩子一律包在 `#if DEBUG` | build 21 因 Release 包保留 `-UITest*` 被 Guideline 5.6 拒审；Debug 配置仍能截图，App Store 包完全无测试分支 |
| release 加二进制断言 `grep -a '-UITest'` | 防止测试钩子再次随包发布；CI 直接失败而不是等 Apple 拒审 |

## 遇到的错误

| 错误 | 尝试次数 | 解决方案 |
|------|---------|---------|
| 官方 Protomaps 样式地图空白：`pmtiles://file://file:///var/...` | 2 | Swift 只替换占位符绝对路径，不重复补 `file://` |
| UI Screenshots runner 容量失败（"job was not acquired by Runner"） | 1 | 非代码问题，CI 重跑；不要当构建失败处理 |
| Vercel token 过期、API 不可达 | 1 | 改用 GitHub Pages 发布 `docs/privacy.html`，Listing URL 同步 |
| ASC export 90713 / 90022 / 90023 / 90474 | 2 | 补齐 5 个 AppIcon 尺寸；`TARGETED_DEVICE_FAMILY: "1"` 限定 iPhone |
| Release archive 自动新建 profile 风险 | 1 | `release.yml` 指定已存在 profile UUID `916648bf-7e7b-4a8f-98ab-650834663bbf` |
| build 21 被 Guideline 5.6 拒审（疑似隐藏功能） | 1 | 根因是 Release 包保留 `-UITestSeedTrip` 等截图钩子；全部包进 `#if DEBUG`，build 22 重传，审核备注直答 5.6 |
| 1.0.1 CI 反复失败但拿不到编译诊断 | 4+ | ci.yml 的 `tail` 吞掉错误 → 已加失败打印；连续 push 触发 `concurrency` 互相取消 → 改为一次性 push 后等结果 |
| `MLNAnnotationImage` 构造误用工厂方法 | 1 | 头文件 `annotationImageWithImage:reuseIdentifier:` 返回 `instancetype` 且无 `NS_SWIFT_NAME`，Swift 桥接为构造器 `init(image:reuseIdentifier:)`；本地 `887dc67` 已回正 |

| 1.0.1 CI 编译错误诊断被 `tail` 吞掉 | 多轮 | ci.yml 失败时 `grep error` 打印；一次性 push 避免 concurrency 互取消 |
| `MLNMapView.annotationImage` 成员不存在 | 1 | 改用 `MLNAnnotationImage(image:reuseIdentifier:)` 构造器 |
| `Palette` 未限定命名空间 | 1 | 改回 `DesignSystem.Palette.warning` |
| `UIBezierPath.ellipseIn` 不存在 | 1 | 改用 `ovalIn:` |
| ASC 上传 HTTP 429 | 2 | 冷却 90 秒重跑 release workflow 成功 |
| ASC 提示「已有较新的构建版本」 | 1 | 删除版本页旧 build 21，添加 build 23 后重提 |

## 备注
- 本文档为 `planning-with-files-zh` 规划台账，与 `PLAN.md`（工程变更记录）、`docs/product-benchmark-audit.md`（详细对标审计）配合使用。
- 每完成一个阶段需同步更新状态、`progress.md` 与 `findings.md`。
- 2026-12-08：1.0.1 修复全部合入 build 23 并已重提审核，等待 Apple 结果；期间不要再改代码或 push。
