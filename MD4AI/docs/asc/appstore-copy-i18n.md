# md4ai — ASC 多语言商店文案（1.0.1 · 脱敏主舞台）

> 用途：ASC 建档时各语言字段照抄本文件。覆盖首发 5 语 `en-US` / `zh-Hans` / `zh-Hant` / `ja` / `de`，
> 另附 `es-MX` 作为 US 商店双索引英文副槽（标题副标题为墨区西语，Keywords 填英文高意图词）。
> 真值源：`ios/MD4AI/HANDOFF.md §9`。
>
> 红线：无账号 / 无订阅 / 无追踪 / 无后端；商店文案不写试用天数；不写第三方平台名与商标词；
> 只用功能事实（离线、离线脱敏与一键还原 AI 回复、7 项 A1–A7 体检、Token 预估、Pack for AI、免费单文件 + OCR ≤3 页）。
>
> 字符上限（ASC 硬限制）：App Name ≤30 · Subtitle ≤30 · Promotional Text ≤170 ·
> Keywords ≤100 · Description ≤4000。校验一律跑 `python3 tools/check_aso.py`（在 `for-ios` 根目录）。

---

## App Name（≤30）

| locale | 文案 |
|---|---|
| en-US（基线） | `md4ai: PDF & Docs to Markdown` |
| zh-Hans | `md4ai：PDF转Markdown与离线OCR` |
| zh-Hant | `md4ai：PDF轉Markdown與離線OCR` |
| ja | `md4ai：PDF・OfficeをMarkdown化` |
| de | `md4ai: PDF & Docs zu Markdown` |
| es-MX（US 双索引副槽） | `md4ai: PDF y Docs a Markdown` |

命名口径：品牌 `md4ai` 一律前置不译；品类词只写真实能力（PDF/Office → Markdown、离线 OCR），
不写「AI 聊天」「云转换」等做不到的事。

## Subtitle（≤30）

| locale | 文案 |
|---|---|
| en-US（基线） | `Offline OCR, Tables & AI Prep` |
| zh-Hans | `表格还原与AI文档体检` |
| zh-Hant | `表格還原與AI文件體檢` |
| ja | `オフラインOCRと表の再構成` |
| de | `Offline-OCR & Tabellen für KI` |
| es-MX（US 双索引副槽） | `OCR offline, tablas y IA` |

## Promotional Text（≤170，可随版本改、不用重新提审）

| locale | 文案 |
|---|---|
| en-US（基线） | `Scrub names & amounts offline before pasting to AI, then restore the AI reply in 1 tap. Convert PDF, Office & scans to clean Markdown locally. One-time purchase.` |
| zh-Hans | `喂 AI 前先离线脱敏人名、邮箱与金额，AI 回复一键还原。把 PDF、Office 与扫描件在本机转成干净 Markdown，一次买断无订阅。` |
| zh-Hant | `餵 AI 前先離線去識別人名、信箱與金額，AI 回覆一鍵還原。把 PDF、Office 與掃描檔在本機轉成乾淨 Markdown，一次買斷無訂閱。` |
| ja | `AI に貼る前に氏名・金額をオフラインでマスクし、AI の返信はワンタップで復元。PDF・Office・スキャンを端末内で Markdown 化。買い切り、サブスクなし。` |
| de | `Namen & Beträge offline schwärzen, bevor sie in KI gehen – KI-Antworten in einem Tipp entschwärzen. PDF, Office und Scans lokal in Markdown wandeln. Einmalkauf.` |
| es-MX（US 双索引副槽） | `Tacha nombres e importes sin conexión antes de pegarlos en la IA y restaura la respuesta con 1 toque. Convierte PDF, Office y escaneos a Markdown local. Un solo pago.` |

## Keywords（≤100，逗号分隔，不重复 App 名里的词）

| locale | 文案 |
|---|---|
| en-US（基线） | `docx,xlsx,pptx,csv,scan,converter,context,token,batch,vault,rag,llm,prompt,notes,text,audit,fix,file` |
| zh-Hans | `docx,xlsx,pptx,csv,扫描,转换,大纲,提示词,上下文,隐私,导出,校对,批量,排版,文本` |
| zh-Hant | `docx,xlsx,pptx,csv,掃描,轉換,大綱,提示詞,上下文,隱私,匯出,校對,批次,排版,文字` |
| ja | `docx,xlsx,pptx,csv,スキャン,変換,見出し,プロンプト,トークン,監査,修正,補正,バッチ,ローカル,プライバシー,文書,テーブル,読み取り` |
| de | `docx,xlsx,pptx,csv,scan,konvertieren,prüfen,korrektur,kontext,tokens,prompt,stapel,lokal,datenschutz` |
| es-MX（US 双索引副槽） | `office,word,excel,powerpoint,slides,spreadsheet,local,privacy,export,clean,merge,pack,parse,reader` |

