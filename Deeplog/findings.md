# Findings & Decisions

<!-- 项目的外部记忆。任何发现后更新，尤其是 2 次查看/浏览器/搜索操作后。 -->

## Requirements

来自用户 2026-11-27 的明确要求：
- 把 Grok 与 Gemini 两份报告的核心内容**全部整理出来**
- 在 `/Users/danglei/Documents/vibe coding/iOS/Deeplog`（用户口误说 deeplog，实际目录 Deeplog）组织项目
- 使用 **planning-with-files** 和 **superpowers** 组织
- 当前代码为 0，即将从 0 开始做
- 产品名称已定为 **Deeplog**（本轮二选一决策结论）

完整需求基线见 `docs/PROJECT_BRIEF.md`（唯一事实源）。

## Research Findings

### 来自 Grok 对话记录（31 轮，~/Downloads/grok-ios-hourglass-discussion.md）
- 起点是「有道云笔记 + 滴答清单」融合面向海外收费，Grok 判定竞争极激烈、独立开发者成功概率中低。
- 转向寻找「中国已爆、海外空白」品类，锁定长期主义计时（一万小时类）——中国「一万小时」App 已验证需求与低价会员付费。
- 海外已质疑「一万小时=专家」，必须去伪科学叙事，改讲 deliberate practice / 时间复利可见。
- Grok 主推 Hourglass；用户后续提出「极简、以简为美」后对话因免费额度中断。
- 用户设备约束：仅 2020 M1 MBP，无 iPhone；此前已用 GitHub Actions 成功构建并提交一款简单离线应用到 App Store（审核中）。
- 关键结论：iOS 17+ 最低支持；$6.99 一次性买断；3 天试用；免费版 1 项目；3 Tab + 齿轮设置。

### 来自 Gemini 纪要（~/Downloads/ios.md）
- 收敛为工程级交接文档，六大块：定位/审美/命名/架构数据/变现/技术栈。
- 推翻 Hourglass：重名极多 + 沙漏意象与长期累积相反 → 推 Deeplog / Hourlog。
- 数据模型落到字段级：Project + PracticeSession 两个事实源，其余实时聚合。
- 计时引擎：绝对时间戳（lastResumedAt + accumulatedSeconds），后台/杀进程/跨时区精确还原；支持手动补录。
- 技术栈定案：Swift 6 + SwiftUI / iOS 17+ / 轻量 MVVM + @Observable / SwiftData+CloudKit / WidgetKit+StoreKit 2 / Swift Charts / GitHub Actions + 二手真机。
- 配色两套：深炭黑+冰蓝 / 暖米白+鼠尾草绿；Liquid Glass 渐进增强。

### 本轮新增决策
- **Deeplog vs Hourglass → Deeplog**：deep 挂接 Deep Work/Deliberate Practice 正向语义；造词可占名；符合 Obsidian/Things/Craft 抽象质感路线。Hourglass 重名 + 倒计时意象是硬伤。
- 两份报告合并为 `docs/PROJECT_BRIEF.md`，冲突处已裁决（第 9 节）。
- **真机方案 → 先用模拟器开发，晚点再买真机**（用户 2026-11-27 确认）：先在模拟器完成功能开发，TestFlight/上架前再采购真机验证后台计时、小组件、CloudKit、StoreKit。风险：后台/小组件问题延后暴露，需在 Phase 5 预留充分真机验证时间。
- **账号与仓库状态 → 开发者账号已有，GitHub 仓库未建**（用户 2026-11-27 确认）：bundle id 待定，仓库初始化 + GitHub Actions 工作流需纳入 Phase 4 前置步骤。
- **MVP 范围 → 全都要，一次做到位**（用户 2026-11-27 确认）：第一阶段包含计时+项目+洞察+WidgetKit 小组件+Onboarding+iCloud 同步+CSV 导出+付费墙+买断，一次跑通完整审核与商业闭环。
- **GitHub 仓库 → 已建好且为空**：`https://github.com/Rocktier/deeplog`（用户 2026-11-27 提供）。已用 `git ls-remote` 验证可访问、无 refs，从 0 起步。
- **工程架构 → 方案 A（SwiftPM 本地包 + 单 App Target）**（用户 2026-11-27 确认）：拆 DeeplogCore（纯 Swift 计时/聚合逻辑）、DeeplogData（SwiftData/CloudKit）、DeeplogUI（共享组件）；Widget 单独 target 依赖 Core+Data。核心诉求：计时引擎与聚合逻辑只有一份实现。

