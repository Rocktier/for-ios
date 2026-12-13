# Deeplog 1.2 提审清单

> 生成于 2026-12-03。**1.2 已于 2026-12-03 15:55 提审成功**：ASC API run `47061887253`
> 确认 `1.2 | IOS | WAITING_FOR_REVIEW | AFTER_APPROVAL`，build 5 VALID，IAP APPROVED。
> 版本号改成 1.2 后由 CI `46929758562` 全量复验通过
> （`test-and-build` / `widget-compile` / `storekit-test` 全绿）。
> 1.1 已 `READY_FOR_SALE`，IAP `APPROVED`。1.2 是功能版本，主打桌面组件。
>
> **提审实际改动（与下方「11 张清单」的差异）**：Apple 每设备槽位硬限 10 张截图，
> 用户拍板砍掉 `11-paywall`（已单独作 IAP 审核截图），实际上传 10 张到 6.9" 大屏槽位。
> 1320×2868 属 6.9"，必须传「带灵动岛的 iPhone（大显示屏）」，传中等屏会报尺寸无效。

---

## 阶段 0：提交前核对

| 项 | 值 | 状态 |
|---|---|---|
| `CFBundleShortVersionString` | `1.2` | ✅ 已改（`project.yml:71`） |
| `CFBundleVersion`（build） | **5** | ⬜ ASC 现有 build 1–4（1.1 用 4），1.2 必须从 5 起 |
| 代码 CI | 改版本号后 `46929758562` 三 job 全绿；此前 `87491e0` 的 15 单测 + 1 UI，0 skip | ✅ |
| 组件渲染图 | `docs/widget-renders/round2/` 四张已肉眼确认 | ✅ |
| Widget 签名链路 | `archive-check` 验过扩展 profile 带 `application-groups` | ✅ |
| IAP | `com.rocktier.deeplog.pro` 已 `APPROVED`，随版本自动关联 | ✅ |
| 商店截图 11 张 | `docs/asc/screenshots/annotated/` 11 张，全部 1320×2868，已逐张走查 | ✅ |

改版本号之后要跑一次 CI 再上传——`project.yml` 变了，必须确认 XcodeGen 仍能生成且编译通过。

---

## 阶段 1：打包上传

```bash
gh workflow run release.yml -f build_number=5
```

- `release.yml` 会 archive → 导出 → `destination=upload` 直传 ASC（TestFlight）
- runner 必须 `macos-26`（ASC 要求 iOS 26 SDK）
- build 号必须递增：ASC 对同一 App 全局判重，用过的号不能复用
- 上传后等处理完成（几分钟到二十分钟），用阶段 4 的命令确认 `VALID`

如果上传失败在签名环节，先看 `archive-check.yml` 是否仍绿——它只 archive 不导出，能分清是 archive 还是导出/上传的问题。

---

## 阶段 2：ASC 填元数据

在 App Store Connect → Deeplog → **1.2 版本页**（版本页不存在就先「+ 版本」建 1.2）：

1. **构建版本**：选 build 5（处理完成后才出现）
2. **What's New**：照抄 `docs/asc/appstore-copy.md` 的 1.2 段
   - en-US 那段是主语言
   - zh-Hans 那段只在 ASC 已建简中本地化时填
3. **Promotional Text**：已改成组件主打（该字段免审，可随时改）
4. **截图**：见下方缺口
5. **审核备注**：1.1 那段仍适用，建议补一句组件说明（见下）

### 截图：全套带注释宣传图（2026-12-03 完成）

用户拍板：11 张商店截图全改成带注释的宣传图，比裸截图更能说明特性，也是 App Store
效率类应用的主流做法。**已全部完成**，存于 `docs/asc/screenshots/annotated/`，
11 张全为 1320×2868（6.9"），逐张走查过无遮挡、无裁切、文字可读。

**做法**：`scripts/compose-store-screenshots.swift` 读 CI `46933384742` 跑出的真迹截图
（`appstore-screenshots` artifact），原图铺满不改一个像素，顶部叠一条不透明标题条
（特性名 + 一句话说明），底部 tab bar 原样保留。配置驱动，每张图的文件/标题/副标题
写在脚本顶部的 `shots` 数组，改文案重跑即可。