ASO 口径：`en-US` 100/100 满额，覆盖格式词（docx/xlsx/pptx/csv）、动作词（scan/converter/fix）、
AI 语境词（context/token/rag/llm/prompt）与场景词（batch/vault/notes）。`obsidian` 已替换为通用
生态词 `vault`；`claude/chatgpt/cursor/notion` 等第三方商标词一律不填（Guideline 2.3.7）。
`es-MX` 为 US 商店英文副槽，覆盖 office/word/excel/powerpoint/slides/spreadsheet 等高意图办公词。

---

## Description

### en-US（基线）

Stop pasting broken PDFs and tables into AI — and stop leaking names, emails and amounts. Convert DOCX, XLSX, PPTX, PDF & scans to clean, audited Markdown 100% offline, scrub sensitive details with local placeholders, then restore the AI reply in one tap.

No cloud upload. No account. No subscription. One-time purchase.

WHY MD4AI
• 100% offline — every conversion, OCR page and audit runs on your device. Contracts, financials and unreleased decks never touch a conversion cloud.
• Offline redaction & restore — replace names, emails, companies, keys and amounts with local placeholders before pasting into AI, then restore the AI reply in one tap. The mapping never leaves your device.
• 7-point AI-readiness audit — Pass / Warn / Fail checks tell you exactly which table collapsed, where heading levels skipped, and where garbled text hides. No fake scores.
• Pack for AI — merge multiple files into one context.md with a table of contents, separators, YAML front matter and an approximate token estimate.
• Clean Markdown output — aligned GFM tables, stitched paragraphs, dynamic code fences, collapsed merged cells.

FORMATS
PDF (text layer and scanned), DOCX, XLSX, PPTX, CSV, TXT, MD. Import from Files or share from any app.

FREE
• Single-file conversion with layout preview, copy and export .md
• Offline OCR up to 3 pages per file (scanned PDFs, photos, screenshots)
• Basic A1–A7 audit badge

PRO — ONE-TIME PURCHASE (FAMILY SHARING)
• Unlimited offline OCR pages
• Offline privacy redactor, custom terms and one-tap AI reply restore
• Batch import and Pack for AI with token budget estimates
• Full A1–A7 audit report, jump to problem blocks, one-click safe fixes
• No subscription, no account

PRIVACY
No tracking, no analytics SDK, no backend. md4ai requests no network permission at all.

### zh-Hans

别再把坏表格和乱码 PDF 直接丢给 AI，也别把真名、邮箱和金额一起贴出去。离线把 DOCX、XLSX、PPTX、PDF 与扫描件转成干净、经 7 项体检的 Markdown，再脱敏成占位符，AI 回复本机一键还原。

不上传云端。不要账号。没有订阅。一次买断。

为什么选 md4ai
• 100% 离线——转换、OCR 与体检全在本机完成，合同、财报和未公开 PPT 绝不经过第三方转换云。
• 离线脱敏与还原——喂 AI 前把真名、邮箱、公司、密钥和金额替换成本地占位符，AI 回复一键还原。全程本机完成，映射表绝不离开设备。
• 7 项 AI 友好度体检——Pass / Warn / Fail 直接指出哪张表塌了、哪级标题跳了、哪里藏着乱码，不编造分数。
• Pack for AI——多份文件合并为一份 context.md，带目录索引、分隔符、YAML front matter 与近似 Token 预估。
• 干净的 Markdown 输出——对齐的 GFM 表格、跨行段落拼接、动态代码围栏、合并单元格降级。

支持格式
PDF（文本层与扫描件）、DOCX、XLSX、PPTX、CSV、TXT、MD。可从文件 App 导入，也可从任意 App 分享。

免费版
• 单文件转换，排版预览、复制与导出 .md
• 单文件离线 OCR 最多 3 页（扫描 PDF、拍照文档、截图）
• 基础 A1–A7 体检角标

Pro 一次性买断（支持家人共享）
• 无限页离线 OCR
• 离线隐私脱敏、自定义敏感词与 AI 回复一键还原
• 批量导入与 Pack for AI（含 Token 预算预估）
• 完整 A1–A7 体检报告、问题块跳转与一键安全修复
• 无订阅、无账号

隐私
无追踪、无统计 SDK、无后端。md4ai 不申请任何网络权限。

### zh-Hant