## Technical Decisions

| Decision | Rationale |
|----------|-----------|
| 采用 Deeplog 命名 | 见上，挂接海外正向语义、可占名 |
| PROJECT_BRIEF 作为唯一事实源 | 两份报告有冲突，需要单一裁决后基线 |
| 遵循 superpowers 门槛：先设计后编码 | 用户明确要求用 superpowers；其硬性规则禁止未经批准写码 |
| planning 三件套放项目根目录 | planning-with-files 规范 |
| SwiftData + CloudKit（无自建后端） | 隐私优先、自动 iCloud、降低运维成本 |
| 绝对时间戳计时 | 不依赖前台累加，后台/杀进程/跨时区可靠 |

## 本地验证技术（2026-11-28 会话新增）

- **UI 包本地编译验证**：DeeplogUI Package.swift 声明 `.macOS(.v14)` 平台，SwiftUI 组件 API 在 macOS 14 与 iOS 17 一致，`swift build --package-path Packages/DeeplogUI` 可提前抓类型/语法错误（实测通过）。
- **App 层部分本地验证**：`swiftc -typecheck -swift-version 6 -target arm64-apple-macosx15.0 -sdk <CLT MacOSX.sdk> -I <已构建子包 Modules 目录> Sources/DeeplogApp/AppModel.swift ...` 可查类型与并发错误；**不含 @Model 宏的文件才能过**（CLT 无 SwiftDataMacros 插件，Persistence.swift 交给 CI 验证）。
- **App 暂停语义（依规格 4.2）**：暂停 = 并入累计 + 清 lastResumedAt，会话保持打开可恢复；结束才置 endedAt。全局同时最多一个运行会话。
- **引擎调用用当下 Date()**：显示用 `now`（ticker 每秒写），状态转移不用它，避免前台恢复瞬间最多 1 秒的误差。
- **SwiftData + CloudKit 实体约束**：所有属性必须有默认值或可选、禁用 @Attribute(.unique)。
- **持久化错误不静默吞**：AppModel.lastError 状态 + do/catch，视图据此提示。

## 页面设计工作流（用户 2026-11-28 决定）

- 页面代码动工前，用本机 **OpenPencil**（`/Applications/OpenPencil.app` + CLI `~/.npm-global/bin/openpencil` v0.17.0，支持脚本驱动画布/导出/lint）出设计稿，多轮打磨后再写 SwiftUI。
- 待设计页面：Home、全屏计时、Projects、项目详情、Insights、Settings、Paywall、Onboarding（3 步）、Widget 小组件。
- 配色两套（Palette glacier / sage）在稿子里都要体现。
- 设计稿：`docs/design/deeplog-ui-draft.fig` + 可复现脚本 `docs/design/draft-01-home-timer.js`（Home/Timer v0.2 已过 HIG 自查）。
- OpenPencil 实操备忘：`eval --stdin` 无 stdout（用 `eval -c 'return ...'` 取值）；PNG 导出有渲染延迟（脚本跑完 sleep ≥3s 再导）；zsh 不分词，多 ID 用 `cut -d' ' -fN`；arcData innerRadius 渲染不可靠，进度弧用「描边 + dashPattern + relativeTransform 旋转 90°」实现；文本节点树里 name 不自动同步 characters。

## ASC 全自动化 + Release 排障记录（2026-11-28）

**ego-browser 自动化成果**：ASC 登录（用户 handOff 一次）→ API Key 复用本机现成 .p8（`72YZB3ALG2`，Admin，实测 JWT 验证通过）→ gh secret set ×4（KEY_ID/ISSUER_ID/PRIVATE_KEY/TEAM_ID `7384875SK5`）→ bundle ID 注册（API）→ iCloud 容器创建（portal DOM 自动化）。

