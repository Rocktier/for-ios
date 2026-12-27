import Foundation
import DeeplogCore
import DeeplogData

print("Running DeeplogData tests...")

// MARK: - PlanLimits（免费版裁剪）

do {
    print("[PlanLimits]")
    TestRunner.check(PlanLimits.free.maxActiveProjects == 1, "免费版活跃项目上限 = 1")
    TestRunner.check(PlanLimits.paid.maxActiveProjects == nil, "付费版活跃项目无上限")
    TestRunner.check(PlanLimits.free.heatmapDays == 30, "免费版热力图窗口 = 30 天")
    TestRunner.check(PlanLimits.paid.heatmapDays == nil, "付费版热力图完整")
    TestRunner.check(PlanLimits.free.historyDays == 14, "免费版历史窗口 = 14 天")
    TestRunner.check(PlanLimits.paid.historyDays == nil, "付费版历史完整")
    TestRunner.check(!PlanLimits.free.canCreateProject(existingActive: 1), "免费版已有 1 个项目不可再建")
    TestRunner.check(PlanLimits.free.canCreateProject(existingActive: 0), "免费版 0 个项目可建")
    TestRunner.check(PlanLimits.paid.canCreateProject(existingActive: 5), "付费版任意数量可建")
}

// MARK: - InMemoryProjectRepository

do {
    print("[InMemoryProjectRepository]")
    let repo = InMemoryProjectRepository()
    let p1 = Project(title: "钢琴")
    await repo.save(project: p1)
    let all = await repo.allProjects()
    TestRunner.check(all.count == 1 && all[0].id == p1.id, "保存后可读回 1 个项目")
    let activeAfterCreate = await repo.activeProjectCount()
    TestRunner.check(activeAfterCreate == 1, "活跃项目数 = 1")

    // upsert：同 id 保存覆盖，不追加
    var updated = p1
    updated.title = "Piano"
    await repo.save(project: updated)
    let countAfterUpsert = await repo.allProjects().count
    TestRunner.check(countAfterUpsert == 1, "同 id 保存为覆盖（upsert）")

    // 归档项目不计入活跃数
    let archived = Project(title: "旧目标", isArchived: true)
    await repo.save(project: archived)
    let activeAfterArchive = await repo.activeProjectCount()
    TestRunner.check(activeAfterArchive == 1, "归档项目不计入活跃数")
    let countAfterArchive = await repo.allProjects().count
    TestRunner.check(countAfterArchive == 2, "归档项目仍在列表中")
}

// MARK: - InMemorySessionRepository

do {
    print("[InMemorySessionRepository]")
    let repo = InMemorySessionRepository()
    let pid = UUID()
    let now = Date()
    let s1 = PracticeSession(projectId: pid, startedAt: now, endedAt: now, accumulatedSeconds: 600)
    let s2 = PracticeSession(
        projectId: pid, startedAt: now.addingTimeInterval(-86400 * 30),
        endedAt: now.addingTimeInterval(-86400 * 30), accumulatedSeconds: 1200
    )
    await repo.save(session: s1)
    await repo.save(session: s2)
    let initial = await repo.allSessions()
    TestRunner.check(initial.count == 2, "保存后可读回 2 条会话")

    // upsert：同 id 保存覆盖
    var edited = s1
    edited.accumulatedSeconds = 900
    await repo.save(session: edited)
    let afterUpsert = await repo.allSessions()
    TestRunner.check(afterUpsert.count == 2, "同 id 会话保存为覆盖")
    TestRunner.check(
        afterUpsert.first { $0.id == s1.id }?.accumulatedSeconds == 900,
        "覆盖后累计秒数 = 900"
    )

    // sessions(since:)：按结束时刻过滤最近 N 天
    let recent = await repo.sessions(since: 14)
    TestRunner.check(recent.count == 1 && recent[0].id == s1.id, "最近 14 天只有 1 条会话")
    let all = await repo.sessions(since: nil)
    TestRunner.check(all.count == 2, "since: nil 返回全部会话")
}

// MARK: - CSVExporter

