# Deeplog 设计规格 v1.0（MVP · 可上架第一版）

> 状态：待用户审查批准（superpowers-brainstorming 门槛）
> 日期：2026-11-27
> 上游依据：`docs/PROJECT_BRIEF.md`（两份报告合并基线）
> 远程：`https://github.com/Rocktier/deeplog`（空仓库）

---

## 1. 设计目标与约束

**目标**：从 0 构建 Deeplog，第一阶段交付可直接提交 App Store 的完整 MVP。

**已确认约束**：
- 产品名 **Deeplog**；面向中国大陆以外全球市场，英文先行
- 设备现状：仅 M1 MBP，无 iPhone → **先用模拟器开发，真机验证延后到 TestFlight/上架前**
- 开发者账号已有；GitHub 仓库已建好且为空
- MVP 范围：**全量一次做到位**（计时/项目/洞察/小组件/Onboarding/iCloud/CSV/付费墙/买断）
- 工程架构：**方案 A — SwiftPM 本地包 + 单 App Target**

**明确不做（YAGNI）**：
- 不做 Apple Watch（第三阶段）
- 不做 Android（后期）
- 不做自建后端、账号体系、社交、成就徽章墙、鸡汤文案
- 不做订阅制（一次性买断 + 端内 3 天试用）
- 不做 rocktier.com 功能集成（仅挂隐私政策与 Support URL）

---

## 2. 架构总览

### 2.1 模块划分（SwiftPM 本地包）

```
Deeplog.xcworkspace
├── DeeplogApp (iOS App target)          ← UI 编排、入口、导航、付费墙呈现
├── DeeplogWidget (WidgetKit extension)  ← 桌面小组件，只读
└── Packages/
    ├── DeeplogCore   (纯 Swift，无 UIKit/SwiftUI 依赖)
    │   ├── Domain 模型：Project, PracticeSession
    │   ├── TimerEngine（绝对时间戳计时核心）
    │   └── Aggregation（进度/热力图/趋势的聚合计算）
    ├── DeeplogData   (依赖 Core)
    │   ├── SwiftData 持久化（ModelContainer / @Query）
    │   ├── CloudKit 同步配置
    │   ├── Repository 协议与实现
    │   └── 导出（CSV 生成）
    └── DeeplogUI     (依赖 Core，SwiftUI)
        ├── 共享视图组件（ProgressRing / Heatmap / StatCard）
        └── Design Tokens（配色/字体/间距，方案 A/B）
```

### 2.2 依赖关系

```
DeeplogApp ──► DeeplogUI ──► DeeplogCore
     │              │             ▲
     │              └─────────────┘
     ├──► DeeplogData ──► DeeplogCore
     └──► DeeplogWidget ──► DeeplogCore + DeeplogData
```

**关键原则**：`DeeplogCore` 是唯一的计时与聚合真相源，App 与 Widget 都调用它，杜绝两套算法。Core 不依赖任何 UI 框架，可纯 Swift 单元测试。

### 2.3 架构模式

- **轻量 MVVM + `@Observable`**：View 持有 ViewModel，ViewModel 调 Repository，不引入 Coordinator/Router 框架（单工程导航用 SwiftUI `NavigationStack` + `TabView` 足够）。
- **依赖注入**：通过 SwiftUI `.environment` 注入 Repository / Store，便于预览与测试替身。

---

## 3. 数据模型（DeeplogCore）

只有两个事实源，所有派生数据实时聚合，不冗余存储：

```swift
struct Project: Identifiable, Codable, Sendable {
    let id: UUID
    var title: String
    var targetHours: Double?      // 可选，nil = 纯累计模式
    var accentKey: String          // Design Token key，非硬编码颜色
    var sortOrder: Int
    var isArchived: Bool
    let createdAt: Date
}

struct PracticeSession: Identifiable, Codable, Sendable {
    let id: UUID
    let projectId: UUID
    var startedAt: Date
    var endedAt: Date?
    var accumulatedSeconds: TimeInterval   // 已完成累计（不含当前运行段）
    var lastResumedAt: Date?               // 当前运行段起点；nil = 未运行
    var note: String?                      // 可选短记
    let createdAt: Date
}
```

> 注：Gemini 纪要的字段列表未含 `lastResumedAt`，但计时引擎规则要求记录它。本规格补入该字段，属实现必需（见第 4 节），已在选择中明确，非模糊项。

---

## 4. 计时引擎（DeeplogCore · 核心命门）

### 4.1 绝对时间戳算法

不依赖前台每秒累加。会话总时长：

```
totalSeconds(session, now) =
    session.accumulatedSeconds
  + (session.lastResumedAt.map { now.timeIntervalSince($0) } ?? 0)
```