**环境硬限制（多次踩坑后确认）**：ASC 新版页面（profile / apps/new / App 详情部分路由）在 Ego 浏览器里 canvas 渲染失败——DOM 有时活着（列表页 39KB 可读写）、有时整页空壳；开发者后台 Identifiers 页面 DOM 正常。**App 记录创建与 App Groups 注册被迫 handOff 用户**（团队密钥 403 禁 CREATE 是 Apple 政策，个人密钥页画不出来）。

**Release 五连排障**（每轮 pipefail 前后）：
1. #2 Archive 失败：App ID 缺 iCloud/App Groups 能力（供应描述档与 entitlements 不匹配）→ 用户 portal 配置
2. `| tail -30` **吞掉 xcodebuild 退出码**（管道默认取末命令码）→ 工作流加 `set -o pipefail`，真错现形
3. Export 前缺 `build/` 目录 → `mkdir -p build`
4. #4 暴露真错：SwiftPM 包无 platforms 声明 → 设备归档默认 **iOS 12.0**，async 代码编译失败 → DeeplogCore/Data 补 `platforms: [.iOS(.v17), .macOS(.v14)]`
5. #5 取消（种子数据漏 try）→ #6 带 try 修复运行中
- 教训：CI 里 xcodebuild 管道必须 pipefail；本地 typecheck 子集每次都能抓到 1-2 个真错（frame 重载混用、seed 类型），值得持续跑

**App Store 命名**：「Deeplog」全局被占（占名测试失败，Brief 预警过）→ 商店名 **「Deeplog - Practice Timer」**（App 记录已建，App ID 6840284722）；设备名/品牌仍为 Deeplog（Display Name 不查重）。备选名单见 findings 上文。

**IAP**（网页 DOM 自动化 + 用户一次 handOff 表单）：Non-Consumable `com.rocktier.deeplog.pro`，$6.99 基准美国（172 地区自动换算），en-US 本地化（显示名 Deeplog Pro，描述 52 字符），销售范围 174/175（剔除中国大陆）。审核截图待 CI 截图 job 产出后补传。

**App 供应情况**：174/175（App Availability API 语义），剔除中国大陆 ✓，未来新增地区自动可用 ✓。

**可用性注意**：ASC 网页保存会把当时的勾选状态整个持久化——务必全勾完再点 Save（本次 capability 勾选被 Save 清空过一次，用户重配）。

## iPhone 配色主题系统（用户 2026-11-28 提出，已实现）

- 需求：用户用不同颜色 iPhone 时能找到贴合自己设备配色的主题。
- **Theme 目录（DeeplogUI/DesignTokens.swift）8 款**，显示名用诗意命名（2026-11-28 用户要求），id 保持稳定兼容存储：
  - 深色：Blue Hour（Midnight）、Nocturne（Deep Purple）、Eclipse（Space Black）、Golden Hour（Desert Titanium）
  - 浅色：Sage（Green）、Dawn（Sierra Blue）、Lamplight（Starlight）、First Blush（Pink）
  - 命名家族 = 「光的时刻」，扣「让时间可见」定位；Blue Hour / Golden Hour 摄影成对；Nocturne 呼应音乐示例；Sage 双关智者；Eclipse 呼应进度环视觉。
- 每款 = 底色外观（light/dark，带 2–4% 色相倾向）+ 低饱和 accent；buttonText 统一近黑（所有 accent 亮度均通过对比）。
- **迁移兼容**：旧存储值 glacier→Blue Hour(旧glacier值)、sage→Sage（`Theme.resolved`，id 不变）。
- **选择入口（已出稿）**：① 设置 → Appearance 网格（浅/深两组、点击即时生效）② Onboarding「Make it yours」步（可跳过）③ Follow System Appearance 开关（浅/深各记最近选择）。
- 设计稿：Theme Gallery 卡 + Appearance 页 + Onboarding 选色步（画布第二/三行，与代码目录一致）。
- 环境键更名：`\.palette` → `\.theme`（无存量消费者，安全）。

## Grilling Round 1 已定决策（2026-11-28 用户确认）+ Best Minds 裁决