```bash
swift scripts/compose-store-screenshots.swift /tmp/shots-current docs/asc/screenshots/annotated
```

**11 张清单**（文件名 → 特性标题）：

| 文件 | 标题 |
|---|---|
| 01-onboarding-value | Practice, made visible |
| 02-home | Your practice, at a glance |
| 03-timer | Start a session |
| 15-completion | A session, closed honestly |
| 05-deepmode | Stay with the work |
| 16-completion-share | A record for yourself |
| 07-projects | Track anything |
| 08-project-detail | Every session, kept |
| 09-insights | See the pattern |
| 10-settings | Make it yours |
| 11-paywall | Unlock the full picture |

**选图变化**：原 04-deepmode-sheet 与 06-endsheet 是过渡态弹层（04 还叠着 iOS
通知权限层，文字糊成一片），不适合做宣传图，换成 15 完成态与 16 海报——两张都是
1.2 新特性，更值得展示。

**合规红线（守住）**：

- 底图是真迹截图，不手画界面
- 标题条是营销包装，Apple 允许
- 注释只描述当前版本真有的功能，不暗示不存在的能力

**另外两张组件专用图**（不与上面 11 张混用，作补充素材）：

- `docs/asc/screenshots/12-widgets.png`：三尺寸组件一览，`scripts/compose-widget-shot.swift` 生成
- `docs/asc/screenshots/12-widgets-annotated-demo.png`：组件带引线注释示范，
  `scripts/compose-annotated-shot.swift` 生成。**引线方案最终未采用**——真迹截图自带界面文字，
  引线容易打架；标题条方案更干净，也是主流做法。保留作对照。

组件内部两处留白（中号底部约 40pt、大号 RECENT 下约 73pt）用户已拍板先留着，
真机到位再补，不为了好看改图掩盖产品问题。

### 审核备注补充建议

在 1.1 那段后面加：

```
- New in 1.2: Home Screen widgets (small / medium / large) read the same local data as
  the app and follow the app's theme. The widget's Start button opens the app via the
  deeplog:// URL scheme. No additional permission is required.
```

---

## 阶段 3：提交审核

- 发布方式沿用 `AFTER_APPROVAL`（过审自动上线，无需手动点发布）
- 「此版本有什么新内容」必须填，否则不能提交
- 提交后 IAP 会自动跟着走（已 APPROVED，不需要重新提）

---

## 阶段 4：提交后核对

```bash
gh workflow run asc-status.yml
# 等它跑完（ubuntu runner，约 1 分钟）
gh run list --workflow=asc-status.yml --limit 1
```

看到这三行就说明进入队列了：

```
1.2 | IOS | WAITING_FOR_REVIEW
build 5 | VALID
com.rocktier.deeplog.pro | ... | APPROVED
```

状态推进依次是 `WAITING_FOR_REVIEW` → `IN_REVIEW` → `PENDING_DEVELOPER_RELEASE`（若是自动发布则直接 `READY_FOR_SALE`）。

---

## 已知风险

1. **`macos-26` runner 排队**：实测最长等 22 分钟，`storekit-test` 单 job 约 10 分钟。上传前先确认没有别的 run 在抢槽位。
2. **纯文档提交也会触发全量 CI**：`ci.yml` 没配 `paths-ignore`，改个 md 也要排一次队。发版期间最好别夹文档提交。
3. **真机四项沙盒未验**：购买解锁、卸载重装、试用到期、退款撤销，判定层已机器化，但「StoreKit 真给不给」没验过。1.1 线上已有真实用户，出问题影响面比 1.0 大——如果能在提审前借到一台设备跑一遍，值得。
4. **组件桌面合成未验**：圆角裁切、壁纸叠色、iOS 尺寸微调、灵动岛，都只有真机能看。1.2 主打组件，这块属于「发了才知道」，风险偏高。

---

## 一页版（照着做）

```bash
# 1. 上传 build 5
gh workflow run release.yml -f build_number=5

# 2. 等处理完，确认 VALID
gh workflow run asc-status.yml && sleep 90 && gh run view --workflow=asc-status.yml --log | grep -E "1\.2|build 5"

# 3. ASC 网页：建 1.2 版本 → 选 build 5 → 贴 What's New → 处理截图 → 提交审核

# 4. 核对状态
gh workflow run asc-status.yml
```
