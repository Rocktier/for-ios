# Deeplog — ASC 多语言商店文案（1.9 提交用 · 白噪音声景改版）

> 用途：ASC 里各语言字段照抄本文件。英文基线见 `appstore-copy.md`；覆盖 11 语：
> `en-US` / `zh-Hans` / `zh-Hant` / `ja` / `ko` / `de` / `es-ES` / `es-MX` / `pt-BR` / `fr-FR` / `pl`（线上回写）。
>
> 红线：无一万小时叙事 ✓ 无 streak / 徽章 / 排行榜 / 彩带 ✓ 无「限时」「最后一次」类催促 ✓
> 商店文案不写试用天数（App 内试用机制不上商店描述）✓ 不承诺「锁住手机」✓
>
> 字符上限（ASC 硬限制）：App Name ≤30 · Subtitle ≤30 · Promotional Text ≤170 ·
> Keywords ≤100 · Description ≤4000。校验一律跑 `python3 tools/check_aso.py`（在 `for-ios` 根目录）。
>
> 1.9 ASO 改动：Title/Subtitle/Keywords 全面换词，打开 ambient noise / brown noise / rain sounds 搜索池；
> 9 语逐语去重；`es-MX` 用 US 双索引英文副槽（标题副标题仍为墨区西语）；回写线上 `pl`。

---

## App Name（≤30）

| locale | 文案 |
|---|---|
| en-US（基线） | `Deeplog: Deep Work & Practice` |
| zh-Hans | `Deeplog：深度工作与刻意练习` |
| zh-Hant | `Deeplog：深度工作與刻意練習` |
| ja | `Deeplog：深い集中と反復練習` |
| ko | `Deeplog: 딥 워크와 연습 기록` |
| de | `Deeplog: Fokus & Übungstimer` |
| es-ES | `Deeplog: Enfoque y Práctica` |
| es-MX | `Deeplog: Enfoque y Constancia` |
| pt-BR | `Deeplog: Foco e Prática` |
| fr-FR | `Deeplog: Concentration` |
| pl | `Deeplog: Praca głęboka` |

命名口径：品牌名 `Deeplog` 一律前置不译，「- 」后面只放品类词。品类词不写 Pomodoro /
番茄钟——这个 App 不是番茄工作法，写错会招来错误预期的差评，也踩了「不夸大」的红线。

## Subtitle（≤30）

| locale | 文案 |
|---|---|
| en-US（基线） | `Focus Timer & Ambient Noise` |
| zh-Hans | `白噪音专注计时与离线混音` |
| zh-Hant | `白噪音專注計時與離線混音` |
| ja | `集中タイマー＆オフライン環境音` |
| ko | `집중 타이머와 오프라인 사운드` |
| de | `Offline-Rauschen & Fokusmodus` |
| es-ES | `Temporizador con ruido blanco` |
| es-MX | `Cronómetro y sonidos ambiente` |
| pt-BR | `Timer com ruído branco offline` |
| fr-FR | `Minuteur & bruit blanc` |
| pl | `Timer z białym szumem` |

## Promotional Text（≤170，可随版本改、不用重新提审）

| locale | 文案 |
|---|---|
| en-US（基线） | `Deep work timer with built-in offline rain, brown noise & 5-track DSP mixer. Locks screen without cutting audio. Buy once, no subscription.` |
| zh-Hans | `内置离线雨声、褐噪音与 5 轨 DSP 混音的白噪音深度工作计时器。锁屏不断声，一次买断，无订阅。` |
| zh-Hant | `內建離線雨聲、褐噪音與 5 軌 DSP 混音的深度工作計時器。鎖屏不斷聲，一次買斷，無訂閱。` |
| ja | `オフラインの雨音・ブラウンノイズと5トラックDSPミキサーを内蔵した集中タイマー。ロック画面でも再生継続。買い切り、サブスクなし。` |
| ko | `오프라인 빗소리·브라운 노이즈와 5트랙 DSP 믹서를 내장한 딥 워크 타이머. 화면을 잠가도 소리가 이어지고, 한 번 구매로 구독이 없어요.` |
| de | `Fokus-Timer mit offline Regen, braunem Rauschen und 5-Spur-DSP-Mixer. Läuft bei gesperrtem Bildschirm weiter. Einmal kaufen, kein Abo.` |
| es-ES | `Temporizador de trabajo profundo con lluvia offline, ruido marrón y mezclador DSP de 5 pistas. Sigue sonando con la pantalla bloqueada. Compra única, sin suscripción.` |
| es-MX | `Cronómetro de trabajo profundo con lluvia sin conexión, ruido marrón y mezclador DSP de 5 pistas. Sigue sonando con la pantalla apagada. Un solo pago, sin suscripción.` |
| pt-BR | `Timer de trabalho profundo com chuva offline, ruído marrom e mixer DSP de 5 faixas. Continua tocando com a tela bloqueada. Compra única, sem assinatura.` |
| fr-FR | `Minuteur de travail profond avec pluie hors ligne, bruit brun et mixeur DSP à 5 pistes. Continue avec l'écran verrouillé. Achat unique, sans abonnement.` |
| pl | `Timer pracy głębokiej z deszczem offline, brązowym szumem i 5-kanałowym mikserem DSP. Gra dalej przy zablokowanym ekranie. Jednorazowy zakup, bez subskrypcji.` |

## Keywords（≤100，逗号分隔，不重复 App 名里的词）

| locale | 文案 |
|---|---|
| en-US（基线） | `见 `appstore-copy.md`` |
| zh-Hans | `褐噪音,雨声,环境音,时间管理,习惯,记录,复盘,买断,自律,钢琴,写作,编程,学习` |
| zh-Hant | `褐噪音,雨聲,環境音,時間管理,習慣,記錄,回顧,買斷,自律,鋼琴,寫作,程式設計,學習` |
| ja | `ホワイトノイズ,ブラウンノイズ,雨音,ミキサー,勉強,習慣,記録,振り返り,買い切り,ピアノ,プログラミング,作業用BGM,暗記` |
| ko | `백색소음,브라운노이즈,빗소리,믹서,습관,루틴,회고,자기관리,시간관리,피아노,코딩,공부,집중력` |
| de | `braun,weiß,regen,mix,gewohnheit,tagebuch,zeitmanagement,lernen,klavier,konzentration,disziplin` |
| es-ES | `marrón,lluvia,sonido,mezclador,hábito,registro,disciplina,estudio,piano,productividad,concentración` |
| es-MX | `binaural,fireplace,waves,wind,alpha,discipline,music,instrument,session,goal,minimal,calm,clock` |
| pt-BR | `marrom,chuva,som,mixer,hábito,registro,disciplina,estudo,piano,produtividade,concentração,constância` |
| fr-FR | `brun,pluie,son,mixeur,habitude,journal,discipline,étude,piano,productivité,apprentissage,constance` |
| pl | `brązowy,deszcz,dźwięk,mikser,nawyk,dziennik,dyscyplina,nauka,pianino,skupienie,produktywność,offline` |

ASO 口径：每门语言都留了「练习 / 专注 / 习惯 / 时间管理」这一组核心词，因为 Deeplog 的
搜索入口就是这几类；`deeplog` 本身不写进 keywords（App 名已含，重复浪费字符）。

---

## Description

### zh-Hans

