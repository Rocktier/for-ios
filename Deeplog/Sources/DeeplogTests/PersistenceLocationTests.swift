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

    // MARK: - 落盘库全开不出来时不许崩在启动路径

    /// 容器必须永远给得出东西：崩在 `DeeplogApp` 的 `@State` 初始化上，
    /// 就是审核自动检查里的 "The app crashed after the initial launch"（2.1）。
    /// 先证明这个 URL 真开不出库（fixture 成立），再断言内存兜底可用。
    func testUnwritableStoreFallsBackToInMemoryInsteadOfCrashing() throws {
        let blocked = URL(fileURLWithPath: "/private/etc/deeplog-unwritable/default.store")
        let schema = Schema([ProjectEntity.self, SessionEntity.self])
        let config = ModelConfiguration(
            schema: schema,
            url: blocked,
            allowsSave: true,
            cloudKitDatabase: .none
        )
        let direct = Result { try ModelContainer(for: schema, configurations: [config]) }
        if case .success = direct {
            throw XCTSkip("fixture 不成立：\(blocked.path) 竟能直接开库，兜底分支没被触发")
        }

        let container = Persistence.makeContainer(
            options: PersistenceOptions(
                forceLegacy: true,
                sharedDirectory: nil,
                legacyURL: blocked,
                cloudKit: .none
            )
        )

        XCTAssertTrue(Persistence.fellBackToInMemory, "开不出落盘库时应记下内存兜底标记")
        let model = AppModel(
            projectRepository: InMemoryProjectRepository(),
            sessionRepository: InMemorySessionRepository()
        )
        XCTAssertTrue(model.isUsingEphemeralStore, "兜底状态必须传到界面模型，界面才能提示退出即丢")
        let context = ModelContext(container)
        context.insert(ProjectEntity(Project(id: UUID(), title: "Piano", sortOrder: 0)))
        try context.save()
        XCTAssertEqual(
            try context.fetch(FetchDescriptor<ProjectEntity>()).count, 1,
            "内存兜底库要真能读写"
        )
        XCTAssertFalse(
            FileManager.default.fileExists(atPath: blocked.path),
            "兜底不该在被拒位置留下文件"
        )

        let healthy = Persistence.makeContainer(
            options: PersistenceOptions(
                inMemory: true,
                forceLegacy: true,
                sharedDirectory: nil,
                legacyURL: legacyURL,
                cloudKit: .none
            )
        )
        _ = ModelContext(healthy)
        XCTAssertFalse(Persistence.fellBackToInMemory, "成功开库后标记要清掉，不能泄漏给下一次启动")
    }
}
