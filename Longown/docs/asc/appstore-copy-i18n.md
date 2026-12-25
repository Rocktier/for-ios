# Longown — ASC 多语言商店文案（1.3 提交用 · 本地化 Title & Keywords 改版）

> 用途：ASC 里各语言字段照抄本文件；`scripts/asc_release.py` 直接解析本文件。
> 红线：无订阅、无账号、无第三方追踪；分享卡默认可隐藏原价；一次性买断。
> 1.3 改动：11 语 Title 本地化、Keywords 去空格去重换长尾、`es-MX` 修正 `coste→costo`；
> 等 `1.2 (14)` 过审后再随 `1.3` 提交（`1.2` 在审禁碰）。
>
> 字符上限（ASC 硬限制）：App Name ≤30 · Subtitle ≤30 · Promotional Text ≤170 ·
> Keywords ≤100 · Description ≤4000。校验跑 `python3 tools/check_aso.py`。

---

## App Name（≤30）

| locale | 文案 |
|---|---|
| en-US（基线） | `Longown: Cost Per Day Tracker` |
| zh-Hans | `Longown - 日均成本与持有记账` |
| zh-Hant | `Longown - 日均成本與持有記帳` |
| ja | `Longown - 日割コスト・所有記録` |
| ko | `Longown - 일일 비용・소유 기록` |
| de | `Longown - Kosten pro Tag` |
| es-ES | `Longown - Coste por día` |
| es-MX | `Longown - Costo por día` |
| pt-BR | `Longown - Custo por dia` |
| fr-FR | `Longown - Coût par jour` |
| ar-SA | `Longown - تكلفة اليوم` |

## Subtitle（≤30）

| locale | 文案 |
|---|---|
| en-US（基线） | `Wear Value & Ownership Ledger` |
| zh-Hans | `残值、保修与断舍离清单` |
| zh-Hant | `殘值、保固與斷捨離清單` |
| ja | `残価・保証・手放し台帳` |
| ko | `잔존 가치·보증·정리 장부` |
| de | `Abnutzungswert & Besitz-Ledger` |
| es-ES | `Valor de uso y propiedad` |
| es-MX | `Valor de uso y registro` |
| pt-BR | `Valor de uso e posse` |
| fr-FR | `Valeur d'usage et possession` |
| ar-SA | `قيمة الاستخدام وسجل الملكية` |

## Promotional Text（≤170，可随版本改、不用重新提审）

| locale | 文案 |
|---|---|
| en-US（基线） | `Bought something expensive and wondering if it paid off? Track cost-per-day, wear value & resale net cost offline. Hide prices when sharing. One-time purchase.` |
| zh-Hans | `把持有变成安静的长期故事。10 秒建档，日均成本随天数下降；分享卡片默认隐藏原价，只讲你与物品的故事。` |
| zh-Hant | `把持有變成安靜的長期故事。10 秒建檔，日均成本隨天數下降；分享卡片預設隱藏原價，只講你與物品的故事。` |
| ja | `持ち物を静かな長期の物語に。10秒で記録し、1日あたりのコストが下がるのを見守る。共有カードは購入価格を隠せます。` |
| ko | `소유물을 조용한 장기 이야기로. 10초 만에 기록하고 하루 비용이 내려가는 걸 지켜보세요. 공유 카드는 구매가를 숨깁니다.` |
| de | `Ein ruhiger Tracker für alles, was Sie besitzen. In zehn Sekunden erfassen, sinkende Tageskosten beobachten, saubere Karten ohne Kaufpreis teilen.` |
| es-ES | `¿Compraste algo caro y dudas si ha valido la pena? Sigue el coste por día, el valor de uso y el neto de reventa sin conexión. Oculta el precio al compartir. Pago único.` |
| es-MX | `¿Compraste algo caro y no sabes si ya se pagó? Sigue el costo por día, el valor de uso y el neto de reventa sin conexión. Oculta el precio al compartir. Un solo pago.` |
| pt-BR | `Um registro tranquilo de tudo o que você tem. Adicione em dez segundos, veja o custo por dia cair e compartilhe cartões sem o preço pago.` |
| fr-FR | `Un suivi serein de tout ce que vous possédez. Ajoutez en dix secondes, regardez le coût par jour baisser et partagez des cartes sans le prix d'achat.` |
| ar-SA | `تتبّع هادئ لكل ما تملك. أضف العنصر في عشر ثوانٍ، راقب انخفاض التكلفة اليومية، وشارك بطاقات دون إظهار سعر الشراء.` |

## Keywords（≤100）

