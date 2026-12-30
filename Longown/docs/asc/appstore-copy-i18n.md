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
---

## What's New — 1.3

### en-US

```
Before you buy, try the new Calibrator: enter a price, expected years of use and resale value to see the projected cost per day, the date it drops under 1 per day, and how it compares with what you already own. Save an idea to a 7-day watchlist to revisit it later.
The home screen widget now recalculates at midnight and shows today's drop, with a lock screen countdown to your next milestone and optional local reminders when you reach one. Track items by day or by use, and log maintenance, upgrades and warranty claims on a service timeline.
Longown Pro exports a searchable vector PDF: a home inventory for insurance or a resale provenance dossier for one item. You can also import a JSON backup, search and filter your list, and share sharper posters.
```

### zh-Hans

```
买之前先用新的「买前校准器」算一算：输入价格、预期使用年数和残值，立刻看到预计日均成本、日均降到 1 以下的日期，以及和已持有物品的对比。还可以放进 7 天冷静期观察单，过几天再决定。
桌面小组件现在会在午夜自动重算并显示今天的降价；锁屏能看到下一个里程碑倒计时，达成的里程碑也会发本地提醒。新增按天/按次两种记录方式，并可为物品记录维修、升级和保修时间轴。
Longown Pro 支持导出可搜索的矢量 PDF：家庭财产保险清单，或单品的二手转卖履历书。也可以导入 JSON 备份、搜索排序筛选列表，分享海报更清晰。
```

### zh-Hant

```
買之前先用新的「買前校準器」算一算：輸入價格、預期使用年數與殘值，立刻看到預計日均成本、日均降到 1 以下的日期，以及和已持有物品的比較。還可以放進 7 天冷靜期觀察單，過幾天再決定。
桌面小工具現在會在午夜自動重算並顯示今天的降價；鎖定畫面能看到下一個里程碑倒數，達成的里程碑也會發出本機提醒。新增按日／按次兩種記錄方式，並可為物品記錄維修、升級與保固時間軸。
Longown Pro 支援匯出可搜尋的向量 PDF：家庭財產保險清單，或單品的二手轉賣履歷書。也可以匯入 JSON 備份、搜尋排序篩選清單，分享海報更清晰。
```

### ja

```
買う前に新機能「買前キャリブレーター」で試算：価格・想定使用年数・残価を入れると、予想される1日あたりコスト、1日あたり1を下回る日、すでに記録しているモノとの比較がすぐに分かります。7日間の様子見リストに入れて、後で見直すこともできます。
ホーム画面ウィジェットは深夜0時に自動で再計算し、今日の値下がりを表示。ロック画面には次のマイルストーンまでのカウントダウンが並び、達成時にはローカル通知で知らせます。日割り／回数制の両方に対応し、メンテナンス・アップグレード・保証の履歴をタイムラインで記録できます。
Longown Pro は検索可能なベクターPDFを書き出せます：保険用の家財目録、または単品の売却用来歴書。JSONバックアップの読み込み、検索・並べ替え・絞り込み、より鮮明な共有ポスターも使えます。
```

### ko

```
구매 전에 새 보정기로 미리 계산해 보세요. 가격, 예상 사용 연수, 잔존 가치를 입력하면 예상 일일 비용과 일일 비용이 1 아래로 떨어지는 날짜, 이미 가진 물건과의 비교가 바로 보입니다. 7일 고민 목록에 담아 두고 나중에 다시 판단할 수 있습니다.
홈 화면 위젯은 이제 자정에 자동으로 다시 계산해 오늘의 하락분을 보여 주며, 잠금 화면에는 다음 마일스톤까지의 남은 날짜가 표시되고, 달성하면 로컬 알림으로 알려 줍니다. 일 단위·사용 횟수 단위 기록을 모두 지원하고, 수리·업그레이드·보증 내역을 타임라인으로 남길 수 있습니다.
Longown Pro는 검색 가능한 벡터 PDF를 내보냅니다. 보험용 가정 용품 목록이나 단일 품목의 중고 거래 이력서를 만들 수 있습니다. JSON 백업 가져오기, 목록 검색·정렬·필터, 더 선명한 공유 포스터도 지원합니다.
```

### de

```
Vor dem Kauf hilft der neue Kalibrator: Preis, erwartete Nutzungsdauer und Restwert eingeben und sehen, welche Tageskosten zu erwarten sind, ab wann sie unter 1 pro Tag fallen und wie das Objekt im Vergleich zu Ihrem Bestand abschneidet. Ideen lassen sich 7 Tage auf einer Beobachtungsliste parken.
Das Home-Bildschirm-Widget rechnet jetzt um Mitternacht neu und zeigt den heutigen Rückgang; auf dem Sperrbildschirm läuft der Countdown zum nächsten Meilenstein, und erreichte Meilensteine lösen lokale Erinnerungen aus. Erfassen Sie täglich oder pro Nutzung und dokumentieren Sie Wartung, Upgrades und Garantiefälle in einer Zeitleiste.
Longown Pro exportiert durchsuchbare Vektor-PDFs: ein Hausratsverzeichnis für die Versicherung oder eine Verkaufschronik für einen einzelnen Gegenstand. Außerdem: JSON-Backup importieren, Liste durchsuchen und filtern, schärfere Share-Poster.
```

