# RealWuhan iOS App 产品对标与 UX/UI 优化台账（2026-12-03）

## 对标基准与核心方向

- **对标产品**：App Store 头部旅行与离线工具产品（Wanderlog / Tripsy 的行程联动、Organic Maps 的离线地图交互、Culture Trip 的编辑部视觉、Rick Steves 的现场导览）。
- **核心结论**：当前应用已完成全离线内容打包（101 篇文章、345 张 WebP 图片、40 个地点、6MB 矢量离线地图与英文底图）以及高对比度编辑部视觉体系，但整体交互仍偏「静态网页移植」，尚未打通「查地点 → 看地图 → 现场出示给本地人/司机 → 排入行程」的闭环。
- **下一步总方向**：从**「能离线阅读的城市指南」**转向**「无网状态下零摩擦的随身现场工具」**。

---

## 一、现有亮点（需保留与强化）

1. **真·零网络架构**：文章、图片、40 处地点与 Protomaps 71 层英文离线矢量底图（`wuhan-core.pmtiles`）全量随包内置，落地飞行模式即可使用，无账号/订阅/同步阻断。
2. **克制的编辑部视觉系统**：`DesignSystem.swift` 采用暖纸色底（`#F7F4EE`）、楚汉砖红主色（`#A83A28`）与长江青（`#0C6B63`），明暗双模式全量适配 WCAG 对比度与 Dynamic Type。
3. **直击外国游客痛点的本地化字段**：`PlaceDetailView` 提供 `English OK` 徽章、本地支付方式标签（`Mobile pay / Card / Cash`）、地铁出口（`metro`）、建议耗时（`timeNeeded`）、`lastChecked` 核验时间及中英文双语地名。
4. **实用的离线生存工具基础**：`PhrasebookViewModel` 内置 `AVSpeechSynthesizer` 离线语音播报；`TripDetailView` 支持多日行程编排与纯文本导出分享。

---

## 二、核心差距

1. **核心使用链路断裂（信息孤岛）**
   - `HomeView` 的 `featuredCard` 中 `Read the guide` 使用外部 `Link` 跳去 Safari，离线环境下会打不开网页，未进入 App 内置 `ArticleDetailView`。
   - `HomeView` 的 `Bookmarks` 列表与全局搜索中的 `Tips` 结果均为静态展示，无法点击跳转详情。
   - `PlaceDetailView` 仅提供跳外部 Apple Maps 的 `Open in Maps`，无法直接定位到内置离线矢量地图，也缺少「一键加入行程（Add to Trip）」。
2. **「中国现场」最后一米交互缺失**
   - 缺少打车/问路大字卡（Taxi Card）：`nameZh` 与 `address` 仅作小字展示，无一键复制中文地址（用于粘贴到 DiDi/高德）或全屏放大出示模式。
   - 缺少行前/落地高焦虑场景的独立前置引导（如 Alipay/WeChat 绑外卡、eSIM/VPN、博物馆预约）。
3. **信息架构与视觉密度失衡**
   - `SurvivalView` 将 12 个功能模块全部平铺在一个垂直 `ScrollView` 内，首屏查找成本高。
   - `PlacesView` 列表卡片无缩略图、开启 `Nearest` 排序后未展示具体直线距离（`km` / `mi`），分类标签直接 `capitalized` 导致出现 `Food-Street` 等原始格式。
   - `PlanTabView` 缺少预置经典路线模板（如 1/2/3 日本地人推荐行程），新用户面对空白页启动成本高。
4. **离线地图交互偏薄**
   - `WuhanOfflineMapView` 仅支持点击图钉直接跳转，缺少点击图钉后的底部摘要浮层（Bottom Sheet Preview）、当前定位蓝点与分类联动。

---

## 三、待办路线图（按优先级）

### P0：修补核心闭环与离线体验一致性（近期优先）
> 2026-12-04 已按本节完成代码改造，待 CI 与真机验证。
- [x] **P0-1 打通首页与搜索点击跳转**：`HomeView` 的 `featuredCard` 改为 `NavigationLink` 跳转 `ArticleDetailView`；`Bookmarks` 列表项与搜索 `Tips` 支持点击直达详情。
- [x] **P0-2 `PlaceDetailView` 现场能力补齐**：
  - 增加 **Taxi Card（打车/问路全屏大字卡）**：全屏展示大号中文名称 + 中文地址 + 离线语音播报。
  - 增加 **Copy 中文地址** 按钮（带触觉反馈）。
  - 增加 **Add to Trip** 快捷加入行程，以及 **Show on Offline Map** 站内地图定位。
- [x] **P0-3 Places 数据展示规范化**：清洗分类显示名称（如 `Food-Street` → `Food Streets`）；定位授权后在地点卡片上显示距当前位置距离。

### P1：重构高频使用场景
- [x] **P1-1 Survival 宫格导航化**：顶部提炼 4 个高频应急入口（`Arrival & SIM` / `Pay & Money` / `Metro & Taxi` / `Emergency & SOS`），其余工具折叠或分级收纳。
- [x] **P1-2 离线地图底部预览浮层**：点击地图图钉弹出可上滑的地点摘要卡片（营业时间、English OK、一键导航/加行程），并支持显示用户当前位置蓝点。
- [x] **P1-3 Plan Tab 预置经典路线模板**：将现有优质攻略（如 `3 Days in Wuhan`）转为可一键导入的行程模板，降低冷启动门槛。

### P2：长线差异化壁垒
- [x] **P2-1 文章与地点双向关联**：阅读街区/美食攻略时，文末或正文内嵌相关 `Place` 卡片，支持直接收藏或加入行程。
- [x] **P2-2 首次启动「行前 3 分钟检查清单」**：引导国外用户完成绑外卡、网络准备与离线包确认。
- [x] **P2-3 英/美制单位适配**：根据系统 `Locale` 自动切换距离（`km` / `mi`）与温度（`°C` / `°F`）。
