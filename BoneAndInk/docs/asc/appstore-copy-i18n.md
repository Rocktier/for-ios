# Bone & Ink — ASC 多语言商店文案（1.2 ASO 改版定稿；线上 1.1 只读备份）

> 状态：`1.1 (20)` 已上架 `READY_FOR_SALE`（只读快照见 `live-1.1-metadata.json`，本文件不改线上）。
> 本文件是 `1.2` ASO 改版的唯一真值源：Title/Subtitle/Keywords/Promo/Description 按 locale 落位。
> 校验：在 `for-ios` 根目录跑 `python3 tools/check_aso.py BoneAndInk/docs/asc/appstore-copy-i18n.md`。
>
> 红线：Title ≤30 · Subtitle ≤30 · Keywords ≤100 · Promo ≤170；0 逗号后空格 / 0 跨栏重复 /
> 0 停用词 / 0 第三方商标词；文案禁试用天数（15 字永久免费不算试用）。
>
> 1.2 ASO 要点：Title 补 `Chinese Etymology` 等高意图词；`Tattoo Meaning` 切入纹身搜索；
> 11 语逐语本地化 Title/Subtitle（不照搬纯英文）；`es-MX` 用墨西哥用词且与 `es-ES` 不逐字相同；
> 线上 11 语描述保留并加「三千年本意」首行钩子 + 买断/离线信任收尾。

---
## App Name（≤30）

| locale | 文案 |
|---|---|
| en-US | `Bone & Ink: Chinese Etymology` |
| zh-Hans | `Bone & Ink：汉字字源与甲骨文` |
| zh-Hant | `Bone & Ink：漢字字源與甲骨文` |
| ja | `Bone & Ink: 漢字の成り立ち辞典` |
| ko | `Bone & Ink: 한자 어원과 갑골문` |
| de-DE | `Bone & Ink: Hanzi Herkunft` |
| es-ES | `Bone & Ink: Etimología China` |
| es-MX | `Bone & Ink: Origen del Hanzi` |
| pt-BR | `Bone & Ink: Etimologia Chinesa` |
| fr-FR | `Bone & Ink: Étymologie Hanzi` |
| ar-SA | `Bone & Ink: أصل الحروف الصينية` |

## Subtitle（≤30）

| locale | 文案 |
|---|---|
| en-US | `Hanzi, Kanji & Tattoo Meaning` |
| zh-Hans | `甲骨、小篆到楷体与纹身寓意` |
| zh-Hant | `甲骨、小篆到楷體與紋身寓意` |
| ja | `甲骨文字・小篆・タトゥーの意味` |
| ko | `소전·한자의 뜻과 타투 의미` |
| de-DE | `Bedeutung, Radikale & Tattoo` |
| es-ES | `Significado de Hanzi y Tatuaje` |
| es-MX | `Caligrafía China y Tatuajes` |
| pt-BR | `Hanzi, Kanji e Significado` |
| fr-FR | `Sens, Calligraphie & Tatouage` |
| ar-SA | `الهانزي والكانجي ومعنى الوشم` |

## Promotional Text（≤170）

| locale | 文案 |
|---|---|
| en-US | `Before a Chinese tattoo, wallpaper, or gift — check the 3,000-year meaning. 80 characters in oracle bone, seal & modern script. Offline, one-time purchase.` |
| zh-Hans | `纹身、壁纸或送礼前先看清三千年的字源。80 字甲骨、小篆、今体三段字形，全程离线，一次买断。` |
| zh-Hant | `紋身、壁紙或送禮前先看清三千年的字源。80 字甲骨、小篆、今體三段字形，全程離線，一次買斷。` |
| ja | `タトゥー・壁紙・贈り物の前に、三千年の字源を確認。80字の甲骨文・小篆・現在形をオフラインで、買い切り。` |
| ko | `타투·배경화면·선물 전에 3천 년의 어원을 확인하세요. 80자의 갑골문·소전·현대 자형을 오프라인으로, 한 번 구매.` |
| de-DE | `Vor Tattoo, Hintergrundbild oder Geschenk die 3000-jährige Herkunft prüfen. 80 Zeichen, Orakel bis heute, offline, einmal kaufen.` |
| es-ES | `Antes de un tatuaje, fondo o regalo, mira su origen de 3.000 años. 80 caracteres de oráculo a hoy, sin conexión, pago único.` |
| es-MX | `Antes de tu tatuaje, fondo o regalo, revisa su origen de 3,000 años. 80 caracteres del oráculo a hoy, sin conexión, un solo pago.` |
| pt-BR | `Antes de uma tatuagem, papel de parede ou presente, veja a origem de 3 mil anos. 80 caracteres do oráculo a hoje, offline, compra única.` |
| fr-FR | `Avant un tatouage, un fond d'écran ou un cadeau, voyez l'origine vieille de 3 000 ans. 80 caractères de l'os oracle à aujourd'hui, hors ligne.` |
| ar-SA | `قبل الوشم أو الخلفية أو الهدية، اعرف أصل الحرف عبر ثلاثة آلاف عام. 80 حرفًا من العظم إلى اليوم، دون اتصال، شراء واحد.` |

