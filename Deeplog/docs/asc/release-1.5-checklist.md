# Deeplog 1.5 提审清单

> 创建于 2026-12-07。1.5 的核心是「更顺手 + 更全球化」：补录与微调会话、时长改自然格式
> （`2h 12m`）、3 天试用改为按需开启、语种从 6 扩到 9（新增西语 / 巴西葡语 / 法语），
> 并把商店宣传图换成 9 语可复用的「暖纸白」版式。
> 本清单按 `HANDOFF.md` Dispatch A 的五步执行，每步留证据再进下一步。
>
> **1.4 已于 2026-12-07 过审 `READY_FOR_SALE`**（`1.4 | build 7`，`asc-status.yml` run `47777642443`）。
> **1.5 已于 2026-12-08 过审并自动上线**（`1.5 | build 8`，`asc-status.yml` run `47972108049`，
> 公开接口确认美区 `version=1.5`，发布于 `2026-12-07T20:20:37Z`）。本清单五阶段全部收口。

---

## 阶段 0：提交前核对

| 项 | 值 | 状态 |
|---|---|---|
| `CFBundleShortVersionString` | `1.5` | ✅ 已改（`project.yml:85`） |
| `CFBundleVersion`（build） | **8** | ✅ 已上传 `VALID`（`release.yml` `47821813077`） |
| 1.5 内容 | Card A（9 语）+ Card D（宣传图流水线）+ Card B（补录/微调）+ Card C（包级 macOS 核查）+ Card E（时长/文案/试用/ASO v3） | ✅ 已合入 `f3ff44d` |
| 单测 | CoreTests **107 passed**；`testManualSessionEntryReachesFormAndSubmits` 通过 | ✅ `47795732635`（`test-and-build`） |
| 语言覆盖 | **9 语**（`en` / `zh-Hans` / `zh-Hant` / `ja` / `ko` / `de` / `es` / `pt-BR` / `fr`），288 词条/语 | ✅ |
| `sync_localizations.py --check` | 9 种语言 288 条一致 | ✅ CI「Check localization tables match the catalog」通过 |
| 截图走查 | `es` / `pt-BR` / `fr` 各 5 张本地化走查，逐张肉眼确认无裁切 | ✅ （`47659524900` / `47661449468` / `47663319145`） |
| IAP `com.rocktier.deeplog.pro` | `APPROVED`（$6.99，174/175 区） | ✅ 无需改动 |
| 商店截图 | ASO v3 暖纸白 10 张 1320×2868（6.9" 槽位） | ✅ 已入库 `docs/asc/screenshots/aso-v3-2026-12/` 并上传 |

---

## 阶段 1：打包上传 build 8

```bash
gh workflow run release.yml --repo Rocktier/deeplog -f build_number=8
```

核实日志三件事（同 1.4）：

1. `scripts/prune_api_dev_certs.py` 只清最旧的 `Created via API` 开发证，个人证书 / DISTRIBUTION / DEVELOPER_ID 不动；
2. `** ARCHIVE SUCCEEDED **`；
3. `Upload succeeded` + `** EXPORT SUCCEEDED **`。

上传后：

```bash
gh workflow run asc-status.yml --repo Rocktier/deeplog
# 期望：build 8 | VALID | expired=False
```

**实测**：`47821813077` 全绿（Archive / Export / Upload succeeded）；`asc-status` `47823269196` 与
`47832629652` 均确认 `build 8 | VALID | expired=False`。

---

## 阶段 2：ASC 建 1.5 版本页、11 语元数据与 ASO v3 宣传图

> **执行方式改了：不再走网页。** ASC 网页登录态一两天就掉，每次都要人守密码 + 2FA；
> 而建版本页 / 填本地化 / 传图 / 提审这套动作本身是确定的。仓库本来就有
> `ASC_KEY_ID` / `ASC_ISSUER_ID` / `ASC_PRIVATE_KEY`（`release.yml`、`asc-status.yml` 在用），
> 于是做成脚本 + 工作流，一条命令跑完，不需要任何人登录。
>
> ```bash
> gh workflow run asc-release.yml --repo Rocktier/deeplog -f mode=inspect      # 只读体检
> gh workflow run asc-release.yml --repo Rocktier/deeplog -f mode=prepare      # 建版本页 + 挂 build + 本地化
> gh workflow run asc-release.yml --repo Rocktier/deeplog -f mode=screenshots  # 上传 6.9" 十张
> gh workflow run asc-release.yml --repo Rocktier/deeplog -f mode=submit       # 提交审核
> ```
>
> 脚本 `scripts/asc_release.py` 的文案输入全部来自 `docs/asc/appstore-copy-i18n.md`
> （英文 description/keywords 来自 `appstore-copy.md`），**改文案只改文档，不改代码**。
> `prepare` 幂等：已有版本页就复用，缺字段从上一版本继承；`screenshots` 会先清空旧集再传。