```
重点从来不是一万小时，而是下一个小时你拿它做什么。

Deeplog 是给刻意练习用的一只安静计时器 —— 钢琴、外语、写作、代码，任何你会反复回去的事。
它只做一件事，并做好：让长期投入变得看得见。

没有鸡血，只有记录

动机是会退的，记录不会。每一次练完都是一份安静的证明：你出现过。不想练的时候打开
Deeplog，让记录替你说话。

一下就开始

不用注册，没有仪式。写下你在做什么，点开始，把手机放下。锁屏、切后台、离开 App，
计时都是准的。

深度模式

一个承诺，没有暂停键。离开 App 就把这次标记为中断 —— 如实记录，不惩罚，也不庆祝。

看见复利

每个坚持的手艺都有自己的进度环，热力图一天一天被填满。本周、本月、全部时间。
看曲线弯下去，是最温和的动机 —— 因为那是你自己的。

声音也是工具

内置白噪音与褐噪音，另有雨声、风声、壁炉与柔脉冲共 5 轨，可同时叠加 3 轨并分别调节音量，还有 4 个场景预设与双耳节拍。全程离线合成，锁屏与切后台都不断声，会话末尾 30 秒自然渐弱。

免费版
• 1 个项目
• 30 天热力图、14 天历史
• 后台计时与深度模式
• 内置雨声与褐噪音
• iCloud 同步（用你自己的账号）

Deeplog Pro —— 一次买断
• 无限项目
• 整年热力图与完整历史
• CSV 导出
• 完整声景：全部 5 轨、3 轨混音、场景预设与双耳节拍
• 一次买断，不是订阅，不会自动续费。

克制的设计

没有连续打卡，没有徽章，没有排行榜，没有彩带。你的练习属于你，Deeplog 只负责记账。

隐私

记录只存在你的设备和你自己的私有 iCloud 里。我们不收集任何东西：没有账号，
没有统计，没有追踪。
```

### zh-Hant

```
重點從來不是一萬小時，而是下一個小時你拿它做什麼。

Deeplog 是給刻意練習用的一只安靜計時器 —— 鋼琴、外語、寫作、程式，任何你會反覆回去的事。
它只做一件事，並做好：讓長期投入變得看得見。

沒有雞血，只有記錄

動機會退，記錄不會。每一次練完都是一份安靜的證明：你出現過。不想練的時候打開
Deeplog，讓記錄替你說話。

一下就開始

不用註冊，沒有儀式。寫下你在做什麼，點開始，把手機放下。鎖屏、切到背景、離開 App，
計時都是準的。

深度模式

一個承諾，沒有暫停鍵。離開 App 就把這次標記為中斷 —— 如實記錄，不懲罰，也不慶祝。

看見複利

每個堅持的手藝都有自己的進度環，熱力圖一天一天被填滿。本週、本月、全部時間。
看曲線彎下去，是最溫和的動機 —— 因為那是你自己的。

聲音也是工具

內建白噪音與褐噪音，另有雨聲、風聲、壁爐與柔脈衝共 5 軌，可同時疊加 3 軌並分別調節音量，還有 4 個場景預設與雙耳節拍。全程離線合成，鎖屏與切背景都不斷聲，工作階段末尾 30 秒自然漸弱。

免費版
• 1 個專案
• 30 天熱力圖、14 天歷史
• 背景計時與深度模式
• 內建雨聲與褐噪音
• iCloud 同步（用你自己的帳號）

Deeplog Pro —— 一次買斷
• 無限專案
• 整年熱力圖與完整歷史
• CSV 匯出
• 完整聲景：全部 5 軌、3 軌混音、場景預設與雙耳節拍
• 一次買斷，不是訂閱，不會自動續費。

克制的設計

沒有連續打卡，沒有徽章，沒有排行榜，沒有彩帶。你的練習屬於你，Deeplog 只負責記帳。

隱私

記錄只存在你的裝置和你自己的私有 iCloud 裡。我們不收集任何東西：沒有帳號，
沒有統計，沒有追蹤。
```

### ja

```
大事なのは 1 万時間ではなく、次の 1 時間を何に使うかです。

Deeplog は意図的な練習のための、静かなタイマーです。ピアノ、語学、文章、コード——
何度でも戻ってくるもののために。やることはひとつだけ。長期の積み上げを、見える形にする。

気合いはいらない、記録だけ

やる気は薄れます。記録は残ります。練習を終えるたびに、そこに居た証拠がひとつ増える。
やる気が出ない日は Deeplog を開いてください。記録のほうが、あなたの代わりに語ります。

ワンタップで開始

登録も、決まった儀式もありません。何をやるかを書いて、開始を押して、スマホを置く。
画面をロックしても、アプリを離れても、時間は正確に進みます。

ディープモード

ひとつの約束、一時停止はありません。アプリを離れると中断として記録されます。
ありのままに残すだけで、罰もご褒美もありません。

積み上がりを見る

続けているものにはそれぞれ進捗リングがあり、ヒートマップは一日ずつ埋まっていく。
今週、今月、全期間。曲線が動くのを見るのは、いちばん穏やかな動機です。それがあなたのものだから。

音も道具になります

雨音・ブラウンノイズに加え、風、暖炉、やわらかいパルスの全5トラックを内蔵。最大3トラックを重ねて個別に音量を調整でき、4つのシーンプリセットとバイノーラルビートも使えます。すべてオフラインで合成し、ロック画面やアプリ切り替え中も途切れず、セッション終了前の30秒で静かにフェードアウトします。

無料
• プロジェクト 1 件
• 30 日のヒートマップ、14 日の履歴
• バックグラウンド計測とディープモード
• 雨音とブラウンノイズを内蔵
• iCloud 同期（ご自分のアカウント）

Deeplog Pro — 買い切り
• プロジェクト無制限
• 1 年分のヒートマップと完全な履歴
• CSV 書き出し
• フル音景：全5トラック、3トラックミックス、シーンプリセット、バイノーラルビート
• 買い切り。サブスクリプションではなく、自動更新もありません。

控えめな設計

連続記録も、バッジも、ランキングも、紙吹雪もありません。あなたの練習はあなたのもの。
Deeplog は記録を預かるだけです。

プライバシー

記録は端末と、ご自分のプライベート iCloud にだけ保存されます。何も収集しません。
アカウントも、解析も、トラッキングもありません。
```

### ko

