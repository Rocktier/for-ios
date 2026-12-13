import Foundation
import DeeplogCore

/// 项目持久化接口。包内只定义协议与内存实现；
/// SwiftData + CloudKit 的真实实现在 App target 侧（见 Sources/DeeplogApp）。
public protocol ProjectRepository: Sendable {
    func allProjects() async throws -> [Project]
    /// 保存或按 id 覆盖。
    func save(project: Project) async throws
    func activeProjectCount() async throws -> Int
}

/// 投入记录持久化接口。
public protocol SessionRepository: Sendable {
    func allSessions() async throws -> [PracticeSession]
    /// 保存或按 id 覆盖（计时引擎每次 pause/end 都会重写同一条会话）。
    func save(session: PracticeSession) async throws
    /// 删除会话（End sheet 的 Discard：误触会话整条丢弃）。
    func delete(session: PracticeSession) async throws
    /// 最近 days 天的会话（按结束时刻过滤）；nil 返回全部。
    func sessions(since days: Int?) async throws -> [PracticeSession]
}

/// 供测试与预览使用的内存实现。
public actor InMemoryProjectRepository: ProjectRepository {
    private var projects: [UUID: Project] = [:]

    public init() {}

    public func allProjects() -> [Project] {
        projects.values.sorted { $0.sortOrder < $1.sortOrder }
    }

    public func save(project: Project) {
        projects[project.id] = project
    }

    public func activeProjectCount() -> Int {
        projects.values.filter { !$0.isArchived }.count
    }
}

/// 供测试与预览使用的内存实现。
public actor InMemorySessionRepository: SessionRepository {
    private var sessions: [UUID: PracticeSession] = [:]

    public init() {}

    public func allSessions() -> [PracticeSession] {
        sessions.values.sorted { $0.startedAt < $1.startedAt }
    }

    public func save(session: PracticeSession) {
        sessions[session.id] = session
    }

    public func delete(session: PracticeSession) {
        sessions.removeValue(forKey: session.id)
    }

    public func sessions(since days: Int?) -> [PracticeSession] {
        guard let days else { return allSessions() }
        let cutoff = Calendar.current.date(byAdding: .day, value: -days, to: Date())!
        return sessions.values
            .filter { ($0.endedAt ?? $0.startedAt) >= cutoff }
            .sorted { $0.startedAt < $1.startedAt }
    }
}