### es-ES

```
Antes de comprar, prueba el nuevo Calibrador: introduce el precio, los años de uso previstos y el valor residual para ver el coste diario estimado, la fecha en que baja de 1 al día y cómo se compara con lo que ya tienes. Guarda una idea en la lista de observación de 7 días para decidir más tarde.
El widget de inicio ahora recalcula a medianoche y muestra la bajada de hoy, con una cuenta atrás en la pantalla de bloqueo hasta el próximo hito y avisos locales opcionales al alcanzarlo. Registra por día o por uso, y anota mantenimiento, mejoras y garantías en una línea de tiempo.
Longown Pro exporta PDF vectoriales con texto buscable: un inventario del hogar para el seguro o un historial de procedencia para un artículo. También puedes importar una copia JSON, buscar y filtrar la lista, y compartir pósters más nítidos.
```

### es-MX

```
Antes de comprar, prueba el nuevo Calibrador: escribe el precio, los años de uso esperados y el valor de reventa para ver el costo diario estimado, la fecha en que baja de 1 al día y cómo se compara con lo que ya tienes. Guarda una idea en la lista de observación de 7 días para decidir después.
El widget de inicio ahora recalcula a medianoche y muestra la bajada de hoy, con una cuenta regresiva en la pantalla de bloqueo hasta el próximo hito y avisos locales opcionales al lograrlo. Registra por día o por uso, y anota mantenimiento, mejoras y garantías en una línea de tiempo.
Longown Pro exporta PDF vectoriales con texto buscable: un inventario del hogar para el seguro o un historial de procedencia para un artículo. También puedes importar una copia JSON, buscar y filtrar la lista, y compartir pósters más nítidos.
```

### pt-BR

```
Antes de comprar, experimente o novo Calibrador: informe o preço, os anos de uso esperados e o valor de revenda para ver o custo diário projetado, a data em que ele cai abaixo de 1 por dia e como se compara ao que você já tem. Salve uma ideia em uma lista de observação de 7 dias para decidir depois.
O widget da tela de início agora recalcula à meia-noite e mostra a queda de hoje, com uma contagem regressiva na tela de bloqueio até o próximo marco e lembretes locais opcionais quando você o alcança. Registre por dia ou por uso e anote manutenção, upgrades e garantias em uma linha do tempo.
O Longown Pro exporta PDFs vetoriais com texto pesquisável: um inventário da casa para o seguro ou um histórico de procedência para um item. Você também pode importar um backup JSON, buscar e filtrar a lista, e compartilhar pôsteres mais nítidos.
```

### fr-FR

```
Avant d'acheter, essayez le nouveau Calibreur : saisissez le prix, la durée d'usage prévue et la valeur de revente pour voir le coût par jour estimé, la date à laquelle il passe sous 1 par jour et la comparaison avec ce que vous possédez déjà. Enregistrez une idée dans la liste d'observation de 7 jours pour y revenir plus tard.
Le widget de l'écran d'accueil se recalcule désormais à minuit et affiche la baisse du jour ; sur l'écran verrouillé, un compte à rebours mène au prochain jalon, et des rappels locaux optionnels vous préviennent quand vous l'atteignez. Suivez par jour ou par usage, et consignez entretien, mises à niveau et garanties dans une chronologie.
Longown Pro exporte des PDF vectoriels avec texte sélectionnable : un inventaire du foyer pour l'assurance ou un dossier de provenance pour un objet. Vous pouvez aussi importer une sauvegarde JSON, rechercher et filtrer la liste, et partager des affiches plus nettes.
```

### ar-SA

```
قبل الشراء، جرّب المقياس الجديد: أدخل السعر وسنوات الاستخدام المتوقعة وقيمة إعادة البيع لترى التكلفة اليومية المتوقعة، وتاريخ انخفاضها تحت 1 في اليوم، ومقارنتها بما تملكه بالفعل. احفظ الفكرة في قائمة مراقبة لمدة 7 أيام لتعود إليها لاحقًا.
يعيد ويدجت الشاشة الرئيسية الحساب الآن عند منتصف الليل ويعرض انخفاض اليوم، مع عدّاد تنازلي على شاشة القفل حتى المحطة التالية، وتنبيهات محلية اختيارية عند بلوغها. سجّل باليوم أو بالاستخدام، ودوّن الصيانة والترقيات والضمان في خط زمني.
يصدّر Longown Pro ملفات PDF متجهة قابلة للبحث: جرد منزل للتأمين أو سجل تتبّع لعنصر واحد. يمكنك أيضًا استيراد نسخة JSON الاحتياطية، والبحث في القائمة وفرزها وتصفيتها، ومشاركة ملصقات أكثر وضوحًا.
```