```
중요한 건 1만 시간이 아니라, 다음 1시간을 무엇에 쓰느냐입니다.

Deeplog는 의도된 연습을 위한 조용한 타이머예요. 피아노, 외국어, 글쓰기, 코드 —
다시 돌아오는 무엇이든. 하는 일은 하나뿐이고, 그것을 제대로 합니다.
오랜 시간의 노력이 눈에 보이게.

자극 대신 기록

의욕은 식어요. 기록은 남습니다. 연습을 마칠 때마다 거기 있었다는 조용한 증거가 하나씩 쌓여요.
하기 싫은 날 Deeplog를 여세요. 기록이 대신 말해줄 거예요.

한 번 누르면 시작

가입도, 준비 의식도 없어요. 무엇을 하는지 적고, 시작을 누르고, 폰을 내려놓으세요.
화면을 잠그거나 앱을 떠나도 시간은 정확히 흘러갑니다.

딥 모드

하나의 약속, 일시정지 버튼은 없어요. 앱을 떠나면 중단으로 기록됩니다.
있는 그대로 남길 뿐, 벌도 축하도 없어요.

쌓이는 것을 보기

이어가는 일마다 진행 링이 있고, 히트맵은 하루씩 채워져요. 이번 주, 이번 달, 전체 기간.
곡선이 움직이는 걸 보는 것이 가장 부드러운 동기예요. 그것이 당신의 것이니까.

소리도 도구가 됩니다

빗소리와 브라운 노이즈에 더해 바람, 벽난로, 부드러운 펄스까지 5개 트랙을 내장했습니다. 최대 3개 트랙을 겹치고 각각 볼륨을 조절하며, 장면 프리셋 4개와 바이노럴 비트도 쓸 수 있어요. 전부 오프라인으로 합성하고 화면 잠금이나 앱 전환 중에도 끊기지 않으며, 세션 마지막 30초에 부드럽게 사라집니다.

무료
• 프로젝트 1개
• 30일 히트맵, 14일 기록
• 백그라운드 측정과 딥 모드
• 빗소리와 브라운 노이즈 내장
• iCloud 동기화 (본인 계정)

Deeplog Pro — 일회 구매
• 프로젝트 무제한
• 1년치 히트맵과 전체 기록
• CSV 내보내기
• 전체 사운드스케이프: 5개 트랙, 3트랙 믹스, 장면 프리셋, 바이노럴 비트
• 일회 구매. 구독이 아니고, 자동 갱신도 없어요.

절제된 디자인

연속 기록도, 배지도, 순위표도, 색종이도 없어요. 당신의 연습은 당신의 것.
Deeplog는 기록만 보관합니다.

개인정보

기록은 기기와 본인의 비공개 iCloud에만 저장돼요. 무엇도 수집하지 않습니다.
계정도, 분석도, 추적도 없어요.
```

### de

```
Es ging nie um 10.000 Stunden. Es geht um die nächste.

Deeplog ist ein leiser Timer für bewusste Praxis – Klavier, Sprache, Schreiben, Code,
alles, wohin Sie zurückkehren. Er tut eine Sache und tut sie gut:
langfristige Anstrengung sichtbar machen.

KEINE MOTIVATIONSSHOW, NUR DAS LOG

Motivation vergeht. Das Log bleibt. Jede beendete Session ist ein stiller Beleg, dass Sie da waren.
Öffnen Sie Deeplog, wenn Sie keine Lust haben – das Log argumentiert für Sie.

IN EINEM TIPPEN STARTEN

Kein Konto, kein Ritual. Schreiben Sie hin, woran Sie arbeiten, tippen Sie auf Start, legen Sie das
Telefon weg. Die Uhr läuft ehrlich, auch wenn Sie den Bildschirm sperren oder die App verlassen.

TIEFENMODUS

Eine Zusage, keine Pause-Taste. Verlassen Sie die App, wird die Session als unterbrochen markiert –
so aufgezeichnet, wie es war. Nicht bestraft. Nicht gefeiert.

DEN ZINSEFFEKT SEHEN

Ein Fortschrittsring für jedes Können, das Sie halten. Eine Heatmap, die Tag für Tag voller wird.
Diese Woche, diesen Monat, alle Zeit. Der Kurve beim Biegen zuzusehen ist die sanfteste Motivation,
die es gibt – weil sie Ihre ist.

KLANG ALS WERKZEUG

Regen und braunes Rauschen sind eingebaut, dazu Wind, Kamin und ein sanfter Puls – fünf Spuren, bis zu drei gleichzeitig mischbar, jede mit eigener Lautstärke. Dazu vier Szenen-Presets und ein sanfter Binaural-Beat. Alles wird offline erzeugt, läuft bei gesperrtem Bildschirm und im App-Wechsel weiter und blendet in den letzten 30 Sekunden einer Session weich aus.

GRATIS
• 1 Projekt
• 30-Tage-Heatmap, 14-Tage-Verlauf
• Timing im Hintergrund & Tiefenmodus
• Regen und braunes Rauschen inklusive
• iCloud-Sync (Ihr eigenes Konto)

DEEPLOG PRO – EINMAL ZAHLEN
• Unbegrenzte Projekte
• Heatmap fürs ganze Jahr & vollständiger Verlauf
• CSV-Export
• Vollständige Klangwelt: alle 5 Spuren, 3-Spur-Mix, Szenen-Presets, Binaural-Beat
• Einmal kaufen. Kein Abo. Keine Verlängerung.

MIT ZURÜCKHALTUNG GESTALTET

Keine Serien. Keine Abzeichen. Keine Ranglisten. Kein Konfetti. Ihre Praxis gehört Ihnen –
Deeplog führt nur das Log.

DATENSCHUTZ

Sessions liegen auf Ihrem Gerät und in Ihrem privaten iCloud. Wir erheben nichts:
kein Konto, keine Analyse, kein Tracking.
```

### es-ES

```
No se trata de 10.000 horas. Se trata de la siguiente.

Deeplog es un temporizador silencioso para la práctica deliberada: piano, idiomas,
escritura, código, cualquier cosa a la que vuelves. Hace una cosa y la hace bien:
hacer visible el esfuerzo a largo plazo.

SIN MOTIVACIÓN, SOLO REGISTRO

La motivación se apaga. El registro queda. Cada sesión terminada es una prueba silenciosa
de que estuviste ahí. Abre Deeplog cuando no te apetezca: el registro habla por ti.

EMPIEZA CON UN TOQUE

Sin cuenta, sin ritual. Escribe en qué trabajas, pulsa iniciar y deja el móvil.
El tiempo sigue exacto aunque bloquees la pantalla o salgas de la app.

MODO PROFUNDO

Una promesa, sin botón de pausa. Si sales de la app, la sesión se marca como interrumpida:
se registra tal como fue. Sin castigo. Sin celebración.

VER EL EFECTO ACUMULADO

Un anillo de progreso para cada habilidad que mantienes, un mapa de calor que se llena
día a día. Esta semana, este mes, todo el tiempo. Ver curvarse la gráfica es la motivación
más suave, porque es tuya.

EL SONIDO TAMBIÉN ES UNA HERRAMIENTA

Lluvia y ruido marrón incluidos, más viento, chimenea y pulso suave: cinco pistas que puedes mezclar hasta tres a la vez, cada una con su volumen. Cuatro escenas predefinidas y un latido binaural suave. Todo se sintetiza sin conexión, sigue sonando con la pantalla bloqueada o al cambiar de app y se desvanece en los últimos 30 segundos de cada sesión.

GRATIS
• 1 proyecto
• Mapa de 30 días e historial de 14 días
• Temporización en segundo plano y modo profundo
• Lluvia y ruido marrón incluidos
• Sincronización iCloud (tu propia cuenta)

DEEPLOG PRO — PAGO ÚNICO
• Proyectos ilimitados
• Mapa de calor de todo el año e historial completo
• Exportación CSV
• Paisaje sonoro completo: 5 pistas, mezcla de 3, escenas predefinidas, latido binaural
• Pago único. Sin suscripción, sin renovación.

DISEÑO CONTENIDO

Sin rachas, sin insignias, sin clasificaciones, sin confeti. Tu práctica es tuya;
Deeplog solo lleva el registro.

PRIVACIDAD

Las sesiones están en tu dispositivo y en tu iCloud privado. No recogemos nada:
sin cuenta, sin análisis, sin rastreo.
```

### es-MX