### 主语言 `en-US`

- **What's New**：`docs/asc/appstore-copy-i18n.md` 的 `### en-US（基线）` 段（1.5）
- **构建版本**：`build 8`（`76fed651-6cf7-4f4d-90f2-f52c3630a878`）
- **发布方式**：`AFTER_APPROVAL`（过审后自动上线）

### 本地化语言（实际 11 个槽位）

`zh-Hans` / `zh-Hant` / `ja` / `ko` / `de-DE` / `pl` 沿用 1.4 已填内容，只换 **What's New**；
`es-ES` / `es-MX` / `pt-BR` / `fr-FR` 为新增语种，**六字段全填**
（App Name / Subtitle / Promotional Text / Description / Keywords / What's New）。

> `pl` 是 inspect 才发现的：线上 1.4 有 7 个本地化槽位，多出来这个波兰语槽位
> 内容其实是英文模板。九语清单会把它漏掉、导致波兰商店列表回退，故一并保留并兜底。

### 商店截图

6.9" 槽位（API 枚举 `APP_IPHONE_67`，同槽位接受 1320×2868）传 10 张 ASO v3 暖纸白成品，
源文件已入库 `docs/asc/screenshots/aso-v3-2026-12/`，上传顺序即展示顺序：

```
annotated-01-onboarding-value.png   annotated-08-project-detail.png
annotated-02-home.png               annotated-09-insights.png
annotated-03-timer.png              annotated-10-settings.png
annotated-07-projects.png           annotated-11-paywall.png
                                    annotated-15-completion.png
                                    annotated-16-completion-share.png
```

其他语种不单独传图，走主语言回退（Apple 规则），与「9 语复用英文图」的既定取舍一致。

### 提交

`submit` 会先挂 build、再从上一版本复制审核备注（`appStoreReviewDetail`），
然后用 `reviewSubmissions` 新流程建提交单 → 加 item → `submitted: true`。

**执行记录**：✅ 全部完成，见下表。

| 动作 | 证据 |
|---|---|
| 建 `1.5` 版本页 | 版本 id `8826a04d-538a-4b86-ac53-27f664f196e6`，`AFTER_APPROVAL`，挂 `build 8` |
| 本地化 11 语 | `prepare` `47831062452`：6 语更新 + 4 语新建 + `pl` 兜底，appInfo 补 es-ES/es-MX/pt-BR/fr-FR 名称与副标题 |
| 6.9" 十张 | `screenshots` `47831976535`：10 张全部 `COMPLETE`，截图集 `b64fe7e1-c6d6-4202-9055-cb21c7e212ac` |
| 提交审核 | `submit` `47832458329`：提交单 `d9b737fd-99b0-4c2a-a196-f430653a3503`，`1.5` 已提交 |

### 文案实测

| 字段 | 上限 | 1.5 实测范围 |
|---|---|---|
| App Name | 30 | 14–24（10 语） |
| Subtitle | 30 | 9–30（10 语） |
| Promotional Text | 170 | 49–145（11 语） |
| Keywords | 100 | 31–91（11 语） |
| What's New | 4000 | 154–438（11 语，最长法语 438）；**ASC 实际上限 4000**，无风险 |

---

## 阶段 3：提交后核验

```bash
gh workflow run asc-status.yml --repo Rocktier/deeplog
```

期望：

- `1.5 | IOS | WAITING_FOR_REVIEW | releaseType=AFTER_APPROVAL`
- `1.4 | IOS | READY_FOR_SALE`（新版本过审后才会替换）
- `build 8 | VALID | expired=False`
- `com.rocktier.deeplog.pro | APPROVED`

**实测**：`asc-status.yml` `47832629652` → `1.5 | IOS | WAITING_FOR_REVIEW | AFTER_APPROVAL`，
`1.4 | READY_FOR_SALE`，`build 8 | VALID`。

---

## 阶段 4：过审上线（2026-12-08）

Apple 审核通过后，不能只看 ASC 状态就宣布上线，两个源交叉验证：