別再把壞表格和亂碼 PDF 直接丟給 AI，也別把真名、信箱和金額一起貼出去。離線把 DOCX、XLSX、PPTX、PDF 與掃描檔轉成乾淨、經 7 項檢查的 Markdown，再去識別化成佔位符，AI 回覆本機一鍵還原。

不上傳雲端。不要帳號。沒有訂閱。一次買斷。

為什麼選 md4ai
• 100% 離線——轉換、OCR 與檢查全在本機完成，合約、財報和未公開簡報絕不經過第三方轉換雲。
• 離線去識別與還原——餵 AI 前把真名、信箱、公司、金鑰和金額替換成本機佔位符，AI 回覆一鍵還原。全程本機完成，對照表絕不離開裝置。
• 7 項 AI 友善度檢查——Pass / Warn / Fail 直接指出哪張表塌了、哪級標題跳了、哪裡藏著亂碼，不編造分數。
• Pack for AI——多份檔案合併為一份 context.md，附目錄索引、分隔符、YAML front matter 與近似 Token 預估。
• 乾淨的 Markdown 輸出——對齊的 GFM 表格、跨行段落拼接、動態程式碼圍欄、合併儲存格降級。

支援格式
PDF（文字層與掃描檔）、DOCX、XLSX、PPTX、CSV、TXT、MD。可從檔案 App 匯入，也可從任意 App 分享。

免費版
• 單檔轉換，排版預覽、複製與匯出 .md
• 單檔離線 OCR 最多 3 頁（掃描 PDF、拍照文件、截圖）
• 基礎 A1–A7 檢查角標

Pro 一次性買斷（支援家人共享）
• 無限頁離線 OCR
• 離線隱私去識別、自訂敏感詞與 AI 回覆一鍵還原
• 批次匯入與 Pack for AI（含 Token 預算預估）
• 完整 A1–A7 檢查報告、問題區塊跳轉與一鍵安全修復
• 無訂閱、無帳號

隱私
無追蹤、無統計 SDK、無後端。md4ai 不要求任何網路權限。

### ja

壊れた表や文字化けした PDF をそのまま AI に貼り付けていませんか。氏名やメール、金額まで晒す必要はありません。DOCX・XLSX・PPTX・PDF・スキャンをオフラインで 7 項目チェック済みのきれいな Markdown に変換し、機密をプレースホルダーにマスク、AI の返信はワンタップで復元できます。

クラウドへアップロードしません。アカウント不要。サブスクなし。買い切りです。

md4ai が選ばれる理由
• 100% オフライン——変換・OCR・チェックはすべて端末内で完結。契約書や決算資料、未公開のスライドが変換クラウドを通ることはありません。
• オフラインでのマスクと復元——AI に貼る前に氏名・メール・会社名・キー・金額を端末内のプレースホルダーへ置換し、AI の返信をワンタップで復元。処理はすべて端末内で完結し、対応表が外部に出ることはありません。
• 7項目の AI 向けチェック——Pass / Warn / Fail で、崩れた表、飛んだ見出しレベル、文字化けの位置を具体的に指摘。根拠のないスコアは出しません。
• Pack for AI——複数ファイルを見出し・区切り・YAML front matter・トークン概算付きの 1 本の context.md にまとめます。
• きれいな Markdown 出力——揃った GFM テーブル、改行またぎの段落結合、動的なコードフェンス、結合セルの展開。

対応形式
PDF（テキスト層・スキャン）、DOCX、XLSX、PPTX、CSV、TXT、MD。ファイル App からの読み込み、他 App からの共有に対応。

無料
• 単一ファイルの変換、レイアウトプレビュー、コピーと .md 書き出し
• 単一ファイルのオフライン OCR は最大3ページ（スキャン PDF・撮影書類・スクリーンショット）
• 基本の A1–A7 チェックバッジ

Pro（買い切り・ファミリー共有対応）
• オフライン OCR のページ数無制限
• オフラインのプライバシーマスク、カスタム用語、AI 返信のワンタップ復元
• 複数ファイルの一括読み込みと Pack for AI（トークン概算付き）
• 完全な A1–A7 チェックレポート、問題箇所へのジャンプ、ワンタップ安全修正
• サブスクなし・アカウント不要

プライバシー
トラッキングなし、解析 SDK なし、バックエンドなし。md4ai はネットワーク権限を一切要求しません。

### de

Kaputte Tabellen und PDFs nicht mehr direkt in KI einfügen – und keine Namen, E-Mails oder Beträge mehr mitliefern. DOCX, XLSX, PPTX, PDF und Scans offline in sauberes, geprüftes Markdown wandeln, sensible Daten in lokale Platzhalter schwärzen und KI-Antworten mit einem Tipp entschwärzen.