```
No se trata de 10,000 horas. Se trata de la siguiente.

Deeplog es un temporizador silencioso para la práctica deliberada: piano, idiomas,
escritura, código, cualquier cosa a la que regresas. Hace una cosa y la hace bien:
hacer visible el esfuerzo a largo plazo.

SIN MOTIVACIÓN, SOLO REGISTRO

La motivación se apaga. El registro queda. Cada sesión terminada es una prueba silenciosa
de que estuviste ahí. Abre Deeplog cuando no tengas ganas: el registro habla por ti.

EMPIEZA CON UN TOQUE

Sin cuenta, sin ritual. Escribe en qué trabajas, presiona iniciar y deja el celular.
El tiempo sigue exacto aunque bloquees la pantalla o salgas de la app.

MODO PROFUNDO

Una promesa, sin botón de pausa. Si sales de la app, la sesión se marca como interrumpida:
se registra tal como fue. Sin castigo. Sin celebración.

VER EL EFECTO ACUMULADO

Un anillo de progreso para cada habilidad que mantienes, un mapa de calor que se llena
día con día. Esta semana, este mes, todo el tiempo. Ver curvarse la gráfica es la motivación
más suave, porque es tuya.

EL SONIDO TAMBIÉN ES UNA HERRAMIENTA

Lluvia y ruido marrón incluidos, además de viento, chimenea y pulso suave: cinco pistas que puedes mezclar hasta tres a la vez, cada una con su volumen. Cuatro escenas predefinidas y un latido binaural suave. Todo se sintetiza sin conexión, sigue sonando con la pantalla apagada o al cambiar de app y se desvanece en los últimos 30 segundos de cada sesión.

GRATIS
• 1 proyecto
• Mapa de 30 días e historial de 14 días
• Temporización en segundo plano y modo profundo
• Lluvia y ruido marrón incluidos
• Sincronización iCloud (tu propia cuenta)

DEEPLOG PRO — PAGO ÚNICO
• Proyectos ilimitados
• Mapa de calor de todo el año e historial completo
• Exportación CSV
• Paisaje sonoro completo: 5 pistas, mezcla de 3, escenas predefinidas, latido binaural
• Pago único. Sin suscripción, sin renovación.

DISEÑO CONTENIDO

Sin rachas, sin insignias, sin clasificaciones, sin confeti. Tu práctica es tuya;
Deeplog solo lleva el registro.

PRIVACIDAD

Las sesiones están en tu dispositivo y en tu iCloud privado. No recopilamos nada:
sin cuenta, sin análisis, sin rastreo.
```

### pt-BR

```
Não se trata de 10.000 horas. Trata-se da próxima.

O Deeplog é um cronômetro silencioso para a prática deliberada: piano, idiomas, escrita,
código, qualquer coisa à qual você volta. Faz uma coisa e faz bem: tornar visível
o esforço de longo prazo.

SEM MOTIVAÇÃO, SÓ REGISTRO

A motivação passa. O registro fica. Cada sessão concluída é uma prova silenciosa de que
você esteve lá. Abra o Deeplog quando não estiver com vontade: o registro fala por você.

COMECE COM UM TOQUE

Sem conta, sem ritual. Escreva no que você trabalha, toque em iniciar e largue o celular.
O tempo corre exato mesmo com a tela bloqueada ou fora do app.

MODO PROFUNDO

Uma promessa, sem botão de pausa. Sair do app marca a sessão como interrompida:
registrada como foi. Sem punição. Sem comemoração.

VER O EFEITO ACUMULADO

Um anel de progresso para cada habilidade que você mantém, um mapa de calor que enche
dia a dia. Esta semana, este mês, todo o tempo. Ver a curva se mexer é a motivação
mais suave, porque é sua.

O SOM TAMBÉM É FERRAMENTA

Chuva e ruído marrom incluídos, além de vento, lareira e pulso suave: cinco faixas que você pode misturar até três ao mesmo tempo, cada uma com seu volume. Quatro cenas predefinidas e uma batida binaural suave. Tudo é sintetizado offline, continua tocando com a tela bloqueada ou ao trocar de app e se desvanece nos últimos 30 segundos de cada sessão.

GRÁTIS
• 1 projeto
• Mapa de 30 dias e histórico de 14 dias
• Cronometragem em segundo plano e modo profundo
• Chuva e ruído marrom incluídos
• Sincronização iCloud (sua própria conta)

DEEPLOG PRO — PAGAMENTO ÚNICO
• Projetos ilimitados
• Mapa de calor do ano inteiro e histórico completo
• Exportação CSV
• Paisagem sonora completa: 5 faixas, mixagem de 3, cenas predefinidas, batida binaural
• Pagamento único. Sem assinatura, sem renovação.

DESIGN CONTIDO

Sem sequências, sem emblemas, sem rankings, sem confete. Sua prática é sua;
o Deeplog só guarda o registro.

PRIVACIDADE

As sessões ficam no seu dispositivo e no seu iCloud privado. Não coletamos nada:
sem conta, sem análise, sem rastreamento.
```

### fr-FR

```
Ce n'est pas une question de 10 000 heures. C'est la suivante qui compte.

Deeplog est un chrono silencieux pour la pratique délibérée : piano, langues, écriture,
code, tout ce auquel vous revenez. Il fait une seule chose et la fait bien :
rendre visible l'effort à long terme.

PAS DE MOTIVATION, JUSTE LE JOURNAL

La motivation s'estompe. Le journal reste. Chaque session terminée est une preuve discrète
que vous étiez là. Ouvrez Deeplog quand vous n'en avez pas envie : le journal parle pour vous.

UN SEUL GESTE POUR COMMENCER

Pas de compte, pas de rituel. Notez ce sur quoi vous travaillez, appuyez sur démarrer,
posez le téléphone. Le temps reste exact même écran verrouillé ou hors de l'app.

MODE PROFOND

Un engagement, pas de bouton pause. Quitter l'app marque la session comme interrompue :
enregistrée telle quelle. Sans punition. Sans célébration.

VOIR L'EFFET S'ACCUMULER

Un anneau de progression pour chaque compétence que vous entretenez, une carte de chaleur
qui se remplit jour après jour. Cette semaine, ce mois, toute la période. Voir la courbe
bouger est la motivation la plus douce, parce qu'elle est la vôtre.

LE SON AUSSI EST UN OUTIL

Pluie et bruit brun inclus, plus vent, cheminée et pulsation douce : cinq pistes que vous pouvez mixer jusqu'à trois en même temps, chacune avec son volume. Quatre scènes prédéfinies et un léger battement binaural. Tout est synthétisé hors ligne, continue avec l'écran verrouillé ou en changeant d'app, et s'estompe sur les 30 dernières secondes de chaque session.

GRATUIT
• 1 projet
• Carte de 30 jours et historique de 14 jours
• Chronométrage en arrière-plan et mode profond
• Pluie et bruit brun inclus
• Synchronisation iCloud (votre propre compte)

DEEPLOG PRO — ACHAT UNIQUE
• Projets illimités
• Carte de chaleur sur un an et historique complet
• Export CSV
• Paysage sonore complet : 5 pistes, mixage de 3, scènes prédéfinies, battement binaural
• Achat unique. Pas d'abonnement, pas de renouvellement.

DESIGN DISCRET

Pas de séries, pas de badges, pas de classement, pas de confettis. Votre pratique vous
appartient ; Deeplog ne fait que tenir le journal.

CONFIDENTIALITÉ

Les sessions restent sur votre appareil et dans votre iCloud privé. Nous ne collectons rien :
pas de compte, pas d'analyse, pas de suivi.
```

---

## What's New — 1.4

> 只写用户感知得到的变化。退款后解锁撤销、明暗跨度判据、渲染闸门这些不写。
> Card 4 的转场条目带 ⚠︎ 标记：**若 Card 4 未合入 1.4，提交前删掉该行**。

### en-US（基线，同步写进 `appstore-copy.md`）

