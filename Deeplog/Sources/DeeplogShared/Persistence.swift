import Foundation
import SwiftData
import DeeplogCore
import DeeplogData

// SwiftData 实体与 Core 领域 struct 之间的映射层。
// CloudKit 同步的硬性要求：所有属性必须有默认值或为可选，
// 且不能使用 @Attribute(.unique)（唯一性由业务层保证）。

@Model
final class ProjectEntity {
    var id: UUID = UUID()
    var title: String = ""
    var goal: String?
    var targetHours: Double?
    var accentKey: String = "sage"
    var sortOrder: Int = 0
    var isArchived: Bool = false
    var createdAt: Date = Date()
    /// 2.1 新增，optional → 轻量迁移；老记录为 nil。
    var updatedAt: Date?

    init(
        id: UUID = UUID(),
        title: String,
        goal: String? = nil,
        targetHours: Double? = nil,
        accentKey: String = "sage",
        sortOrder: Int = 0,
        isArchived: Bool = false,
        createdAt: Date = Date(),
        updatedAt: Date? = nil
    ) {
        self.id = id
        self.title = title
        self.goal = goal
        self.targetHours = targetHours
        self.accentKey = accentKey
        self.sortOrder = sortOrder
        self.isArchived = isArchived
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    convenience init(_ model: Project) {
        self.init(
            id: model.id,
            title: model.title,
            goal: model.goal,
            targetHours: model.targetHours,
            accentKey: model.accentKey,
            sortOrder: model.sortOrder,
            isArchived: model.isArchived,
            createdAt: model.createdAt,
            updatedAt: model.updatedAt
        )
    }

    func toModel() -> Project {
        Project(
            id: id,
            title: title,
            goal: goal,
            targetHours: targetHours,
            accentKey: accentKey,
            sortOrder: sortOrder,
            isArchived: isArchived,
            createdAt: createdAt,
            updatedAt: updatedAt
        )
    }

    /// 覆盖可变字段（id / createdAt 不可变）。
    func apply(_ p: Project) {
        title = p.title
        goal = p.goal
        targetHours = p.targetHours
        accentKey = p.accentKey
        sortOrder = p.sortOrder
        isArchived = p.isArchived
        updatedAt = p.updatedAt
    }
}

@Model
final class SessionEntity {
    var id: UUID = UUID()
    var projectId: UUID = UUID()
    var startedAt: Date = Date()
    var endedAt: Date?
    var accumulatedSeconds: TimeInterval = 0
    var lastResumedAt: Date?
    var note: String?
    var focus: String?
    var deepMode: Bool = false
    var plannedMinutes: Int?
    /// 本次会话首次离开 App 的时刻（1.2 新增，optional → 轻量迁移；老记录为 nil）。
    var leftAppAt: Date?
    var createdAt: Date = Date()
    /// 2.1 新增，optional → 轻量迁移；老记录为 nil。
    var updatedAt: Date?

