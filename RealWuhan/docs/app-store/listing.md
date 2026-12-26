# App Store Listing — RealWuhan（1.2 ASO 改版）

Copy for App Store Connect. Character limits noted per field.

> 1.2 ASO：`en-US` Title/Subtitle/Keywords 换词去重，新增 `es-MX` 本地化（US 商店英文副槽，吃双索引）。
> 等 `1.1 (29)` 审核出结果后随 `1.2` 提交；**严禁碰在审 `1.1` 的元数据/截图**。
> 校验：`python3 tools/check_aso.py RealWuhan/docs/app-store/listing.md`。

## Name (30)

| locale | 文案 |
|---|---|
| en-US（基线） | `RealWuhan: Offline City Guide` |
| es-MX | `RealWuhan: Wuhan Map & Guide` |

`en-US` 29 characters；去掉重复的 `Wuhan`，把品类词换成 `Offline City Guide`。

## Subtitle (30)

| locale | 文案 |
|---|---|
| en-US（基线） | `Maps, Metro, Taxi & China Tips` |
| es-MX | `Mapa, metro, taxi y consejos` |

## Promotional text (170)

| locale | 文案 |
|---|---|
| en-US（基线） | `Landing in Wuhan with no SIM card or roaming? Every map, metro station, taxi card and street guide works in airplane mode. No account. No ads. No downloads.` |
| es-MX | `¿Llegas a Wuhan sin SIM ni roaming? Mapas, metro, tarjeta de taxi y guía de calle funcionan en modo avión. Sin cuenta. Sin anuncios. Sin descargas.` |

## Keywords (100)

| locale | 文案 |
|---|---|
| en-US（基线） | `wuhan,hubei,travel,yangtze,subway,food,phrase,translate,itinerary,airport,layover,roaming,tour,trip` |
| es-MX | `yellow,crane,tower,east,lake,breakfast,noodles,hankou,wuchang,hanyang,bridge,station,bus,hotel,pay` |

`en-US` 99/100，全语种逗号后无空格、无跨栏重复词；`es-MX` 为 US 商店英文副槽，
补黄鹤楼/东湖/过早/三镇等英文高意图地标与救急长尾词（98/100）。

## Description

```
Landing in Wuhan with no SIM card or roaming? Every map, metro station, taxi card and street guide works in airplane mode.

Wuhan is a city of two rivers, three towns and a breakfast culture that starts at five in the morning. RealWuhan is a guide written from the street, built for the moment you step off the train with no signal.

No account. No ads. No downloads.

WHAT IS INSIDE

101 stories about the city — what guo zao actually costs, how to order hot dry noodles, why Hankou looks the way it does, where to go when it rains for a week.

39 places with the details that matter on the ground: opening hours, ticket prices, which metro exit, how long to allow, whether English is spoken, and what locals actually pay with.

A metro map that does not need a connection.

A phrasebook with the characters you can point at, plus pinyin for the ones you want to say.

An offline map of central Wuhan, drawn from open data bundled in the app.

A day planner: build a trip, add places to each day, then share it as plain text with whoever you are travelling with.

Practical guides — arrival, SIM cards and payment apps, taxi cards, weather month by month, what to eat, what to avoid.

WHO IT IS FOR

First-time visitors who want to understand the city rather than tick off a list. Long-stay travellers who are tired of guessing. Anyone who has stood in a queue with no signal, trying to remember whether the museum closes on Mondays.

A NOTE ON ACCURACY

Prices and opening hours change. Every story carries the date it was last checked on the ground, and marks what is a personal observation rather than an official figure. The app is honest about what it does not know.

No tracking. No advertising. No account.
```

## Description — es-MX（同内容本地化，待 1.2 建页时粘贴）

```
¿Llegas a Wuhan sin SIM ni roaming? Cada mapa, estación de metro, tarjeta de taxi y guía de calle funciona en modo avión.

Wuhan es una ciudad de dos ríos, tres pueblos y una cultura del desayuno que empieza a las cinco de la mañana. RealWuhan es una guía escrita desde la calle, pensada para el momento en que bajas del tren sin señal.

Sin cuenta. Sin anuncios. Sin descargas.

QUÉ INCLUYE

101 historias sobre la ciudad: cuánto cuesta de verdad el guo zao, cómo pedir fideos secos picantes, por qué Hankou se ve así, adónde ir cuando llueve una semana.

39 lugares con los datos que importan en la calle: horarios, precios de entrada, qué salida de metro tomar, cuánto tiempo reservar, si se habla inglés y con qué paga la gente.

Un mapa de metro que no necesita conexión.

Un libro de frases con caracteres para señalar y pinyin para lo que quieras decir.

Un mapa sin conexión del centro de Wuhan, hecho con datos abiertos incluidos en la app.

Un planificador de viaje: arma un recorrido, agrega lugares a cada día y compártelo como texto plano.

Guías prácticas: llegada, SIM y apps de pago, tarjetas de taxi, clima mes a mes, qué comer y qué evitar.

PARA QUIÉN ES

Para quien visita Wuhan por primera vez y quiere entender la ciudad, no solo tachar una lista. Para quien se queda más tiempo y está cansado de adivinar. Para quien ha hecho fila sin señal sin recordar si el museo cierra los lunes.

SOBRE LA EXACTITUD

Los precios y horarios cambian. Cada historia lleva la fecha en que se verificó en el lugar y marca lo que es observación personal frente a un dato oficial. La app es honesta sobre lo que no sabe.

Sin rastreo. Sin publicidad. Sin cuenta.
```

## URLs

| Field | Value |
|---|---|
| Support URL | `https://realwuhan.com/about.html` |
| Marketing URL | `https://realwuhan.com` |
| Privacy Policy URL | `https://rocktier.github.io/realwuhan-app/privacy.html` |

Use the GitHub Pages URL for submission: it is live and states the app collects
no personal data. `https://realwuhan.com/app-privacy.html` is the long-term
home for the same page (source in the site repo), but the site deploy is
blocked on an expired Vercel CLI token; switch the ASC URL once it is live.
The site-wide `/privacy-policy.html` covers the website (analytics and ads)
and must not be used for the app.

## Category and rating

- Primary category: Travel
- Secondary: Reference
- Age rating: 4+ (no objectionable content, no user-generated content, no ads)

## Screenshots

App Store requires at least three per device size. CI already produces the
content, but App Store screenshots must be composed with captions rather than
raw simulator dumps.

| Order | Screen | Caption |
|---|---|---|
| 1 | Home with featured story | "101 stories from the street" |
| 2 | Article body with photo | "Written on the ground, checked in person" |
| 3 | Places list | "40 places with hours, tickets and metro exits" |
| 4 | Offline map | "The whole city, no signal required" |
| 5 | Place detail | "What locals actually pay with" |
| 6 | Plan tab | "Build a trip, share it as text" |

Required sizes: 6.9" (1320×2868) and 6.5" (1284×2778). The CI screenshot job
now boots a Pro Max device, so `simctl` captures land at 1320×2868 and can be
uploaded as-is. Raw captures still carry no captions — if a composed set is
wanted later, the same files only need a caption band on top.

## Review notes

Paste `docs/app-review-notes.md` into App Review Information → Notes.