```
Speaks your language.
• Japanese, Korean and German — full app and widget translation, joining English and both Chinese scripts

Faster to start.
• Start or pause a session right on the widget, without opening the app
• New Control Center button for the same thing

Built for the nightstand.
• StandBy: a large, centered clock layout that stays readable across the room

Smaller things.
• Smoother transition between the timer and your projects ⚠︎
• Clearer section headers at larger text sizes
```

### zh-Hans

```
说你的语言
· 新增日语、韩语、德语全量翻译，覆盖 App 与桌面组件（连同英文、简中、繁中共六种）

开始得更快
· 桌面组件上直接开始或暂停，不用先打开 App
· 控制中心新增同样的按钮

为床头而做
· StandBy 横屏：大号数字居中，三步之外仍看得清

一些小事
· 计时页与项目页之间的转场更连贯 ⚠︎
· 大字号下分节标题不再被挤成两行
```

### zh-Hant

```
說你的語言
· 新增日語、韓語、德語全量翻譯，涵蓋 App 與桌面小工具（連同英文、簡中、繁中共六種）

開始得更快
· 桌面小工具上直接開始或暫停，不用先打開 App
· 控制中心新增同樣的按鈕

為床頭而做
· StandBy 橫屏：大號數字居中，三步之外仍看得清

一些小事
· 計時頁與專案頁之間的轉場更連貫 ⚠︎
· 大字號下分節標題不再被擠成兩行
```

### ja

```
あなたの言語で
• 日本語・韓国語・ドイツ語に対応。アプリとウィジェットの全文を翻訳しました（英語・簡体字・繁体字と合わせて 6 言語）

もっとすぐ始められる
• ウィジェット上でそのまま開始・一時停止。アプリを開く必要はありません
• コントロールセンターにも同じボタンを追加

枕元のために
• StandBy：大きな数字を中央に置いた横位置レイアウト。離れても読み取れます

小さな改善
• タイマーとプロジェクトの間の切り替えがより滑らかに ⚠︎
• 大きな文字サイズでセクション見出しが 2 行に折り返さなくなりました
```

### ko

```
당신의 언어로
• 일본어, 한국어, 독일어 지원. 앱과 위젯 전체를 번역했어요 (영어, 간체, 번체 포함 6개 언어)

더 빠르게 시작
• 위젯에서 바로 시작하거나 일시정지하세요. 앱을 열 필요 없어요
• 제어 센터에도 같은 버튼을 추가했어요

침대 옆을 위해
• StandBy: 큰 숫자를 가운데 둔 가로 배치. 멀리서도 읽혀요

작은 개선
• 타이머와 프로젝트 화면 전환이 더 매끄러워졌어요 ⚠︎
• 큰 글자 크기에서 섹션 제목이 두 줄로 꺾이지 않아요
```

### de

```
Spricht Ihre Sprache.
• Japanisch, Koreanisch und Deutsch – vollständig übersetzt, in App und Widget (mit Englisch und beiden chinesischen Schriften sechs Sprachen)

Schneller starten.
• Session direkt im Widget starten oder pausieren, ohne die App zu öffnen
• Derselbe Knopf jetzt auch im Kontrollzentrum

Für die Nacht.
• StandBy: großes, mittiges Zifferblatt-Layout, das auch aus der Entfernung lesbar bleibt

Kleinigkeiten.
• Weicherer Übergang zwischen Timer und Projekten ⚠︎
• Abschnittsüberschriften brechen bei großer Schrift nicht mehr um
```

### es-ES / es-MX

```
Tu idioma.
• Japonés, coreano y alemán: app y widget completamente traducidos, junto al inglés y ambas variantes del chino

Más rápido de empezar.
• Inicia o pausa una sesión directamente en el widget, sin abrir la app
• Nuevo botón en el Centro de Control para lo mismo

Hecho para la mesilla.
• StandBy: un reloj grande y centrado, legible desde lejos

Detalles menores.
• Transición más fluida entre el temporizador y tus proyectos
• Los encabezados de sección ya no se parten en dos líneas con texto grande
```

### pt-BR

```
Seu idioma.
• Japonês, coreano e alemão: app e widget totalmente traduzidos, junto com o inglês e as duas variantes do chinês

Mais rápido para começar.
• Inicie ou pause uma sessão direto no widget, sem abrir o app
• Novo botão na Central de Controle para o mesmo

Feito para a mesinha.
• StandBy: um relógio grande e centralizado, legível de longe

Detalhes menores.
• Transição mais suave entre o cronômetro e seus projetos
• Os títulos de seção não quebram mais em duas linhas com fonte grande
```

### fr-FR

```
Votre langue.
• Japonais, coréen et allemand : app et widget entièrement traduits, avec l'anglais et les deux variantes du chinois

Démarrer plus vite.
• Démarrez ou mettez en pause une session directement sur le widget, sans ouvrir l'app
• Nouveau bouton dans le Centre de contrôle pour la même chose

Pensé pour la table de nuit.
• StandBy : un grand cadran centré, lisible à distance

Petites améliorations.
• Transition plus fluide entre le chrono et vos projets
• Les titres de section ne se coupent plus en deux lignes avec une grande police
```

---

## What's New — 1.5

> 只写用户感知得到的变化。`leftAppAt` 清理、快照同步、渲染闸门这类内部改动不写。
> 9 语齐备；新增 `es-ES` / `pt-BR` / `fr-FR` 与本轮 9 语版本页一起填。

### en-US（基线，同步写进 `appstore-copy.md`）

```
Log past sessions or edit existing ones directly from any project timeline.
More natural duration formatting (2h 12m instead of 2.2 h) across the app.
On-demand 3-day free trial: explore your first project freely, and start your trial whenever you're ready for unlimited projects, full heatmap, and CSV export.
Refined localization for Spanish, Portuguese (Brazil), and French.
```

### zh-Hans

```
支持从项目时间线补录过往练习记录，或修改已有记录的起止时间、焦点与备注。
应用内时长统一改用更直观的自然格式（如 2h 12m）。
3 天免费试用改为按需开启：首个项目可自由无限期使用，首次尝试新建第二个项目、导出 CSV 或查看完整年度热力图时再激活试用。
全面优化西班牙语、巴西葡萄牙语与法语本地化体验。
```

### zh-Hant

```
支援於專案時間線補錄過往練習記錄，或修改現有記錄的起訖時間、焦點與備註。
App 內時長統一改用更直覺的自然格式（如 2h 12m）。
3 天免費試用改為按需開啟：首個專案可自由無限期使用，首次嘗試建立第二個專案、匯出 CSV 或檢視完整年度熱力圖時再啟用試用。
全面最佳化西班牙語、巴西葡萄牙語與法語在地化體驗。
```

### ja

```
プロジェクトのタイムラインから、過去のセッションを手動で記録・編集できるようになりました。
アプリ内の時間表示をより自然な形式（例：2h 12m）に統一しました。
3日間の無料トライアルをオンデマンド開始に変更：最初のプロジェクトは期限なしで自由に使え、2つ目のプロジェクト作成やCSV書き出し時にトライアルを開始できます。
スペイン語、ポルトガル語（ブラジル）、フランス語のローカライズを改善しました。
```

### ko