**Round 1（12 项，全部按推荐答案定案）**
1. 结束计时 → 弹确认 sheet（时长回顾 + 反思备注 + Save/Discard）
2. 离开计时页 = 会话继续跑，Home 呼吸圆点提示
3. Deep Mode 完成：环收拢 → ✓ + "45 min invested" + 轻触觉，静音庆祝
4. interrupted 会话：详情列表灰色小字，无惩罚视觉
5. Deep Mode 时长 25/45/60/自定义 四档
6. Deep Mode 入口只在计时页
7. Home 当前项目：计时中优先 → 最近有动态 → 排序第一；Home 内横向切换器
8. Projects 手动长按拖拽排序
9. 归档项目：列表底部可折叠分组，不计活跃数
10. Insights：总时长+活跃天数 → 热力图 → 本周趋势 → 分布
11. Widget v1 只做 systemSmall（项目名+环+running 呼吸）
12. Onboarding 4 步：价值 → 选色 → 建项 → 引导计时，可跳过

**Grilling Round 2 已定决策（2026-11-28 用户确认，7/7 推荐方案）**
1. focus 录入：计时页自动聚焦一次（键盘弹起一次可跳过）；Deep Mode 在配置 sheet 填；Home Start 零摩擦
2. Discard = 会话完全丢弃不写库 + 系统级二次确认（"This time won't be saved"）
3. 补录入口只在项目详情页右上角「+」
4. Settings 7 项：Appearance / iCloud 状态 / Export CSV / Restore / Deep Mode & Guided Access 说明 / Privacy Policy / Version
5. Paywall 克制版：价值主张 + 三条对比清单 + $6.99 按钮 + Restore + 试用细则；无倒计时无促销横幅
6. Deep Mode 配置 sheet：四档分段 + focus 输入 + Start 按钮 + 中断说明行
7. 详情页四段：头部（名+goal+小环）/ 统计行（总/本月/连续天数）/ 会话时间线（按天分组）/ 导航栏编辑+补录

**Best Minds 裁决（Ericsson/Newport/Rams/Ive 复核，用户 2026-11-28 批准执行）**
1. ⭐ 会话加可跳过「focus」一行（今天练什么）；结束反思进 sheet → PracticeSession 增 focus/deepMode/plannedMinutes 字段（25/26 测试绿）
2. ⭐ Home 最近记录卡 → 一行 caption "Last: Yesterday · 45 min"（本质减法）
3. 分享海报 Phase 2，定调 record for yourself；永远不做 streak
4. 默认主题 Blue Hour（代码默认值本就是 midnight ✓）
5. Deep Mode 留白维持

## 「一万小时」品类拆解（2026-11-28 调研，对照 Deeplog 范围）

代表应用：iHour·时间投资（少数派 3.0 评测）、App Store「一万小时」系（专注打卡计时器 / 技能追踪）。来源见会话记录。三档结论：

**已覆盖**：手动打卡补录、心流导向正计时（iHour 同样摒弃番茄钟休息）、统计图表、CSV 导出（iHour 无）、深色模式（iHour 缺失）、小组件（已规划 Task 10）、多端预留。

**值得吸收（按优先级）**：
1. **报表分享图**（日/周/月累计海报，分享社媒）——海外 IG/X 分享是免费增长引擎；Insights 批次加「导出分享卡」
2. **温和连续天数**（当前/最长投入天数，不清零不羞辱）——无焦虑原则下可做；详情页展示
3. **定时提醒**（本地通知，周期性温和提醒开始计时）——第二阶段
4. **里程碑庆祝**（克制版成就：项目达 100h 时环上一次性庆祝 + 触觉，不做徽章墙）
5. **离开计时页召回通知**（Deep Mode 专属：离开后推送提醒返回，iHour 的防退出手段）

**刻意不做（与定位冲突）**：怪兽图鉴/游戏化收集（违背克制美学）、徽章墙（brief 已裁决）、社区广场（隐私优先、单人工具）、番茄钟（品类定位差异，iHour 亦摒弃）、自定义背景图（干扰内容层）。

**后置观察**：iPad/macOS 端、Apple Watch（Phase 3）、AI 复盘总结（新趋势，观察即可）、每日配额（targetHours 之外的子目标，第二阶段评估）。