    init(
        id: UUID = UUID(),
        projectId: UUID,
        startedAt: Date = Date(),
        endedAt: Date? = nil,
        accumulatedSeconds: TimeInterval = 0,
        lastResumedAt: Date? = nil,
        note: String? = nil,
        focus: String? = nil,
        deepMode: Bool = false,
        plannedMinutes: Int? = nil,
        leftAppAt: Date? = nil,
        createdAt: Date = Date(),
        updatedAt: Date? = nil
    ) {
        self.id = id
        self.projectId = projectId
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.accumulatedSeconds = accumulatedSeconds
        self.lastResumedAt = lastResumedAt
        self.note = note
        self.focus = focus
        self.deepMode = deepMode
        self.plannedMinutes = plannedMinutes
        self.leftAppAt = leftAppAt
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    convenience init(_ model: PracticeSession) {
        self.init(
            id: model.id,
            projectId: model.projectId,
            startedAt: model.startedAt,
            endedAt: model.endedAt,
            accumulatedSeconds: model.accumulatedSeconds,
            lastResumedAt: model.lastResumedAt,
            note: model.note,
            focus: model.focus,
            deepMode: model.deepMode,
            plannedMinutes: model.plannedMinutes,
            leftAppAt: model.leftAppAt,
            createdAt: model.createdAt,
            updatedAt: model.updatedAt
        )
    }

    func toModel() -> PracticeSession {
        PracticeSession(
            id: id,
            projectId: projectId,
            startedAt: startedAt,
            endedAt: endedAt,
            accumulatedSeconds: accumulatedSeconds,
            lastResumedAt: lastResumedAt,
            note: note,
            focus: focus,
            deepMode: deepMode,
            plannedMinutes: plannedMinutes,
            leftAppAt: leftAppAt,
            createdAt: createdAt,
            updatedAt: updatedAt
        )
    }

    /// 覆盖可变字段（id / projectId / createdAt 不可变）。
    func apply(_ s: PracticeSession) {
        startedAt = s.startedAt
        endedAt = s.endedAt
        accumulatedSeconds = s.accumulatedSeconds
        lastResumedAt = s.lastResumedAt
        note = s.note
        focus = s.focus
        deepMode = s.deepMode
        plannedMinutes = s.plannedMinutes
        leftAppAt = s.leftAppAt
        updatedAt = s.updatedAt
    }
}

// MARK: - Repository（SwiftData 实现）

/// App target 侧的 SwiftData 持久化实现，落实 DeeplogData 定义的仓库协议。
/// 单用户数据量级下直接全量读取（数年记录 ≈ 数千行），窗口裁剪在内存完成。
@ModelActor
actor SwiftDataRepository {
    // MARK: ProjectRepository

    func allProjects() throws -> [Project] {
        let descriptor = FetchDescriptor<ProjectEntity>(
            sortBy: [SortDescriptor(\.sortOrder), SortDescriptor(\.createdAt)]
        )
        return try modelContext.fetch(descriptor).map { $0.toModel() }
    }

    func save(project: Project) throws {
        let id = project.id
        var descriptor = FetchDescriptor<ProjectEntity>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        if let existing = try modelContext.fetch(descriptor).first {
            existing.apply(project)
        } else {
            modelContext.insert(ProjectEntity(project))
        }
        try modelContext.save()
    }

    func activeProjectCount() throws -> Int {
        let descriptor = FetchDescriptor<ProjectEntity>(
            predicate: #Predicate { $0.isArchived == false }
        )
        return try modelContext.fetchCount(descriptor)
    }

    // MARK: SessionRepository

    func allSessions() throws -> [PracticeSession] {
        let descriptor = FetchDescriptor<SessionEntity>(
            sortBy: [SortDescriptor(\.startedAt, order: .reverse)]
        )
        return try modelContext.fetch(descriptor).map { $0.toModel() }
    }

    func save(session: PracticeSession) throws {
        let id = session.id
        var descriptor = FetchDescriptor<SessionEntity>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        if let existing = try modelContext.fetch(descriptor).first {
            existing.apply(session)
        } else {
            modelContext.insert(SessionEntity(session))
        }
        try modelContext.save()
    }

    func delete(session: PracticeSession) throws {
        let id = session.id
        var descriptor = FetchDescriptor<SessionEntity>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        if let existing = try modelContext.fetch(descriptor).first {
            modelContext.delete(existing)
            try modelContext.save()
        }
    }

    func sessions(since days: Int?) throws -> [PracticeSession] {
        let all = try allSessions()
        guard let days else { return all }
        let cutoff = Calendar.current.date(byAdding: .day, value: -days, to: Date())!
        return all.filter { ($0.endedAt ?? $0.startedAt) >= cutoff }
    }
}

extension SwiftDataRepository: ProjectRepository, SessionRepository {}

// MARK: - Container

/// store 位置决策的输入。
///
/// 抽成可注入的值类型，是为了让 `-legacyStore` 回滚分支能在 CI 里跑断言：
/// 单元测试进程的启动参数由 XCTest 决定，测试里没法真的往自己身上加 `-legacyStore`。
/// 生产路径仍从 `ProcessInfo` 读，行为与 1.3 完全一致。
struct PersistenceOptions {
    var inMemory = false
    /// 强制用 1.2 及更早版本的旧库位置（真机回滚与 A/B）。
    var forceLegacy = false
    /// App Group 共享目录；模拟器 / 未签名构建里通常为 nil。
    var sharedDirectory: URL?
    var legacyURL: URL = Persistence.legacyStoreURL
    var cloudKit: ModelConfiguration.CloudKitDatabase = .automatic