```
프로젝트 타임라인에서 지난 세션을 직접 추가하거나 기존 기록의 시간과 메모를 수정할 수 있습니다.
앱 내 시간 표시를 더 읽기 쉬운 자연 형식(2h 12m)으로 통일했습니다.
3일 무료 체험을 온디맨드 방식으로 변경: 첫 프로젝트는 기한 없이 자유롭게 사용하고, 두 번째 프로젝트나 CSV 내보내기 시점에 체험을 시작하세요.
스페인어, 포르투갈어(브라질), 프랑스어 현지화를 다듬었습니다.
```

### de

```
Vergangene Einheiten direkt in der Projekt-Zeitleiste nachtragen oder bestehende Einträge bearbeiten.
Natürlichere Zeitangaben (2h 12m statt 2,2 h) in der gesamten App.
3-Tage-Testphase auf Abruf: Das erste Projekt bleibt dauerhaft frei nutzbar; der Test startet erst, wenn Sie ein zweites Projekt anlegen oder CSV exportieren möchten.
Verbesserte Lokalisierung für Spanisch, Portugiesisch (Brasilien) und Französisch.
```

### es-ES / es-MX（同一份）

```
Registra sesiones pasadas o edita las existentes directamente desde la línea temporal de cada proyecto.
Formato de duración más natural (2h 12m en lugar de 2.2 h) en toda la app.
Prueba gratuita de 3 días bajo demanda: usa tu primer proyecto libremente y activa la prueba cuando quieras proyectos ilimitados o exportación CSV.
Localización completa y pulida al español, portugués (Brasil) y francés.
```

### pt-BR

```
Registre sessões passadas ou edite sessões existentes direto na linha do tempo de cada projeto.
Exibição de duração mais natural (2h 12m em vez de 2.2 h) em todo o app.
Teste grátis de 3 dias sob demanda: use seu primeiro projeto livremente e ative o teste quando quiser projetos ilimitados ou exportação CSV.
Localização completa e refinada para espanhol, português (Brasil) e francês.
```

### fr-FR

```
Ajoutez des sessions passées ou modifiez vos entrées existantes directement depuis la chronologie d'un projet.
Affichage des durées plus naturel (2h 12m au lieu de 2.2 h) dans toute l'application.
Essai gratuit de 3 jours à la demande : profitez librement de votre premier projet et activez l'essai lorsque vous souhaitez des projets illimités ou l'export CSV.
Localisation complète et soignée en espagnol, portugais (Brésil) et français.
```

---

## What's New — 1.6

> 1.6 是纯体验打磨版：不新增功能入口，只写用户看得见、摸得着的质感变化。
> 9 语齐备；`pl` 槽位缺译文时由脚本回落英文。

### en-US（基线，同步写进 `appstore-copy.md`）

```
A mechanical dial for your timer ring: subtle tick marks and a soft glow at the progress tip.
Smoother rolling digits, plus light tactile feedback when you start, pause, or finish.
Entering Deep Mode now quietly fades the interface away; complete your promise and a minimal PROMISE KEPT seal appears.
Share posters tilt gently with your touch and catch a soft light sheen.
Insights charts now grow in calmly as you open them.
```

### zh-Hans

```
计时圆环加入机械表盘刻度，进度末端带一层微光。
数字滚动更顺滑，开始、暂停、结束时新增轻微触感反馈。
进入 Deep Mode 时界面柔和隐去；练满承诺后落下极简的「PROMISE KEPT」印章。
分享海报可随手指轻倾，表面掠过一层柔和高光。
打开洞察页时，图表会安静地生长出现。
```

### zh-Hant

```
計時圓環加入機械錶盤刻度，進度末端帶一層微光。
數字滾動更順暢，開始、暫停、結束時新增輕微觸感回饋。
進入 Deep Mode 時介面柔和隱去；練滿承諾後落下極簡的「PROMISE KEPT」印章。
分享海報可隨手指輕傾，表面掠過一層柔和高光。
開啟洞察頁時，圖表會安靜地生長出現。
```

### ja

```
タイマーリングに機械式の目盛りと、進行末端の柔らかな光を追加しました。
数字のスクロールがより滑らかになり、開始・一時停止・終了時に軽い触覚フィードバックが加わります。
Deep Mode に入ると画面が静かにフェードし、約束を完遂すると控えめな「PROMISE KEPT」の印章が現れます。
共有ポスターは指で軽く傾けられ、表面に柔らかな光沢が走ります。
インサイトを開くと、グラフが穏やかに伸びて表示されます。
```

### ko

```
타이머 링에 기계식 다이얼 눈금과 진행 끝부분의 은은한 빛을 더했습니다.
숫자 스크롤이 더 부드러워지고, 시작·일시정지·종료 시 가벼운 촉각 피드백이 추가됩니다.
Deep Mode에 들어가면 화면이 조용히 사라지고, 약속을 채우면 미니멀한 ‘PROMISE KEPT’ 도장이 나타납니다.
공유 포스터는 손가락으로 살짝 기울일 수 있고, 표면에 부드러운 광택이 흐릅니다.
인사이트를 열면 차트가 차분하게 자라납니다.
```

### de

```
Der Timer-Ring erhält ein mechanisches Zifferblatt mit feinen Teilstrichen und einem sanften Licht am Fortschrittsende.
Zahlen rollen weicher, und beim Starten, Pausieren oder Beenden gibt es eine leichte haptische Rückmeldung.
Beim Eintritt in den Deep Mode blendet sich die Oberfläche ruhig aus; nach erfülltem Versprechen erscheint ein minimalistischer „PROMISE KEPT“-Stempel.
Geteilte Poster lassen sich mit dem Finger leicht neigen und fangen einen weichen Lichtschein ein.
Die Diagramme in „Insights“ wachsen beim Öffnen ruhig heran.
```

### es-ES / es-MX（同一份）

```
El anillo del temporizador incorpora un dial mecánico con marcas sutiles y un brillo suave en el extremo del progreso.
Los números se deslizan con más suavidad y hay una ligera respuesta táctil al iniciar, pausar o terminar.
Al entrar en Deep Mode, la interfaz se desvanece con calma; al cumplir tu promesa aparece un sello minimalista «PROMISE KEPT».
Los pósteres compartidos se inclinan ligeramente con el dedo y reciben un suave brillo.
Los gráficos de Insights ahora crecen con calma al abrirlos.
```

### pt-BR

```
O anel do cronômetro ganhou um mostrador mecânico com marcações sutis e um brilho suave na ponta do progresso.
Os números rolam com mais suavidade e há um leve retorno tátil ao iniciar, pausar ou encerrar.
Ao entrar no Deep Mode, a interface se dissolve com calma; ao cumprir sua promessa, surge um selo minimalista “PROMISE KEPT”.
Os pôsteres compartilhados inclinam levemente com o dedo e recebem um brilho suave.
Os gráficos de Insights agora crescem com calma ao abri-los.
```

### fr-FR

```
L'anneau du minuteur accueille un cadran mécanique avec de fines graduations et une douce lueur à l'extrémité de la progression.
Les chiffres défilent plus souplement, avec un léger retour tactile au démarrage, à la pause et à la fin.
À l'entrée en Deep Mode, l'interface s'efface en douceur ; une fois la promesse tenue, un sceau minimaliste « PROMISE KEPT » apparaît.
Les affiches de partage s'inclinent légèrement sous le doigt et captent un doux reflet.
Les graphiques d'Insights s'épanouissent calmement à l'ouverture.
```

---

## What's New — 1.7

> 1.7 是「可探索的数据」：把已有的记录变成可以摸、可以看、可以分享的东西。
> 9 语齐备；`pl` 槽位缺译文时由脚本回落英文。

### en-US（基线，同步写进 `appstore-copy.md`）