do {
    print("[CSVExporter]")
    let p = Project(title: "写作")
    let t0 = Date(timeIntervalSince1970: 1_000_000)
    let s = PracticeSession(
        projectId: p.id, startedAt: t0, endedAt: t0.addingTimeInterval(3600),
        accumulatedSeconds: 3600, note: "测试,逗号", focus: "第一节, 慢板"
    )
    let csv = CSVExporter.export(sessions: [s], projects: [p], at: t0.addingTimeInterval(3600))
    let lines = csv.split(separator: "\n").map(String.init)
    TestRunner.check(
        lines[0] == "project,startedAt,endedAt,hours,focus,note",
        "CSV 首行为表头（含 focus 列）"
    )
    TestRunner.check(lines[1].contains("写作"), "CSV 行包含项目名")
    TestRunner.check(lines[1].contains("\"测试,逗号\""), "含逗号备注被引号包裹")
    TestRunner.check(lines[1].contains("\"第一节, 慢板\""), "含逗号焦点被引号包裹")
    TestRunner.check(lines[1].contains(",1.00,"), "时长列格式化为两位小数")

    // RFC-4180：引号转义 + 含换行（整串断言，不按 \n 切行）
    let quoted = PracticeSession(
        projectId: p.id, startedAt: t0, endedAt: t0,
        accumulatedSeconds: 60, note: "他说\"加油\"\n然后走了"
    )
    let csv2 = CSVExporter.export(sessions: [quoted], projects: [p], at: t0)
    TestRunner.check(
        csv2.contains("\"他说\"\"加油\"\"\n然后走了\""),
        "引号加倍且含换行备注整体被引号包裹"
    )

    // 运行中会话：endedAt 列为空
    let running = PracticeSession(projectId: p.id, startedAt: t0, accumulatedSeconds: 120)
    let csv3 = CSVExporter.export(sessions: [running], projects: [p], at: t0.addingTimeInterval(120))
    let row3 = csv3.split(separator: "\n").map(String.init)[1]
    TestRunner.check(row3.contains("0.03"), "运行中会话按绝对时间计入时长")
}

// MARK: - 备份编解码与合并（1.4 数据主权）

do {
    print("[Backup]")

    let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    let project = Project(
        id: UUID(), title: "Piano", goal: "Chopin", targetHours: 100,
        accentKey: "sage", sortOrder: 0, isArchived: false, createdAt: t0
    )
    let session = PracticeSession(
        projectId: project.id,
        startedAt: t0,
        endedAt: t0.addingTimeInterval(1_800),
        accumulatedSeconds: 1_800,
        focus: "Nocturne bars 1-24",
        deepMode: true,
        plannedMinutes: 30
    )

    let data = try BackupCodec.encode(
        projects: [project],
        sessions: [session],
        exportedAt: t0
    )
    let json = String(decoding: data, as: UTF8.self)
    TestRunner.check(json.contains("deeplog-backup"), "备份文件带格式名，肉眼可辨")
    TestRunner.check(json.contains("\"version\" : 1"), "备份带版本号")
    TestRunner.check(json.contains("T") && json.contains("Z"), "日期用 ISO 8601，可读且跨时区稳定")

    let decoded = try BackupCodec.decode(data)
    TestRunner.check(decoded.projects.count == 1 && decoded.projects[0].title == "Piano", "项目往返")
    TestRunner.check(decoded.sessions.count == 1, "会话往返")
    TestRunner.check(decoded.sessions[0].focus == "Nocturne bars 1-24", "焦点往返")
    TestRunner.check(decoded.sessions[0].deepMode && decoded.sessions[0].plannedMinutes == 30, "Deep Mode 承诺往返")
    // ISO 8601 编码会截到秒，断言到秒内而不是完全相等
    TestRunner.check(
        abs(decoded.sessions[0].startedAt.timeIntervalSince(t0)) < 1,
        "时间戳精度到秒，不丢日期"
    )

    // 不是备份文件：明确报错，不静默当空备份
    var rejected = false
    do {
        _ = try BackupCodec.decode(Data("just some text".utf8))
    } catch {
        rejected = (error as? BackupError) == .notADeeplogBackup
    }
    TestRunner.check(rejected, "非备份文件报 notADeeplogBackup")

    // 更高版本：拒绝，并说清楚原因
    let future = BackupDocument(
        version: 99, exportedAt: t0, projects: [], sessions: []
    )
    var futureData = Data()
    do {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        futureData = try encoder.encode(future)
    } catch {
        TestRunner.check(false, "构造高版本备份失败: \(error)")
    }
    var versionRejected = false
    do {
        _ = try BackupCodec.decode(futureData)
    } catch let error as BackupError {
        if case .unsupportedVersion(let found, _) = error, found == 99 {
            versionRejected = true
        }
    } catch {}
    TestRunner.check(versionRejected, "更高版本的备份拒绝恢复，不静默丢字段")
}

