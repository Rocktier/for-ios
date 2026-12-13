# Bone & Ink — Handoff

> 最后更新：2026-12-13  
> 状态：**Phase 1 原型首稿已出（4 张 PNG）· 待用户反馈改稿；Dispatch 1 第 2–4 项未启动**  
> 长期台账：`task_plan.md` / `findings.md` / `progress.md`（必读）
> 原型目录：`design/prototypes/`（`*.png` / `*.fig` / `*.html` / `generate_prototypes.py`）

---

## 1. 产品定位、命名与受众

- **名称 / 副标题**：`Bone & Ink` / `Living Chinese Characters`（25/30 字符，严禁改回 `Wen` 或裸 `Hanzi`）
- **Bundle ID (拟)**：`com.rocktier.boneandink`
- **一句话本质**：面向非中文母语海外用户的**「汉字拆字 + 甲骨/金文/篆/楷演变」视觉文化探索器**。
- **高付费目标池**：欧美东方美学/正念爱好者、平面设计师、中文初学者、欧美纹身字义确认刚需人群。

---

## 2. 中国风高级 UI 规范与四屏逐屏设计（OpenPencil & SwiftUI 必遵）

> 原则：**做“宋代文人书房 / 宣纸金石”的克制高级中国风，严禁廉价景区大红大绿、俗套龙纹边框、AI 荧光渐变。**

### 2.1 色彩、字体与材质 Token
- **宣纸昼（Warm Xuan Paper Light）**：暖宣纸底 `#F7F3EA` + 淡绢卡面 `#FFFFFF` / `#EFE9DC`（0.5pt `#E2DACB` 细描边）+ 徽墨主字 `#1C1B18` + 次级墨 `#5B574F` + 朱砂印泥高亮 `#B23A2A` + 远山青瓷辅助 `#2E6B62`。
- **松烟夜（Midnight Ink Dark）**：松烟黑底 `#111210` + 乌木卡面 `#1B1C19`（0.5pt `#2A2B26` 细描边）+ 月白主字 `#F2EFE9` + 次级月白 `#A7A298` + 淡朱砂 `#E06B58` + 青瓷 `#5FC8BD`。
- **字体与构图秩序**：
  - 中文主字：优雅宋/楷韵味，搭配淡雅**九宫格 / 米字格虚线（0.08 透明度）**衬底与大量四周留白（立轴呼吸感）。
  - 英文排版：标题 `.serif` 社论风，正文简洁无衬线，年代（`~1200 BCE`）与计数强制 `.monospacedDigit()`。
  - **金石朱砂方印**：仅在主题标签、时代节点或海报落款处点缀小巧朱砂方印，保持锐利几何比例。

### 2.2 核心 4 屏逐屏设计规格（供 OpenPencil 出图 & SwiftUI 实现）

1. **屏 1：Explore（探索首页 `01-explore-home.png`）**
   - 顶部左标题 `Bone & Ink`（Serif）+ 右上角极轻朱砂小胶囊 `Pro` / 设置齿轮。
   - **Hero 卡「今日一字（Glyph of the Day）」**：左半边展示当天汉字 + 甲骨文淡影背景，右半边竖排朱砂小标签 + 英文意象（如 `明 · Bright`）+ 一行入口按钮 `Explore evolution`。
   - **5 大主题 Bento 网格**：`Nature` / `Human` / `Home & Craft` / `Philosophy` / `Seasons`，每张卡右上角附极轻数量与已解锁数（`.monospacedDigit()`），按压带 `PressScale(0.97)` 弹簧回弹。
   - **底部常驻微提示**：非侵入式状态行（如 `15 of 80 characters free`）。

2. **屏 2：Glyph Stage（单字剧场核心页 `02-glyph-stage.png`）**
   - 顶部精简导航：返回 + 简繁切换胶囊（`简/繁`）+ 收藏/分享图标。
   - **中央演进舞台**：全尺寸自适应方形画布（SE 2 上限 ~230pt，Pro Max ~290pt），淡米字格衬底；当该字配齐 `artwork` 意象插画时，右上角浮现 `Glyph / Artwork` 切换胶囊（无图时不显示）。
   - **3000 年时间轴滑块**：紧贴舞台下方，4 档物理刻度（`Oracle` · `Bronze` · `Seal` · `Modern`），拖动时 SVG 轮廓平滑过渡 + `CoreHaptics` 机械棘轮轻震，下方 1 行精炼说明随时代丝滑淡入切换。
   - **渐显信息流（ScrollView 下方，不压迫主舞台）**：
     - 拆字公式横向胶囊（`Sun 日 + Moon 月 → Bright 明`，可点击跳转部首页）；
     - 1 句经典古诗微摘（斜体 Serif + 极淡朱砂引线）+ `Listen` 标准中文朗读胶囊；
     - 文化/纹身避坑说明折叠卡片（`Tattoo & Cultural Note`）。