| locale | 文案 |
|---|---|
| en-US（基线） | `bifl,purchase,warranty,resale,depreciation,inventory,declutter,capsule,minimal,spend,gear,asset,use` |
| zh-Hans | `耐用品,长期主义,保值,转卖,折旧,收纳,极简,资产,消费,回本,买断,用品` |
| zh-Hant | `耐用品,長期主義,保值,轉賣,折舊,收納,極簡,資產,消費,回本,買斷,用品` |
| ja | `家計簿,ミニマル,断捨離,長く使う,買い替え,売却,減価償却,耐久性,コスパ,節約,持ち物,管理,買い切り` |
| ko | `가계부,미니멀,장기사용,중고판매,감가상각,내구성,가성비,절약,소장,환급,구매기록,재테크` |
| de | `anschaffung,garantie,wiederverkauf,inventar,minimalismus,ausgaben,gebraucht,eigentum,lebensdauer` |
| es-ES | `garantía,reventa,depreciación,inventario,minimalismo,ahorro,gastos,duradero,colección,bifl,compra` |
| es-MX | `garantía,reventa,depreciación,inventario,minimalismo,ahorro,gastos,duradero,colección,bifl,compra` |
| pt-BR | `garantia,revenda,depreciação,inventário,minimalismo,economia,gastos,durável,itens,coleção,compra` |
| fr-FR | `garantie,revente,dépréciation,inventaire,minimalisme,économies,dépenses,durable,collection,bifl` |
| ar-SA | `ضمان,إعادة البيع,إهلاك,جرد,ممتلكات,بساطة,ادخار,مصروفات,متانة,أصول,شراء,قطع` |

ASO 口径：每语 Keywords 均无逗号后空格、已剔除与各自 Title/Subtitle 重复的词（如 `cost per day`、
`tracker`、`propiedad`），补入保修 / 转卖 / 折旧 / 断舍离 / 极简长尾。`es-MX` 用墨区拼法 `costo`。

## Description（≤4000）

### en-US（基线）

```
Longown turns what you own into a calm, long-term story. Log an item in ten seconds — photo, price, purchase date — and watch its cost per day fall with every day you keep it.

Retire or sell an item and the final cost stays honest. Milestones show how far each piece has come, from day one to pennies a day. Share clean cards that never expose what you paid.

No account. No subscription. Your data stays on your device and in your private iCloud container. One-time purchase unlocks unlimited items. iCloud sync and CSV / JSON export are available to everyone.
```

### zh-Hans

```
Longown 把持有变成安静的长期故事。10 秒建档：拍照、价格、购买日期，然后看着日均成本随持有天数一天天下降。

退役或转卖时，最终成本依然真实。里程碑记录每件物品从第一天到几毛钱一天的全过程。分享卡片默认隐藏原价，只讲故事。

无账号、无订阅。数据只留在设备和你的私有 iCloud。一次买断解锁无限物品；iCloud 同步与 CSV / JSON 导出对所有用户开放。
```

### zh-Hant

```
Longown 把持有變成安靜的長期故事。10 秒建檔：拍照、價格、購買日期，然後看著日均成本隨持有天數一天天下降。

退役或轉賣時，最終成本依然真實。里程碑記錄每件物品從第一天到幾毛錢一天的過程。分享卡片預設隱藏原價，只講故事。

無帳號、無訂閱。資料只留在裝置與你的私密 iCloud。一次買斷解鎖無限物品；iCloud 同步與 CSV / JSON 匯出對所有使用者開放。
```

### ja

```
Longown は、持ち物を静かな長期の物語に変えます。写真・価格・購入日を入れるだけ、10秒で記録完了。持ち続けるほど1日あたりのコストは下がっていきます。

使い終えたり売ったりしても、最終コストは正直なまま。マイルストーンは初日から数円へ至る道のりを記録します。シェアカードは購入価格を隠せます。

アカウント不要、サブスクなし。データは端末とプライベート iCloud だけに保存。一度の購入で登録数が無制限になります。iCloud 同期と CSV / JSON 書き出しはすべてのユーザーが利用できます。
```

### ko

```
Longown은 소유물을 조용한 장기 이야기로 바꿉니다. 사진, 가격, 구매일을 넣으면 10초에 기록 완료. 오래 가질수록 하루 비용은 계속 내려갑니다.

퇴역이나 판매 후에도 최종 비용은 정직하게 남습니다. 마일스트는 첫날부터 몇 원 단위까지의 여정을 기록합니다. 공유 카드는 구매가를 숨길 수 있습니다.

계정 없음, 구독 없음. 데이터는 기기와 개인 iCloud에만 저장됩니다. 한 번 구매로 항목 수 제한이 사라집니다. iCloud 동기화와 CSV / JSON 내보내기는 모든 사용자가 이용할 수 있습니다.
```

### de

```
Longown macht aus Ihren Dingen eine ruhige, langfristige Geschichte. In zehn Sekunden erfasst: Foto, Preis, Kaufdatum. Je länger Sie behalten, desto tiefer sinken die Kosten pro Tag.

Ausgedient oder verkauft? Die Endkosten bleiben ehrlich. Meilensteine zeigen den Weg vom ersten Tag bis zu wenigen Cent. Share-Karten können den Kaufpreis verbergen.

Kein Konto. Kein Abo. Ihre Daten bleiben auf dem Gerät und in Ihrer privaten iCloud. Eine einmalige Zahlung hebt das Limit aktiver Gegenstände auf. iCloud-Sync und CSV-/JSON-Export stehen allen Nutzern zur Verfügung.
```

### es-ES

