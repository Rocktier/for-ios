import XCTest
import SwiftData
@testable import DeeplogApp
import DeeplogCore
import DeeplogData

/// store 位置决策与 `-legacyStore` 回滚分支。
///
/// 为什么补这一组：1.3 把 store 从 App 自己容器搬进 App Group，`-legacyStore`
/// 是唯一退路，但此前只靠「读代码觉得对」。单元测试进程的启动参数由 XCTest 决定，
/// 测试里没法真往自己身上加 `-legacyStore`，所以把决策抽成 `PersistenceOptions`
/// 注入；共享目录用临时目录代替（模拟器无签名构建拿不到 App Group 写权限，
/// 而这里要验的是「该不该迁库」，不是沙箱权限）。
@MainActor
final class PersistenceLocationTests: XCTestCase {
    private var root: URL!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory
            .appendingPathComponent("deeplog-persistence-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        if let root { try? FileManager.default.removeItem(at: root) }
    }

    private var legacyURL: URL { root.appendingPathComponent("app/default.store") }
    private var sharedDirectory: URL { root.appendingPathComponent("group", isDirectory: true) }

    // MARK: - 决策层

    func testLegacyStoreFlagIsDetectedFromArguments() {
        XCTAssertTrue(
            PersistenceOptions.fromProcess(arguments: ["DeeplogApp", "-legacyStore"]).forceLegacy
        )
        XCTAssertFalse(
            PersistenceOptions.fromProcess(arguments: ["DeeplogApp"]).forceLegacy,
            "没有开关时不该走回滚分支"
        )
    }

    func testForceLegacyBeatsSharedDirectory() {
        // 共享目录明明在，但带了回滚开关 → 必须走旧库
        let options = PersistenceOptions(
            forceLegacy: true,
            sharedDirectory: sharedDirectory,
            legacyURL: legacyURL
        )
        XCTAssertEqual(Persistence.location(for: options), .legacy)
    }

    func testSharedDirectoryWinsWhenNotForced() {
        let options = PersistenceOptions(
            sharedDirectory: sharedDirectory,
            legacyURL: legacyURL
        )
        XCTAssertEqual(
            Persistence.location(for: options),
            .shared(destination: sharedDirectory.appendingPathComponent(Persistence.storeFileName))
        )
    }

    func testNoAppGroupFallsBackToLegacy() {
        let options = PersistenceOptions(sharedDirectory: nil, legacyURL: legacyURL)
        XCTAssertEqual(Persistence.location(for: options), .legacy)
    }

    func testInMemoryNeverUsesSharedDirectory() {
        let options = PersistenceOptions(
            inMemory: true,
            sharedDirectory: sharedDirectory,
            legacyURL: legacyURL
        )
        XCTAssertEqual(Persistence.location(for: options), .legacy)
    }

    // MARK: - 真开库（回滚分支不许迁库）

    func testForceLegacyOpensOldStoreWithoutMigrating() throws {
        try seedLegacyStore()
        let destination = sharedDirectory.appendingPathComponent(Persistence.storeFileName)

        let options = PersistenceOptions(
            forceLegacy: true,
            sharedDirectory: sharedDirectory,
            legacyURL: legacyURL,
            cloudKit: .none
        )
        let container = Persistence.makeContainer(options: options)
        let sessions = try ModelContext(container).fetch(FetchDescriptor<SessionEntity>())

        XCTAssertEqual(sessions.count, 1, "回滚分支必须读到旧库里的记录")
        XCTAssertEqual(sessions.first?.accumulatedSeconds, 2_700, "时长要原样")
        XCTAssertFalse(
            FileManager.default.fileExists(atPath: destination.path),
            "强制旧库时不该在共享位置建库"
        )
        XCTAssertTrue(
            FileManager.default.fileExists(atPath: legacyURL.path),
            "旧库不能被搬走（回滚后用户可能还要切回去）"
        )
    }

    private func seedLegacyStore() throws {
        try FileManager.default.createDirectory(
            at: legacyURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let schema = Schema([ProjectEntity.self, SessionEntity.self])
        let config = ModelConfiguration(
            schema: schema,
            url: legacyURL,
            allowsSave: true,
            cloudKitDatabase: .none
        )
        let container = try ModelContainer(for: schema, configurations: [config])
        let context = ModelContext(container)
        let projectId = UUID()
        context.insert(ProjectEntity(Project(id: projectId, title: "Piano", sortOrder: 0)))
        context.insert(
            SessionEntity(
                projectId: projectId,
                endedAt: Date(),
                accumulatedSeconds: 2_700
            )
        )
        try context.save()
    }
}