3. **屏 3：Radical Sandbox（拆字积木与部首家族 `03-radical-sandbox.png`）**
   - 顶部交互拆合卡：点击部首或拖动两枚基础字元触发并合/拆解弹性动画（如 `亻 + 木 ↔ 休`）。
   - 下方同源家族图谱：以当前部首（如 `木 Tree`）为中心节点，网格/横轴展开衍生字卡（`林`、`森`、`休`、`本`、`末`），点击任意衍生字可直达对应单字剧场。

4. **屏 4：Share Studio & Paywall（3D 视差印章诗卡 + 买断墙 `04-share-and-paywall.png`）**
   - **Share Studio**：支持 `3:4` / `9:16` 切换、宣纸昼/松烟夜底色切换；海报内置右上角一枚朱砂「Bone & Ink」小方印、中央大字（或甲骨轮廓 / 意象画）、底部拆解公式与英文释义；拖动触发 `±6°` 3D 视差倾斜 + 相纸高光；导出直接呼出系统 `ActivityShareSheet`（禁套孤立 `ShareLink`）。
   - **PaywallView**：顶部用真实 80 字微缩字格阵列预览（15 字清晰墨迹 + 65 字淡隐宣纸网格）替代干瘪文字；下方 3 条克制权益说明，主按钮突出 **`$7.99 — Buy Once`** + **`80 curated characters at launch · expanding free with future updates`**。

### 2.3 动效与全尺寸底座铁律
- 全库统一 `PressScaleButtonStyle(0.97)` 弹簧回弹；时间轴节点与字数变化使用 `.contentTransition(.numericText())` + 语义 `Haptics`。
- 所有长文切换禁止用 `.segmented`（防 375pt + 多语截断），改用 `.menu` 或自适应胶囊；全呈现边界强制 `applyTheme(_:followSystem:)`；通过 SE 2 (`375×667`) ↔ 16 Pro Max (`440×956`) + AX 大字号校验。

---

## 3. 内容字库与商业化（v1.0 MVP）

- **字量策略（80 字首发 · 免费持续扩充）**：
  - 天象自然（15）：日、月、山、水、火、木、林、森、雨、云、风、星、川、石、土
  - 人与动作（15）：人、大、立、休、从、众、见、言、心、手、目、耳、口、走、舞
  - 居所器物（15）：门、家、室、舟、车、刀、弓、皿、玉、丝、网、衣、书、琴、灯
  - 哲学情感（20）：明、好、安、信、和、仁、道、静、思、忘、悟、爱、友、乐、真、善、空、梦、光、影
  - 时光四季（15）：春、夏、秋、冬、旦、暮、昔、今、年、岁、朝、夕、时、生、长
- **商业化与 ASO**：
  - 免费：15 个核心基础字 + Daily Glyph Widget。
  - Pro 一次性买断（`$7.99–$9.99` US 基准 + 非大陆 PPP 阶梯定价）：即刻解锁 **80 个精选字与部首图谱 + 高清无水印 3:4/9:16 视觉卡/SVG 导出 + 宣纸/松烟多主题**（`80 curated characters at launch · expanding free with future updates`）。
  - ASO Keywords：`chinese,characters,oracle,bone,etymology,calligraphy,kanji,symbol,tattoo,meaning,radical,learn,mandarin`。

---

## 4. 不可破工程红线（继承自 Rocktier iOS 矩阵）

1. **三零隐私底线**：无账号、无订阅制、无第三方追踪/广告/后端；全离线 JSON + 标准化 SVG Path（`data/sample-glyphs.json` 已附 `明/休/月` 样板）；预留 `ja` / `ko` / `zh-Hant` 译注扩展槽。
2. **无 Xcode 全托管发包**：CI/单测/打包/上传走 GitHub Actions `macos-26` + ASC API。
3. **跨应用已验证铁律**：全呈现边界强制 `applyTheme(_:followSystem:)`（防 Sheet 深底黑字）；iOS 导出用原生 `ActivityShareSheet`（禁套裸 `ShareLink`）；StoreKit 2 拉取硬超时 `10s`；通过 SE 2 (`375×667`) ↔ 16 Pro Max (`440×956`) 全尺寸校验；禁止留零引用死文件。