do {
    print("[BackupMerge]")

    let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    let sharedId = UUID()

    // 本地：同 id 的项目已被用户改名，另有一条会话
    let localProject = Project(id: sharedId, title: "Piano (renamed)", sortOrder: 0, createdAt: t0)
    let localSession = PracticeSession(id: UUID(), projectId: sharedId, startedAt: t0, accumulatedSeconds: 600)

    // 备份：同 id 的旧名字项目 + 一个新项目；一条重复会话 + 一条新会话
    let oldProject = Project(id: sharedId, title: "Piano", sortOrder: 0, createdAt: t0)
    let newProject = Project(id: UUID(), title: "Writing", sortOrder: 1, createdAt: t0)
    let duplicateSession = PracticeSession(id: localSession.id, projectId: sharedId, startedAt: t0, accumulatedSeconds: 600)
    let newSession = PracticeSession(projectId: newProject.id, startedAt: t0.addingTimeInterval(3_600), accumulatedSeconds: 900)

    let document = BackupDocument(
        exportedAt: t0,
        projects: [oldProject, newProject],
        sessions: [duplicateSession, newSession]
    )

    let plan = BackupMerge.plan(
        document: document,
        localProjects: [localProject],
        localSessions: [localSession]
    )
    TestRunner.check(plan.projectsToAdd.map(\.title) == ["Writing"], "只补本地没有的项目")
    TestRunner.check(plan.sessionsToAdd.count == 1, "只补本地没有的会话")
    TestRunner.check(plan.skippedProjects == 1, "同 id 项目跳过，不用备份覆盖本地改名")
    TestRunner.check(plan.skippedSessions == 1, "同 id 会话跳过")
    TestRunner.check(!plan.isEmpty, "有计划内容时 isEmpty = false")

    // 本地为空：全部导入
    let emptyLocal = BackupMerge.plan(document: document, localProjects: [], localSessions: [])
    TestRunner.check(emptyLocal.projectsToAdd.count == 2, "空本地导入全部项目")
    TestRunner.check(emptyLocal.sessionsToAdd.count == 2, "空本地导入全部会话")
    TestRunner.check(
        emptyLocal.sessionsToAdd.map(\.startedAt) == emptyLocal.sessionsToAdd.map(\.startedAt).sorted(),
        "导入顺序按开始时刻稳定排序"
    )

    // 完全重复：没有可做之事
    let noop = BackupMerge.plan(
        document: BackupDocument(exportedAt: t0, projects: [localProject], sessions: [localSession]),
        localProjects: [localProject],
        localSessions: [localSession]
    )
    TestRunner.check(noop.isEmpty, "全重复时计划为空（界面据此提示无新增）")
}

// MARK: - CSV 导入（1.4 迁移）

do {
    print("[CSVImporter·Toggl]")

    var utc = Calendar(identifier: .gregorian)
    utc.timeZone = TimeZone(identifier: "UTC")!

    // Toggl 导出：带引号备注里的逗号，与缺失时长的坏行
    let toggl = """
    Project,Description,Start date,Start time,End date,End time,Duration,Tags
    Piano,"Nocturne, bars 1-24",2026-11-20,19:30:00,2026-11-20,20:15:00,00:45:00,practice
    Writing,Outline,2026-11-21,09:00:00,2026-11-21,09:25:00,00:25:00,
    Piano,Broken row,not-a-date,19:00:00,2026-11-22,20:00:00,01:00:00,
    ,No project,2026-11-22,10:00:00,2026-11-22,10:30:00,00:30:00,
    """
    let togglResult = try CSVImporter.parse(toggl, now: Date(), calendar: utc)
    TestRunner.check(togglResult.rows.count == 2, "Toggl：两行可读")
    TestRunner.check(togglResult.skippedRows == 2, "Toggl：坏日期与缺项目各跳过一行，不静默补零")
    TestRunner.check(togglResult.rows[0].projectTitle == "Piano", "Toggl：项目名")
    TestRunner.check(togglResult.rows[0].durationSeconds == 2_700, "Toggl：00:45:00 = 2700s")
    TestRunner.check(togglResult.rows[0].note == "Nocturne, bars 1-24", "Toggl：引号内的逗号不切列")
    TestRunner.check(
        abs(togglResult.rows[0].startedAt.timeIntervalSince(
            utc.date(from: DateComponents(year: 2026, month: 11, day: 20, hour: 19, minute: 30))!
        )) < 1,
        "Toggl：日期 + 开始时间合成绝对时刻"
    )
}

