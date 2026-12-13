#!/usr/bin/env python3
"""Generate Localizable.xcstrings from source keys (one-time authoring aid).

Locale order: en, zh-Hans, zh-Hant, ja, ko, de, es, pt-BR, fr.
English is the base; every other locale ships in its own .lproj via
sync_localizations.py. Format specifiers (%@ / %lld) stay byte-identical.
"""
import json
import re
import pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
LOCALES = ["en", "zh-Hans", "zh-Hant", "ja", "ko", "de", "es", "pt-BR", "fr", "ar"]

# key -> (zh-Hans, zh-Hant, ja, ko, de, es, pt-BR, fr)
T = {
    "%@ · %lld": ("%@ · %lld", "%@ · %lld", "%@ · %lld", "%@ · %lld", "%@ · %lld", "%@ · %lld", "%@ · %lld", "%@ · %lld"),
    "%lld active items": ("%lld 件在役物品", "%lld 件在役物品", "%lld 件の利用中アイテム", "%lld개의 사용 중 항목", "%lld aktive Gegenstände", "%lld artículos activos", "%lld itens ativos", "%lld articles actifs"),
    "%lld days held": ("已持有 %lld 天", "已持有 %lld 天", "%lld 日間保有", "%lld일 보유", "%lld Tage gehalten", "%lld días de uso", "%lld dias de posse", "%lld jours détenus"),
    "%lld days left": ("剩余 %lld 天", "剩餘 %lld 天", "残り %lld 日", "%lld일 남음", "Noch %lld Tage", "Quedan %lld días", "Restam %lld dias", "Encore %lld jours"),
    "%lld days left — expiring soon": ("剩余 %lld 天 — 即将到期", "剩餘 %lld 天 — 即將到期", "残り %lld 日 — まもなく期限切れ", "%lld일 남음 — 곧 만료", "Noch %lld Tage — bald ablaufend", "Quedan %lld días — caduca pronto", "Restam %lld dias — expira em breve", "Encore %lld jours — expire bientôt"),
    "%lld days of ownership": ("持有 %lld 天", "持有 %lld 天", "%lld 日間の所有", "%lld일 소유", "%lld Tage Besitz", "%lld días de propiedad", "%lld dias de posse", "%lld jours de possession"),
    "%lld days · %@": ("%lld 天 · %@", "%lld 天 · %@", "%lld 日 · %@", "%lld일 · %@", "%lld Tage · %@", "%lld días · %@", "%lld dias · %@", "%lld jours · %@"),
    "%lld more days to %@ / day": ("再持有 %lld 天降至 %@ / 天", "再持有 %lld 天降至 %@ / 天", "あと %lld 日で %@ / 日", "%lld일 더 필요: %@ / 일", "Noch %lld Tage bis %@ / Tag", "%lld días más para %@ / día", "Mais %lld dias para %@ / dia", "Encore %lld jours pour %@ / jour"),
    "+1 Use": ("+1 次使用", "+1 次使用", "+1 回使用", "+1회 사용", "+1 Nutzung", "+1 uso", "+1 uso", "+1 utilisation"),
    "Active": ("服役中", "服役中", "使用中", "사용 중", "Aktiv", "Activo", "Ativo", "Actif"),
    "Add Item": ("添加物品", "添加物品", "アイテムを追加", "항목 추가", "Gegenstand hinzufügen", "Añadir artículo", "Adicionar item", "Ajouter un article"),
    "Add Photo": ("添加照片", "添加照片", "写真を追加", "사진 추가", "Foto hinzufügen", "Añadir foto", "Adicionar foto", "Ajouter une photo"),
    "All milestones reached": ("已达成全部里程碑", "已達成全部里程碑", "すべてのマイルストーン達成", "모든 이정표 달성", "Alle Meilensteine erreicht", "Todos los hitos alcanzados", "Todos os marcos atingidos", "Tous les jalons atteints"),
    "Already below %@ / day": ("已低于 %@ / 天", "已低於 %@ / 天", "Already below %@ / day", "이미 %@ / 일 이하", "Bereits unter %@ / Tag", "Ya por debajo de %@ / día", "Já abaixo de %@ / dia", "Déjà sous %@ / jour"),
    "Appearance": ("外观", "外觀", "外観", "외관", "Erscheinungsbild", "Apariencia", "Aparência", "Apparence"),
    "Archived": ("已归档", "已歸檔", "アーカイブ済み", "보관됨", "Archiviert", "Archivado", "Arquivado", "Archivé"),
    "Avg Days": ("平均天数", "平均天數", "平均日数", "평균 일수", "Ø Tage", "Días promedio", "Média de dias", "Jours moyens"),
    "Basics": ("基本信息", "基本資訊", "基本情報", "기본 정보", "Grunddaten", "Datos básicos", "Dados básicos", "Informations de base"),
    "Buy Once": ("一次买断", "一次買斷", "一度だけ購入", "한 번 구매", "Einmal kaufen", "Compra única", "Compra única", "Achat unique"),
    "By Category": ("按分类", "按分類", "カテゴリ別", "카테고리별", "Nach Kategorie", "Por categoría", "Por categoria", "Par catégorie"),
    "CSV and JSON export": ("CSV 与 JSON 导出", "CSV 與 JSON 匯出", "CSV / JSON エクスポート", "CSV / JSON 내보내기", "CSV- und JSON-Export", "Exportar CSV y JSON", "Exportar CSV e JSON", "Export CSV et JSON"),
    "Cancel": ("取消", "取消", "キャンセル", "취소", "Abbrechen", "Cancelar", "Cancelar", "Annuler"),
    "Category": ("分类", "分類", "カテゴリ", "카테고리", "Kategorie", "Categoría", "Categoria", "Catégorie"),
    "Close": ("关闭", "關閉", "閉じる", "닫기", "Schließen", "Cerrar", "Fechar", "Fermer"),
    "Collection Snapshot": ("收藏总览", "收藏總覽", "コレクション一覧", "컬렉션 스냅샷", "Sammlungsübersicht", "Resumen de colección", "Resumo da coleção", "Aperçu de la collection"),
    "Confirm": ("确认", "確認", "確認", "확인", "Bestätigen", "Confirmar", "Confirmar", "Confirmer"),
    "Cost Per Day": ("日均成本", "日均成本", "1日あたりのコスト", "일일 비용", "Kosten pro Tag", "Costo por día", "Custo por dia", "Coût par jour"),
    "Could not delete the item. Please try again.": ("无法删除物品，请重试。", "無法刪除物品，請重試。", "アイテムを削除できませんでした。もう一度お試しください。", "항목을 삭제할 수 없습니다. 다시 시도해 주세요.", "Gegenstand konnte nicht gelöscht werden. Bitte erneut versuchen.", "No se pudo eliminar el artículo. Inténtelo de nuevo.", "Não foi possível excluir o item. Tente novamente.", "Impossible de supprimer l'article. Réessayez."),
    "Could not save the item. Please try again.": ("无法保存物品，请重试。", "無法儲存物品，請重試。", "アイテムを保存できませんでした。もう一度お試しください。", "항목을 저장할 수 없습니다. 다시 시도해 주세요.", "Gegenstand konnte nicht gespeichert werden. Bitte erneut versuchen.", "No se pudo guardar el artículo. Inténtelo de nuevo.", "Não foi possível salvar o item. Tente novamente.", "Impossible d'enregistrer l'article. Réessayez."),
    "Could not update the item. Please try again.": ("无法更新物品，请重试。", "無法更新物品，請重試。", "アイテムを更新できませんでした。もう一度お試しください。", "항목을 업데이트할 수 없습니다. 다시 시도해 주세요.", "Gegenstand konnte nicht aktualisiert werden. Bitte erneut versuchen.", "No se pudo actualizar el artículo. Inténtelo de nuevo.", "Não foi possível atualizar o item. Tente novamente.", "Impossible de mettre à jour l'article. Réessayez."),
    "Currency": ("货币", "貨幣", "通貨", "통화", "Währung", "Moneda", "Moeda", "Devise"),
    "Daily Burn": ("每日摊销", "每日攤銷", "1日あたりの費用", "일일 비용", "Tägliche Kosten", "Coste diario", "Gasto diário", "Coût quotidien"),
    "Daily Cost": ("日均成本", "日均成本", "1日あたりのコスト", "일일 비용", "Kosten pro Tag", "Costo por día", "Custo por dia", "Coût par jour"),
    "%@ less than yesterday": ("比昨天少 %@", "比昨天少 %@", "昨日より %@ 少ない", "어제보다 %@ 적음", "%@ weniger als gestern", "%@ menos que ayer", "%@ menos que ontem", "%@ de moins qu'hier"),
    "Cost Decay": ("成本衰减", "成本衰減", "コスト減衰", "비용 감소", "Kostenverfall", "Decaimiento del costo", "Queda do custo", "Décroissance du coût"),
    "%@ down from Day 1": ("较第 1 天下降 %@", "較第 1 天下降 %@", "1 日目から %@ 低下", "1일차 대비 %@ 감소", "%@ weniger als Tag 1", "%@ menos que el día 1", "%@ menos que o dia 1", "%@ de moins que le jour 1"),
    "Load Sample Gear": ("加载示例物品", "載入範例物品", "サンプルを読み込む", "샘플 불러오기", "Beispiel laden", "Cargar ejemplo", "Carregar exemplo", "Charger un exemple"),
    "Under %@ / day": ("低于 %@ / 天", "低於 %@ / 天", "%@ / 日未満", "%@ / 일 미만", "Unter %@ / Tag", "Menos de %@ / día", "Abaixo de %@ / dia", "Moins de %@ / jour"),
    "Data": ("数据", "資料", "データ", "데이터", "Daten", "Datos", "Dados", "Données"),
    "Day 1 → Today": ("第 1 天 → 今天", "第 1 天 → 今天", "1 日目 → 今日", "1일차 → 오늘", "Tag 1 → Heute", "Día 1 → Hoy", "Dia 1 → Hoje", "Jour 1 → Aujourd'hui"),
    "Days Held": ("持有天数", "持有天數", "保有日数", "보유 일수", "Tage gehalten", "Días de uso", "Dias de posse", "Jours détenus"),
    "Default Currency": ("默认货币", "預設貨幣", "デフォルト通貨", "기본 통화", "Standardwährung", "Moneda predeterminada", "Moeda padrão", "Devise par défaut"),
    "Edit": ("编辑", "編輯", "編集", "편집", "Bearbeiten", "Editar", "Editar", "Modifier"),
    "Export CSV": ("导出 CSV", "匯出 CSV", "CSV エクスポート", "CSV 내보내기", "CSV exportieren", "Exportar CSV", "Exportar CSV", "Exporter CSV"),
    "Export JSON Backup": ("导出 JSON 备份", "匯出 JSON 備份", "JSON バックアップをエクスポート", "JSON 백업 내보내기", "JSON-Sicherung exportieren", "Exportar copia JSON", "Exportar backup JSON", "Exporter la sauvegarde JSON"),
    "Filter": ("筛选", "篩選", "フィルタ", "필터", "Filtern", "Filtrar", "Filtrar", "Filtrer"),
    "Format": ("画幅", "畫幅", "形式", "형식", "Format", "Formato", "Formato", "Format"),
    "Free plan holds 10 active items. Archive one or unlock Pro.": ("免费版可保留 10 件在役物品。请归档一件或解锁 Pro。", "免費版可保留 10 件在役物品。請歸檔一件或解鎖 Pro。", "無料版は 10 件まで。アーカイブするか Pro を解除してください。", "무료 버전은 10개까지입니다. 보관하거나 Pro를 잠금 해제하세요.", "Kostenlos 10 aktive Gegenstände. Archivieren oder Pro freischalten.", "Plan gratuito: 10 artículos activos. Archive uno o desbloquea Pro.", "Plano gratuito: 10 itens ativos. Arquive um ou desbloqueie o Pro.", "Gratuit : 10 articles actifs. Archivez-en un ou débloquez Pro."),
    "Free plan holds 10 active items. Archive one to add more.": ("免费版可保留 10 件在役物品，归档一件后可继续添加。", "免費版可保留 10 件在役物品，歸檔一件後可繼續新增。", "無料版は 10 件まで。追加するには 1 件アーカイブしてください。", "무료 버전은 10개까지입니다. 추가하려면 하나를 보관하세요.", "Kostenlos 10 aktive Gegenstände. Einen archivieren, um weitere hinzuzufügen.", "Plan gratuito: 10 artículos. Archive uno para añadir más.", "Plano gratuito: 10 itens. Arquive um para adicionar mais.", "Gratuit : 10 articles. Archivez-en un pour en ajouter d'autres."),
    "Has Warranty": ("有保修期", "有保固期", "保証あり", "보증 있음", "Mit Garantie", "Con garantía", "Com garantia", "Avec garantie"),
    "Hide purchase price": ("隐藏买入价", "隱藏買入價", "購入価格を非表示", "구매가 숨기기", "Kaufpreis verbergen", "Ocultar precio de compra", "Ocultar preço de compra", "Masquer le prix d'achat"),
    "Insights": ("洞察", "洞察", "インサイト", "인사이트", "Einblicke", "Análisis", "Análises", "Aperçus"),
    "Items": ("物品", "物品", "アイテム", "항목", "Gegenstände", "Artículos", "Itens", "Articles"),
    "Items Active": ("在役件数", "在役件數", "利用中の件数", "사용 중 항목 수", "Aktive Gegenstände", "Artículos activos", "Itens ativos", "Articles actifs"),
    "Items Archived": ("已归档件数", "已歸檔件數", "アーカイブ済み件数", "보관된 항목 수", "Archivierte Gegenstände", "Artículos archivados", "Itens arquivados", "Articles archivés"),
    "Keep the things you love. Watch them cost less every day.": ("珍惜长久之物，看它每天更便宜。", "珍惜長久之物，看它每天更便宜。", "大切なものを、毎日少しずつお得に。", "좋아하는 물건, 매일 더 저렴해지는 모습을 지켜보세요.", "Dinge behalten, die man liebt — jeden Tag ein bisschen günstiger.", "Conserva lo que te gusta y míralo costar menos cada día.", "Guarde o que ama e veja o custo cair a cada dia.", "Gardez ce que vous aimez et voyez son coût baisser chaque jour."),
    "Longown Pro": ("Longown Pro", "Longown Pro", "Longown Pro", "Longown Pro", "Longown Pro", "Longown Pro", "Longown Pro", "Longown Pro"),
    "Mark Retired": ("标记为退役", "標記為退役", "使用終了にする", "사용 종료로 표시", "Als beendet markieren", "Marcar como retirado", "Marcar como aposentado", "Marquer comme retiré"),
    "Mark Sold": ("标记为已售", "標記為已售", "売却済みにする", "판매 완료로 표시", "Als verkauft markieren", "Marcar como vendido", "Marcar como vendido", "Marquer comme vendu"),
    "Milestone": ("里程碑", "里程碑", "マイルストーン", "이정표", "Meilenstein", "Hito", "Marco", "Jalon"),
    "Milestone Journey": ("里程碑之旅", "里程碑之旅", "マイルストーンの歩み", "이정표 여정", "Meilenstein-Reise", "Viaje de hitos", "Jornada de marcos", "Parcours de jalons"),
    "Milestone Wall": ("里程碑墙", "里程碑牆", "マイルストーンウォール", "이정표 벽", "Meilenstein-Wand", "Muro de hitos", "Mural de marcos", "Mur des jalons"),
    "My Long Owners": ("我的长期持有", "我的長期持有", "私の長期保有品", "내 장기 소유물", "Meine Dauerbesitzer", "Mis posesiones duraderas", "Minhas posses duradouras", "Mes possessions durables"),
    "Name": ("名称", "名稱", "名前", "이름", "Name", "Nombre", "Nome", "Nom"),
    "Net Cost": ("净成本", "淨成本", "純コスト", "순비용", "Nettokosten", "Costo neto", "Custo líquido", "Coût net"),
    "New Item": ("新物品", "新物品", "新しいアイテム", "새 항목", "Neuer Gegenstand", "Nuevo artículo", "Novo item", "Nouvel article"),
    "Next: %@ / day": ("下一个：%@ / 天", "下一個：%@ / 天", "次は %@ / 日", "다음: %@ / 일", "Als Nächstes: %@ / Tag", "Siguiente: %@ / día", "Próximo: %@ / dia", "Suivant : %@ / jour"),
    "No active item yet": ("还没有在役物品", "還沒有在役物品", "利用中のアイテムはまだありません", "사용 중인 항목이 없습니다", "Noch keine aktiven Gegenstände", "Aún no hay artículos activos", "Ainda não há itens ativos", "Aucun article actif"),
    "No active items": ("没有在役物品", "沒有在役物品", "利用中のアイテムなし", "사용 중 항목 없음", "Keine aktiven Gegenstände", "Sin artículos activos", "Sem itens ativos", "Aucun article actif"),
    "No items yet. Add the first one.": ("还没有物品，添加第一件吧。", "還沒有物品，新增第一件吧。", "アイテムがありません。最初の1件を追加しましょう。", "항목이 없습니다. 첫 항목을 추가하세요.", "Noch keine Gegenstände. Füge den ersten hinzu.", "Aún no hay artículos. Añade el primero.", "Ainda não há itens. Adicione o primeiro.", "Aucun article. Ajoutez le premier."),
    "No subscription. No ads. No tracking.": ("无订阅、无广告、无追踪。", "無訂閱、無廣告、無追蹤。", "サブスクなし、広告なし、トラッキングなし。", "구독 없이, 광고 없이, 추적 없이.", "Kein Abo. Keine Werbung. Kein Tracking.", "Sin suscripción. Sin anuncios. Sin rastreo.", "Sem assinatura. Sem anúncios. Sem rastreamento.", "Pas d'abonnement. Pas de pub. Pas de suivi."),
    "No warranty date": ("未设置保修期", "未設定保固期", "保証日が未設定", "보증일 미설정", "Kein Garantiedatum", "Sin fecha de garantía", "Sem data de garantia", "Aucune date de garantie"),
    "Note": ("备注", "備註", "メモ", "메모", "Notiz", "Nota", "Nota", "Note"),
    "OK": ("好", "好", "OK", "확인", "OK", "Aceptar", "OK", "OK"),
    "One-time purchase, no subscription": ("一次买断，无订阅", "一次買斷，無訂閱", "一度きりの購入、サブスクなし", "한 번 구매, 구독 없음", "Einmaliger Kauf, kein Abo", "Compra única, sin suscripción", "Compra única, sem assinatura", "Achat unique, pas d'abonnement"),
    "Photo": ("照片", "照片", "写真", "사진", "Foto", "Foto", "Foto", "Photo"),
    "Preview Share Card": ("预览分享卡", "預覽分享卡", "シェアカードをプレビュー", "공유 카드 미리보기", "Share-Karte ansehen", "Vista previa de tarjeta", "Pré-visualizar cartão", "Prévisualiser la carte"),
    "Price": ("价格", "價格", "価格", "가격", "Preis", "Precio", "Preço", "Prix"),
    "Private by default: data stays on device and in your private iCloud container.": ("默认私密：数据只留在设备和你的私有 iCloud 容器中。", "預設私密：資料只留在裝置和你的私密 iCloud 容器中。", "基本は非公開：データは端末とプライベート iCloud にのみ保存されます。", "기본적으로 비공개: 데이터는 기기와 개인 iCloud에만 저장됩니다.", "Standardmäßig privat: Daten bleiben auf Gerät und privater iCloud.", "Privado por defecto: los datos quedan en el dispositivo y tu iCloud privado.", "Privado por padrão: os dados ficam no dispositivo e no seu iCloud privado.", "Privé par défaut : les données restent sur l'appareil et dans votre iCloud privé."),
    "Private iCloud sync across devices": ("跨设备私有 iCloud 同步", "跨裝置私有 iCloud 同步", "デバイス間のプライベート iCloud 同期", "기기 간 개인 iCloud 동기화", "Private iCloud-Synchronisierung zwischen Geräten", "Sincronización privada en iCloud entre dispositivos", "Sincronização privada via iCloud entre dispositivos", "Synchronisation iCloud privée entre appareils"),
    "Pro is already unlocked": ("Pro 已解锁", "Pro 已解鎖", "Pro はすでに解除済み", "Pro가 이미 잠금 해제됨", "Pro ist bereits freigeschaltet", "Pro ya está desbloqueado", "Pro já está desbloqueado", "Pro est déjà débloqué"),
    "Pro unlocked": ("Pro 已解锁", "Pro 已解鎖", "Pro 解除済み", "Pro 잠금 해제됨", "Pro freigeschaltet", "Pro desbloqueado", "Pro desbloqueado", "Pro débloqué"),
    "Progress": ("进度", "進度", "進捗", "진행률", "Fortschritt", "Progreso", "Progresso", "Progression"),
    "Purchase Date": ("购买日期", "購買日期", "購入日", "구매일", "Kaufdatum", "Fecha de compra", "Data de compra", "Date d'achat"),
    "Recovered by Selling": ("出售回收金额", "出售回收金額", "売却での回収額", "판매 회수금", "Durch Verkauf zurückgewonnen", "Recuperado por venta", "Recuperado com venda", "Récupéré par vente"),
    "Restore Purchase": ("恢复购买", "恢復購買", "購入を復元", "구매 복원", "Kauf wiederherstellen", "Restaurar compra", "Restaurar compra", "Restaurer l'achat"),
    "Save": ("保存", "儲存", "保存", "저장", "Speichern", "Guardar", "Salvar", "Enregistrer"),
    "Save Sharing Card": ("保存分享卡", "儲存分享卡", "シェアカードを保存", "공유 카드 저장", "Share-Karte speichern", "Guardar tarjeta", "Salvar cartão", "Enregistrer la carte"),
    "Settings": ("设置", "設定", "設定", "설정", "Einstellungen", "Ajustes", "Ajustes", "Réglages"),
    "Share Card": ("分享卡", "分享卡", "シェアカード", "공유 카드", "Share-Karte", "Tarjeta para compartir", "Cartão de compartilhar", "Carte à partager"),
    "Single Item": ("单品", "單品", "単一アイテム", "단일 항목", "Einzelgegenstand", "Artículo único", "Item único", "Article unique"),
    "Sold Price": ("卖出价", "賣出價", "売却価格", "판매가", "Verkaufspreis", "Precio de venta", "Preço de venda", "Prix de vente"),
    "Starting Rate": ("起始日均", "起始日均", "初期の1日あたり", "시작 일일 비용", "Startkosten pro Tag", "Coste inicial por día", "Custo inicial por dia", "Coût initial par jour"),
    "Template": ("模板", "範本", "テンプレート", "템플릿", "Vorlage", "Plantilla", "Modelo", "Modèle"),
    "Theme": ("主题", "主題", "テーマ", "테마", "Design", "Tema", "Tema", "Thème"),
    "Total Held": ("持有总额", "持有總額", "保有合計", "보유 합계", "Gesamtbesitz", "Total retenido", "Total retido", "Total détenu"),
    "Unable to save": ("无法保存", "無法儲存", "保存できません", "저장할 수 없음", "Speichern nicht möglich", "No se puede guardar", "Não é possível salvar", "Impossible d'enregistrer"),
    "Unlimited active items": ("无限在役物品", "無限在役物品", "利用中アイテム無制限", "사용 중 항목 무제한", "Unbegrenzt aktive Gegenstände", "Artículos activos ilimitados", "Itens ativos ilimitados", "Articles actifs illimités"),
    "Unlock Pro — one-time": ("解锁 Pro — 一次买断", "解鎖 Pro — 一次買斷", "Pro を解除 — 一度きり", "Pro 잠금 해제 — 한 번 구매", "Pro freischalten — einmalig", "Desbloquear Pro — pago único", "Desbloquear Pro — compra única", "Débloquer Pro — achat unique"),
    "Warranty": ("保修", "保固", "保証", "보증", "Garantie", "Garantía", "Garantia", "Garantie"),
    "Warranty Expires": ("保修到期日", "保固到期日", "保証期限", "보증 만료일", "Garantieende", "Vencimiento de garantía", "Vencimento da garantia", "Fin de garantie"),
    "Warranty expired": ("保修已过期", "保固已過期", "保証期限切れ", "보증 만료됨", "Garantie abgelaufen", "Garantía caducada", "Garantia expirada", "Garantie expirée"),
    "active items": ("在役物品", "在役物品", "利用中のアイテム", "사용 중 항목", "aktive Gegenstände", "artículos activos", "itens ativos", "articles actifs"),
    "day": ("天", "天", "日", "일", "Tag", "día", "dia", "jour"),
    "days": ("天", "天", "日", "일", "Tage", "días", "dias", "jours"),
    "item.row.": ("item.row.", "item.row.", "item.row.", "item.row.", "item.row.", "item.row.", "item.row.", "item.row."),
    "per day across %lld items": ("%lld 件物品的日均", "%lld 件物品的日均", "%lld 件の1日あたり", "%lld개 항목의 일일 비용", "%lld Gegenstände pro Tag", "%lld artículos por día", "%lld itens por dia", "%lld articles par jour"),
    "use": ("次", "次", "回", "회", "Nutzung", "uso", "uso", "utilisation"),
    "Private home inventory — generated on device": ("设备上生成的私密资产清单", "裝置上生成的私密資產清單", "端末で生成されたプライベート資産リスト", "기기에서 생성된 개인 자산 목록", "Private Inventarliste — auf dem Gerät erstellt", "Inventario privado generado en el dispositivo", "Inventário privado gerado no dispositivo", "Inventaire privé généré sur l'appareil"),
    "Days held": ("持有天数", "持有天數", "保有日数", "보유 일수", "Tage gehalten", "Días de uso", "Dias de posse", "Jours détenus"),
    "Serial": ("序列号", "序號", "シリアル番号", "시리얼 번호", "Seriennummer", "Número de serie", "Número de série", "Numéro de série"),
}