    static func fromProcess(
        arguments: [String] = ProcessInfo.processInfo.arguments,
        inMemory: Bool = false,
        sharedDirectory: URL? = Persistence.sharedStoreDirectory,
        legacyURL: URL = Persistence.legacyStoreURL,
        cloudKit: ModelConfiguration.CloudKitDatabase = .automatic
    ) -> PersistenceOptions {
        PersistenceOptions(
            inMemory: inMemory,
            forceLegacy: arguments.contains("-legacyStore"),
            sharedDirectory: sharedDirectory,
            legacyURL: legacyURL,
            cloudKit: cloudKit
        )
    }
}

/// store 最终落在哪。纯值、不带 IO，便于断言「这次启动该不该迁库」。
enum StoreLocation: Equatable {
    /// 共享位置。`destination` 既是迁移目标也是打开位置。
    case shared(destination: URL)
    /// 旧位置（回滚、无 App Group、内存模式）。
    case legacy
}

enum Persistence {
    /// 与 widget 扩展共享的 App Group。store 放这里，扩展进程才能读写同一份记录
    /// （交互式 Widget / ControlWidget 的前置）。
    static let appGroupID = "group.com.rocktier.deeplog"
    static let storeFileName = "default.store"

    /// 本次启动的容器是不是兜底内存库（true = 记录不会落盘）。
    ///
    /// `nonisolated(unsafe)` 只为一个 Bool：它在容器创建时写一次（App 结构体初始化，
    /// 单线程），之后只读。Swift 6 严格并发下普通 `static var` 会直接编译失败。
    nonisolated(unsafe) static private(set) var fellBackToInMemory = false

    /// 共享目录；模拟器/未配置时会返回 nil（此时退回 App 自己的容器）。
    static var sharedStoreDirectory: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID)
    }

    /// 1.2 及更早版本的 store 位置（SwiftData 默认：Application Support/default.store）。
    static var legacyStoreURL: URL {
        URL.applicationSupportDirectory.appending(path: storeFileName)
    }

    /// 位置策略：`-legacyStore` > 有 App Group 就用共享位置 > 旧位置。
    /// 只做判断，不碰文件系统。
    static func location(for options: PersistenceOptions) -> StoreLocation {
        guard !options.inMemory, !options.forceLegacy,
              let directory = options.sharedDirectory
        else { return .legacy }
        return .shared(destination: directory.appending(path: storeFileName))
    }

    /// 创建 ModelContainer。
    ///
    /// 位置策略（改之前先读 `docs/plans/2026-12-04-app-group-store-migration.md`）：
    /// 1. `-legacyStore` 启动参数 → 强制用旧位置（真机回滚与 A/B 用），**不触发迁移**。
    /// 2. 有 App Group → 先把旧库迁过去（幂等、失败不动源），再以共享位置打开。
    /// 3. 迁移失败 / 没有 App Group → 退回旧位置，**绝不用空库顶替**。
    /// 4. 两个位置都开不出来 → 兜底内存库（见 `fellBackToInMemory`），不在启动路径崩。
    ///
    /// CloudKit 优先自动；无 entitlement / 未登录时降级本地，保持原有行为。
    static func makeContainer(inMemory: Bool = false) -> ModelContainer {
        makeContainer(options: .fromProcess(inMemory: inMemory))
    }