do {
    print("[CSVImporter·Generic]")

    var utc = Calendar(identifier: .gregorian)
    utc.timeZone = TimeZone(identifier: "UTC")!

    // 通用/iHour：Date, Project, Duration, Note；纯数字按分钟
    let generic = """
    Date,Project,Duration,Note
    2026/11/20,Piano,90,warmup
    2026/11/21,Writing,1:30:00,long form
    2026/11/22,Piano,2026-11-22,
    """
    let result = try CSVImporter.parse(generic, now: Date(), calendar: utc)
    TestRunner.check(result.rows.count == 2, "通用：两行可读")
    TestRunner.check(result.skippedRows == 1, "通用：时长列塞了日期 → 跳过")
    TestRunner.check(result.rows[0].durationSeconds == 5_400, "纯数字按分钟：90 → 5400s")
    TestRunner.check(result.rows[1].durationSeconds == 5_400, "1:30:00 → 5400s")
    TestRunner.check(result.rows[1].note == "long form", "备注读入")

    // 引号里带换行的备注（我们自己的导出就允许）
    let multiline = """
    Date,Project,Duration,Note
    2026-11-20,Piano,30,"first line
    second line"
    """
    let parsedMultiline = try CSVImporter.parse(multiline, now: Date(), calendar: utc)
    TestRunner.check(parsedMultiline.rows.count == 1, "引号内换行不切行")
    TestRunner.check(
        parsedMultiline.rows[0].note == "first line\nsecond line",
        "引号内换行原样保留"
    )

    // 认不出表头：明确报错
    var thrown: CSVImportError?
    do {
        _ = try CSVImporter.parse("a,b,c\n1,2,3", now: Date(), calendar: utc)
    } catch let error as CSVImportError {
        thrown = error
    } catch {}
    TestRunner.check(thrown == .unrecognizedFormat, "陌生表头报 unrecognizedFormat")

    var emptyThrown: CSVImportError?
    do {
        _ = try CSVImporter.parse("", now: Date(), calendar: utc)
    } catch let error as CSVImportError {
        emptyThrown = error
    } catch {}
    TestRunner.check(emptyThrown == .emptyFile, "空文件报 emptyFile")

    // 边界：两段时长按 H:MM；0 与负数视为无效
    TestRunner.check(CSVImporter.parseDuration("1:30") == 5_400, "两段时长按 H:MM")
    TestRunner.check(CSVImporter.parseDuration("0") == nil, "0 分钟无效")
    TestRunner.check(CSVImporter.parseDuration("-5") == nil, "负数无效")
    TestRunner.check(CSVImporter.parseDuration("") == nil, "空时长无效")
}

do {
    print("[CSVImporter·自有导出往返]")

    let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    let project = Project(title: "Piano", sortOrder: 0, createdAt: t0)
    let session = PracticeSession(
        projectId: project.id,
        startedAt: t0,
        endedAt: t0.addingTimeInterval(2_700),
        accumulatedSeconds: 2_700,
        note: "first line\nsecond line",
        focus: "Nocturne, bars 1-24"
    )
    let exported = CSVExporter.export(sessions: [session], projects: [project], at: t0)
    let result = try CSVImporter.parse(exported, now: t0, calendar: .current)
    TestRunner.check(result.skippedRows == 0, "自己导出的文件没有坏行")
    TestRunner.check(result.rows.count == 1, "自己导出的文件能导回")
    TestRunner.check(result.rows[0].projectTitle == "Piano", "往返保住项目名")
    TestRunner.check(
        TestRunner.almostEqual(result.rows[0].durationSeconds, 2_700, accuracy: 1),
        "hours 列按小时读，往返时长一致"
    )
    TestRunner.check(result.rows[0].note == "first line\nsecond line", "往返保住含换行的备注")
}

// MARK: - Store 迁移（App Group 前置）