- **开始**：`lastResumedAt = now`
- **暂停**：`accumulatedSeconds += now - lastResumedAt`；`lastResumedAt = nil`
- **结束**：同暂停，并置 `endedAt = now`
- **切后台/锁屏/杀进程**：无需特殊处理，重开 App 时用当前 `now` 重新计算即可精确还原真实时长
- **跨时区**：`Date` 为绝对时间点，天然不受时区影响；展示层按当前日历计算「今日/本周」归属

### 4.2 持久化与恢复

- 状态变化（开始/暂停/结束）立即落盘 SwiftData，不等待 App 进入后台
- App 启动 / Scene 进入前台时，扫描所有 `lastResumedAt != nil` 的会话，交给聚合层按 `now` 计算（不自动结束，保持计时连续）
- **定时器**：UI 层用 `Timer` 每秒刷新显示，但 Timer 只读不算；真实时长永远由绝对时间戳求值

### 4.3 手动补录

- 设置/详情页提供「添加记录」：选项目、起止时间、可选备注
- 支持编辑已有会话的起止时间与累计秒数
- 补录与计时产生的会话在数据层无差别，统一进聚合

### 4.4 边界情况

| 场景 | 处理 |
|------|------|
| 设备重启后重开 | `lastResumedAt` 仍在 SwiftData，按 now 还原 |
| 系统时间被用户改回过去 | 用 `now.timeIntervalSince(lastResumedAt)` 可能为负 → 钳制为 `max(0, ...)` |
| 会话跨「今日」边界 | 计时不中断；聚合按 session 覆盖的日期区间分摊到各日（热力图按日均摊或按结束日归属，见第 5 节决策） |
| 同一项目多个会话并行 | 允许；聚合求和 |

---

## 5. 聚合与可视化（DeeplogCore + DeeplogUI）

聚合函数全部为纯函数，输入 sessions + 日历，输出展示模型：

- `totalHours(project)` — 累计总时长
- `hoursInRange(sessions, from, to)` — 区间时长（今日/本周/本月）
- `heatmapData(sessions, days)` — 每日时长字典，供热力图
- `projectDistribution(sessions)` — 项目时间占比

**决策（明确，非模糊）**：
- 热力图归属规则：会话按**结束时刻**所在日计入；跨日长会话整体计入结束日（简化实现，避免复杂的按日分摊逻辑；单人 MVP 可接受）。
- 「今日/本周」按设备当前日历（Culture/时区）计算。
- 免费版热力图仅返回最近 30 天数据；历史记录仅返回最近 7–14 天 —— 在 **Repository 层**做裁剪，不在聚合层，便于测试与后续调整。

UI 组件：
- `ProgressRing` — SwiftUI 自绘，目标小时数可选；无目标时显示累计总量
- `Heatmap` — 类 GitHub 贡献图，SwiftUI 网格自绘
- `StatCard` / 趋势条 — Swift Charts

---

## 6. 界面与交互（DeeplogApp）

### 6.1 导航结构

`TabView` 3 Tab + 主页面右上角齿轮：

| Tab | 内容 |
|-----|------|
| Home | 当前活跃项目大进度环、今日/本周时长、一键开始/暂停、最近一次记录 |
| Projects | 活跃/归档列表、累计时长、右上角 `+` 新建（触发付费墙判断） |
| Insights | 热力图、周/月趋势、总时长、项目分布 |

二级页面（push/sheet）：项目详情、全屏沉浸计时页、付费墙、Onboarding、设置。

### 6.2 Onboarding（3 步可跳过）

1. 价值页：*See your practice compound over time.* + 进度环示意
2. 创建第一个项目：预设 Language / Instrument / Writing / Coding / Fitness 模板
3. 引导第一次计时：*Start your first session?*

原则：不强制注册、不讲「一万小时成为专家」、可跳过。用 `@AppStorage` 记录 onboarding 完成标记。

### 6.3 设计 Token（以简为美）

- 方案 A（冷峻专注）：深炭黑底 + 低饱和冰蓝 Glacier/Mist Blue
- 方案 B（温润沉淀）：暖米白/深灰底 + 低饱和鼠尾草绿 Soft Sage
- 两套都实现，设置里可切换；跟随系统外观为默认
- Liquid Glass 渐进增强：iOS 26+ 控制层用系统玻璃材质，iOS 17–25 保持实体层级；内容层（进度环/热力图/列表）始终高可读性实体
- 无徽章墙、无彩蛋动画、无鸡汤标语、无断签惩罚

---

## 7. 商业化（StoreKit 2）

### 7.1 模式

免费下载 + 3 天全功能试用 + **$6.99 一次性买断（Non-Consumable IAP）**。

试用方案：端内逻辑控制 3 天（记录首次安装日期 `@AppStorage`，`now - firstLaunch <= 3d` 为试用期），不引入 StoreKit 订阅（避开审核与决策摩擦）；买断后永久解锁。

