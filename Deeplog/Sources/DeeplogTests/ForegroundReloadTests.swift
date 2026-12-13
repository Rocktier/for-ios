import XCTest
@testable import DeeplogApp
import DeeplogCore
import DeeplogData

/// 「另一个进程写了库，App 回前台要看得见」。
///
/// Card 3 把「原地开练」做成了 Widget / 控制中心里的 `Button(intent:)`——intent 在
/// **扩展进程**里直接对同一个 App Group store 落一条会话，完全绕过 `AppModel`。
/// App 挂起期间内存里的 `sessions` 不会自己更新，于是最典型的失败就是：
/// 桌面点了 Start，切回 App 界面还在原地，用户以为没生效，再点一次就有了两条。
///
/// 这里用一个共享的 repository 实例扮演「同一个 store」：先绕过 `AppModel` 写入，
/// 再走一次 `handleForeground()`，断言内存里出现了那条会话。
@MainActor
final class ForegroundReloadTests: XCTestCase {

    func testForegroundPicksUpSessionWrittenOutsideTheModel() async throws {
        let projectRepo = InMemoryProjectRepository()
        let sessionRepo = InMemorySessionRepository()
        let model = AppModel(projectRepository: projectRepo, sessionRepository: sessionRepo)

        let project = Project(title: "Piano", sortOrder: 0)
        await projectRepo.save(project: project)
        await model.load()
        XCTAssertNil(model.runningSession, "空库加载后不该有运行中的会话")

        // 「扩展进程」直接写库：不经过 AppModel，模型这边毫不知情
        let startedAt = Date().addingTimeInterval(-90)
        let running = PracticeSession(
            projectId: project.id,
            startedAt: startedAt,
            accumulatedSeconds: 0,
            lastResumedAt: startedAt
        )
        await sessionRepo.save(session: running)
        XCTAssertNil(model.runningSession, "还没回前台，内存里不该凭空出现会话")

        await model.handleForeground()

        XCTAssertEqual(
            model.runningSession?.id, running.id,
            "回前台必须重读库；否则桌面/控制中心开的会话在 App 里根本不存在"
        )
    }

    /// 反过来的方向也要成立：App 里结束的会话，回前台不能又被旧的库状态覆盖回去。
    /// （intent 只写库，不通知 App；重读是唯一的事实来源。）
    func testForegroundKeepsFinishedSessionFinished() async throws {
        let projectRepo = InMemoryProjectRepository()
        let sessionRepo = InMemorySessionRepository()
        let model = AppModel(projectRepository: projectRepo, sessionRepository: sessionRepo)

        let project = Project(title: "Piano", sortOrder: 0)
        await projectRepo.save(project: project)
        await model.load()

        await model.startTimer(for: project)
        await model.endTimer(note: "done")
        XCTAssertNil(model.runningSession)

        await model.handleForeground()

        XCTAssertNil(model.runningSession, "回前台重读后不该把已结束的会话又当成运行中")
        XCTAssertEqual(model.sessions.count, 1, "只有那一条，重读不该重复计数")
    }
}