---

## 5. 下一 Agent 立即执行清单（Dispatch 1）

1. **用本机 `openpencil` CLI 出 4 张中国风高保真英文原型**（宣纸昼 `#F7F3EA` + 徽墨 + 朱砂 `#B23A2A` + 青瓷 `#2E6B62`）：
   - `01-explore-home.png`（今日一字 + 5 大主题入口）
   - `02-glyph-stage.png`（九宫格衬底 + 4 阶段时间滑块 + 诗意微摘）
   - `03-radical-sandbox.png`（拆字公式与部首家族网）
   - `04-share-and-paywall.png`（宣纸印章 3D 视差图腾卡 + `$7.99` 买断付费墙）
2. **搭建三层 Swift Package 骨架**：`BoneAndInkCore` / `BoneAndInkData` / `BoneAndInkUI` + `CoreTests` / `DataTests`。
3. **复刻全托管 CI**：移植 `Longown/.github/workflows/`（含 `testflight` / `attach-build`）与 `scripts/sync_localizations.py`。
4. **扩充 80 字标准 SVG 数据包**：基于 `data/sample-glyphs.json` 完成 80 字字源校对、简繁对照、多音字校音与 `artwork` 提示词。

---

## 6. Phase 1 原型首稿进度（2026-12-13 · Dispatch 1 第 1 项已完成）

### 6.1 已交付产物（全部在 `design/prototypes/`）
| 文件 | 内容 |
|---|---|
| `01-explore-home.png` | 今日一字 Hero（甲骨淡影 + 现代字）+ 5 大主题 Bento + `15 of 80 free` 底部状态 |
| `02-glyph-stage.png` | 米字格方舞台 + `Glyph/Artwork` 胶囊 + 4 档时间轴（Oracle/Bronze/Seal/Modern）+ 拆字公式 + 古诗微摘 + `Listen` + 纹身折叠卡 |
| `03-radical-sandbox.png` | `亻+木↔休` 拆合卡 + 木部首家族图谱（林/森/休/本/末） |
| `04-share-and-paywall.png` | 3:4 宣纸海报（朱砂方印 + 大字 + 公式）+ 80 字微缩格阵（15 清晰/65 淡隐）+ 3 权益 + `$7.99 — Buy Once` |

四张均为 393×852 @2x（实 786×1704）英文稿；同名 `.fig` 与 `.html` 为可编辑源，`generate_prototypes.py` 为可复现生成脚本（改脚本重跑即可全量再出图）。

### 6.2 出图链路与硬约束（务必继承，踩坑已验证）
- 链路：`generate_prototypes.py` → HTML → `openpencil import <html> -o <fig> --no-icon-names` → `openpencil export <fig> -f png -o <png> -s 2`。
- **中文文本节点 = 导出卡死**：本机代理环境下，OpenPencil v0.17.0 的 `import` 遇中文可转 `.fig`，但 `export` 时字体回退到不可达的 Noto/Songti，网络重试无限挂起（>5min）。**所有汉字必须用 inline SVG `<path>` 绘制**（脚本内置 30+ 字矢量库 `G`/`ORACLE`），HTML 文本节点保持纯 ASCII。
- **仅 bundled Inter 可用**：本机无可用 serif；本地 TTF（`file://`）与 data-URI `@font-face` 均被 `substitute → Inter`。原型阶段标题 serif 感以字距/字重近似；真实 serif 留到 SwiftUI 真机实现。`--no-icon-names` 避免 iconify provider 联网。

### 6.3 首稿自评待改点（等用户反馈，未动手）
1. `01`：底部留白偏大；Bento 卡文字挤压；Hero 甲骨淡影与现代字重叠；朱砂印为空框（只画了外框）。
2. `04`：80 字格阵中脚本字库未覆盖的字回退为「日」形（需补字库或统一占位符）。
3. `02`/`03`：下半部有余白，下一稿可加密信息或调整垂直节奏。
4. 全局：中文为简笔金石风 SVG（非楷体），属字体约束下的既定取舍，非缺陷。

### 6.4 下一 Agent 接续顺序
1. 收到用户对 4 张原型的修改意见 → 改 `generate_prototypes.py` 重跑出图，直到确认。
2. 原型定稿后，再执行本文件第 5 节 Dispatch 1 的第 2–4 项（Swift Package → CI → 80 字数据包）。
3. 任何新会话先读 `HANDOFF.md` + 三本台账，避免重复踩 OpenPencil 字体坑。
