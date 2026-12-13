# Bone & Ink — Findings

> 记录设计、命名、审核规避与工程实践中的关键发现，供跨会话直接复用。

## 1. 命名与 ASO 实证（2026-12-13）
- **`Wen` 必须避坑**：英文词典中 `wen` 为实词，意为「粉瘤 / 皮脂腺囊肿（sebaceous cyst）」，绝不可用作面向欧美美学圈的品牌名。
- **`Hanzi` vs `Chinese Characters`**：泛欧美文化/纹身/设计用户搜索 `Chinese characters`、`Chinese symbols`、`Oracle bone`，极少搜 `Hanzi`。主副标题 **`Bone & Ink` / `Living Chinese Characters`（25/30 字符）** 无任何负面联想且吃满核心词根。

## 2. 防 4.3 电子书套壳与盈利策略（2026-12-13）
- **为何放弃纯诗词**：唐诗/古诗背景与用典跨度过大，老外完全依赖翻译，极易被 Apple 按 Guideline 4.3（静态电子书）拒审。
- **字源演变 + 拆字壁垒**：「时间轴形变滑块（Oracle → Bronze → Seal → Modern）」+「部首积木网络」+「Daily Glyph Widget」构成电子书/网页无法替代的交互壁垒。
- **80 字 + 持续更新话术合规边界**：v1.0 首版严选 80 个零争议汉字（质 > 量），Paywall 宣传 **`80 curated characters at launch · expanding free with future updates`**。即刻交付 80 字完整体验 + 免费获赠后续扩充，既抬高买断转化率，又避免 Apple 禁止仅靠未实现未来承诺收费的红线。

## 3. 继承自 Deeplog / Longown / RealWuhan 的工程铁律
1. **ThemeKey 边界防丢失**：所有 `.sheet` / `.fullScreenCover` 必须显式包裹同源 `applyTheme(_:followSystem:)`（严防回落深色默认值 + 浅色系统字导致「深底黑字」）。
2. **原生导出面板**：iOS 导出图片/文件禁止套裸 `ShareLink` 进 `.sheet`（会出现无关闭键的孤立白页），统一用 `UIActivityViewController` 封装的 `ActivityShareSheet`。
3. **StoreKit 2 稳定性**：商品拉取硬超时设 `10s`（兼容国内网络沙盒抖动与 UI 测试窗），并提醒 IAP 剔除中国大陆时必须用美区沙盒号测试；提审时 IAP 与 App Version 必须同一提交单（防 3.1.1）。
4. **全尺寸覆盖**：任何写死固定尺寸的海报/容器/Picker 必须过 375pt（SE 2）与 440pt（16 Pro Max）验证；禁止长文模板使用 `.segmented` Picker。
5. **孤立死文件零容忍**：App 正式包内不留零引用视图文件与硬编码路径，避免触发 Guideline 5.6 误判。

## 4. 中国风 UI 视觉与防俗套共识（2026-12-13）
- **取宋代文人书房与金石印章的克制美学**：以宣纸暖白（`#F7F3EA`）、松烟墨黑（`#111210`）、朱砂印泥（`#B23A2A`）、青瓷（`#2E6B62`）配合极淡米字格衬底与大留白，避免景区大红大绿、繁复龙纹边框或 AI 荧光渐变。
- **意象插画（`artwork`）预制管线**：后期批量用 ChatGPT/生图模型生成「汉字×实体水墨意象融合」插画离线随包发布，不连线上生图 API；无图时自动隐藏切换入口，严禁空白占位符。

## 5. OpenPencil CLI 出图硬约束（2026-12-13 实测）
- **中文文本节点 = 导出卡死**：本机代理下，`openpencil import` 遇中文文本虽能转 .fig，但 `export` PNG/SVG 时字体回退到不可达的 Noto/Songti，网络重试无限挂起（>5min 不出图）。解法：**汉字一律用 inline SVG `<path>` 绘制**（`design/prototypes/generate_prototypes.py` 内置 30+ 字矢量库），HTML 文本保持纯 ASCII。
- **字体只有 bundled Inter**：本机无可用 serif；本地 TTF（`file://`）与 data-URI `@font-face` 均被 `substitute → Inter`。故标题 serif 社论感在原型阶段以字距/字重近似，真实字体留给 SwiftUI 实现（`Georgia`/系统 serif 真机可用）。
- **稳定出图链路**：`openpencil import <html> -o <fig> --no-icon-names` + `openpencil export <fig> -f png -o <png> -s 2`。`--no-icon-names` 避免 iconify provider 联网；4 屏生成脚本可重复运行。