## Keywords（≤100）

| locale | 文案 |
|---|---|
| en-US | `oracle,seal,script,character,radical,symbol,calligraphy,dictionary,learn,mandarin,origin,story,art` |
| zh-Hans | `说文解字,部首,书法,学中文,金文,象形文字,篆书,汉字故事,中文入门,六书,偏旁,字典,学习` |
| zh-Hant | `說文解字,部首,書法,學中文,金文,象形文字,篆書,漢字故事,中文入門,六書,偏旁,字典,學習` |
| ja | `字源,説文解字,部首,書道,中国語,ピンイン,漢検,金文,象形文字,中国語学習,音訓,ルーツ,デザイン` |
| ko | `부수,서예,중국어,병음,상형문자,중국어 학습,서체,자원,사전,디자인,루트,캘리그래피` |
| de-DE | `orakelknochen,siegel,schrift,etymologie,kalligrafie,chinesisch,lernen,mandarin,geschichte,zeichen` |
| es-ES | `oráculo,hueso,sello,caligrafía,radical,carácter,aprender,chino,mandarín,historia,arte,diseño` |
| es-MX | `oráculo,hueso,sello,radical,etimología,aprender chino,mandarín,historia,arte,diseño,glifo` |
| pt-BR | `oráculo,osso,sino,caligrafia,radical,aprender,mandarim,história,arte,design,caractere` |
| fr-FR | `oracle,os,sinogramme,radical,apprendre,chinois,mandarin,histoire,art,dessin,caractère` |
| ar-SA | `عظم العراف,الجذور,الخط,الكتابة,التعلم,الماندرين,علم الأصل,القاموس,الفن,التصميم,الرموز` |

---

## Description

### en-US

```
Before choosing a Chinese tattoo, wallpaper, or gift — check the 3,000-year meaning offline.

Every Chinese character began as a picture.

Bone & Ink takes 80 carefully chosen characters and lets you watch them move from oracle-bone scratch to small seal script and the modern form. Scrub through three thousand years, open the seal to see the story inside the character, and follow the radicals that tie a family of words together.

THREE SCRIPTS, ONE CHARACTER
• 80 curated characters, each in oracle-bone, small-seal and modern forms
• Real historical script shapes from open-licensed fonts

DECOMPOSE & ASK
• Character decomposition and radical families
• A radical sandbox that shows how the parts fit together
• Meaning, pronunciation audio and poem fragments

EIGHTY ILLUSTRATIONS, REAL VOICE
• Ink-wash illustration for every character
• Pronunciation audio for every character
• Fully offline — no account, no ads, no tracking

EXPORT IT YOUR WAY
• 3:4 and 9:16 share cards, plus a tattoo stencil mode
• Illustrated, Study, Pure Ink and Tattoo Stencil styles
• Wallpaper-ready 9:16 frames

The first 15 characters are free forever. One purchase unlocks all 80. No subscription. 100% offline.
```

### zh-Hans

```
纹身、壁纸或送礼之前，先离线看清这个字三千年的本意。

每个汉字，最初都是一幅画。

Bone & Ink 精选 80 个汉字，带你看它们从甲骨刻辞走到小篆，再成为今天的写法。拖动时间轴穿过三千年，拆开字形看部件与部首，读一句同源的诗。

• 80 字，每字三段字形
• 甲骨文与小篆采用开源古文字字体
• 字形拆解，同部首的字彼此串联
• 释义、拼音与逐字发音
• 3:4 与 9:16 分享卡，另有纹身模板稿
• 完全离线：无账号、无广告

前 15 字永久免费，一次买断解锁全部 80 字，没有订阅。

写给语言爱好者、设计师、书法练习者，和所有想知道汉字怎么来的人。

一次买断，无订阅，100% 离线。
```

### zh-Hant

```
紋身、壁紙或送禮之前，先離線看清這個字三千年的本意。

每個漢字，最初都是一幅畫。

Bone & Ink 精選 80 個漢字，帶你看它們從甲骨刻辭走到小篆，再成為今天的寫法。拖動時間軸穿過三千年，拆開字形看部件與部首，讀一句同源的詩。

• 80 字，每字三段字形
• 甲骨文與小篆採用開源古文字字型
• 字型拆解，同部首的字彼此串連
• 釋義、拼音與逐字發音
• 3:4 與 9:16 分享卡，另有紋身模板稿
• 完全離線：無帳號、無廣告

前 15 字永久免費，一次買斷解鎖全部 80 字，沒有訂閱。

寫給語言愛好者、設計師、書法練習者，和所有想知道漢字怎麼來的人。

一次買斷，無訂閱，100% 離線。
```

