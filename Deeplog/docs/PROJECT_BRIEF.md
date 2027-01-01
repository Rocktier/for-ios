# Deeplog 项目基线（两份讨论纪要合并版）

> 本文件是 Deeplog 项目的**唯一事实源（Single Source of Truth）**，由两份讨论纪要合并提炼而成：
> 1. **Grok 记录**：`~/Downloads/grok-ios-hourglass-discussion.md` — 31 轮原始问答，覆盖从市场验证到上架策略的完整推演
> 2. **Gemini 纪要**：`~/Downloads/ios.md` — 结构化交接文档，已收敛到工程级约束
>
> 合并日期：2026-11-27。冲突处以 Gemini 纪要 + 最新命名决策（Deeplog）为准，并在「冲突裁决」一节标明。

---

## 0. 一句话定义

面向**中国大陆以外全球市场**的极简 iOS 长期投入追踪工具：不喊「一万小时成为专家」，只做一件事——**让长期刻意练习与时间复利变得可见**（*See your deliberate practice compound / Long-term progress, made visible*）。

---

## 1. 产品定位与商业逻辑

### 1.1 立项推演链（Grok 记录的核心脉络）

| 阶段 | 讨论内容 | 结论 |
|------|---------|------|
| 起点 | 「有道云笔记 + 滴答清单」融合，面向海外收费 | 方向对但竞争极度内卷，Notion/TickTick/Apple 原生已覆盖主流场景，独立开发者成功概率中低 |
| 转向 | 找「中国已爆、海外空白」的品类 | 锁定**长期主义计时（一万小时类）**——中国有「一万小时」App 验证过需求与付费，海外以短期专注（Forest/Pomodoro）为主，长期积累叙事存在空位 |
| 定位修正 | 海外用户已质疑「一万小时=专家」 | **去伪科学叙事**，改讲「deliberate practice / 时间复利可见」 |
| 命名 | Grok 主推 Hourglass | Gemini 推翻：Hourglass 重名极多、沙漏意象=短期倒计时，与长期累积相反 → **改推 Deeplog / Hourlog** |
| 收敛 | 用户确认二选一 | **Deeplog**（本轮决策，见第 2 节） |

### 1.2 北极星指标

- 让用户**愿意下载并开始用**（低门槛、无焦虑、无强制注册）
- 让用起来的人**愿意付费**（$9.99 一次性买断，核心转化卡点=多项目）
- 体验**符合海外习惯**（清晰、克制、不打扰、专业感）

### 1.3 产品线边界

- **独立产品**，不作为 rocktier.com 等功能分支，避免品牌认知割裂。
- 官网母站仅承接 Privacy Policy 与 Support URL。

---

## 2. 命名决策：Deeplog

**决策：Deeplog**（2026-11-27 用户与 AI 共同确认）

| 候选 | 状态 | 理由 |
|------|------|------|
| **Deeplog** | ✅ 采用 | `deep` 直接挂接 Deep Work / Deliberate Practice 的海外正向语义；造词可占名、能积累品牌资产；符合 Obsidian/Things/Craft 的抽象质感路线 |
| Hourglass | ❌ 弃用 | App Store 计时类重名极多拿不到唯一主标题；沙漏=倒计时=消耗，与「长期累积」意象相反 |
| Hourlog | 备选 | 零理解成本，避开重名，但品牌质感略弱于 Deeplog |
| 其他 | 备选 | Spanlog / Chronolog / Stratalog / Craftlog / Dialog（Dialog 需副标题强说明，避免误认聊天工具） |

**命名策略**：透明词根 + `-log` 后缀，让英语母语者 1 秒理解记录工具属性。
**副标题**：塞入高频搜索词，如 *Deliberate Practice Timer* 或 *Long-Term Progress Tracker*。
**风险提示**：Deeplog 无搜索量，流量靠 Product Hunt / Reddit；占名需在 App Store Connect 后台最终验证。

---

## 3. 设计美学：以简为美

- **视觉只留「时间与呼吸」**：大面积留白或深色背景；砍掉徽章墙、花哨彩蛋、鸡汤标语、多余边框。
- **克制配色**（规避高饱和暖金，贴合近期 iPhone 审美）：
  - 方案 A（冷峻专注）：深炭黑底 + 低饱和浅冰蓝（Glacier / Mist Blue）
  - 方案 B（温润沉淀）：暖米白或深灰底 + 低饱和鼠尾草绿（Soft Sage）
- **Liquid Glass 渐进增强**：内容层（进度环/热力图/列表）保持实体高可读性；控制层（底部/顶部栏）在 iOS 26+ 适配系统玻璃质感，iOS 17–25 优雅降级。
- **无焦虑交互**：不设断签清零；目标小时数可选（支持纯累计模式）；计时结束一键完成，笔记/标签可选。

---

## 4. 信息架构

### 4.1 页面结构（3 Tab + 顶栏设置）

- **Home（首页）**：当前活跃项目大进度环、今日/本周投入、一键开始/暂停、最近一次记录
- **Projects（项目）**：活跃/归档列表、累计时长与进度、右上角 `+` 新建（触发付费墙判断）
- **Insights（洞察）**：年度/近期热力图、周/月趋势、总时长与项目时间分布
- **Settings（设置）**：从底部 Tab 移除，置于主页面右上角**齿轮图标**（外观、iCloud 同步、CSV 导出、恢复购买、隐私政策）
- **二级页面**：项目详情、全屏沉浸计时页、付费墙、3 步可跳过 Onboarding

### 4.2 Onboarding（3 步可跳过）

