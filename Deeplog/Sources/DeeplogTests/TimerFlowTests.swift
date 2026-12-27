import XCTest
@testable import DeeplogApp
import DeeplogCore
import DeeplogData

/// 会话状态机的回归测试。
///
/// 覆盖 1.3 改掉的那条反直觉路径：暂停中必须能直接结束 / 丢弃 / 改焦点，
/// 且结束时把运行段算进来。这些是纯状态判断，不驱动任何 Apple UI，
/// 所以在模拟器上能稳定跑。
@MainActor
final class TimerFlowTests: XCTestCase {
    private func makeModel() async -> (AppModel, InMemoryProjectRepository) {
        let projectRepo = InMemoryProjectRepository()
        let sessionRepo = InMemorySessionRepository()
        let model = AppModel(projectRepository: projectRepo, sessionRepository: sessionRepo)
        return (model, projectRepo)
    }

    private func makeProject(_ repo: InMemoryProjectRepository, title: String = "Piano") async -> Project {
        let project = Project(title: title, sortOrder: 0)
        await repo.save(project: project)
        return project
    }

    func testPausedSessionCanBeEndedDirectly() async throws {
        let (model, projectRepo) = await makeModel()
        let project = await makeProject(projectRepo)
        await model.load()

        await model.startTimer(for: project)
        XCTAssertNotNil(model.runningSession, "开始后应有运行中的会话")

        await model.pauseTimer()
        XCTAssertNil(model.runningSession, "暂停后不再是运行中")
        XCTAssertNotNil(model.openPausedSession, "暂停后仍是未结束会话")
        XCTAssertNotNil(model.activeSession, "activeSession 要同时认运行与暂停")

        await model.endTimer(note: "done")
        XCTAssertNil(model.activeSession, "结束后不该再有未结束会话")
        XCTAssertNil(model.runningSession, "结束后不该再有运行中会话")
        XCTAssertNil(model.openPausedSession, "结束后不该再有打开会话")

        let sessions = model.sessions
        XCTAssertEqual(sessions.count, 1, "结束只落一条会话")
        let ended = try XCTUnwrap(sessions.first)
        XCTAssertNotNil(ended.endedAt, "结束后必须写 endedAt")
        XCTAssertNil(ended.lastResumedAt, "结束后必须清掉运行标记")
        XCTAssertEqual(ended.note, "done", "备注要落盘")
        XCTAssertGreaterThanOrEqual(ended.accumulatedSeconds, 0)
    }

    func testEndWhileRunningFoldsRunningSegment() async throws {
        let (model, projectRepo) = await makeModel()
        let project = await makeProject(projectRepo)
        await model.load()

        await model.startTimer(for: project)
        let started = try XCTUnwrap(model.runningSession)
        XCTAssertNotNil(started.lastResumedAt)

        await model.endTimer(note: nil)

        let ended = try XCTUnwrap(model.sessions.first)
        XCTAssertNotNil(ended.endedAt)
        XCTAssertNil(ended.lastResumedAt, "运行中直接结束也要并入累计段")
        // 结束后 accumulatedSeconds 就是最终时长，不再有运行段可加。
        let finalTotal = TimerEngine.totalSeconds(of: ended, at: Date())
        XCTAssertEqual(finalTotal, ended.accumulatedSeconds, accuracy: 0.001)
    }

    func testFocusCanBeEditedWhilePaused() async throws {
        let (model, projectRepo) = await makeModel()
        let project = await makeProject(projectRepo)
        await model.load()

        await model.startTimer(for: project)
        await model.pauseTimer()

        await model.updateFocus("  Chopin Nocturnes  ")
        let paused = try XCTUnwrap(model.openPausedSession)
        XCTAssertEqual(paused.focus, "Chopin Nocturnes", "暂停态改焦点要落盘并去掉首尾空白")
    }

    func testDiscardWorksWhilePaused() async throws {
        let (model, projectRepo) = await makeModel()
        let project = await makeProject(projectRepo)
        await model.load()

        await model.startTimer(for: project)
        await model.pauseTimer()
        await model.discardRunningSession()

        XCTAssertNil(model.activeSession, "丢弃后不该再有未结束会话")
        XCTAssertTrue(model.sessions.isEmpty, "丢弃 = 整条不写库")
    }

    func testOnlyOneSessionCanRun() async throws {
        let (model, projectRepo) = await makeModel()
        let first = await makeProject(projectRepo, title: "Piano")
        let second = await makeProject(projectRepo, title: "Writing")
        await model.load()

        await model.startTimer(for: first)
        await model.startTimer(for: second)

        let running = model.sessions.filter { $0.lastResumedAt != nil }
        XCTAssertEqual(running.count, 1, "全局同时最多一个运行会话")
        XCTAssertEqual(running.first?.projectId, second.id, "后开始的接管运行位")
    }

    func testStartingAnotherProjectClosesThePausedOne() async throws {
        let (model, projectRepo) = await makeModel()
        let first = await makeProject(projectRepo, title: "Piano")
        let second = await makeProject(projectRepo, title: "Writing")
        await model.load()

        await model.startTimer(for: first)
        await model.pauseTimer()
        await model.startTimer(for: second)

        // 换项目时旧会话按「结束」收尾，不留永远关不掉的孤儿
        let open = model.sessions.filter { $0.endedAt == nil }
        XCTAssertEqual(open.count, 1, "全局同时最多一条未结束会话")
        XCTAssertEqual(open.first?.projectId, second.id, "未结束的是刚起步的那条")

        let pausedFirst = try XCTUnwrap(model.sessions.first { $0.projectId == first.id })
        XCTAssertNotNil(pausedFirst.endedAt, "旧会话被结束，而不是挂起")
        XCTAssertNil(pausedFirst.lastResumedAt, "结束后不再有运行标记")
    }

    func testCountdownFormatsHoursAboveSixtyMinutes() {
        XCTAssertEqual(Format.countdown(45 * 60), "45:00")
        XCTAssertEqual(Format.countdown(60 * 60), "1:00:00")
        XCTAssertEqual(Format.countdown(90 * 60), "1:30:00")
        XCTAssertEqual(Format.countdown(2 * 3600 + 5 * 60 + 9), "2:05:09")
    }

    func testRecentFocusSuggestionsAndEditingFocusNote() async throws {
        let (model, projectRepo) = await makeModel()
        let project = await makeProject(projectRepo)
        await model.load()

        let now = Date()
        let issue = await model.addManualSession(
            project: project,
            start: now.addingTimeInterval(-3600),
            end: now.addingTimeInterval(-1800),
            note: "bar 12 left hand rushes",
            focus: "Chopin Op.9 No.2"
        )
        XCTAssertNil(issue)

        let suggestions = model.recentFocusSuggestions(for: project, limit: 3)
        XCTAssertEqual(suggestions.count, 1)
        XCTAssertEqual(suggestions.first?.title, "Chopin Op.9 No.2")
        XCTAssertEqual(suggestions.first?.lastReflection, "bar 12 left hand rushes")

        let stored = try XCTUnwrap(model.sessions.first)
        let editIssue = await model.editSession(
            stored,
            start: stored.startedAt,
            end: stored.endedAt ?? now,
            focus: "Chopin Op.9 No.2",
            note: "metronome 72 bpm steady",
            updateTextFields: true
        )
        XCTAssertNil(editIssue)
        XCTAssertEqual(model.recentFocusSuggestions(for: project).first?.lastReflection, "metronome 72 bpm steady")
    }
}