### ja

```
タトゥー、壁紙、贈り物の前に——その字の三千年の由来をオフラインで確かめる。

すべての漢字は、もともと絵でした。

Bone & Ink は 80 の漢字を選び、甲骨文字から小篆、そして今の字形へ至る三段の変化を静かに見せてくれます。タイムラインをドラッグして三千年をわたり、部首に分解された成り立ちを開き、その漢字にあわせた詩の断片に耳を傾けてください。

• 80 字、それぞれ 3 つの段階
• 甲骨文字と小篆はオープンソースの古文字フォントで表示
• 部首の分解と同じ系統のつながり
• 意味・ピンイン・文字ごとの音声
• 3:4 と 9:16 の共有カード、タトゥーの下絵も
• オフライン動作。アカウントも広告もありません

最初の 15 字は永久に無料。買い切りで 80 字すべて解放、サブスクはありません。

語学が好きな人、デザイナー、書を学ぶ人、漢字の由来が気になるすべての人へ。

買い切り、サブスクなし、100% オフライン。
```

### ko

```
타투, 배경화면, 선물 전에 이 글자의 3천 년 뜻을 오프라인으로 확인하세요.

모든 한자는 원래 그림이었습니다.

Bone & Ink는 뜻이 분명한 한자 80자를 골라 갑골문에서 소전, 오늘의 글자로 바뀌는 세 단계를 보여줍니다. 타임라인을 끌어 삼천년을 지나고, 부수로 나뉜 구성을 열고, 그 글자와 짝을 이룬 시구를 들어 보세요.

• 80자, 자마다 세 단계 자형
• 갑골문과 소전은 오픈소스 고문자 글꼴로 표시
• 부수 분해와 같은 계열 글자 연결
• 뜻, 병음, 글자별 음성
• 3:4·9:16 공유 카드와 타투 밑그림
• 오프라인 동작 — 계정도 광고도 없음

첫 15자는 영원히 무료입니다. 한 번 구매로 80자 전체가 열리고, 구독은 없습니다.

언어를 좋아하는 사람, 디자이너, 서예를 연습하는 사람, 한자의 유래가 궁금한 모두를 위해.

일회 구매, 구독 없음, 100% 오프라인.
```

### de-DE

```
Vor Tattoo, Hintergrundbild oder Geschenk — prüfe die 3000-jährige Bedeutung offline.

Jedes chinesische Zeichen begann als Bild.

Bone & Ink folgt 80 sorgfältig gewählten Zeichen vom Orakelknochen über die kleine Siegelschrift bis zur heutigen Form. Zieh die Zeitleiste durch dreitausend Jahre, öffne die Zerlegung in Radikale und lies den Vers, der zu jedem Zeichen gehört.

• 80 Zeichen, jeweils drei Stufen
• Orakel- und Siegelschrift aus freien Schriften
• Zerlegung in Radikale und Zeichenfamilien
• Bedeutung, Pinyin und Audio pro Zeichen
• Karten in 3:4 und 9:16, dazu Tattoo-Vorlagen
• Komplett offline — kein Konto, keine Werbung

Die ersten 15 Zeichen bleiben dauerhaft frei. Ein Kauf schaltet alle 80 frei, ohne Abo.

Für Sprachbegeisterte, Gestaltende, Kalligraphinnen — und alle, die wissen wollen, woher Hanzi kommen.

Einmalkauf. Kein Abo. 100 % offline.
```

### es-ES

```
Antes de un tatuaje, un fondo de pantalla o un regalo, consulta su significado de 3.000 años sin conexión.

Cada carácter chino empezó siendo un dibujo.

Bone & Ink sigue 80 caracteres escogidos desde los huesos de oráculo hasta la escritura sello pequeña y la forma actual. Arrastra la línea de tiempo por tres mil años, abre la descomposición en radicales y lee el verso que acompaña a cada carácter.

• 80 caracteres, tres etapas cada uno
• Formas oráculo y sello con tipografías libres
• Descomposición en radicales y familias
• Significado, pinyin y audio de cada carácter
• Tarjetas 3:4 y 9:16, más plantillas de tatuaje
• Totalmente sin conexión: sin cuenta ni anuncios

Los 15 primeros caracteres son gratis para siempre. Una compra desbloquea los 80, sin suscripción.

Para quien ama los idiomas, diseñadores, calígrafos y curiosos del chino.

Pago único. Sin suscripción. 100 % sin conexión.
```

### es-MX