```
Scrub the heatmap and trend charts to inspect any day or month.
See your year as a focus ring, and share it as a poster.
Preview Pro with your own real heatmap before you buy.
```

### zh-Hans

```
拖动热力图与趋势图，随时查看任意一天或一个月的投入。
把全年专注变成一枚年轮，并作为海报分享。
购买前，用自己的真实热力图预览 Pro 效果。
```

### zh-Hant

```
拖動熱力圖與趨勢圖，隨時查看任意一天或一個月的投入。
把全年專注變成一年輪，並作為海報分享。
購買前，用自己的真實熱力圖預覽 Pro 效果。
```

### ja

```
ヒートマップとトレンドチャートをなぞって、任意の日や月の記録を確認できます。
1年の集中をリングとして眺め、ポスターとして共有できます。
購入前に、自分のヒートマップで Pro をプレビューできます。
```

### ko

```
히트맵과 추세 차트를 드래그해 원하는 날짜나 월을 확인하세요.
한 해의 집중을 링으로 보고 포스터로 공유할 수 있습니다.
구매 전에 내 실제 히트맵으로 Pro를 미리 볼 수 있습니다.
```

### de

```
Wischen Sie über Heatmap und Trenddiagramme, um jeden Tag oder Monat zu prüfen.
Sehen Sie Ihr Jahr als Fokusring und teilen Sie es als Poster.
Testen Sie Pro vor dem Kauf mit Ihrer eigenen Heatmap.
```

### es-ES / es-MX（同一份）

```
Desliza el mapa de calor y las gráficas de tendencia para consultar cualquier día o mes.
Mira tu año como un anillo de enfoque y compártelo como póster.
Prueba Pro con tu propio mapa de calor antes de comprar.
```

### pt-BR

```
Arraste o mapa de calor e os gráficos de tendência para ver qualquer dia ou mês.
Veja seu ano como um anel de foco e compartilhe como pôster.
Experimente o Pro com seu próprio mapa de calor antes de comprar.
```

### fr-FR

```
Faites glisser la carte de chaleur et les graphiques de tendance pour consulter n'importe quel jour ou mois.
Voyez votre année comme un anneau de concentration et partagez-la en affiche.
Essayez Pro avec votre propre carte de chaleur avant l'achat.
```

---

## What's New — 1.8

> 1.8 只带一样东西：环境音与空态的生成插画（4 张，随包 336 KB）。发版前先确认 `dl-scene-*` 已进 `Assets.xcassets/Artwork`。

### en-US（基线，同步写进 `appstore-copy.md`）

```
Ambient sound now has a scene behind it: rain on a night window while it plays, a watch escapement when the metronome runs, dust in a shaft of dusk light on standby.
The empty screen shows a desk before dawn instead of a bare ring.
Your sessions and rings are untouched — this release is atmosphere.
```

### zh-Hans

```
环境音背后有了画面：播放时是夜雨敲窗，开节拍器是暗处的机芯摆轮，待机时是暮光里浮尘的木桌。
空状态不再是光秃的圆环，换成拂晓前的一张书桌。
你的专注记录和数据没有任何改动——这一版只管气氛。
```

### zh-Hant

```
環境音背後有了畫面：播放時是夜雨敲窗，開節拍器是暗處的機芯擺輪，待機時是暮光裡浮塵的木桌。
空狀態不再是光禿的圓環，換成拂曉前的一張書桌。
你的專注記錄與數據沒有任何改動——這一版只管氣氛。
```

### ja

```
環境音に情景がつきました。再生中は夜の雨窓、メトロノームをオンにすると暗がりのテンプ、待機中は夕光に舞う埃のデスク。
空の画面は素のリングではなく、夜明け前のデスクになります。
記録やデータはそのまま。このバージョンは雰囲気だけの更新です。
```

### ko

```
환경음에 장면이 생겼습니다. 재생 중에는 밤비 맞은 창문, 메트로놈을 켜면 어둠 속 시계의 밸런스 휠, 대기 중에는 석양 빛이 드는 책상.
빈 화면은 맨 링 대신 새벽 전의 책상을 보여줍니다.
기록과 데이터는 그대로이고, 이번 판은 분위기만 바꿨습니다.
```

### de

```
Der Umgebungsklang hat jetzt eine Szene: Regentropfen am Nachtfenster beim Abspielen, eine Unruh im Dunkel beim Metronom, Staub im Dämmerlicht im Leerlauf.
Der leere Bildschirm zeigt einen Schreibtisch vor der Morgendämmerung statt eines nackten Rings.
Ihre Sessions und Ringe bleiben unverändert – dieses Update ist reine Atmosphäre.
```

### es-ES / es-MX（同一份）

```
El sonido ambiente ahora tiene escena: lluvia nocturna en la ventana mientras suena, el volante del reloj con el metrónomo, polvo en la luz del ocaso en espera.
La pantalla vacía muestra un escritorio antes del amanecer en lugar de un anillo desnudo.
Tus sesiones y anillos no cambian — esta actualización es solo atmósfera.
```

### pt-BR

```
O som ambiente agora tem cena: chuva na janela à noite enquanto toca, a roda de um relógio no escuro com o metrônomo, poeira na luz do crepúsculo em repouso.
A tela vazia mostra uma mesa antes do amanhecer em vez de um anel nu.
Suas sessões e anéis continuam iguais — esta versão é só atmosfera.
```

### fr-FR

```
Le son d'ambiance a désormais une scène : pluie nocturne sur la vitre pendant la lecture, un balancier de montre dans l'ombre avec le métronome, de la poussière dans la lumière du crépuscule en veille.
L'écran vide montre un bureau avant l'aube au lieu d'un anneau nu.
Vos sessions et vos anneaux ne changent pas — cette version ne touche qu'à l'atmosphère.
```

### pl

```
Dźwięk w tle ma teraz scenę: nocny deszcz na szybie podczas odtwarzania, koło balansowe w ciemności przy metronomie, kurz w smudze zmierzchu w trybie gotowości.
Pusty ekran pokazuje biurko przed świtem zamiast nagiego pierścienia.
Twoje sesje i pierścienie pozostają bez zmian — ta wersja to tylko klimat.
```

## What's New — 1.9

> 1.9 只带一样东西：内置离线白噪音声景（纯 DSP 合成，零音频资源体积增长）。
> 文案与 `appstore-copy.md` 的 en-US 一致。

### en-US（基线，同步写进 `appstore-copy.md`）

```
Sound, built in.
• Five offline ambient tracks — rain, brown noise, wind, fireplace and soft pulse. Mix up to three at once, each with its own volume.
• Four scene presets and a gentle binaural beat for deep work.
• Keeps playing when you lock the screen or switch apps, and fades out over the last 30 seconds of a session.
Free includes Rain and Brown. Pro unlocks every track, three-track mixing, all scenes and the binaural beat.
Deep Mode has a compact sound bar now, so you can change or stop the sound without leaving the session.
```

### zh-Hans

```
声音，现在也在里面。
• 五条离线环境音轨——雨声、褐噪音、风声、壁炉与柔脉冲，可同时叠加三条并分别调节音量。
• 四个场景预设，另有一道温和的双耳节拍，陪你把深度工作做完。
• 锁屏、切后台都不断声；一次会话的最后 30 秒会自然渐弱。
免费版含雨声与褐噪音；Pro 解锁全部音轨、三轨混音、所有场景与双耳节拍。
深度模式新增紧凑声音条，不用离开会话就能换声音或关掉它。
```