do {
    print("[StoreMigrator]")

    let fm = FileManager.default
    let root = fm.temporaryDirectory.appendingPathComponent("deeplog-migrator-\(UUID().uuidString)")
    try? fm.createDirectory(at: root, withIntermediateDirectories: true)
    defer { try? fm.removeItem(at: root) }

    let appDir = root.appendingPathComponent("app")
    let groupDir = root.appendingPathComponent("group")
    try? fm.createDirectory(at: appDir, withIntermediateDirectories: true)

    let source = appDir.appendingPathComponent("default.store")
    let destination = groupDir.appendingPathComponent("default.store")

    // 新装：没有源库
    let fresh = try StoreMigrator.migrateIfNeeded(source: source, destination: destination)
    TestRunner.check(fresh == .nothingToMigrate, "新装用户没有旧库：nothingToMigrate")
    TestRunner.check(!fm.fileExists(atPath: destination.path), "不该凭空创建目标库")

    // 真库：主文件 + WAL + SHM
    try Data("main-db".utf8).write(to: source)
    try Data("wal-log".utf8).write(to: URL(fileURLWithPath: source.path + "-wal"))
    try Data("shm".utf8).write(to: URL(fileURLWithPath: source.path + "-shm"))

    let outcome = try StoreMigrator.migrateIfNeeded(
        source: source,
        destination: destination,
        now: Date(timeIntervalSince1970: 1_800_000_000)
    )
    guard case .migrated(let backupURL) = outcome else {
        TestRunner.check(false, "有旧库时应迁移，实际 \(outcome)")
        throw NSError(domain: "test", code: 1)
    }
    TestRunner.check(true, "有旧库时迁移成功")
    let mainBytes = String(decoding: try Data(contentsOf: destination), as: UTF8.self)
    let walBytes = String(decoding: try Data(contentsOf: URL(fileURLWithPath: destination.path + "-wal")), as: UTF8.self)
    TestRunner.check(mainBytes == "main-db", "主库字节一致")
    TestRunner.check(walBytes == "wal-log", "WAL 一起搬走（少了它就丢最近几条记录）")
    TestRunner.check(
        fm.fileExists(atPath: destination.path + "-shm"),
        "SHM 一起搬走"
    )
    TestRunner.check(!fm.fileExists(atPath: source.path), "源库已改名，不再占用原位")
    TestRunner.check(backupURL != nil && fm.fileExists(atPath: backupURL!.path), "旧库改名保留，可人工回滚")
    TestRunner.check(
        backupURL!.lastPathComponent.contains(".pre-migration-"),
        "备份名带时间戳，重名不覆盖"
    )

    // 幂等：再跑一次
    let again = try StoreMigrator.migrateIfNeeded(source: source, destination: destination)
    let afterBytes = String(decoding: try Data(contentsOf: destination), as: UTF8.self)
    TestRunner.check(again == .alreadyMigrated, "重复迁移是幂等的")
    TestRunner.check(afterBytes == "main-db", "重复运行不改目标库内容")

    // 只有主文件、无旁路文件：不生成空 sidecar
    let appDir2 = root.appendingPathComponent("app2")
    let groupDir2 = root.appendingPathComponent("group2")
    try? fm.createDirectory(at: appDir2, withIntermediateDirectories: true)
    let source2 = appDir2.appendingPathComponent("default.store")
    let destination2 = groupDir2.appendingPathComponent("default.store")
    try Data("only-main".utf8).write(to: source2)
    _ = try StoreMigrator.migrateIfNeeded(source: source2, destination: destination2)
    TestRunner.check(
        !fm.fileExists(atPath: destination2.path + "-wal"),
        "没有旧 WAL 就不该造一个空 WAL"
    )

    // 写不进去时：源库保持原样，目标目录不留半成品
    let appDir3 = root.appendingPathComponent("app3")
    let groupDir3 = root.appendingPathComponent("group3")
    try? fm.createDirectory(at: appDir3, withIntermediateDirectories: true)
    try? fm.createDirectory(at: groupDir3, withIntermediateDirectories: true)
    try? fm.setAttributes([.posixPermissions: 0o500], ofItemAtPath: groupDir3.path)
    let source3 = appDir3.appendingPathComponent("default.store")
    let destination3 = groupDir3.appendingPathComponent("default.store")
    try Data("keep-me".utf8).write(to: source3)

    var failed = false
    do {
        _ = try StoreMigrator.migrateIfNeeded(source: source3, destination: destination3)
    } catch is StoreMigrationError {
        failed = true
    } catch {
        failed = true
    }
    try? fm.setAttributes([.posixPermissions: 0o700], ofItemAtPath: groupDir3.path)
    let keptBytes = String(decoding: try Data(contentsOf: source3), as: UTF8.self)
    TestRunner.check(failed, "目标不可写时报错，而不是静默成功")
    TestRunner.check(keptBytes == "keep-me", "迁移失败时源库原样保留")
    TestRunner.check(
        !fm.fileExists(atPath: destination3.path),
        "迁移失败时目标位置没有半成品库"
    )
}