**Color**
- 自定义色必须提供 light/dark + 增强对比（Increase Contrast）变体 → DesignTokens 待补 increased-contrast 档
- 次级文字对比度：对齐系统 secondaryLabel（深色下约 60% 白），不用 <0.55 的灰色小字；placeholder 可低至 ~0.4
- 强调色克制：一屏只给一个控件上强调色底（主操作）；次级操作用强调色文字；不把强调色同时用于多个控件底色
- 不用颜色单独传达信息（配合文字/图形）；避免硬编码系统色值（实现用语义色/自定义 Token）
- 文案与 UI 全英文（海外市场）

**Motion**
- 动效有目的、可取消、勿装饰；频繁交互（每秒跳字）不加动画
- Home→Timer：进度环 hero morph（matchedGeometryEffect，spring ≈350ms）；Reduce Motion → 交叉淡入
- 计时跳字：monospacedDigit 无动画；环只在开始/暂停/结束状态变化时动画
- 按钮按压 scale 0.96 + 轻触觉；SF Symbol 可用 symbolBounce 微动效
- 触控目标 ≥44×44pt；Tab 图标用 SF Symbols（house / folder / chart.bar / gearshape）

## Issues Encountered

| Issue | Resolution |
|-------|------------|
| 用户说的目录名 `deeplog` 与实际 `Deeplog` 大小写不符 | 以实际目录 `Deeplog` 为准 |
| 两份报告命名冲突（Hourglass vs Deeplog） | 本轮明确裁决为 Deeplog，写入 PROJECT_BRIEF 第 9 节 |
| superpowers 要求批准 vs 用户想立即开工 | 遵守技能门槛：本轮先出设计规格，待用户批准后再进入实现计划 |
| 1.3 体验审计：`TimerView` / `DeepModeView` 在 `isPaused` 时禁用结束按钮，且 `AppModel.endTimer` 只认 `runningSession` | 新增 `activeSession`（`runningSession ?? openPausedSession`），解除暂停态禁用，支持暂停后直接结算或丢弃 |
| 1.3 体验审计：`EndSheetView` 展示 `session.accumulatedSeconds`，运行中直接结束时漏算当前运行段 | 改用 `TimerEngine.totalSeconds(of: session, at: app.now)` 与实态对齐 |
| 1.3 视觉审计：`ProgressRing` 在无目标时画 `1.0` 满环，与「100% 达成目标」混淆；`TimerView`/`DeepModeView` 含冗余装饰与强弹键盘 | 无目标改虚线刻度环；删假 Home indicator 与 `(immersive · no tab bar)`；取消强制自动弹键盘，Home 顶栏补项目切换 `Menu` |
| 1.3 第一性颜色裁决：`HomeView` 环用 `theme.accent` 而 `ProjectDetailView` 环用 `ProjectAccent` | 进度环与主按钮统一归属「App 主题氛围」（`theme.accent`）保一屏一色；`ProjectAccent` 专注多项目区分（列表圆点 + Insights 分布条） |
| 1.3 HIG/ponytail 修复：44pt 热区缺失、详情页重复数字与标题、CSV 空中间 sheet、Paywall 无商品错走 restore、缺 Reduce Motion 与表单校验 | 全部落码修齐：`ActivityShareSheet` 直弹、合并 Paywall 按钮并重拉/报错、补齐 44pt 热区与 `accessibilityLabel`、接入 `accessibilityReduceMotion` 与目标小时校验 |
| 1.3 排序回归：删 `EditButton()` 后 `List.onMove` 永不进入编辑态 | `onMove` 在 iOS 上只承认编辑态拖拽，非编辑态长按松手不落库；页脚文案却仍承诺长按拖拽。改为长按进 `EditMode` + 编辑态 Done，未在真机验手势命中 |
| R2Q1 决策反转：计时页不再自动聚焦焦点框 | 1.3 改成「点击才弹键盘」，理由是 AX 大字号下键盘吃掉半屏；`findings` 原 R2Q1 条款已过期，以本行为准 |
| 桌面交互式 Widget 的前置成本被低估 | widget 内 `Button(intent:)` 的 intent 在**扩展进程**执行；`Persistence.makeContainer()` 未走 App Group → 扩展会开自己的空库。要做须先把 SwiftData store 迁进 App Group 并处理存量迁移与 CloudKit 承接 |
| `matchedGeometryEffect` 跨不过 `fullScreenCover` | Home→Timer 目前是 fullScreenCover，两端不在同一视图树，namespace 共享无效。要空间连续感得先改呈现方式（ZStack/overlay 自绘） |
| `normalized()` 只判空却返回原串 | 焦点/备注的首尾空白原样入库，再流进海报、CSV 与分享文案。由 `TimerFlowTests.testFocusCanBeEditedWhilePaused` 在 CI 抓到；已改为返回 trim 后的串 |
| CSV 导入的三套表头 | Toggl（`Start date`+`Duration`）、通用（`Date`+`Duration`）、自有导出（`startedAt`+`hours`）。`hours` 按小时读，`duration`/纯数字按分钟读——两种单位不能混 |
| 孤儿暂停会话 | `startTimer` 只 `pauseTimer` 旧会话，不结束它；之后无入口结算，但 `totalHours` 仍计入其 `accumulatedSeconds`。数字虚高且用户无法撤销，待产品决策（自动结束 or 提供入口） |
| 1.3–2.0 路线裁决：对标 App Store 顶级独立应用后的演进优先级 | 独立开发约束下不盲目扩端：① 1.3 先做高 ROI 的交互式 Widget、StandBy、Core Haptics 与空间转场，并补真机沙盒验签；② 1.4 补月度回顾、时段洞察、日韩德中本地化与 JSON 备份；③ 2.0 商业化跑通后再启 macOS / Watch |