```
Antes de elegir un tatuaje, fondo de pantalla o regalo, revisa su significado de 3,000 años sin conexión.

Cada carácter chino comenzó como un dibujo.

Bone & Ink recorre 80 caracteres elegidos, del hueso de oráculo a la escritura sello y al trazo que usamos hoy. Mueve la línea de tiempo a través de tres mil años, abre la descomposición en radicales y escucha el verso ligado a cada carácter.

• 80 caracteres, tres etapas cada uno
• Formas oráculo y sello con fuentes libres
• Descomposición en radicales y familias
• Significado, pinyin y audio por carácter
• Tarjetas 3:4 y 9:16, además de plantillas de tatuaje
• Funciona sin conexión, sin cuenta y sin anuncios

Los primeros 15 caracteres siguen gratis para siempre. Una sola compra abre los 80, sin suscripciones.

Para estudiantes de chino, diseñadores, calígrafos y curiosos.

Un solo pago. Sin suscripción. 100 % sin conexión.
```

### pt-BR

```
Antes de escolher uma tatuagem, papel de parede ou presente, veja o significado de 3 mil anos offline.

Todo caractere chinês começou como um desenho.

Bone & Ink acompanha 80 caracteres escolhidos, do osso oráculo ao selo pequeno e à forma moderna. Arraste a linha do tempo por três mil anos, abra a decomposição em radicais e leia o verso ligado a cada caractere.

• 80 caracteres, três etapas cada um
• Formas oráculo e selo com fontes livres
• Decomposição em radicais e famílias de sinais
• Significado, pinyin e áudio de cada caractere
• Cartões 3:4 e 9:16, além de moldes de tatuagem
• Funciona offline — sem conta, sem anúncios

Os 15 primeiros caracteres são gratuitos para sempre. Uma compra libera os 80, sem assinatura.

Para quem ama idiomas, designers, calígrafos e curiosos sobre o chinês.

Pagamento único. Sem assinatura. 100 % offline.
```

### fr-FR

```
Avant un tatouage, un fond d'écran ou un cadeau, vérifiez son sens vieux de 3 000 ans hors ligne.

Chaque sinogramme a commencé comme un dessin.

Bone & Ink suit 80 caractères bien choisis, de l'inscription sur os oracle au petit sceau puis à la forme moderne. Fais glisser la frise à travers trois mille ans, ouvre la décomposition en radicaux et lis le vers associé à chaque caractère.

• 80 caractères, trois états chacun
• Formes oracle et sceau issues de polices libres
• Décomposition en radicaux et familles de signes
• Sens, pinyin et audio pour chaque caractère
• Cartes 3:4 et 9:16, gabarits de tatouage
• 100 % hors ligne — sans compte ni publicité

Les 15 premiers caractères restent gratuits. Un achat unique débloque les 80, sans abonnement.

Pour les amoureux des langues, les designers, les calligraphes et les curieux du chinois.

Achat unique. Sans abonnement. 100 % hors ligne.
```

### ar-SA

```
قبل اختيار وشم أو خلفية أو هدية، اطّلع على معناه عبر ثلاثة آلاف عام دون اتصال.

كل حرف صيني بدأ رسمة.

يتابع Bone & Ink ثمانين حرفًا مختارًا من نقش عظم العراف إلى ختم صغير ثم الشكل الحديث. اسحب الشريط الزمني عبر ثلاثة آلاف عام، وافتح تفكيك الجذور، واقرأ البيت الذي يرافق كل حرف.

• 80 حرفًا، ثلاث مراحل لكل حرف
• أشكال العراف والختم من خطوط مفتوحة المصدر
• تفكيك الجذور وربط عائلات الحروف
• المعنى والبينيون والصوت لكل حرف
• بطاقات 3:4 و9:16 ونماذج وشوم
• يعمل بلا إنترنت — بلا حساب ولا إعلانات

أول 15 حرفًا مجانية دائمًا، وشراء واحد يفتح الثمانين بلا اشتراك.

لمن يحب اللغات، وللمصممين والخطاطين ومن يهتم بأصول الصينية.

شراء لمرة واحدة. بلا اشتراك. دون اتصال 100%.
```

---

## 1.2 变更清单（相对 1.1 线上）

- 11 语 Title 全部加入本地高意图词（1.1 线上均为裸 `Bone & Ink`，仅 10/30）。
- 11 语 Subtitle 加入纹身寓意 / 含义词（`Tattoo Meaning`、`纹身寓意`、`タトゥーの意味` 等）。
- 11 语 Keywords 逐语去重（不再与各自 Title/Subtitle 重复），en-US 换 `oracle,seal,script,...` 共 98/100。
- 11 语 Description 首行改「三千年本意」钩子，末尾加 `One-time purchase. No subscription. 100% offline.`（本地化）。
- 线上 1.1 原样只读存档：`live-1.1-metadata.json`（11 语 name/subtitle/promo/keywords/description/whatsNew/profile URLs）。
