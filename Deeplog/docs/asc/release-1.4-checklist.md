# Deeplog 1.4 提审清单

> 创建于 2026-12-06。1.4 的核心是「全球化 + 一层在身边」：日/韩/德全量翻译（六语齐备）、
> 交互式 Widget 与 ControlWidget、StandBy 横屏、以及计时页的根层转场。
> 本清单按 `HANDOFF.md` Dispatch A 的五步执行，每步留证据再进下一步。
>
> **已于 2026-12-06 17:41（北京）提审成功**：ASC API `47634485043` 确认
> `1.4 | IOS | WAITING_FOR_REVIEW | AFTER_APPROVAL`、`build 7 | VALID`、IAP `APPROVED`。
> 打包经 `release.yml` `47633462518` 完成，此前版本号改动 CI `47630000057` 三 job 全绿。

---

## 阶段 0：提交前核对

| 项 | 值 | 状态 |
|---|---|---|
| `CFBundleShortVersionString` | `1.4` | ✅ 已改（`project.yml:85`，`487f027`） |
| `CFBundleVersion`（build） | **7** | ✅ 已上传并 `VALID`（`47633462518`） |
| 1.4 内容 | Card 0–5 + 走查弹窗补丁，master `487f027` | ✅ 全部合入 |
| 基线 CI（1.4 全代码） | `47625349327`（`de`）/ `47625358139`（`ja`）5/5 ✅；`47627917420`（push）3/3 ✅ | ✅ |
| 单测 | **52 条 0 失败**（47 基线 + 2 六语闸门 + 3 AmbientMotion） | ✅ |
| 语言覆盖 | 6 语（`en` / `zh-Hans` / `zh-Hant` / `ja` / `ko` / `de`），275 词条/语 | ✅ |
| 截图走查 | `de` 5 屏 / `ja` 5 屏 / 全量 18 屏，逐张肉眼看过无裁切 | ✅ |
| 版本号改动后 CI | `47630000057` 三 job 全绿（`test-and-build` / `widget-compile` / `storekit-test`） | ✅ |
| 升号后 5-job 复验 | `47631081198`：重跑（attempt 2）后 **5/5 全绿** —— `test-and-build` 2m25s / `widget-compile` 1m17s / `screenshots` 12m31s / `storekit-test` 16m30s / `storekit-live` 14m20s；首轮 `Create iOS simulator` 基建抖动，`gh run rerun` 后消失 | ✅ |
| IAP `com.rocktier.deeplog.pro` | `APPROVED`（$6.99，174/175 区） | ✅ |
| 商店截图 | 1.4 版本页槽位已继承 10 张 1320×2868（6.9"/中等显示屏槽位） | ✅ |
| ASC 提交状态 | `1.4 | IOS | WAITING_FOR_REVIEW | AFTER_APPROVAL`（`47634485043`） | ✅ |

---

## 阶段 1：打包上传 build 7

```bash
gh workflow run release.yml --repo Rocktier/deeplog -f build_number=7
```

`release.yml` 在 `macos-26` runner 执行 archive → export → `destination=upload` 直传 ASC。
核实日志三件事：

1. Card 0 加入的 `scripts/prune_api_dev_certs.py` 生效——只删最旧的 `Created via API` 开发证，
   个人证书 / DISTRIBUTION / DEVELOPER_ID 不动（1.3 起每发一版会多一张，别让配额占满）；
2. `ARCHIVE SUCCEEDED`；
3. `EXPORT SUCCEEDED`。

上传后：

```bash
gh workflow run asc-status.yml --repo Rocktier/deeplog
# 期望：build 7 | VALID | expired=False
```

**实测（run `47633462518`，3m50s）**：

- 证书清理生效：删掉 2 张 `Created via API` 的 DEVELOPMENT 孤儿证（`BG329XD677` / `WFUUQV746B`，
  即 1.3 与 Card 4 那两轮留下的），清理后剩 0 张，个人证书未动；
- `** ARCHIVE SUCCEEDED **`；
- `Upload succeeded` + `** EXPORT SUCCEEDED **`；
- 上传后约 1 分钟 `build 7` 即 `VALID`（`uploaded=2026-12-06T01:34:47-08:00`）；
- 附带 warning：用 iOS 26.5 SDK 构建，2027 年 4 月起须用 iOS 27 SDK 上传——记录备查，1.4 不受影响。

---

## 阶段 2：ASC 建 1.4 版本页与五语元数据

入口：`https://appstoreconnect.apple.com/apps/6840284722/distribution` →「添加 iOS App」建 `1.4`。
浏览器操作一律走 `ego-browser`；登录态过期就 handOff 请用户登录 + 2FA，绝不硬绕。

### 主语言 `en-US`

- **What's New**：照抄 `docs/asc/appstore-copy-i18n.md` 的 `### en-US（基线）` 段。
  ⚠︎ 文件里的 `⚠︎` 是内部标记（「若 Card 4 未合入就删掉该行」），Card 4 已合入，
  **填进 ASC 时把行尾的 `⚠︎` 去掉**，正文保留。
- **构建版本**：`build 7`
- **发布方式**：`自动发布此版本（AFTER_APPROVAL）`
- 保留现有评分；沿用 10 张 6.9" 截图（1320×2868）

### 五个本地化语言