---

## What's New — 1.4

### en-US

```
Scan a receipt right from the add form: on-device reading fills in the total, purchase date and item name, with no network. Turn on Clean Cutout to lift an item photo off its background in one tap — processed entirely on device, and it falls back to the original if the subject is unclear.
Add a warranty expiry date or a maintenance interval and get a quiet local reminder when it is due. Attach a receipt photo to any item, and your vector PDF dossier now includes the receipt page.
See a collection's combined daily cost at a glance — group items like EDC or Desk and hide the total whenever you share. On iPad, the ledger now opens as a native split view: list on the left, cost curves and service history on the right.
```

### zh-Hans

```
新增物品时直接扫描小票：本机识别总价、购买日期和商品名并自动填入，全程不联网。打开「一键抠图」即可把商品照从杂乱背景中分离——完全在本机处理，主体不清晰时诚实回退原图。
填写保修到期日或保养周期，到期前会收到轻量本地提醒。为物品添加小票照片后，导出的矢量 PDF 履历也会附上小票页。
「装备组合日均成本」一眼看清一组物品的每日花费——按 EDC、桌面等分组，晒单时可隐藏总价。iPad 上原生分栏：左侧清单，右侧成本曲线与维修保养记录。
```

### zh-Hant

```
新增物品時直接掃描收據：本機辨識總價、購買日期與商品名稱並自動填入，全程不連網。開啟「一鍵去背」即可把商品照從雜亂背景中分離——完全在本機處理，主體不清晰時誠實回退原圖。
填寫保固到期日或保養週期，到期前會收到輕量本機提醒。為物品加上收據照片後，匯出的向量 PDF 履歷也會附上收據頁。
「裝備組合日均成本」一眼看清一組物品的每日花費——按 EDC、桌面等分組，分享時可隱藏總價。iPad 上原生分欄：左側清單，右側成本曲線與維修保養記錄。
```

### ja

```
追加フォームからレシートをそのままスキャン：端末内で合計金額・購入日・商品名を読み取り自動入力します。通信は不要です。「背景をきれいに除去」をオンにすると、商品写真の背景をワンタップで分離。すべて端末内で処理し、被写体が不明瞭なときは元の写真に戻します。
保証期限やメンテナンス周期を設定すると、時期が来たら控えめなローカル通知でお知らせ。レシート写真を添付すると、書き出すベクターPDFの履歴書にレシートページも含まれます。
「コレクションの1日あたりコスト」で、EDCやデスクなどのグループ単位の合計をひと目で確認。共有時は合計金額を隠せます。iPadではネイティブの分割表示に対応し、左にリスト、右にコスト曲線と保証・メンテナンス履歴を表示します。
```

### ko

```
추가 화면에서 영수증을 바로 스캔하세요. 기기 안에서 합계, 구매 날짜, 상품명을 읽어 자동으로 채워 주며 네트워크가 필요 없습니다. '깔끔한 컷아웃'을 켜면 상품 사진의 배경을 탭 한 번으로 분리합니다. 모든 처리는 기기 안에서 이루어지고, 피사체가 불분명하면 원본 사진으로 되돌립니다.
보증 만료일이나 정기 점검 주기를 입력하면 시기가 되었을 때 조용한 로컬 알림으로 알려 줍니다. 영수증 사진을 첨부하면 벡터 PDF 이력서에 영수증 페이지가 함께 들어갑니다.
'컬렉션 일일 비용'으로 EDC나 책상처럼 묶은 그룹의 하루 비용을 한눈에 확인하고, 공유할 때는 총액을 숨길 수 있습니다. iPad에서는 네이티브 분할 화면으로 왼쪽에는 목록, 오른쪽에는 비용 곡선과 정비 기록을 보여 줍니다.
```

### de

```
Scannen Sie einen Beleg direkt im Hinzufügen-Formular: Die Erkennung auf dem Gerät trägt Summe, Kaufdatum und Artikelnamen ein – ganz ohne Netzwerk. Mit „Sauberer Ausschnitt“ lösen Sie ein Produktfoto per Tipp vom Hintergrund. Die Verarbeitung läuft vollständig auf dem Gerät; bei unklarem Motiv bleibt das Original erhalten.
Garantieende oder Wartungsintervall eintragen und eine leise lokale Erinnerung erhalten, wenn es so weit ist. Hängen Sie ein Belegfoto an einen Gegenstand – Ihr Vektor-PDF-Dossier enthält dann auch die Belegseite.
Die „Tageskosten der Sammlung“ zeigen die gemeinsamen Kosten einer Gruppe wie EDC oder Schreibtisch auf einen Blick; beim Teilen lässt sich die Summe verbergen. Auf dem iPad nutzt das Register jetzt eine native geteilte Ansicht: Liste links, Kostenkurve und Wartungshistorie rechts.
```