AR = {
    "Active": "نشط", "Archived": "مؤرشف", "Add Item": "إضافة عنصر",
    "Daily Burn": "التكلفة اليومية", "Total Held": "إجمالي المقتنيات",
    "Items Active": "عناصر نشطة", "Avg Days": "متوسط الأيام",
    "Settings": "الإعدادات", "Insights": "رؤى", "Items": "العناصر",
    "Warranty": "الضمان", "Milestone": "محطة إنجاز", "day": "يوم",
    "days": "أيام", "Save": "حفظ", "Cancel": "إلغاء", "Edit": "تعديل",
    "Export CSV": "تصدير CSV", "Export JSON Backup": "تصدير نسخة JSON",
    "Export PDF Inventory": "تصدير قائمة الأصول PDF", "Longown Pro": "Longown Pro",
    "Buy Once": "شراء لمرة واحدة", "Theme": "المظهر", "Name": "الاسم",
    "Price": "السعر", "Category": "الفئة", "Photo": "الصورة",
    "New Item": "عنصر جديد", "Share Card": "بطاقة المشاركة",
    "Preview Share Card": "معاينة بطاقة المشاركة", "Mark Retired": "تقاعد",
    "Mark Sold": "بيع", "Days Held": "أيام الاحتفاظ", "Net Cost": "صافي التكلفة",
    "Private home inventory — generated on device": "قائمة أصول خاصة — تُنشأ على الجهاز",
    "Serial": "رقم المسلسل",
    "Daily Cost": "التكلفة اليومية", "%@ less than yesterday": "أقل من الأمس بـ %@",
    "Cost Decay": "انخفاض التكلفة", "%@ down from Day 1": "أقل بنسبة %@ من اليوم الأول",
    "Load Sample Gear": "تحميل عينة", "Under %@ / day": "أقل من %@ / يوم",
}


def main():
    keys = set()
    for base in [ROOT / "Packages/LongownUI/Sources", ROOT / "Sources"]:
        for path in base.rglob("*.swift"):
            text = path.read_text()
            keys.update(re.findall(r'String\(localized:\s*"([^"]+)"', text))
            keys.update(re.findall(r'NSLocalizedString\("([^"]+)"', text))
    strings = {}
    for key in sorted(keys):
        values = {"en": {"stringUnit": {"state": "translated", "value": key}}}
        row = T.get(key)
        for i, locale in enumerate(LOCALES[1:]):
            if locale == "ar":
                value = AR.get(key, key)
            else:
                value = row[i] if row else key
            values[locale] = {"stringUnit": {"state": "translated", "value": value}}
        strings[key] = {"localizations": values}
    payload = {"sourceLanguage": "en", "strings": strings, "version": "1"}
    out = ROOT / "Resources/Localizable.xcstrings"
    out.write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n")
    print(f"wrote {len(strings)} keys × {len(LOCALES)} locales")

if __name__ == "__main__":
    main()