    static func makeContainer(options: PersistenceOptions) -> ModelContainer {
        let schema = Schema([ProjectEntity.self, SessionEntity.self])
        fellBackToInMemory = false

        switch location(for: options) {
        case let .shared(destination):
            do {
                _ = try StoreMigrator.migrateIfNeeded(
                    source: options.legacyURL,
                    destination: destination
                )
            } catch {
                // 迁移失败就别碰共享位置：继续用旧库，用户下次启动还能再试
                return openBestEffort(options: options, schema: schema)
            }
            do {
                return try build(
                    options: options,
                    schema: schema,
                    cloudKit: options.cloudKit,
                    groupContainer: .identifier(appGroupID)
                )
            } catch {
                do {
                    return try build(
                        options: options,
                        schema: schema,
                        cloudKit: .none,
                        groupContainer: .identifier(appGroupID)
                    )
                } catch {
                    // 共享库打不开（少见）：退回旧位置，避免 App 直接起不来
                    return openBestEffort(options: options, schema: schema)
                }
            }

        case .legacy:
            return openBestEffort(options: options, schema: schema)
        }
    }

    private static func build(
        options: PersistenceOptions,
        schema: Schema,
        cloudKit: ModelConfiguration.CloudKitDatabase,
        groupContainer: ModelConfiguration.GroupContainer?
    ) throws -> ModelContainer {
        let config: ModelConfiguration
        if options.inMemory {
            config = ModelConfiguration(
                schema: schema,
                isStoredInMemoryOnly: true,
                cloudKitDatabase: cloudKit
            )
        } else if let groupContainer {
            config = ModelConfiguration(
                schema: schema,
                groupContainer: groupContainer,
                cloudKitDatabase: cloudKit
            )
        } else {
            // 显式给 url：SwiftData 的默认位置就是 Application Support/default.store，
            // 写出来才能让测试用临时目录验「回滚分支没动共享位置」。
            config = ModelConfiguration(
                schema: schema,
                url: options.legacyURL,
                allowsSave: true,
                cloudKitDatabase: cloudKit
            )
        }
        return try ModelContainer(for: schema, configurations: [config])
    }

    /// 旧位置打开：先按 options 的 CloudKit 配置，不行再降级本地，都不行走内存库兜底。
    private static func openBestEffort(
        options: PersistenceOptions,
        schema: Schema
    ) -> ModelContainer {
        do {
            return try build(
                options: options,
                schema: schema,
                cloudKit: options.cloudKit,
                groupContainer: nil
            )
        } catch {
            do {
                return try build(
                    options: options,
                    schema: schema,
                    cloudKit: .none,
                    groupContainer: nil
                )
            } catch {
                return openEmergencyInMemory(schema: schema, lastError: error)
            }
        }
    }

    /// 最后的兜底：开一个不落盘的内存库，让 App 至少能启动。
    ///
    /// 为什么不能再 `fatalError`：容器在 `DeeplogApp` 的 `@State` 里创建，崩在启动路径上
    /// 就是 Apple 自动检查里的 "The app crashed after the initial launch"（2.1），
    /// 整份提交直接被拒；而内存库只是这一次不落盘，下次启动仍会重试真实位置。
    private static func openEmergencyInMemory(
        schema: Schema,
        lastError: any Error
    ) -> ModelContainer {
        var options = PersistenceOptions()
        options.inMemory = true
        do {
            let container = try build(
                options: options,
                schema: schema,
                cloudKit: .none,
                groupContainer: nil
            )
            fellBackToInMemory = true
            return container
        } catch {
            fatalError("Failed to create ModelContainer: \(error) (after \(lastError))")
        }
    }
}