### zh-Hant

```
聲音，現在也在裡面。
• 五條離線環境音軌——雨聲、褐噪音、風聲、壁爐與柔脈衝，可同時疊加三條並分別調節音量。
• 四個場景預設，另有一道溫和的雙耳節拍，陪你把深度工作做完。
• 鎖屏、切背景都不斷聲；一次工作階段的最後 30 秒會自然漸弱。
免費版含雨聲與褐噪音；Pro 解鎖全部音軌、三軌混音、所有場景與雙耳節拍。
深度模式新增緊湊聲音條，不用離開工作階段就能換聲音或關掉它。
```

### ja

```
音を、内蔵しました。
• オフラインの環境音トラックを5つ——雨音、ブラウンノイズ、風、暖炉、やわらかいパルス。最大3つを重ね、それぞれ音量を調整できます。
• シーンプリセット4つと、深い集中のための穏やかなバイノーラルビート。
• ロック画面やアプリ切り替え中も再生が続き、セッション最後の30秒で静かにフェードアウトします。
無料版は雨音とブラウンノイズを含みます。Proで全トラック、3トラックミックス、全シーン、バイノーラルビートが解放されます。
ディープモードにはコンパクトなサウンドバーを追加。セッションを離れずに音を変えたり止めたりできます。
```

### ko

```
소리도 이제 안에 있습니다.
• 오프라인 환경음 트랙 다섯 가지 — 빗소리, 브라운 노이즈, 바람, 벽난로, 부드러운 펄스. 최대 세 개를 겹치고 각각 볼륨을 조절할 수 있어요.
• 장면 프리셋 네 가지와 깊은 몰입을 위한 은은한 바이노럴 비트.
• 화면을 잠그거나 앱을 바꿔도 소리가 이어지고, 세션 마지막 30초 동안 부드럽게 사라집니다.
무료에는 빗소리와 브라운 노이즈가 포함됩니다. Pro에서 모든 트랙, 3트랙 믹스, 모든 장면, 바이노럴 비트가 열립니다.
딥 모드에는 간결한 사운드 바가 생겨 세션을 떠나지 않고도 소리를 바꾸거나 끌 수 있어요.
```

### de

```
Klang, jetzt eingebaut.
• Fünf Offline-Umgebungsspuren – Regen, braunes Rauschen, Wind, Kamin und ein sanfter Puls. Bis zu drei gleichzeitig mischen, jede mit eigener Lautstärke.
• Vier Szenen-Presets und ein sanfter Binaural-Beat für tiefe Arbeit.
• Läuft bei gesperrtem Bildschirm und im App-Wechsel weiter und blendet in den letzten 30 Sekunden einer Session weich aus.
Gratis enthält Regen und braunes Rauschen. Pro schaltet alle Spuren, den 3-Spur-Mix, alle Szenen und den Binaural-Beat frei.
Der Tiefenmodus hat jetzt eine kompakte Klangleiste – Klang wechseln oder stoppen, ohne die Session zu verlassen.
```

### es-ES / es-MX（同一份）

```
El sonido, ahora integrado.
• Cinco pistas ambientales sin conexión: lluvia, ruido marrón, viento, chimenea y pulso suave. Mezcla hasta tres a la vez, cada una con su volumen.
• Cuatro escenas predefinidas y un latido binaural suave para el trabajo profundo.
• Sigue sonando con la pantalla bloqueada o al cambiar de app, y se desvanece en los últimos 30 segundos de cada sesión.
Gratis incluye lluvia y ruido marrón. Pro desbloquea todas las pistas, la mezcla de tres, todas las escenas y el latido binaural.
El modo profundo tiene ahora una barra de sonido compacta para cambiarlo o detenerlo sin salir de la sesión.
```

### pt-BR

```
O som, agora integrado.
• Cinco faixas ambientes offline — chuva, ruído marrom, vento, lareira e pulso suave. Misture até três ao mesmo tempo, cada uma com seu volume.
• Quatro cenas predefinidas e uma batida binaural suave para o trabalho profundo.
• Continua tocando com a tela bloqueada ou ao trocar de app e se desvanece nos últimos 30 segundos de cada sessão.
Grátis inclui chuva e ruído marrom. Pro desbloqueia todas as faixas, a mixagem de três, todas as cenas e a batida binaural.
O modo profundo ganhou uma barra de som compacta para trocar ou parar o som sem sair da sessão.
```

### fr-FR

```
Le son, désormais intégré.
• Cinq pistes ambiantes hors ligne — pluie, bruit brun, vent, cheminée et pulsation douce. Mixez-en jusqu'à trois à la fois, chacune avec son volume.
• Quatre scènes prédéfinies et un léger battement binaural pour le travail profond.
• Continue avec l'écran verrouillé ou en changeant d'app, et s'estompe sur les 30 dernières secondes de chaque session.
Gratuit inclut la pluie et le bruit brun. Pro débloque toutes les pistes, le mixage de trois, toutes les scènes et le battement binaural.
Le mode profond dispose d'une barre de son compacte pour changer ou couper le son sans quitter la session.
```

### pl

```
Dźwięk, teraz w środku.
• Pięć offline'owych ścieżek tła — deszcz, brązowy szum, wiatr, kominek i miękki puls. Miksuj do trzech naraz, każdą z własną głośnością.
• Cztery presety scen i delikatny rytm binauralny do głębokiej pracy.
• Gra dalej przy zablokowanym ekranie i po przełączeniu aplikacji, a w ostatnich 30 sekundach sesji łagodnie wygasa.
W wersji darmowej deszcz i brązowy szum. Pro odblokowuje wszystkie ścieżki, miks trzech, wszystkie sceny i rytm binauralny.
Tryb głęboki ma teraz kompaktowy pasek dźwięku — zmienisz lub wyłączysz dźwięk bez wychodzenia z sesji.
```

## 提交顺序与坑

1. **代码先进包，商店文案后填。** 语言支持没进构建就填了日语元数据，审核和用户都会撞见
   「商店说日语、App 说英语」。
2. **ASC 的语言要靠「添加语言」逐个加**，每个语言都要填 Name / Subtitle / Keywords /
   Description，Promotional Text 可不填，What's New 必填。
3. **截图按语言分开**（ASC 支持每 locale 一套）。1.5 的 6.9" 槽位已换成 ASO v3 暖纸白 10 张成品
   （`/Users/danglei/Downloads/deeplog-v1.5-aso-v3/`，英文基线，9 语可复用）；日/韩/德/西/葡/法
   的独立截图等真机走查后再补——本机无模拟器，多语言文字量不能保证不裁切。以下为 1.4 原始记录：1.4 先复用英文截图，日/韩/德截图等真机
   走查后再补——本机无模拟器，多语言文字量不能保证不裁切。
4. **Promotional Text 随时能改**（不触发重新提审）；Subtitle 与 Keywords 改一次要跟着版本走。
5. **德语的 What's New 不要用「Sie」和「du」混着写**，全文统一 Sie（与本文件一致）。

## 字符数校验

改完文案统一跑跨应用校验脚本（在 `for-ios` 根目录）：

```bash
python3 tools/check_aso.py Deeplog/docs/asc/appstore-copy.md Deeplog/docs/asc/appstore-copy-i18n.md
```

硬校验：Name ≤30 / Subtitle ≤30 / Keywords ≤100 / Promo ≤170；Keywords 无逗号后空格、
无重复词/单复数重复、不重复 Name/Subtitle 已有词、无停用词、无第三方商标词；文案禁试用天数。