```
Longown convierte lo que tienes en una historia tranquila y duradera. Registra en diez segundos: foto, precio y fecha. Cuanto más lo guardes, más baja el coste por día.

Al retirar o vender un artículo, el coste final sigue siendo honesto. Los hitos muestran el camino desde el primer día hasta unos céntimos. Las tarjetas pueden ocultar el precio de compra.

Sin cuenta. Sin suscripción. Tus datos quedan en el dispositivo y en tu iCloud privado. Un pago único elimina el límite de artículos activos. La sincronización iCloud y la exportación CSV / JSON están disponibles para todos.
```

### es-MX

```
Longown convierte lo que tienes en una historia tranquila y duradera. Registra en diez segundos: foto, precio y fecha. Cuanto más lo guardes, más baja el costo por día.

Al retirar o vender un artículo, el costo final sigue siendo honesto. Los hitos muestran el camino desde el primer día hasta unos centavos. Las tarjetas pueden ocultar el precio de compra.

Sin cuenta. Sin suscripción. Tus datos quedan en el dispositivo y en tu iCloud privado. Un pago único elimina el límite de artículos activos. La sincronización iCloud y la exportación CSV / JSON están disponibles para todos.
```

### pt-BR

```
Longown transforma o que você tem em uma história calma e duradoura. Registre em dez segundos: foto, preço e data. Quanto mais você guarda, menor o custo por dia.

Ao aposentar ou vender um item, o custo final continua honesto. Os marcos mostram o caminho do primeiro dia até alguns centavos. Os cartões podem ocultar o preço de compra.

Sem conta. Sem assinatura. Seus dados ficam no dispositivo e no seu iCloud privado. Uma compra única remove o limite de itens ativos. A sincronização iCloud e a exportação CSV / JSON estão disponíveis para todos.
```

### fr-FR

```
Longown transforme vos objets en une histoire calme et durable. Ajoutez en dix secondes : photo, prix, date d'achat. Plus vous gardez un objet, plus son coût quotidien baisse.

Retiré ou vendu ? Le coût final reste honnête. Les jalons retracent le chemin du premier jour à quelques centimes. Les cartes peuvent masquer le prix d'achat.

Pas de compte. Pas d'abonnement. Vos données restent sur l'appareil et dans votre iCloud privé. Un achat unique supprime la limite d'objets actifs. La synchronisation iCloud et l'export CSV / JSON sont disponibles pour tous.
```

### ar-SA

```
يحوّل Longown ممتلكاتك إلى قصة هادئة وطويلة الأمد. أضف العنصر في عشر ثوانٍ: صورة، سعر، تاريخ الشراء. وكلما احتفظت به أكثر، انخفضت تكلفته اليومية.

عند التقاعد أو البيع تظل التكلفة النهائية صادقة. تُظهر المحطات الطريق من اليوم الأول إلى بضعة قروش. يمكن إخفاء سعر الشراء في بطاقات المشاركة.

بلا حساب. بلا اشتراك. بياناتك تبقى على الجهاز وفي iCloud الخاص بك. يفتح الشراء لمرة واحدة عددًا غير محدود من العناصر النشطة. مزامنة iCloud وتصدير CSV / JSON متاحان لجميع المستخدمين.
```

---

## What's New — 1.0

### en-US（基线）

```
First release. Log any item in ten seconds, watch its cost per day fall, retire or sell it honestly, and share clean cards that hide the purchase price.
```

### zh-Hans

```
首个版本。10 秒记录任意物品，看着日均成本一天天下降；退役或转卖时如实结算，分享卡片可隐藏购买价。
```

### zh-Hant

```
首個版本。10 秒記錄任意物品，看著日均成本一天天下降；退役或轉賣時如實結算，分享卡片可隱藏購買價。
```

### ja

```
初回リリース。10秒でアイテムを記録し、1日あたりのコストが下がるのを実感。引退・売却も正直に記録し、購入価格を隠せる共有カードも作れます。
```

### ko

```
첫 출시. 10초 만에 물건을 기록하고 하루 비용이 내려가는 것을 확인하세요. 은퇴·판매도 정직하게 기록하며, 구매가를 숨긴 공유 카드를 만들 수 있습니다.
```

### de

```
Erste Version. Erfassen Sie jeden Gegenstand in zehn Sekunden, beobachten Sie sinkende Tageskosten, schließen Sie ehrlich ab und teilen Sie Karten ohne Kaufpreis.
```

### es-ES / es-MX（同一份）

```
Primera versión. Registra cualquier artículo en diez segundos, mira caer su coste por día, retíralo o véndelo con honestidad y comparte tarjetas sin el precio de compra.
```

### pt-BR

```
Primeira versão. Registre qualquer item em dez segundos, veja o custo por dia cair, encerre com honestidade e compartilhe cartões sem o preço pago.
```

### fr-FR

```
Première version. Ajoutez n'importe quel objet en dix secondes, regardez son coût par jour baisser, clôturez honnêtement et partagez des cartes sans le prix d'achat.
```

### ar-SA

```
الإصدار الأول. سجّل أي عنصر في عشر ثوانٍ، راقب انخفاض تكلفته اليومية، وأغلق الحساب بصدق، وشارك بطاقات دون إظهار سعر الشراء.
```