## Resources

- Grok 对话记录：`/Users/danglei/Downloads/grok-ios-hourglass-discussion.md`
- Gemini 纪要：`/Users/danglei/Downloads/ios.md`
- 项目基线：`/Users/danglei/Documents/vibe coding/iOS/Deeplog/docs/PROJECT_BRIEF.md`
- planning-with-files 技能：`~/.workbuddy/skills/planning-with-files/`
- superpowers-brainstorming 技能：`~/.workbuddy/skills/superpowers-brainstorming/`

## Visual/Browser Findings

<!-- 本轮无浏览器/图片操作。Grok 生成的概念图未随文本导出，仅保留文字描述。 -->

---

## 1.6 动效精雕（2026-12-09）

- **按压样式必须自带命中形状**：自定义 `ButtonStyle` 只改 `scaleEffect` 时，按钮的点击区域会缩成标签实际绘制范围；`PressScaleButtonStyle` 需在 label 上加 `.contentShape(Rectangle())`，否则小字号/大字号下都出现「看着能点、点不到」。这是 `8275ef6` 修的第二个问题。
- **`numericText` 只给会变的数**：计时秒数、Deep Mode 倒计时、结算数字加 `.contentTransition(.numericText())` + 0.2s 补间；静态标签不加，避免每秒重排。
- **动效守卫是两把锁**：`AmbientMotion.isUITesting`（防 XCUITest 等空闲卡死）与 `accessibilityReduceMotion`（尊重系统减弱动态）。两者缺一，UI 测试或无障碍任一环境会翻车。
- **分支 push 不跑 CI**：`ci.yml` 的 `push` 只监听 `master` / `main`；feature 分支必须 `gh workflow run ci.yml --ref <branch>` 才能跑 5-job，别把「没触发」当成「没配置」。
- **1.6 发版参数已固化**：`scripts/asc_release.py` 默认 `ASC_VERSION=1.6`、`ASC_BUILD=9`；`What's New — 1.6` 已进 `appstore-copy-i18n.md`（9 语，`pl` 回落英文）。
- **`screenshots` artifact 是发布前必看件**：run `48261620945` 产物 `appstore-screenshots` 4.0MB；动效改动不会改变静态截图内容，但仍需确认 18 屏无布局回归。
- **ITMS-90725 是已知前瞻警告**：Xcode 26.5 / iOS 26.5 SDK 上传会收到，`delivery was successful`；2027-04 起必须 iOS 27 SDK，届时换 Xcode 27 runner 重打包即可。1.5 build 8 与 1.6 build 9 都带此警告正常 `VALID`。

---

*2-Action Rule：每 2 次查看/浏览器/搜索操作后立即更新本文件。*