1. 价值页：*See your practice compound over time.* + 简洁进度环/热力图示意
2. 创建第一个项目：预设 Language / Instrument / Writing / Coding / Fitness 模板
3. 引导第一次计时：温和提示 *Start your first session?*

原则：不强制注册、不讲「一万小时成为专家」、文案克制专业、可随时跳过。

---

## 5. 数据与计时内核

### 5.1 极简数据模型（只有两个事实源）

其余进度环、热力图、趋势图全部由记录**实时聚合计算**，不冗余存储：

```
Project（长期投入项目）
  id, title, targetHours(可选), accentKey, sortOrder, isArchived, createdAt

PracticeSession（单次投入记录）
  id, projectId, startedAt, endedAt, accumulatedSeconds, note(可选), createdAt
```

### 5.2 计时引擎核心规则

- **绝对时间戳**：不依赖前台每秒累加，记录 `lastResumedAt` + `accumulatedSeconds`；切后台/锁屏/杀进程/跨时区后按时间差精确还原。
- **实时落盘**：运行态实时持久化防丢失。
- **手动补录**：支持补充/微调历史记录，应对「忘记点开始」。

---

## 6. 商业化

| 项 | 决策 |
|----|------|
| 模式 | 免费下载 + 3 天全功能试用 + $9.99 一次性买断（Non-Consumable IAP） |
| 试用实现 | 端内逻辑或 $0 非消耗型内购控制 3 天，首版不引入订阅（避开审核与决策摩擦） |
| 免费版限制 | 活跃项目最多 **1 个**（核心转化卡点）；计时与基础统计全开；热力图仅 30 天、历史仅 7–14 天；CSV 导出仅买断版；iCloud 同步保持开放 |
| 付费墙时机 | ① 创建第 2 个项目时（主触发点）② 查看完整热力图/更早历史/导出 ③ 试用结束前 1 天及到期首开温和提示 |
| 定价理由 | 2.1 起 USA 基准价由 $6.99 上调到 $9.99（Watch 版是这一版的主要卖点）；其余 18 区保留手动 PPP 阶梯，不跟随 Apple 自动定价 |

---

## 7. 技术栈

| 维度 | 选型 | 说明 |
|------|------|------|
| 语言/框架 | Swift 6 + SwiftUI | 声明式、原生契合新系统视觉 |
| 最低系统 | iOS 17.0+ | 兼顾覆盖；2026 年 iOS 17 覆盖绝大多数设备 |
| 架构 | 轻量 MVVM + `@Observable` | 清晰边界，不过度工程化 |
| 数据/同步 | SwiftData + CloudKit | 无自建后端、隐私优先、自动 iCloud |
| 系统扩展/内购 | WidgetKit + StoreKit 2 | 桌面小组件、试用解锁、恢复购买 |
| 图表 | Swift Charts + SwiftUI 自绘 | 定制热力图与进度环 |
| 构建验证 | GitHub Actions + 二手真机 | 云端编译打包上传 TestFlight；真机验证后台计时/小组件/手感 |

> **设备现状（关键约束）**：用户仅有 2020 M1 MacBook Pro，**无 iPhone**。此前已用 GitHub Actions 成功构建并提交过一款简单离线应用到 App Store（审核中），云端构建链路已打通，但本项目的后台计时/小组件/CloudKit/StoreKit 必须真机验证。

---

## 8. 演进路线

- **第一阶段（MVP）**：iPhone 核心闭环，做精做稳，快速走通 App Store 审核与上架。第一版即做成可上架的完整产品，先跑通流程再迭代。
- **第二阶段**：深化洞察图表、Shortcuts / 锁屏 Live Activity。
- **第三阶段**：Apple Watch 独立体验及后续跨平台（Android）。

---

## 9. 冲突裁决（两份纪要不一致处）

| 议题 | Grok 记录 | Gemini 纪要 | 最终裁决 |
|------|-----------|-------------|----------|
| 产品名 | Hourglass | Deeplog / Hourlog | **Deeplog**（本轮确认） |
| 沙漏意象 | 认为视觉好做 | 认为与长期累积相反 | 采用 Gemini 判断 |
| 数据模型 | 概念性讨论 | 字段级定义（2 个事实源） | 采用 Gemini 字段定义 |
| 计时引擎 | 未细化 | 绝对时间戳方案 | 采用 Gemini 方案 |
| 技术栈 | 讨论 iOS 17+ / 设备限制 | 全栈选定 | 采用 Gemini 全栈 |
| 商业模式 | $6.99 + 3 天试用 + 1 项目 | 完全一致 | 无冲突（2.1 起 USA 基准价上调至 $9.99） |
| 页面架构 | 4 Tab→用户要求改齿轮 | 3 Tab + 齿轮 | 无冲突，采用 3 Tab |

---

## 10. 待决事项（Open Questions）

以下为进入编码前需你拍板的关键项（superpowers 流程会逐条澄清）：

1. **真机验证方案**：是否现在采购二手 iPhone（Grok 建议 iPhone XR/XS 或 11/12，Gemini 建议 11/12）？还是先用模拟器+TestFlight 众测？
2. **bundle id / 开发者账号**：是否已有 Apple Developer 账号（$99/年）？bundle id 用 `com.<你的域名>.deeplog`？
3. **仓库托管**：GitHub 仓库是否已建？私有还是公开？
4. **构建产物**：是否沿用之前那套 GitHub Actions 工作流？
5. **MVP 范围确认**：第 8 节第一阶段范围是否就是首个可上架版本的全部内容？