### 7.2 免费版限制（Repository 层裁剪）

| 功能 | 免费版 | 买断版 |
|------|--------|--------|
| 活跃项目数 | 1 | 无限 |
| 计时与基础统计 | ✅ | ✅ |
| 热力图 | 最近 30 天 | 完整年度 |
| 历史记录 | 7–14 天 | 全部 |
| CSV 导出 | ❌ | ✅ |
| iCloud 同步 | ✅ | ✅ |

### 7.3 付费墙触发点

1. 创建第 2 个项目时（主触发点）
2. 点击完整热力图 / 更早历史 / 导出
3. 试用结束前 1 天与到期首开温和提示

付费墙内容：一句话价值主张 + 3 天试用按钮（试用期内）/ $6.99 购买 / 恢复购买 / 限制说明。

### 7.4 StoreKit 2 实现要点

- `Product` 拉取非消耗型产品；`purchase()` 完成买断；`AppStore.transactionListener` 监听交易
- 恢复购买：`AppStore.sync()`；解锁状态持久化（建议同时存 SwiftData + UserDefaults 双保险）
- 沙盒测试需在真机或 Xcode 沙盒环境完成 → 属于 Phase 5 真机验证项

---

## 8. 系统扩展与数据

### 8.1 WidgetKit

- 小、中两种尺寸：显示当前项目进度环 + 今日时长 + 一键开始（Deep Link 回到 App 计时）
- 通过 **App Group** 共享 SwiftData 容器或轻量快照，Widget 用 DeeplogCore 的聚合函数求值（保证与 App 一致）
- 时间线：系统刷新 + App 写入快照时 `WidgetCenter.reloadAllTimelines()`

### 8.2 CloudKit

- SwiftData `ModelContainer` 配置 `cloudKitContainerIdentifier`，iCloud 同步开关在设置里
- 离线优先：本地 SwiftData 为真相源，CloudKit 后台同步，冲突由系统处理

### 8.3 CSV 导出

- DeeplogData 提供 `exportCSV(sessions, projects) -> String`，包含项目名、开始/结束、时长、备注
- `ShareLink` 或文件导出，买断版可用

---

## 9. 测试策略

| 层 | 内容 | 工具 |
|----|------|------|
| 单元 | 计时引擎（开始/暂停/结束/后台恢复/负时长钳制）、聚合（总时长/区间/热力图/分布）、CSV 生成 | XCTest（纯 Swift，无需模拟器） |
| 视图 | 关键 View 的 `@Observable` ViewModel 状态 | XCTest |
| UI | 创建项目→计时→查看洞察主流程 | XCUITest（模拟器） |
| 快照 | 进度环/热力图渲染 | 暂不做（单人 MVP 从简） |
| 真机 | 后台计时恢复、Widget、CloudKit、StoreKit 沙盒 | Phase 5，采购真机后 |

**门禁**：Phase 4 每个模块完成后跑对应单元测试；Phase 5 全量回归。

---

## 10. 工程与交付

- 仓库：`https://github.com/Rocktier/deeplog`，本地 clone 后建 `Deeplog.xcworkspace`
- 分支：main 受保护，功能分支 + PR；初期单人可直接在 main 迭代，但保留 tag 记录版本
- CI：GitHub Actions（macOS runner）跑 `xcodebuild test` + 归档上传 TestFlight（沿用用户此前已打通的云端构建链路，具体 workflow 在 Phase 4 落地时确认）
- bundle id：待用户确认（建议 `com.rocktier.deeplog`，与 Rocktier 母站域名一致）
- 隐私政策 / Support URL：挂靠 rocktier.com

---

## 11. 规格自审（作者自检）

| 检查项 | 结果 |
|--------|------|
| 占位符扫描 | 仅 bundle id 标注「待确认」，属需用户提供的事实，非规格遗漏 |
| 内部一致性 | 数据模型补入 `lastResumedAt` 与计时引擎一致；3 Tab 与 PROJECT_BRIEF 一致；商业化与基线一致 |
| 范围检查 | 全量 MVP 较大但聚焦单一 App，建议 Phase 4 按模块拆分提交 |
| 模糊检查 | 热力图跨日归属、试用实现方式、聚合裁剪层级均已明确决策 |

**已知开放项（不影响批准，实现前需确认）**：
1. bundle id 最终值
2. GitHub Actions workflow 是否复用此前那套（需看用户此前配置）
3. 真机采购时间点（延后，但 Phase 5 必须有）

---

## 12. 下一步

用户批准本规格后 → 调用 **superpowers-writing-plans** 生成详细分步实现计划 → 用户再次批准 → 进入 Phase 4 编码。
