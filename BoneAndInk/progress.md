# Bone & Ink — Progress Log

## Session: 2026-12-13（立项定名与三本台账初始化）
- 完成 `Moonlit` 企划方向审计，决定从纯古诗阅读转向「汉字拆字 + 甲骨/金文/篆/楷演变 + 一字一诗微摘」。
- 排查英文歧义与 ASO 搜索习惯后，定名为 **`Bone & Ink — Living Chinese Characters`**。
- 创建项目目录 `/Users/danglei/Documents/vibe coding/iOS/BoneAndInk/`：
  - 确立 80 精选字首发免费持续扩充、`artwork` 意象插画预制槽位及中国风宣纸/松烟/朱砂 UI 规范（全数融入三本台账与 `HANDOFF.md`，移除单独 brief 文件）
  - `data/sample-glyphs.json`（含 `明`、`休`、`月` 三枚样板汉字数据及生图提示词）
  - `task_plan.md`、`findings.md`、`progress.md`、`HANDOFF.md`
- 下一步：调用本机 `openpencil` CLI 生成 4 张核心 UI 原型图并敲定设计 Token。

## Session: 2026-12-13（Phase 1 原型首稿）
- 产出 4 张 393×852 @2x 英文原型 PNG + 对应可复现 `.html` / `.fig`：
  - `design/prototypes/01-explore-home.png`（今日一字 + 5 主题 Bento + 免费状态）
  - `design/prototypes/02-glyph-stage.png`（米字格舞台 + 4 档时间轴 + 古诗微摘 + 纹身折叠卡）
  - `design/prototypes/03-radical-sandbox.png`（拆字公式 + 木部首家族图谱）
  - `design/prototypes/04-share-and-paywall.png`（3:4 宣纸海报 + 80 字格阵 + $7.99 买断墙）
- 生成链路：Python 脚本 `design/prototypes/generate_prototypes.py` 出 HTML → `openpencil import --no-icon-names` 出 `.fig` → `openpencil export -f png -s 2`。
- **关键坑（已验证）**：OpenPencil v0.17.0 在本机代理环境下，**任何中文文本节点都会让 `export` 卡死**（字体回退到不可达的 Noto/serif，网络重试无限挂起）。解决方案：所有汉字走 inline SVG `path`（脚本内 `G`/`ORACLE` 字库），HTML 文本节点保持纯 ASCII，英文只用 bundled Inter。serif 标题被自动替换为 Inter，原型中暂以字距/字重模拟社论风。
- 自评待改（等用户反馈）：① 01 底部留白偏大、Bento 卡文字挤压、Hero 甲骨文淡影与现代字重叠、朱砂印为空框；② 04 字格阵中未定义字形全部回退为「日」形（需补字库或统一占位）；③ 三屏下半部均有余白，可在下一稿加密信息或调整垂直节奏。
