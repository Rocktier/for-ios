# Rocktier iOS

Rocktier 旗下 iOS 产品的统一 monorepo。2026-12-13 由四个独立仓库收敛而来，保留各项目主线 git 历史。

## 项目索引

| 目录 | 产品 | 说明 | 原仓库 |
|---|---|---|---|
| `Deeplog/` | Deeplog | 深度工作计时 + 项目管理 | `Rocktier/deeplog` (master) |
| `RealWuhan/` | Real Wuhan | 武汉本地生活向导 | `Rocktier/realwuhan-app` (main) |
| `Longown/` | Longown | 长期持有物品成本追踪 | `Rocktier/long-own` (master) |
| `BoneAndInk/` | Bone & Ink | 汉字拆字 + 字形演变文化探索器（Phase 1 原型阶段） | 原为本地目录，无独立仓库 |

每个项目目录内均有 `HANDOFF.md`（交接总纲）、`task_plan.md` / `findings.md` / `progress.md`（长期台账），接手前必读。

## 仓库结构约定

- 各项目保持原有顶层结构（`Package.swift` / `*.xcodeproj` / `Sources` / `docs` / `scripts` 等），不改写路径。
- CI / 发包仍走各项目原有 GitHub Actions 配置；路径变更后的 workflow 校准由各项目后续提交处理。
- `BoneAndInk/design/prototypes/` 存 4 张 Phase 1 原型 PNG / FIG / HTML 及可复现脚本 `generate_prototypes.py`。

## 收敛历史

- 2026-12-13：`Deeplog` / `RealWuhan` / `Longown` 主线经 `git subtree add` 迁入，原始提交历史保留在 monorepo 中；`Longown` 迁入本地 HEAD（`a06cc28`），比迁出前远端多 6 个提交（含 theme / Sheet 同源修复）。
- `BoneAndInk` 以文件拷贝方式迁入（原目录无 git）。
- 原三个远端仓库在验证收敛无误后归档；归档前状态为本 monorepo 唯一主来源。

## 工程红线（继承自各项目台账）

- 三零隐私：无账号、无订阅制、无第三方追踪 / 广告 / 后端。
- 无 Xcode 全托管发包：CI / 单测 / 打包 / 上传走 GitHub Actions + ASC API。
- 全呈现边界强制 `applyTheme(_:followSystem:)`；iOS 导出用原生 `ActivityShareSheet`；StoreKit 2 拉取 10s 硬超时；SE 2 ↔ 16 Pro Max 全尺寸校验；零孤立死文件。