Kein Cloud-Upload. Kein Konto. Kein Abo. Einmalkauf.

WARUM MD4AI
• 100 % offline – jede Umwandlung, jede OCR-Seite und jede Prüfung läuft auf deinem Gerät. Verträge, Finanzzahlen und unveröffentlichte Präsentationen verlassen es nie.
• Offline-Schwärzen & Entschwärzen – Namen, E-Mails, Firmen, Schlüssel und Beträge vor dem Einfügen in KI durch lokale Platzhalter ersetzen und KI-Antworten mit einem Tipp wiederherstellen. Die Zuordnung verlässt dein Gerät nie.
• 7-Punkte-Check für KI – Pass / Warn / Fail zeigen genau, welche Tabelle kollabiert ist, wo Überschriftsebenen springen und wo Zeichensalat steckt. Keine erfundenen Scores.
• Pack for AI – mehrere Dateien zu einer context.md mit Inhaltsverzeichnis, Trennern, YAML-Frontmatter und Token-Schätzung zusammenführen.
• Sauberes Markdown – ausgerichtete GFM-Tabellen, zusammengeführte Absätze, dynamische Code-Fences, aufgelöste verbundene Zellen.

FORMATE
PDF (Textebene und Scan), DOCX, XLSX, PPTX, CSV, TXT, MD. Import über Dateien oder Teilen aus jeder App.

KOSTENLOS
• Einzeldatei-Umwandlung mit Layoutvorschau, Kopieren und Export als .md
• Offline-OCR bis 3 Seiten pro Datei (gescannte PDFs, Fotos, Screenshots)
• Basis-Badge für die A1–A7-Prüfung

PRO – EINMALKAUF (FAMILIENFREIGABE)
• Unbegrenzte OCR-Seiten offline
• Offline-Datenschutzschwärzer, eigene Begriffe und Ein-Tipp-Wiederherstellung von KI-Antworten
• Stapelimport und Pack for AI mit Token-Budget-Schätzung
• Vollständiger A1–A7-Bericht, Sprung zu Problemstellen, sichere Ein-Klick-Korrekturen
• Kein Abo, kein Konto

DATENSCHUTZ
Kein Tracking, kein Analyse-SDK, kein Backend. md4ai verlangt keinerlei Netzwerkberechtigung.

### es-MX

Deja de pegar PDFs y tablas rotas en la IA, y de exponer nombres, correos e importes. Convierte DOCX, XLSX, PPTX, PDF y escaneos a Markdown limpio y auditado sin conexión, tacha los datos sensibles con marcadores locales y restaura la respuesta de la IA con un toque.

Sin subir a la nube. Sin cuenta. Sin suscripción. Un solo pago.

POR QUÉ MD4AI
• 100 % sin conexión: cada conversión, página de OCR y auditoría corre en tu dispositivo. Contratos, estados financieros y presentaciones no publicadas nunca pasan por una nube de conversión.
• Tachado y restauración sin conexión: reemplaza nombres, correos, empresas, claves e importes por marcadores locales antes de pegar en la IA y restaura la respuesta con un toque. El mapa nunca sale de tu dispositivo.
• Auditoría de 7 puntos para IA: Pass / Warn / Fail te dice exactamente qué tabla se rompió, dónde se saltó un nivel de título y dónde hay texto ilegible. Sin puntajes inventados.
• Pack for AI: une varios archivos en un solo context.md con índice, separadores, YAML front matter y estimación aproximada de tokens.
• Markdown limpio: tablas GFM alineadas, párrafos unidos, bloques de código con vallas dinámicas y celdas combinadas resueltas.

FORMATOS
PDF (capa de texto y escaneado), DOCX, XLSX, PPTX, CSV, TXT, MD. Importa desde Archivos o comparte desde cualquier app.

GRATIS
• Conversión de un solo archivo con vista de diseño, copiar y exportar .md
• OCR sin conexión hasta 3 páginas por archivo (PDF escaneados, fotos, capturas)
• Insignia básica de auditoría A1–A7

PRO — UN SOLO PAGO (EN FAMILIA)
• Páginas de OCR sin conexión ilimitadas
• Tachado de privacidad sin conexión, términos personalizados y restauración de respuestas con un toque
• Importación por lotes y Pack for AI con presupuesto estimado de tokens
• Informe completo A1–A7, salto al bloque con problema y correcciones seguras con un toque
• Sin suscripción, sin cuenta

PRIVACIDAD
Sin rastreo, sin SDK de analítica, sin servidor. md4ai no solicita ningún permiso de red.
