# 第三方数据来源与授权声明

本项目**所收录的字形、释义与音韵数据均来自第三方**，版权与授权如下。
再分发本页面（含导出的图片）时，请一并保留本文件的声明。

---

## 1. 字形

### 1.1 小篆 —— 開元小篆（唯一来源，已逐字核验）

- 上游：<https://github.com/frankslin/kaiyuan-small-seal-font>（`glyphs/uXXXXX.svg`）
- 授权：**SIL Open Font License 1.1**（全文见 [`OFL-1.1.txt`](OFL-1.1.txt)）；上游**未声明保留字体名（RFN）**，
  故本子集取名 `ShuowenSeal` 不违反 OFL
- 形体依据：将陳昌治本《說文解字》公版扫描逐字重描为矢量字形，覆盖 Unicode 18.0 篆书区
- **取字链（可复现）**：App 简体字 → Unicode 18 `SealSources.txt` 的 `kSEAL_MCJK`（Unicode-3.0 授权）
  \+ OpenCC `SealVariants.txt`／`SealCharacters.txt`（Apache-2.0，值即取自 `kSEAL_MCJK`）→ 篆书码位
  U+3D000–U+3FC3F → 開元小篆对应 SVG
- **核验口径与结果**（2026-12-19，逐字比对，非抽样；脚本
  [`scripts/verify_seal_glyphs.py`](../scripts/verify_seal_glyphs.py) 可复现）：两边都填成二值图后按外接框
  归一化取 IoU，再取**对称容差覆盖**（我们的库是单勾细线、開元是毛笔粗轮廓填充，面积 IoU 会系统性偏低，
  故以容差覆盖为主判据），最后对全部 80 字的左右对照大图逐字人眼复核。79 字有参考码位，结果：
  **47 字轮廓逐点一致（IoU ≥ 0.90）、66 字容差覆盖 ≥ 0.99、74 字 ≥ 0.93**；其余为同形重描
  （笔画粗细、起笔位置略有出入，字头与部件一致）
- **一处字形修正**：`云` 原切片取的是《說文》「云」古文形（无雨头），与本项目引用的說文条目
  「雲，山川气也」字头不符，已替换為 U+3F1ED（`kSEAL_MCJK=雲`）的形体，脚本
  [`scripts/patch_seal_glyphs.py`](../scripts/patch_seal_glyphs.py) 可复现；该脚本同时把上游署名与
  OFL 义务写入字体 `name` 记录（nameID 0/11/13/14）
- **两处如实保留**：
  - `朝`：Unicode 18 篆书区与 OpenCC 字典均无对应码位（上游亦未描摹该部首），此字沿用原切片，
    **未经参考形核验**
  - `明`：取《說文》古文「从日从月」形，而 App 引用的字头是正体「朙」（从囧从月）；二者同字异体
- 上游字库文件本身由 `Ivan666jjj/yigezi` 的 `seal-slices/Seal-*.woff2` 切片子集而来；上述核验即针对该切片，
  结论是其形体确为開元小篆
- 义务：随包保留上游版权声明与 OFL 全文（本节 + [`OFL-1.1.txt`](OFL-1.1.txt)）

### 1.2 全字庫说文解字 —— 核验后未采用

- 上一版本此处声明「小篆补充来源：全字庫说文解字（OGDL-Taiwan-1.0）」。逐字核验（见 §1.1）
  **未发现任何字形取自全字庫**，故删除该来源声明，避免留下无法证实的署名
- 若后续确实引入 <https://www.cns11643.gov.tw> 的字形，必须按 OGDL 第 1 版补上强制显名句：

  > 數位發展部，CNS11643中文標準交換碼全字庫網站，https://www.cns11643.gov.tw

  OGDL 明定「未尽显名标示义务者，视为自始未取得开放资料之授权」，故此句不可省略。


### 1.3 甲骨文 —— Oracular 鏡原甲骨文

- 来源：<https://oracular.azurewebsites.net/>（作者 Peichao Qin，「镜原甲骨数字平台」）
- 授权：**SIL Open Font License 1.1**
- 授权原文（站点「字体下载」页）：「本站提供的字体文件按照 SIL 开放字体许可证（OFL）授权，
  为完全开源的字体作品。您可以用于个人学习、研究、商业用途，无需额外授权。」
  字体二进制内的 `Copyright … All rights reserved.` 是作者未更新的旧 name 记录，以站点许可声明为准。
- 字库版权登记号：国作登字-2024-F-00223767
- **字形依据（真源）**：据其「字库版本说明」，字库绝大部分字形重绘自李宗焜《甲骨文字编》
  （中华书局，2012），字头/子字头部分取《甲骨文字诂林》（中华书局，1996），另补
  《新甲骨文编（增订本）》（福建人民出版社，2014）与新出著录。
- **本项目取字口径**：甲骨阶段的码点 = 大徐本《说文解字》正体字头（明→朙、云→雲、智→知 …，
  见 `scripts/build_oracle_char.py`）；说文无此码点或字库缺字时保留现代字形，**不换字、不造字**。

### 1.4 楷书 —— 霞鹜文楷 GB 子集（现代阶段）