```bash
gh workflow run asc-status.yml --repo Rocktier/deeplog
curl -sS 'https://itunes.apple.com/lookup?id=6840284722&country=us' | python3 -m json.tool
```

| 核验项 | 结果 | 证据 |
|---|---|---|
| ASC 版本状态 | `1.5 | IOS | READY_FOR_SALE | AFTER_APPROVAL` | `asc-status.yml` `47972108049`（2026-12-08 10:35 CST） |
| 商店前台版本 | `version=1.5` | `itunes.apple.com/lookup?country=us` |
| 实际上架时间 | `2026-12-07T20:20:37Z`（北京时间 12-08 04:20） | 同上 `currentVersionReleaseDate` |
| Release Notes | 已是 1.5 文案（`2h 12m` 等） | 同上 `releaseNotes` |
| 中国区 | 查无结果（与 IAP 剔除中国大陆一致） | 同上 `country=cn` |
| build / 内购 | `build 8 | VALID`、`com.rocktier.deeplog.pro | APPROVED` | `47972108049` |

**注意**：ASC 里 `1.4` 也仍显示 `READY_FOR_SALE`，那是历史版本记录，不代表它还在商店前台；
前台版本以公开 lookup 为准。

---

## 1.5 内容清单（写 What's New 与回滚判断时用）

| 卡 | 内容 | 合并提交 |
|---|---|---|
| Card A | 扩语 `es` / `pt-BR` / `fr`（275 → 287 词条，9 语齐备）+ 商店文案 | `43dbccf`（PR #8） |
| Card D | 多语言宣传图合成流水线（标题条自适应、CJK 字体回退、示范套图） | `43dbccf`（PR #8） |
| Card B | 补录加焦点校验 + 历史会话微调与删除（12 词条 × 9 语，287 词条） | `ea6b4ef`（PR #12） |
| Card C | `DeeplogCore` / `DeeplogData` 包级 macOS 兼容核查（早已 `.macOS(.v14)`、零 UIKit，无改动） | 核实结论 |
| Card E | 时长 `Xh Ym` + 英文文案润色 + 按需 3 天试用 + ASO v3 批处理（288 词条） | `f3ff44d`（PR #13） |

---

## ASC API 硬坑（2026-12 实测）

1. **6.9" 槽位的枚举不是 `APP_IPHONE_69`**。2026-12 的合法值是 33 个，
   6.9 与 6.7 合并为 **`APP_IPHONE_67`**（同槽位接受 1320×2868）；写 `APP_IPHONE_69` 直接 409。
2. **分片上传（PUT 预签名 URL）不能带 `Authorization`**。多一个 header 就 400
   `Invalid request`，只带 `uploadOperations[].requestHeaders` 里的东西。
3. **新版本页会自动继承上一版的截图集**，想换就得先 DELETE 掉旧的（脚本已幂等处理）。
4. **`appStoreVersionLocalizations` 每语种必填** `description` / `keywords` / `whatsNew` /
   `supportUrl`，缺一个要么写不进去、要么提交被拒。
5. **审核备注 `appStoreReviewDetail` 是版本级的**，新版本页是空的，不复制就提交会被拒。
6. **`appStoreVersionSubmissions` 已弃用**，走 `reviewSubmissions` → `reviewSubmissionItems` →
   `submitted: true` 三步。
7. **appInfo 有两份**：线上那份 `READY_FOR_SALE` 改不动，新版建好后才会出现
   `PREPARE_FOR_SUBMISSION` 那份；App 名 / 副标题要写到后者（脚本带 10 次重试等它出现）。

---

## 提交前提醒

1. **德语 What's New 全文统一 `Sie`**（1.5 德文段已按 Sie 写）。
2. **推广文案别踩红线**：不写「锁住手机」，不写 streak / 徽章 / 排行榜 / 彩带 / 番茄钟，
   不写「限时」「最后一次」。
3. **试用描述要准确**：1.5 是「首个项目不限、之后按需开启 3 天试用」，
   不要写成「所有功能免费 3 天」或「限时优惠」。
4. **截图槽位**：1320×2868 只能进「带灵动岛的 iPhone（大显示屏）」一格，单槽位上限 10 张。
5. **What's New 只写用户感知得到的变化**：`leftAppAt` 清理、快照同步这类内部改动不写。
6. **真机待验（1.5 上线后）**：Card 4 转场开合手感、浅↔深主题零白闪、德/西/法长词真机裁切、
   CloudKit 双设备同步、StoreKit 真实沙盒购买与恢复。