// MARK: - WidgetSnapshot.build（AppModel 与 AppIntents 共享状态机一致性）

do {
    print("[WidgetSnapshot.build]")
    var utc = Calendar(identifier: .gregorian)
    utc.timeZone = TimeZone(secondsFromGMT: 0)!
    let now = utc.date(from: DateComponents(year: 2026, month: 5, day: 20, hour: 15, minute: 0))!
    let p1 = Project(title: "Piano", targetHours: 100, sortOrder: 0)
    let p2 = Project(title: "Writing", targetHours: 50, sortOrder: 1)

    // 1. Start：运行中会话自动置顶当前项目且 isRunning = true，并实时计入今日时长
    let running = PracticeSession(
        projectId: p2.id,
        startedAt: now.addingTimeInterval(-1800),
        accumulatedSeconds: 0,
        lastResumedAt: now.addingTimeInterval(-1800)
    )
    let snapRunning = WidgetSnapshot.build(
        projects: [p1, p2],
        sessions: [running],
        preferredProjectId: p1.id,
        calendar: utc,
        now: now
    )
    TestRunner.check(snapRunning?.projectTitle == "Writing", "运行中会话所属项目优先于 preferredProject")
    TestRunner.check(snapRunning?.isRunning == true, "Start 后 isRunning = true")
    TestRunner.check(TestRunner.almostEqual(snapRunning?.todayHours ?? 0, 0.5), "运行中段实时计入今日小时")

    // 2. Pause：isRunning = false，但暂停会话所属项目仍为当前项目
    var paused = running
    TimerEngine.pause(&paused, at: now)
    let snapPaused = WidgetSnapshot.build(
        projects: [p1, p2],
        sessions: [paused],
        preferredProjectId: p1.id,
        calendar: utc,
        now: now
    )
    TestRunner.check(snapPaused?.projectTitle == "Writing", "Pause 后仍展示该未结束项目")
    TestRunner.check(snapPaused?.isRunning == false, "Pause 后 isRunning = false")

    // 3. Finish：endedAt 落盘后进入 recent 与年轮快照
    var ended = paused
    TimerEngine.end(&ended, at: now)
    let snapFinished = WidgetSnapshot.build(
        projects: [p1, p2],
        sessions: [ended],
        calendar: utc,
        now: now
    )
    TestRunner.check(snapFinished?.isRunning == false, "Finish 后 isRunning = false")
    TestRunner.check(snapFinished?.recent?.count == 1, "Finish 后写入 recent")
    TestRunner.check(snapFinished?.annualYear == 2026, "快照带当年年轮年份")
    TestRunner.check(snapFinished?.annualActiveDays == 1, "Finish 后年轮活跃天数 = 1")
    TestRunner.check(TestRunner.almostEqual(snapFinished?.annualHours ?? 0, 0.5), "Finish 后年轮小时数 = 0.5")

    // 4. 切换项目后（旧会话结束，新会话开始）：快照立即切到新项目且仅一条运行
    let switched = PracticeSession(
        projectId: p1.id,
        startedAt: now,
        accumulatedSeconds: 0,
        lastResumedAt: now
    )
    let snapSwitched = WidgetSnapshot.build(
        projects: [p1, p2],
        sessions: [ended, switched],
        calendar: utc,
        now: now.addingTimeInterval(600)
    )
    TestRunner.check(snapSwitched?.projectTitle == "Piano", "切项目后快照立即切至新项目")
    TestRunner.check(snapSwitched?.isRunning == true, "切项目后 isRunning = true")
}

TestRunner.finish()