`zh-Hans` / `zh-Hant` / `ja` / `ko` / `de`，逐语言从 `docs/asc/appstore-copy-i18n.md` 填
**App Name / Subtitle / Promotional Text / Description / Keywords / What's New** 六字段。
ASC 里新加语言时只有 Name / Subtitle / Description / Keywords / What's New 必填，
Promotional Text 可空（但 1.4 一并填上，日韩德是这轮的重点市场）。

截图先继承主语言的 6.9" 一套——ASC 支持每 locale 独立一套，日/韩/德本地截图等真机走查后再补。

### 提交

「保存」→「添加以供审核」→ 抽屉确认 `iOS App 1.4 (7)` →「提交以供审核」。
结束后脚本 `await task.finish({ keep: [] })` 关闭任务空间。

**执行记录（2026-12-06 16:5x–17:41）**：

- 新建 `1.4` 版本页后，ASC **自动继承了 1.3 的全部元数据**——包括 `此版本的新增内容` 里
  1.3 那篇（650 字符）。所以 en-US 的 What's New 必须**主动替换**成 1.4 文本（491 字符），
  不能以为「新版本页是空的」。
- 语言选择器是「选语言 = 新建/切换本地化」：选中语言 → 填字段 → 保存，即写入该语种。
  保存后用「切走再切回」复核长度，六语全部对上。
- 商店截图：1.4 页的槽位里已有 10 张 1320×2868 缩略图（`331×719` 是同一批图的缩略尺寸），
  说明截图已继承；页面上的「0/10 张 App 截屏」是**上传区**计数，不是已有图片数。
- **踩坑：坐标点击语言菜单会点错语种。** 菜单是虚拟列表（40+ 语种），按 `y` 坐标点会落到
  相邻项，我第一次误建了「波兰语」的本地化（英文值）。正确做法：`loc=role:menuitem[name*="德语"]`，
  或 JS 给目标按钮打标记再点。误建的语言可在菜单里用 `aria-label="移除X"` 删除，
  **删完必须回「App 信息」页点一次「保存」**，否则提交确认弹窗仍会列出该语种。
- 提交后 ASC 状态变为「正在等待审核」，弹窗提示审核最多 48 小时。

### 文案实测（本轮已跑）

| 字段 | 上限 | 实测范围 |
|---|---|---|
| App Name | 30 | 14–24 |
| Subtitle | 30 | 9–30（en-US 正好 30/30，无余量） |
| Promotional Text | 170 | 49–127 |
| Keywords | 100 | 31–80 |
| Description | 4000 | 602–1699 |

---

## 阶段 3：提交后核验

```bash
gh workflow run asc-status.yml --repo Rocktier/deeplog
```

期望三行：

- `1.4 | IOS | WAITING_FOR_REVIEW | releaseType=AFTER_APPROVAL`
- `build 7 | VALID`
- `com.rocktier.deeplog.pro | APPROVED`

**实测（run `47634485043`，2026-12-06T09:41Z / 北京 17:41）**：

```
1.4 | IOS | WAITING_FOR_REVIEW | releaseType=AFTER_APPROVAL | created=2026-12-06T01:14:26-08:00
1.3 | IOS | READY_FOR_SALE | releaseType=AFTER_APPROVAL | created=2026-12-05T01:01:14-08:00
build 7 | VALID | uploaded=2026-12-06T01:34:47-08:00 | expired=False
com.rocktier.deeplog.pro | NON_CONSUMABLE | APPROVED
```

三行全中，1.3 仍 `READY_FOR_SALE`（新版本过审后才会替换）。

---

## 1.4 内容清单（写 What's New 与回滚判断时用）

| 卡 | 内容 | 合并提交 |
|---|---|---|
| Card 0 | 工程底座（持久化回滚开关 / 提示音防静默 / 发版证书清理） | `d4beecf` |
| Card 1 | 本地化底座 + 简繁中（249 → 271 词条） | `b106dd3` |
| Card 5 | StandBy 横屏 + 锁屏/床头渲染闸门 | `44c6b67` |
| Card 3 | 交互式 Widget 原地开练 + ControlWidget | `c5ec91e` |
| Card 2 | 日 / 韩 / 德全量翻译（275 × 3 = 825 条）+ 五语商店文案 | `7d7463f` + `52b89e5` |
| Card 4 | 根层覆盖转场 + 轨道微呼吸 + 主题零闪烁 | `258e715` |

---

## 提交前提醒

1. **德语 What's New 全文统一 `Sie`**，不要与 `du` 混写（`appstore-copy-i18n.md` 已按 Sie 写）。
2. **推广文案别踩红线**：不写「锁住手机」（iOS 做不到，文案里说的是「标记中断」）、
   不写 streak / 徽章 / 排行榜 / 彩带、不写「限时」「最后一次」。
3. **截图槽位**：当前 ASC 的 iPhone 槽位叫「带灵动岛的 iPhone（中等显示屏）」，1.3 的那 10 张
   1320×2868 就在这一格（单槽位上限 10 张）；页面提示里的 `2556×1179` / `2622×1206` 是横竖两种写法，
   不是要求换尺寸。
4. **What's New 只写用户感知得到的变化**：退款后解锁撤销、明暗跨度判据、渲染闸门这类不写。
5. **真机待验（1.4 上线后）**：Card 4 转场开合手感（展开 0.36s snappy / 收起 0.26s）、
   浅↔深主题切换零白闪、德语真机长词裁切、CloudKit 双设备同步、StoreKit 真实沙盒。