### es-ES

```
Escanea un recibo desde el formulario de alta: la lectura en el dispositivo rellena el total, la fecha de compra y el nombre del artículo, sin conexión. Activa «Recorte limpio» para separar la foto del producto de su fondo con un toque; todo se procesa en el dispositivo y, si el sujeto no está claro, se conserva la foto original.
Añade una fecha de fin de garantía o un intervalo de mantenimiento y recibe un discreto recordatorio local cuando toque. Adjunta una foto del recibo y tu expediente PDF vectorial incluirá también la página del recibo.
El «Costo diario de la colección» muestra de un vistazo el gasto conjunto de un grupo como EDC o escritorio, y permite ocultar el total al compartir. En iPad, el libro usa ahora una vista dividida nativa: lista a la izquierda, curva de coste e historial de servicio a la derecha.
```

### es-MX

```
Escanea un recibo desde el formulario de alta: la lectura en el dispositivo llena el total, la fecha de compra y el nombre del artículo, sin conexión. Activa «Recorte limpio» para separar la foto del producto de su fondo con un toque; todo se procesa en el dispositivo y, si el sujeto no es claro, se conserva la foto original.
Agrega una fecha de vencimiento de garantía o un intervalo de mantenimiento y recibe un discreto recordatorio local cuando corresponda. Adjunta una foto del recibo y tu expediente PDF vectorial incluirá también la página del recibo.
El «Costo diario de la colección» muestra de un vistazo el gasto conjunto de un grupo como EDC o escritorio, y permite ocultar el total al compartir. En iPad, el libro usa ahora una vista dividida nativa: lista a la izquierda, curva de costo e historial de servicio a la derecha.
```

### pt-BR

```
Escaneie um recibo direto no formulário de cadastro: a leitura no dispositivo preenche total, data da compra e nome do item, sem conexão. Ative o «Recorte limpo» para separar a foto do produto do fundo com um toque — tudo é processado no dispositivo e, se o assunto não estiver nítido, a foto original é mantida.
Informe o vencimento da garantia ou um intervalo de manutenção e receba um lembrete local discreto quando chegar a hora. Anexe uma foto do recibo e seu dossiê PDF vetorial passará a incluir a página do recibo.
O «Custo diário da coleção» mostra de relance o gasto conjunto de um grupo como EDC ou mesa, com opção de ocultar o total ao compartilhar. No iPad, o registro agora usa uma visualização dividida nativa: lista à esquerda, curva de custo e histórico de manutenção à direita.
```

### fr-FR

```
Scannez un reçu directement depuis le formulaire d'ajout : la lecture sur l'appareil remplit le total, la date d'achat et le nom de l'article, sans réseau. Activez « Détourage net » pour isoler la photo du produit de son arrière-plan d'un geste — tout est traité sur l'appareil et, si le sujet est flou, la photo d'origine est conservée.
Renseignez une date de fin de garantie ou un intervalle d'entretien et recevez un rappel local discret le moment venu. Joignez une photo du reçu : votre dossier PDF vectoriel inclut désormais la page du reçu.
Le « Coût journalier de la collection » montre d'un coup d'œil la dépense combinée d'un groupe comme EDC ou bureau, avec option pour masquer le total lors du partage. Sur iPad, le registre adopte une vue partagée native : liste à gauche, courbe de coût et historique d'entretien à droite.
```

### ar-SA

```
امسح الإيصال مباشرة من نموذج الإضافة: القراءة على الجهاز تملأ الإجمالي وتاريخ الشراء واسم العنصر دون اتصال. شغّل «قصّ نظيف» لإزالة خلفية صورة المنتج بلمسة واحدة — تتم المعالجة بالكامل على الجهاز، ومع عدم وضوح الهدف تُعاد الصورة الأصلية.
أضف تاريخ انتهاء الضمان أو فترة الصيانة واحصل على تذكير محلي هادئ عند الاستحقاق. أرفق صورة الإيصال ليضم ملف PDF المتجهي صفحة الإيصال أيضًا.
تعرض «التكلفة اليومية للمجموعة» إجمالي مجموعة مثل EDC أو المكتب بنظرة واحدة، مع إمكانية إخفاء الإجمالي عند المشاركة. على iPad يستخدم السجل الآن عرضًا مقسّمًا أصليًا: القائمة يسارًا ومنحنى التكلفة وسجل الصيانة يمينًا.
```
