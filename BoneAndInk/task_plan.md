# Bone & Ink — Task Plan

> 目标：打造面向非中文母语海外用户的「汉字拆字 + 甲骨/金文/篆/楷演变」高审美 iOS 原生应用，以 **App Store 最严苛评审 + 非大陆持续盈利** 为唯一标准。
> 约束：本机无 Xcode，全量构建/单测/签名/发包走 GitHub Actions `macos-26` + ASC API；三零隐私红线（无账号、无订阅制、无第三方追踪）。

## Phase 0：立项与底座初始化（✅ 已完成）
- [x] 完成 `Moonlit` 方向评审，确立「汉字演变（85%）+ 诗意微摘（15%）」产品主轴
- [x] 规避 `wen` 英文歧义与 `Hanzi` 搜索盲区，正式定名 **`Bone & Ink — Living Chinese Characters`**
- [x] 建立 `BoneAndInk` 目录、`data/sample-glyphs.json`（`明`/`休`/`月`）及三本台账 + `HANDOFF.md`（全规范已融入台账与 HANDOFF，不留多余 brief 文件）

## Phase 1：OpenPencil 中国风视觉原型与信息架构（首稿已出 · 待反馈改稿）
- [x] 使用本地 `openpencil` CLI 产出 4 张中国风英文高保真原型首稿（`design/prototypes/*.png`，393×852@2x；待用户反馈后迭代）：
  1. `01-explore-home.png`：今日一字（Glyph of the Day）+ 5 大主题入口 + 免费/Pro 状态
  2. `02-glyph-stage.png`：单字沉浸剧场（3000 年时间轴滑块 Oracle → Bronze → Seal → Modern）
  3. `03-radical-sandbox.png`：拆字公式与部首家族网络（如 `木 → 林 → 森 → 休`）
  4. `04-share-and-paywall.png`：3D 视差图腾海报导出 + Paywall（80 字全集 + 免费持续扩充）
- [x] 确定宣纸（Paper Light）与松烟夜（Midnight Ink）低饱和 `Theme` 色值（见 HANDOFF §2.1，04 稿已双主题预览）
- [ ] 按用户反馈迭代 4 张原型（见 HANDOFF §6.3 待改清单）

## Phase 2：核心数据与三层 Swift Package（待执行）
- [ ] 搭建 `BoneAndInkCore` / `BoneAndInkData` / `BoneAndInkUI` 三层 Swift Package（支持本机 `swift run` 无 Xcode 跑通逻辑与 UI 编译）
- [ ] 扩充并校对首批 **80 个**零争议象形/会意字 JSON 与 4 阶段标准化 SVG Path 数据（含多音字人工校音、简繁对照、纹身避坑说明与 `artwork` 意象插画预留字段；前期无图时自动隐藏切换态，后期可接脚本批量交给 ChatGPT/生图模型生成并离线打包）
- [ ] 实现矢量笔画/轮廓插值渲染引擎与机械棘轮 `CoreHaptics`

## Phase 3：原生差异化特性与全尺寸打磨（待执行）
- [ ] Daily Glyph 桌面 & 锁屏 Widget（App Group 快照驱动）
- [ ] 3D 视差图腾海报与 `ActivityShareSheet` 原生系统分享面板
- [ ] 继承全尺寸 & 对比度规范：全模态边界强制 `applyTheme(_:followSystem:)`；通过 SE 2 (`375×667`) ↔ 16 Pro Max (`440×956`) + AX 大字号校验；`Settings` 补 `Language` 入口

## Phase 4：CI 全托管流水线、StoreKit 2 与首版提审（待执行）
- [ ] 复刻 `Deeplog`/`Longown` 的 `.github/workflows/{ci,archive-check,release,asc-status,asc-release}.yml`
- [ ] StoreKit 2 一次性买断 `com.rocktier.boneandink.pro`（`$7.99`–`$9.99` + 非大陆 PPP + 10s 拉取硬超时），配好 Internal Testers 自动分发与美区沙盒验收
- [ ] 生成 6.9" 局部特写 ASO 截图 + SE 2 物理设备真机录屏 → App + IAP 同单提审