- 上游：**霞鹜文楷 GB** <https://github.com/lxgw/LxgwWenkaiGB> v1.530（`LXGWWenKaiGB-Regular.ttf`）
- 授权：**SIL Open Font License 1.1**（全文见 [`OFL-1.1.txt`](OFL-1.1.txt)）
- 取形标准：其 GB 分支按 **《通用规范汉字表》**（2013）定形，故现代阶段用它而非系统黑体
- 派生方式：仅裁剪到本目录 80 字码位并改名，脚本
  [`scripts/build_kai_subset.py`](../scripts/build_kai_subset.py) 可复现
- **改名义务**：上游声明的保留字体名（RFN）为「霞鹜／霞鶩／落霞孤鹜／落霞孤鶩／LXGW」，其附加许可只允许
  *仅作 web 字体分发且不可安装为桌面字体* 的子集沿用 RFN；App 随包字体不属此列，故本子集取名 `BnInkKai`
- 义务：随包保留上游版权声明（含 RFN 列表）与 OFL 全文；本子集不得以 RFN 名称分发

---

## 2. 《说文解字》数据

- 来源：<http://www.shuowen.org>（数据仓库 `shuowenjiezi/shuowen`）
- 授权：**Apache License 2.0**
- 内容：字头、《说文》原文、反切、拼音、部首、卷次、重文
- **App 入库范围**：仅字头（正体）、原文、部首、反切，以及由原文判定的**六书**归类；入库脚本见
  [`scripts/build_shuowen.py`](../scripts/build_shuowen.py)，可复现。数据文件取自
  <https://github.com/Ivan666jjj/yigezi>（代码 **MIT**，其内说文数据仍为上述 Apache-2.0 来源）
- 处理说明：剔除「凡某之屬皆从某」套语；字头按正体映射（明→朙、春→萅、年→秊 等）；六书在原文未标注时
  按说解人工判定；80 字中 79 字有条目，「朝」无对应说文条，App 内直接不显示该区块，**不编造原文**。

## 3. 简繁映射

- 来源：**OpenCC** <https://github.com/BYVoid/OpenCC>
- 授权：**Apache License 2.0**

## 4. 中古音

- 来源：**PHONO-ML Database** <https://github.com/alxdrdelaporte/PHONO-ML_database>
- 机构：Centre de recherches linguistiques sur l'Asie orientale (**CRLAO**), CNRS UMR 8563
- 作者：Guillaume **JACQUES** 主持，Alexander **DELAPORTE** 开发
- 授权：**Creative Commons Attribution 4.0 International**（CC BY 4.0）
- 内容：26,224 组字／转写对（20,276 字）的**中古音转写**（Baxter-Sagart 记法）、反切、音韵地位
- DOI：[10.5281/zenodo.17349142](https://doi.org/10.5281/zenodo.17349142)
- 参考：Baxter (1992) *A Handbook of Old Chinese Phonology*；Jacques (2021) *Middle Chinese*

## 5. 上古音拟音

> **本节仅存在于设计参考，未编译进 Bone & Ink App。** 入库字段见第 2 节；下列拟音因来源站授权口径未明示，
> 不随应用分发。

### 5.1 主要来源：《广韵形声考》

- 来源：古音小镜 <http://www.kaom.net/sgy_bzd.php>
- 内容：按谐声域组织的「上古音參考」列，本项目取其中的拟音，覆盖 2,963 字
- 授权：**来源站未明示开放授权**。本项目仅作个人学习与学术展示用途；再分发、商用或二次开发前，**请先与古音小镜站方联系确认**
- 说明：上古音为拟音，非历史真实读音；同一字在不同体系下拟音不同，引用时请注明体系

### 5.2 补充：Baxter & Sagart (2014)

- 用于《广韵形声考》未收的 200 字，页面上标 `B-S`
- 来源：Baxter, William H. & Laurent **Sagart** (2014). *Old Chinese: A New Reconstruction*. Oxford University Press（官方补充材料）
- 授权：**CC BY 4.0**

## 6. 明确未采用的来源（供参考）

| 来源 | 未采用原因 |
|---|---|
| 小學堂文字學資料庫（中研院/台大） | 字形图片虽为 CC0，但**字音数据的授权官方声明"仍在研议中"**，且下载页受访问限制 |
| 汉典 zdic.net | 授权口径不一（官网条款页称 CC0，维基百科指出字典部分实际为 CC BY-NC-ND 2.5），商业使用有风险 |
| 季旭昇《说文新证》 | 有版权的现代专著，且 OCR 质量不佳；本页「古文字纠正」条目为据古文字字形事实自行撰写 |

## 7. 甲骨意象注解（App 内 `intent` 字段）

- 80 条英文白话注解（如 "a crescent with a seed of light"）由本项目依甲骨字形结构**原创撰写**，
  不引用第三方释文，无额外授权义务
- 描述的是字形笔画构成，非《说文》原文转述；二者在 App 内分列展示

---

## 引用建议

学术使用请引用上述**原始来源**，而非本页面：

```
Baxter, W. H. & Sagart, L. (2014). Old Chinese: A New Reconstruction. Oxford University Press.
Jacques, G. & Delaporte, A. PHONO-ML Database. CRLAO, CNRS. https://doi.org/10.5281/zenodo.17349142
許慎撰、徐鉉校定《說文解字》. 数据来源：shuowen.org
```
