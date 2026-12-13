import XCTest
import SwiftData
@testable import DeeplogApp
import DeeplogCore
import DeeplogData

/// 真实 SQLite store 的迁移回归（替代「只能靠真机看」的那一层）。
///
/// 纯文件操作已经由 `DataTests` 的 `StoreMigrator` 用例覆盖；这里补的是
/// **SwiftData 自己还能不能打开搬完之后的库**——即真正会让用户看到空账本的那一步。
/// 用临时目录而不是 App Group：模拟器无签名构建拿不到 App Group 写权限
/// （CI 日志里的 `Sandbox access to file-write-create denied`），
/// 但「文件搬到哪里」与「库还能不能读」是两件事，后者用临时目录一样成立。
@MainActor
final class StoreMigrationTests: XCTestCase {
    private var root: URL!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory
            .appendingPathComponent("deeplog-store-migration-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        if let root { try? FileManager.default.removeItem(at: root) }
    }

    func testLegacyStoreKeepsRowsAfterMigrating() throws {
        let schema = Schema([ProjectEntity.self, SessionEntity.self])
        let legacy = root.appendingPathComponent("app/default.store")
        let shared = root.appendingPathComponent("group/default.store")
        try FileManager.default.createDirectory(
            at: legacy.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )

        let projectId = UUID()
        let startedAt = Date(timeIntervalSince1970: 1_800_000_000)

        // 1 · 旧位置先写一份真实数据（等价老用户升级前）
        do {
            let config = ModelConfiguration(
                schema: schema,
                url: legacy,
                allowsSave: true,
                cloudKitDatabase: .none
            )
            let container = try ModelContainer(for: schema, configurations: [config])
            let context = ModelContext(container)
            context.insert(ProjectEntity(Project(id: projectId, title: "Piano", sortOrder: 0)))
            context.insert(SessionEntity(
                projectId: projectId,
                startedAt: startedAt,
                endedAt: startedAt.addingTimeInterval(2_700),
                accumulatedSeconds: 2_700,
                focus: "Nocturne bars 1-24"
            ))
            try context.save()
        }

        // 2 · 搬到共享位置
        let outcome = try StoreMigrator.migrateIfNeeded(source: legacy, destination: shared)
        guard case .migrated = outcome else {
            return XCTFail("应当迁移，实际 \(outcome)")
        }

        // 3 · 用同一份 schema 打开新位置，行数与字段都要在
        let config = ModelConfiguration(
            schema: schema,
            url: shared,
            allowsSave: true,
            cloudKitDatabase: .none
        )
        let container = try ModelContainer(for: schema, configurations: [config])
        let context = ModelContext(container)

        let projects = try context.fetch(FetchDescriptor<ProjectEntity>())
        XCTAssertEqual(projects.count, 1, "项目不能少")
        XCTAssertEqual(projects.first?.title, "Piano")

        let sessions = try context.fetch(FetchDescriptor<SessionEntity>())
        XCTAssertEqual(sessions.count, 1, "会话不能少")
        XCTAssertEqual(sessions.first?.accumulatedSeconds, 2_700, "时长要原样")
        XCTAssertEqual(sessions.first?.focus, "Nocturne bars 1-24", "焦点要原样")
    }

    func testMigratedStoreAcceptsNewWrites() throws {
        let schema = Schema([ProjectEntity.self, SessionEntity.self])
        let legacy = root.appendingPathComponent("app/default.store")
        let shared = root.appendingPathComponent("group/default.store")
        try FileManager.default.createDirectory(
            at: legacy.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )

        do {
            let config = ModelConfiguration(schema: schema, url: legacy, allowsSave: true, cloudKitDatabase: .none)
            let container = try ModelContainer(for: schema, configurations: [config])
            let context = ModelContext(container)
            context.insert(ProjectEntity(Project(title: "Piano", sortOrder: 0)))
            try context.save()
        }

        _ = try StoreMigrator.migrateIfNeeded(source: legacy, destination: shared)

        let config = ModelConfiguration(schema: schema, url: shared, allowsSave: true, cloudKitDatabase: .none)
        let container = try ModelContainer(for: schema, configurations: [config])
        let context = ModelContext(container)
        // 迁移后还能写：证明不是「只读打开」或 WAL 缺失导致的假成功
        context.insert(ProjectEntity(Project(title: "Writing", sortOrder: 1)))
        try context.save()

        let projects = try context.fetch(FetchDescriptor<ProjectEntity>())
        XCTAssertEqual(projects.count, 2, "迁移后写入应生效")
    }

    func testSecondLaunchReusesSharedStore() throws {
        let schema = Schema([ProjectEntity.self, SessionEntity.self])
        let legacy = root.appendingPathComponent("app/default.store")
        let shared = root.appendingPathComponent("group/default.store")
        try FileManager.default.createDirectory(
            at: legacy.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )

        do {
            let config = ModelConfiguration(schema: schema, url: legacy, allowsSave: true, cloudKitDatabase: .none)
            let container = try ModelContainer(for: schema, configurations: [config])
            let context = ModelContext(container)
            context.insert(ProjectEntity(Project(title: "Piano", sortOrder: 0)))
            try context.save()
        }

        _ = try StoreMigrator.migrateIfNeeded(source: legacy, destination: shared)

        // 第二次启动：源已经改名，迁移应当是 no-op，且数据仍可读
        let second = try StoreMigrator.migrateIfNeeded(source: legacy, destination: shared)
        XCTAssertEqual(second, .alreadyMigrated, "第二次启动不应重复迁移")

        let config = ModelConfiguration(schema: schema, url: shared, allowsSave: true, cloudKitDatabase: .none)
        let container = try ModelContainer(for: schema, configurations: [config])
        let projects = try ModelContext(container).fetch(FetchDescriptor<ProjectEntity>())
        XCTAssertEqual(projects.count, 1, "第二次启动数据仍在")
    }
}
