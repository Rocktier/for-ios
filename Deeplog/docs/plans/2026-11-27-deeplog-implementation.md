# Deeplog MVP Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** 从 0 构建 Deeplog iOS App 的第一版可上架 MVP：SwiftPM 模块化工程 + 精准计时引擎 + 3 Tab 界面 + 热力图洞察 + Widget + 买断/试用付费墙 + iCloud 同步 + CSV 导出 + Onboarding。

**Architecture:** 采用 SwiftPM 本地包 + 单 App Target。`DeeplogCore`（纯 Swift，计时引擎与聚合逻辑的唯一真相源，App 与 Widget 共享）→ `DeeplogData`（SwiftData/CloudKit/CSV/Repository）→ `DeeplogUI`（共享组件与设计 Token）→ `DeeplogApp`（UI 编排）+ `DeeplogWidget`（WidgetKit extension）。轻量 MVVM + `@Observable`，依赖通过 `.environment` 注入。

**Tech Stack:** Swift 6, SwiftUI, SwiftData, CloudKit, WidgetKit, StoreKit 2, Swift Charts, XCTest, XCUITest, GitHub Actions (macOS runner), XcodeGen 2.46 (生成本地 .xcodeproj)。

**环境约束（重要）**：本机仅 Command Line Tools + Swift 6.1.2 + XcodeGen，**无完整 Xcode / iOS SDK**，因此：
- ✅ 可执行：写 Swift 源码、用 `swift test` 跑 `DeeplogCore` 纯 Swift 单元测试、用 `xcodegen generate` 生成工程文件、写 CI 配置
- ❌ 不可执行：编译 iOS App target、跑模拟器、XCUITest、真实 StoreKit/CloudKit 验证
- 这些需在用户装有完整 Xcode 的机器上或 CI macOS runner 完成

---

## 实施约定（所有 Task 通用）

- 工作目录：`/Users/danglei/Documents/vibe coding/iOS/Deeplog`
- 仓库：`https://github.com/Rocktier/deeplog`（已建，空）
- 每个 Task 结束提交一次：`git commit -m "<type>: <描述>"`（type: feat/test/chore/refactor/docs）
- TDD 节奏：写失败测试 → 跑确认失败 → 最小实现 → 跑确认通过 → commit
- Swift API Design Guidelines；纯 Swift 模块不 import UIKit/SwiftUI
- 每 Task 完成更新 `progress.md`，决策更新 `findings.md`

---

### Task 1: 初始化仓库、工程骨架与 SwiftPM 包结构

**Files:**
- Create: `.gitignore`
- Create: `Package.swift`
- Create: `project.yml`（XcodeGen 配置）
- Create: `Packages/DeeplogCore/Package.swift`
- Create: `Packages/DeeplogData/Package.swift`
- Create: `Packages/DeeplogUI/Package.swift`
- Create: `Sources/DeeplogApp/DeeplogApp.swift`
- Create: `README.md`

**Step 1: git 初始化并关联远程**

```bash
cd "/Users/danglei/Documents/vibe coding/iOS/Deeplog"
git init
git remote add origin https://github.com/Rocktier/deeplog
```

Expected: `.git/` 创建；`git remote -v` 显示 origin。

**Step 2: 写 .gitignore**

```gitignore
# Xcode
build/
DerivedData/
*.xcuserstate
xcuserdata/
*.xccheckout
*.moved-aside
.DS_Store

# SwiftPM
.build/
.swiftpm/

# CI / signing
*.mobileprovision
*.p12
*.cer
fastlane/report.xml
```

**Step 3: 写根 Package.swift（workspace 级，声明本地包依赖）**

```swift
// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DeeplogWorkspace",
    products: [],
    targets: [],
    dependencies: [
        .package(path: "Packages/DeeplogCore"),
        .package(path: "Packages/DeeplogData"),
        .package(path: "Packages/DeeplogUI"),
    ]
)
```

**Step 4: 写三个子包 Package.swift**

`Packages/DeeplogCore/Package.swift`:
```swift
// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DeeplogCore",
    products: [.library(name: "DeeplogCore", targets: ["DeeplogCore"])],
    targets: [
        .target(name: "DeeplogCore"),
        .testTarget(name: "DeeplogCoreTests", dependencies: ["DeeplogCore"]),
    ]
)
```

`Packages/DeeplogData/Package.swift`:
```swift
// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DeeplogData",
    products: [.library(name: "DeeplogData", targets: ["DeeplogData"])],
    dependencies: [.package(path: "../DeeplogCore")],
    targets: [
        .target(name: "DeeplogData", dependencies: [.product(name: "DeeplogCore", package: "DeeplogCore")]),
        .testTarget(name: "DeeplogDataTests", dependencies: ["DeeplogData"]),
    ]
)
```

`Packages/DeeplogUI/Package.swift`:
```swift
// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DeeplogUI",
    platforms: [.iOS(.v17)],
    products: [.library(name: "DeeplogUI", targets: ["DeeplogUI"])],
    dependencies: [.package(path: "../DeeplogCore")],
    targets: [
        .target(name: "DeeplogUI", dependencies: [.product(name: "DeeplogCore", package: "DeeplogCore")]),
    ]
)
```

**Step 5: 写 XcodeGen project.yml（生成可编译的 iOS App + Widget target）**

```yaml
name: Deeplog
options:
  bundleIdPrefix: com.rocktier
  deploymentTarget:
    iOS: "17.0"
packages:
  DeeplogCore:
    path: Packages/DeeplogCore
  DeeplogData:
    path: Packages/DeeplogData
  DeeplogUI:
    path: Packages/DeeplogUI
targets:
  DeeplogApp:
    type: application
    platform: iOS
    sources:
      - path: Sources/DeeplogApp
    dependencies:
      - package: DeeplogCore
      - package: DeeplogData
      - package: DeeplogUI
    info:
      path: Sources/DeeplogApp/Info.plist
      properties:
        CFBundleDisplayName: Deeplog
        UILaunchScreen: {}
        UIApplicationSceneManifest:
          UIApplicationSupportsMultipleScenes: false
    settings:
      configs:
        Debug:
          CODE_SIGN_STYLE: Automatic
          DEVELOPMENT_TEAM: ""   # 用户填自己的 Team ID
        Release:
          CODE_SIGN_STYLE: Automatic
          DEVELOPMENT_TEAM: ""
  DeeplogWidget:
    type: app_extension
    platform: iOS
    sources:
      - path: Sources/DeeplogWidget
    dependencies:
      - package: DeeplogCore
      - package: DeeplogData
    info:
      path: Sources/DeeplogWidget/Info.plist
      properties:
        CFBundleDisplayName: Deeplog Widget
    settings:
      configs:
        Debug:
          CODE_SIGN_STYLE: Automatic
          DEVELOPMENT_TEAM: ""
        Release:
          CODE_SIGN_STYLE: Automatic
          DEVELOPMENT_TEAM: ""
```

**Step 6: 写 App 入口占位与 Widget 占位**

`Sources/DeeplogApp/DeeplogApp.swift`:
```swift
import SwiftUI

@main
struct DeeplogApp: App {
    var body: some Scene {
        WindowGroup {
            Text("Deeplog")
        }
    }
}
```

`Sources/DeeplogWidget/DeeplogWidget.swift`:
```swift
import WidgetKit
import SwiftUI

struct DeeplogWidget: Widget {
    let kind: String = "DeeplogWidget"
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider()) { entry in
            Text("Deeplog")
        }
        .configurationDisplayName("Deeplog")
        .description("Your long-term progress at a glance.")
    }
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> SimpleEntry { SimpleEntry(date: Date()) }
    func getSnapshot(in context: Context, completion: @escaping (SimpleEntry) -> Void) { completion(SimpleEntry(date: Date())) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<SimpleEntry>) -> Void) {
        completion(Timeline(entries: [SimpleEntry(date: Date())], policy: .atEnd))
    }
}

struct SimpleEntry: TimelineEntry { let date: Date }
```

**Step 7: 验证纯 Swift 包可解析、生成 Xcode 工程**

```bash
cd "/Users/danglei/Documents/vibe coding/iOS/Deeplog"
swift package describe --package-path Packages/DeeplogCore
xcodegen generate --spec project.yml
```

Expected: `swift package describe` 输出 DeeplogCore 信息；`xcodegen generate` 输出 `Deeplog.xcodeproj` 创建成功。

**Step 8: Commit**

```bash
git add -A && git commit -m "chore: init repo, SwiftPM packages and XcodeGen project"
```

---

### Task 2: DeeplogCore — 领域模型（Project / PracticeSession）

**Files:**
- Create: `Packages/DeeplogCore/Sources/DeeplogCore/Models.swift`
- Test: `Packages/DeeplogCore/Tests/DeeplogCoreTests/ModelsTests.swift`

**Step 1: 写失败测试**

```swift
import XCTest
@testable import DeeplogCore

final class ModelsTests: XCTestCase {
    func testProjectOptionalTargetSupportsCumulativeMode() {
        let p = Project(id: UUID(), title: "写作", targetHours: nil,
                        accentKey: "sage", sortOrder: 0, isArchived: false, createdAt: Date())
        XCTAssertNil(p.targetHours, "纯累计模式的目标小时数应为 nil")
    }

    func testSessionCodableRoundTrip() throws {
        let s = PracticeSession(id: UUID(), projectId: UUID(), startedAt: Date(),
                                endedAt: nil, accumulatedSeconds: 3600,
                                lastResumedAt: Date(), note: "测试", createdAt: Date())
        let data = try JSONEncoder().encode(s)
        let decoded = try JSONDecoder().decode(PracticeSession.self, from: data)
        XCTAssertEqual(decoded.id, s.id)
        XCTAssertEqual(decoded.accumulatedSeconds, 3600)
    }
}
```

**Step 2: 跑测试确认失败**

```bash
cd "/Users/danglei/Documents/vibe coding/iOS/Deeplog"
swift test --package-path Packages/DeeplogCore
```
Expected: 编译失败，"cannot find type 'Project' in scope"。

**Step 3: 写最小实现**

```swift
import Foundation

public struct Project: Identifiable, Codable, Sendable, Equatable {
    public let id: UUID
    public var title: String
    public var targetHours: Double?
    public var accentKey: String
    public var sortOrder: Int
    public var isArchived: Bool
    public let createdAt: Date

    public init(id: UUID = UUID(), title: String, targetHours: Double? = nil,
                accentKey: String = "sage", sortOrder: Int = 0,
                isArchived: Bool = false, createdAt: Date = Date()) {
        self.id = id; self.title = title; self.targetHours = targetHours
        self.accentKey = accentKey; self.sortOrder = sortOrder
        self.isArchived = isArchived; self.createdAt = createdAt
    }
}

public struct PracticeSession: Identifiable, Codable, Sendable, Equatable {
    public let id: UUID
    public let projectId: UUID
    public var startedAt: Date
    public var endedAt: Date?
    public var accumulatedSeconds: TimeInterval
    public var lastResumedAt: Date?
    public var note: String?
    public let createdAt: Date

    public init(id: UUID = UUID(), projectId: UUID, startedAt: Date = Date(),
                endedAt: Date? = nil, accumulatedSeconds: TimeInterval = 0,
                lastResumedAt: Date? = nil, note: String? = nil, createdAt: Date = Date()) {
        self.id = id; self.projectId = projectId; self.startedAt = startedAt
        self.endedAt = endedAt; self.accumulatedSeconds = accumulatedSeconds
        self.lastResumedAt = lastResumedAt; self.note = note; self.createdAt = createdAt
    }
}
```

**Step 4: 跑测试确认通过**

```bash
swift test --package-path Packages/DeeplogCore
```
Expected: 2 tests passed。

**Step 5: Commit**

```bash
git add -A && git commit -m "feat(core): add Project and PracticeSession domain models"
```

---

### Task 3: DeeplogCore — 计时引擎 TimerEngine

**Files:**
- Create: `Packages/DeeplogCore/Sources/DeeplogCore/TimerEngine.swift`
- Test: `Packages/DeeplogCore/Tests/DeeplogCoreTests/TimerEngineTests.swift`

**Step 1: 写失败测试（覆盖后台恢复、暂停、负时长钳制）**

```swift
import XCTest
@testable import DeeplogCore

final class TimerEngineTests: XCTestCase {
    func testTotalSecondsWhileRunning() {
        let t0 = Date(timeIntervalSince1970: 1_000_000)
        let now = t0.addingTimeInterval(90)
        var s = PracticeSession(projectId: UUID(), startedAt: t0,
                                accumulatedSeconds: 600, lastResumedAt: t0)
        XCTAssertEqual(TimerEngine.totalSeconds(of: s, at: now), 690, accuracy: 0.001)
    }

    func testPauseCommitsElapsedAndClearsResume() {
        let t0 = Date(timeIntervalSince1970: 1_000_000)
        var s = PracticeSession(projectId: UUID(), startedAt: t0,
                                accumulatedSeconds: 600, lastResumedAt: t0)
        TimerEngine.pause(&s, at: t0.addingTimeInterval(30))
        XCTAssertEqual(s.accumulatedSeconds, 630, accuracy: 0.001)
        XCTAssertNil(s.lastResumedAt)
    }

    func testClockMovedBackClampsToZero() {
        let t0 = Date(timeIntervalSince1970: 1_000_000)
        let earlier = t0.addingTimeInterval(-100)
        var s = PracticeSession(projectId: UUID(), startedAt: t0,
                                accumulatedSeconds: 600, lastResumedAt: t0)
        XCTAssertEqual(TimerEngine.totalSeconds(of: s, at: earlier), 600, accuracy: 0.001)
    }

    func testStartThenEndProducesCorrectTotal() {
        let t0 = Date(timeIntervalSince1970: 1_000_000)
        var s = PracticeSession(projectId: UUID(), startedAt: t0)
        TimerEngine.start(&s, at: t0)
        TimerEngine.end(&s, at: t0.addingTimeInterval(120))
        XCTAssertEqual(TimerEngine.totalSeconds(of: s, at: t0.addingTimeInterval(120)), 120, accuracy: 0.001)
        XCTAssertNotNil(s.endedAt)
        XCTAssertNil(s.lastResumedAt)
    }
}
```

**Step 2: 跑测试确认失败**

```bash
swift test --package-path Packages/DeeplogCore --filter TimerEngineTests
```
Expected: 编译失败，"cannot find 'TimerEngine' in scope"。

**Step 3: 写最小实现**

```swift
import Foundation

public enum TimerEngine {
    /// 会话在给定时刻的总秒数。不依赖前台累加，后台/杀进程/跨时区均按绝对时间还原。
    public static func totalSeconds(of session: PracticeSession, at now: Date) -> TimeInterval {
        let running = session.lastResumedAt.map { now.timeIntervalSince($0) } ?? 0
        return session.accumulatedSeconds + max(0, running)
    }

    /// 开始（或恢复）计时。
    public static func start(_ session: inout PracticeSession, at now: Date) {
        session.lastResumedAt = now
    }

    /// 暂停：把当前运行段并入累计，清除运行标记。
    public static func pause(_ session: inout PracticeSession, at now: Date) {
        if let resumed = session.lastResumedAt {
            session.accumulatedSeconds += max(0, now.timeIntervalSince(resumed))
            session.lastResumedAt = nil
        }
    }

    /// 结束：同暂停，并标记结束时刻。
    public static func end(_ session: inout PracticeSession, at now: Date) {
        pause(&session, at: now)
        session.endedAt = now
    }

    /// App 回前台时的恢复扫描：返回所有仍在运行会话的当前总秒数。
    public static func restoreTotals(of sessions: [PracticeSession], at now: Date) -> [UUID: TimeInterval] {
        Dictionary(uniqueKeysWithValues: sessions.map { ($0.id, totalSeconds(of: $0, at: now)) })
    }
}
```

**Step 4: 跑测试确认通过**

```bash
swift test --package-path Packages/DeeplogCore --filter TimerEngineTests
```
Expected: 4 tests passed。

**Step 5: Commit**

```bash
git add -A && git commit -m "feat(core): add absolute-timestamp TimerEngine"
```

---

### Task 4: DeeplogCore — 聚合逻辑 Aggregation

**Files:**
- Create: `Packages/DeeplogCore/Sources/DeeplogCore/Aggregation.swift`
- Test: `Packages/DeeplogCore/Tests/DeeplogCoreTests/AggregationTests.swift`

**Step 1: 写失败测试**

```swift
import XCTest
@testable import DeeplogCore

final class AggregationTests: XCTestCase {
    private let cal = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(secondsFromGMT: 0)!
        return c
    }()

    func testTotalHoursSumsAllSessions() {
        let pid = UUID()
        let now = Date()
        let sessions = [
            PracticeSession(projectId: pid, accumulatedSeconds: 3600, endedAt: now),
            PracticeSession(projectId: pid, accumulatedSeconds: 1800, endedAt: now),
        ]
        XCTAssertEqual(Aggregation.totalHours(of: pid, in: sessions, at: now), 1.5, accuracy: 0.001)
    }

    func testHeatmapGroupsByEndDate() {
        let now = Date()
        let d1 = Calendar(identifier: .gregorian).date(byAdding: .day, value: -1, to: now)!
        let sessions = [
            PracticeSession(projectId: UUID(), accumulatedSeconds: 3600, endedAt: now),
            PracticeSession(projectId: UUID(), accumulatedSeconds: 7200, endedAt: d1),
        ]
        let heat = Aggregation.heatmap(sessions: sessions, days: 7, calendar: cal, now: now)
        XCTAssertEqual(heat.count, 7)
        XCTAssertEqual(heat.values.reduce(0, +), 10800, accuracy: 0.001)
    }

    func testDistributionSumsToTotal() {
        let now = Date()
        let a = UUID(), b = UUID()
        let sessions = [
            PracticeSession(projectId: a, accumulatedSeconds: 3600, endedAt: now),
            PracticeSession(projectId: b, accumulatedSeconds: 3600, endedAt: now),
        ]
        let dist = Aggregation.distribution(sessions: sessions, at: now)
        XCTAssertEqual(dist[a], 0.5, accuracy: 0.001)
        XCTAssertEqual(dist[b], 0.5, accuracy: 0.001)
    }
}
```

**Step 2: 跑测试确认失败**

```bash
swift test --package-path Packages/DeeplogCore --filter AggregationTests
```
Expected: 编译失败，"cannot find 'Aggregation' in scope"。

**Step 3: 写最小实现**

```swift
import Foundation

public enum Aggregation {
    /// 某项目累计小时数（所有会话，含正在运行）。
    public static func totalHours(of projectId: UUID, in sessions: [PracticeSession], at now: Date) -> Double {
        sessions.filter { $0.projectId == projectId }
            .reduce(0) { $0 + TimerEngine.totalSeconds(of: $1, at: now) } / 3600
    }

    /// 区间小时数（按会话结束时刻落在区间内判定）。
    public static func hours(from start: Date, to end: Date, in sessions: [PracticeSession], at now: Date) -> Double {
        sessions.filter { s in
            guard let e = s.endedAt else { return false }
            return e >= start && e < end
        }.reduce(0) { $0 + TimerEngine.totalSeconds(of: $1, at: now) } / 3600
    }

    /// 最近 days 天的每日秒数热力图，key 为当天零点。
    public static func heatmap(sessions: [PracticeSession], days: Int, calendar: Calendar, now: Date) -> [Date: TimeInterval] {
        let today = calendar.startOfDay(for: now)
        var result: [Date: TimeInterval] = [:]
        for d in 0..<days {
            let day = calendar.date(byAdding: .day, value: -d, to: today)!
            result[day] = 0
        }
        for s in sessions {
            guard let e = s.endedAt else { continue }
            let day = calendar.startOfDay(for: e)
            if result[day] != nil {
                result[day, default: 0] += TimerEngine.totalSeconds(of: s, at: now)
            }
        }
        return result
    }

    /// 各项目时间占比（0...1）。
    public static func distribution(sessions: [PracticeSession], at now: Date) -> [UUID: Double] {
        let totals = sessions.reduce(into: [UUID: TimeInterval]()) { acc, s in
            acc[s.projectId, default: 0] += TimerEngine.totalSeconds(of: s, at: now)
        }
        let sum = totals.values.reduce(0, +)
        guard sum > 0 else { return [:] }
        return totals.mapValues { $0 / sum }
    }
}
```

**Step 4: 跑测试确认通过**

```bash
swift test --package-path Packages/DeeplogCore --filter AggregationTests
```
Expected: 3 tests passed。

**Step 5: Commit**

```bash
git add -A && git commit -m "feat(core): add aggregation (total/hours/heatmap/distribution)"
```

---

### Task 5: DeeplogData — SwiftData 持久化 + Repository + 免费版裁剪

**Files:**
- Create: `Packages/DeeplogData/Sources/DeeplogData/Repository.swift`
- Create: `Packages/DeeplogData/Sources/DeeplogData/Limits.swift`
- Test: `Packages/DeeplogData/Tests/DeeplogDataTests/LimitsTests.swift`

**Step 1: 写失败测试（免费版裁剪）**

```swift
import XCTest
@testable import DeeplogData

final class LimitsTests: XCTestCase {
    func testFreePlanAllowsOnlyOneActiveProject() {
        XCTAssertEqual(PlanLimits.free.maxActiveProjects, 1)
        XCTAssertNil(PlanLimits.paid.maxActiveProjects)
    }

    func testFreeHeatmapWindowIs30Days() {
        XCTAssertEqual(PlanLimits.free.heatmapDays, 30)
        XCTAssertNil(PlanLimits.paid.heatmapDays)
    }

    func testCanCreateSecondProjectGate() {
        XCTAssertFalse(PlanLimits.free.canCreateProject(existingActive: 1))
        XCTAssertTrue(PlanLimits.free.canCreateProject(existingActive: 0))
    }
}
```

**Step 2: 跑测试确认失败**

```bash
swift test --package-path Packages/DeeplogData --filter LimitsTests
```
Expected: 编译失败，"cannot find 'PlanLimits' in scope"。

**Step 3: 写最小实现**

```swift
import Foundation

public struct PlanLimits: Sendable {
    public let maxActiveProjects: Int?     // nil = 无限
    public let heatmapDays: Int?           // nil = 完整
    public let historyDays: Int?

    public func canCreateProject(existingActive: Int) -> Bool {
        guard let max = maxActiveProjects else { return true }
        return existingActive < max
    }

    public static let free = PlanLimits(maxActiveProjects: 1, heatmapDays: 30, historyDays: 14)
    public static let paid = PlanLimits(maxActiveProjects: nil, heatmapDays: nil, historyDays: nil)
}
```

**Step 4: 写 Repository 协议（SwiftData 实现放 App target 侧，包内只定义接口与内存实现供测试）**

```swift
import Foundation
import DeeplogCore

public protocol ProjectRepository: Sendable {
    func allProjects() async throws -> [Project]
    func save(project: Project) async throws
    func activeProjectCount() async throws -> Int
}

public protocol SessionRepository: Sendable {
    func allSessions() async throws -> [PracticeSession]
    func save(session: PracticeSession) async throws
    func sessions(since days: Int?) async throws -> [PracticeSession]
}

public actor InMemoryProjectRepository: ProjectRepository {
    private var projects: [Project] = []
    public init() {}
    public func allProjects() async -> [Project] { projects }
    public func save(project: Project) async { projects.append(project) }
    public func activeProjectCount() async -> Int { projects.filter { !$0.isArchived }.count }
}

public actor InMemorySessionRepository: SessionRepository {
    private var sessions: [PracticeSession] = []
    public init() {}
    public func allSessions() async -> [PracticeSession] { sessions }
    public func save(session: PracticeSession) async { sessions.append(session) }
    public func sessions(since days: Int?) async -> [PracticeSession] {
        guard let d = days else { return sessions }
        let cutoff = Calendar.current.date(byAdding: .day, value: -d, to: Date())!
        return sessions.filter { ($0.endedAt ?? Date()) >= cutoff }
    }
}
```

**Step 5: 跑测试确认通过**

```bash
swift test --package-path Packages/DeeplogData --filter LimitsTests
```
Expected: 3 tests passed。

**Step 6: Commit**

```bash
git add -A && git commit -m "feat(data): add plan limits, repository protocols and in-memory impls"
```

---

### Task 6: DeeplogData — CSV 导出

**Files:**
- Create: `Packages/DeeplogData/Sources/DeeplogData/CSVExporter.swift`
- Test: `Packages/DeeplogData/Tests/DeeplogDataTests/CSVExporterTests.swift`

**Step 1: 写失败测试**

```swift
import XCTest
import DeeplogCore
@testable import DeeplogData

final class CSVExporterTests: XCTestCase {
    func testCSVHasHeaderAndRow() {
        let p = Project(id: UUID(), title: "写作")
        let s = PracticeSession(projectId: p.id, accumulatedSeconds: 3600, endedAt: Date(), note: "测试,逗号")
        let csv = CSVExporter.export(sessions: [s], projects: [p], at: Date())
        XCTAssertTrue(csv.hasPrefix("project,startedAt,endedAt,hours,note"))
        XCTAssertTrue(csv.contains("写作"))
        XCTAssertTrue(csv.contains("\"测试,逗号\""), "含逗号备注需被引号包裹")
    }
}
```

**Step 2: 跑测试确认失败**

```bash
swift test --package-path Packages/DeeplogData --filter CSVExporterTests
```
Expected: 编译失败。

**Step 3: 写最小实现**

```swift
import Foundation
import DeeplogCore

public enum CSVExporter {
    public static func export(sessions: [PracticeSession], projects: [Project], at now: Date) -> String {
        let names = Dictionary(uniqueKeysWithValues: projects.map { ($0.id, $0.title) })
        var lines = ["project,startedAt,endedAt,hours,note"]
        let iso = ISO8601DateFormatter()
        for s in sessions {
            let hours = TimerEngine.totalSeconds(of: s, at: now) / 3600
            let name = escape(names[s.projectId] ?? "")
            let note = escape(s.note ?? "")
            lines.append("\(name),\(iso.string(from: s.startedAt)),\(s.endedAt.map { iso.string(from: $0) } ?? ""),\(String(format: "%.2f", hours)),\(note)")
        }
        return lines.joined(separator: "\n")
    }

    private static func escape(_ value: String) -> String {
        if value.contains(",") || value.contains("\"") || value.contains("\n") {
            return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return value
    }
}
```

**Step 4: 跑测试确认通过**

```bash
swift test --package-path Packages/DeeplogData --filter CSVExporterTests
```
Expected: 1 test passed。

**Step 5: Commit**

```bash
git add -A && git commit -m "feat(data): add CSV exporter with RFC-4180 escaping"
```

---

### Task 7: DeeplogUI — 设计 Token 与共享组件（ProgressRing / Heatmap）

**Files:**
- Create: `Packages/DeeplogUI/Sources/DeeplogUI/DesignTokens.swift`
- Create: `Packages/DeeplogUI/Sources/DeeplogUI/ProgressRing.swift`
- Create: `Packages/DeeplogUI/Sources/DeeplogUI/HeatmapView.swift`

> 说明：UI 组件无法在本机编译验证（无 iOS SDK）。本 Task 产出源码，需在用户 Xcode 环境编译。测试以代码审查 + 后续真机为准。

**Step 1: Design Tokens（两套克制配色 + 可切换）**

```swift
import SwiftUI

public enum Palette: String, CaseIterable, Sendable {
    case glacier   // 方案 A：深炭黑 + 冰蓝
    case sage      // 方案 B：暖米白 + 鼠尾草绿

    public var background: Color {
        switch self {
        case .glacier: return Color(white: 0.08)
        case .sage:    return Color(red: 0.96, green: 0.95, blue: 0.92)
        }
    }
    public var accent: Color {
        switch self {
        case .glacier: return Color(red: 0.62, green: 0.83, blue: 0.95)
        case .sage:    return Color(red: 0.55, green: 0.68, blue: 0.55)
        }
    }
    public var foreground: Color {
        switch self {
        case .glacier: return .white
        case .sage:    return Color(white: 0.15)
        }
    }
}
```

**Step 2: ProgressRing（SwiftUI 自绘，目标可选）**

```swift
import SwiftUI
import DeeplogCore

public struct ProgressRing: View {
    let hours: Double
    let targetHours: Double?
    let accent: Color

    public init(hours: Double, targetHours: Double?, accent: Color) {
        self.hours = hours; self.targetHours = targetHours; self.accent = accent
    }

    private var progress: Double {
        guard let t = targetHours, t > 0 else { return 1 } // 纯累计模式显示满环
        return min(1, hours / t)
    }

    public var body: some View {
        ZStack {
            Circle().stroke(accent.opacity(0.2), lineWidth: 14)
            Circle().trim(from: 0, to: progress)
                .stroke(accent, style: StrokeStyle(lineWidth: 14, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeInOut, value: progress)
            VStack {
                Text(String(format: "%.1f", hours)).font(.system(size: 34, weight: .semibold))
                Text(targetHours == nil ? "hours total" : "of \(Int(targetHours!)) h")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("累计 \(String(format: "%.1f", hours)) 小时")
    }
}
```

**Step 3: HeatmapView（类 GitHub 贡献图）**

```swift
import SwiftUI
import DeeplogCore

public struct HeatmapView: View {
    let data: [Date: TimeInterval]
    let accent: Color
    let days: Int

    public init(data: [Date: TimeInterval], accent: Color, days: Int = 30) {
        self.data = data; self.accent = accent; self.days = days
    }

    private func intensity(_ seconds: TimeInterval) -> Double {
        min(1, seconds / 3600) // 1 小时为满格
    }

    public var body: some View {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let ordered = (0..<days).reversed().compactMap { cal.date(byAdding: .day, value: -$0, to: today) }
        HStack(alignment: .bottom, spacing: 3) {
            ForEach(ordered, id: \.self) { day in
                RoundedRectangle(cornerRadius: 2)
                    .fill(accent.opacity(0.15 + 0.85 * intensity(data[day] ?? 0)))
                    .frame(width: 10, height: 10)
            }
        }
        .accessibilityLabel("最近 \(days) 天投入热力图")
    }
}
```

**Step 4: Commit**

```bash
git add -A && git commit -m "feat(ui): add design tokens, ProgressRing and HeatmapView"
```

---

### Task 8: DeeplogApp — 数据容器、DI、Home / Projects / Insights 三 Tab

**Files:**
- Create: `Sources/DeeplogApp/DeeplogApp.swift`（扩展）
- Create: `Sources/DeeplogApp/ContentView.swift`
- Create: `Sources/DeeplogApp/HomeView.swift`
- Create: `Sources/DeeplogApp/ProjectsView.swift`
- Create: `Sources/DeeplogApp/InsightsView.swift`
- Create: `Sources/DeeplogApp/SettingsView.swift`
- Modify: `project.yml`（加入 Info.plist / 签名配置）

> 本 Task 同样需 Xcode 编译验证。

**Step 1: App 入口 + ModelContainer + 环境注入**

```swift
import SwiftUI
import SwiftData
import DeeplogCore
import DeeplogData
import DeeplogUI

@main
struct DeeplogApp: App {
    @AppStorage("palette") private var paletteRaw: String = Palette.glacier.rawValue
    @AppStorage("onboardingDone") private var onboardingDone = false

    var body: some Scene {
        WindowGroup {
            ContentView()
                .modelContainer(for: [ProjectEntity.self, SessionEntity.self])
                .environment(\.palette, Palette(rawValue: paletteRaw) ?? .glacier)
                .sheet(isPresented: Binding(get: { !onboardingDone }, set: { onboardingDone = !$0 })) {
                    OnboardingView()
                }
        }
    }
}
```

> 注：`ProjectEntity/SessionEntity` 为 SwiftData `@Model` 类，映射到 DeeplogCore 的 struct（在 DeeplogData 的 SwiftDataRepository 中实现转换）。此映射层在真实 Xcode 环境编译。

**Step 2: ContentView（TabView 3 Tab + 齿轮）**

```swift
import SwiftUI

struct ContentView: View {
    @Environment(\.palette) private var palette
    var body: some View {
        TabView {
            HomeView().tabItem { Label("Home", systemImage: "house") }
            ProjectsView().tabItem { Label("Projects", systemImage: "folder") }
            InsightsView().tabItem { Label("Insights", systemImage: "chart.bar") }
        }
        .tint(palette.accent)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink(destination: SettingsView()) {
                    Image(systemName: "gearshape")
                }
            }
        }
        .background(palette.background)
    }
}
```

**Step 3-5**: HomeView（ProgressRing + 今日/本周 + 开始/暂停）、ProjectsView（列表 + `+` 新建触发付费墙判断）、InsightsView（HeatmapView + Swift Charts 趋势）按设计规格实现，代码在对应 Task 执行时展开。

**Step 6: Commit**

```bash
git add -A && git commit -m "feat(app): add 3-tab navigation and core views"
```

---

### Task 9: DeeplogApp — StoreKit 2 买断 + 3 天试用 + 付费墙

**Files:**
- Create: `Sources/DeeplogApp/Store/StoreManager.swift`
- Create: `Sources/DeeplogApp/Views/PaywallView.swift`

**Step 1: StoreManager（非消耗型买断 + 试用到期判断 + 恢复购买）**

```swift
import StoreKit

@MainActor
@Observable
final class StoreManager {
    enum PurchaseState { case unknown, trial, purchased }
    var state: PurchaseState = .unknown
    var product: Product?

    private let productID = "com.rocktier.deeplog.pro"
    private let firstLaunchKey = "firstLaunchDate"

    func configure() async {
        if let result = try? await Product.products(for: [productID]), let p = result.first {
            product = p
        }
        await refreshEntitlement()
        for await result in Transaction.currentEntitlements {
            if case .verified = result, result.productID == productID { state = .purchased }
        }
    }

    func refreshEntitlement() async {
        if UserDefaults.standard.bool(forKey: "unlocked") { state = .purchased; return }
        let first = UserDefaults.standard.object(forKey: firstLaunchKey) as? Date ?? {
            let d = Date(); UserDefaults.standard.set(d, forKey: firstLaunchKey); return d
        }()
        state = Date().timeIntervalSince(first) <= 3 * 86400 ? .trial : .unknown
    }

    func purchase() async throws {
        guard let product else { return }
        let result = try await product.purchase()
        if case .success(let verification) = result,
           case .verified = verification {
            UserDefaults.standard.set(true, forKey: "unlocked")
            state = .purchased
        }
    }

    func restore() async throws {
        try await AppStore.sync()
        await configure()
    }

    var isUnlocked: Bool { state == .purchased || state == .trial }
}
```

**Step 2: PaywallView（价值主张 + 购买/恢复 + 限制说明）**

```swift
import SwiftUI

struct PaywallView: View {
    @Environment(StoreManager.self) private var store
    var body: some View {
        VStack(spacing: 20) {
            Text("See your practice compound").font(.title2.bold())
            Text("Track unlimited projects and see your full progress.")
                .multilineTextAlignment(.center).foregroundStyle(.secondary)
            if let product = store.product {
                Button("Unlock for \(product.displayPrice)") {
                    Task { try? await store.purchase() }
                }.buttonStyle(.borderedProminent)
            }
            Button("Restore Purchase") { Task { try? await store.restore() } }
            Text("Free: 1 project · 30-day heatmap · 14-day history")
                .font(.caption).foregroundStyle(.secondary)
        }.padding()
    }
}
```

**Step 3: Commit**

```bash
git add -A && git commit -m "feat(app): add StoreKit 2 purchase, trial gate and paywall"
```

---

### Task 10: DeeplogWidget — 桌面小组件

**Files:**
- Modify: `Sources/DeeplogWidget/DeeplogWidget.swift`
- Create: `Sources/DeeplogWidget/Provider.swift`

**Step 1: Provider 通过 App Group 读快照，用 DeeplogCore 聚合**

```swift
import WidgetKit
import DeeplogCore

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> SimpleEntry { SimpleEntry(date: Date(), hours: 0, title: "") }
    func getSnapshot(in context: Context, completion: @escaping (SimpleEntry) -> Void) {
        completion(loadEntry())
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<SimpleEntry>) -> Void) {
        completion(Timeline(entries: [loadEntry()], policy: .after(Date().addingTimeInterval(3600))))
    }
    private func loadEntry() -> SimpleEntry {
        guard let defaults = UserDefaults(suiteName: "group.com.rocktier.deeplog"),
              let data = defaults.data(forKey: "snapshot"),
              let snap = try? JSONDecoder().decode(WidgetSnapshot.self, from: data) else {
            return SimpleEntry(date: Date(), hours: 0, title: "")
        }
        let total = snap.sessions.reduce(0) { $0 + TimerEngine.totalSeconds(of: $1, at: Date()) } / 3600
        return SimpleEntry(date: Date(), hours: total, title: snap.projectTitle)
    }
}

struct WidgetSnapshot: Codable {
    let projectTitle: String
    let sessions: [PracticeSession]
}

struct SimpleEntry: TimelineEntry {
    let date: Date
    let hours: Double
    let title: String
}
```

**Step 2: Commit**

```bash
git add -A && git commit -m "feat(widget): add timeline provider using shared Core aggregation"
```

---

### Task 11: Onboarding、设置、CSV 导出入口、CloudKit 配置

**Files:**
- Create: `Sources/DeeplogApp/Views/OnboardingView.swift`
- Modify: `Sources/DeeplogApp/SettingsView.swift`
- Modify: `project.yml`（App Group entitlement）

**Step 1: Onboarding 3 步（价值页 / 创建项目 / 首次计时）** — 按规格实现，可跳过。

**Step 2: SettingsView（外观切换 / iCloud 开关 / CSV 导出 / 恢复购买 / 隐私政策链接）** — 用 `ShareLink` 导出 CSV。

**Step 3: project.yml 加 entitlements**

```yaml
  DeeplogApp:
    entitlements:
      path: Sources/DeeplogApp/DeeplogApp.entitlements
      properties:
        com.apple.developer.icloud-container-identifiers: [iCloud.com.rocktier.deeplog]
        com.apple.developer.ubiquity-kvstore-identifier: $(TeamIdentifierPrefix)com.rocktier.deeplog
        com.apple.security.application-groups: [group.com.rocktier.deeplog]
```

**Step 4: Commit**

```bash
git add -A && git commit -m "feat(app): add onboarding, settings, CSV export and iCloud entitlements"
```

---

### Task 12: GitHub Actions CI（构建 + 测试 + TestFlight 上传）

**Files:**
- Create: `.github/workflows/ci.yml`

**Step 1: 写 workflow**

```yaml
name: CI
on:
  push:
    branches: [main]
  pull_request:

jobs:
  test:
    runs-on: macos-15
    steps:
      - uses: actions/checkout@v4
      - name: Select Xcode
        run: sudo xcode-select -s /Applications/Xcode_16.app
      - name: Generate project
        run: xcodegen generate --spec project.yml
      - name: Run Core & Data unit tests
        run: |
          swift test --package-path Packages/DeeplogCore
          swift test --package-path Packages/DeeplogData
      - name: Build & test app
        run: xcodebuild test -workspace Deeplog.xcworkspace -scheme DeeplogApp -destination 'platform=iOS Simulator,name=iPhone 16'
```

**Step 2: Commit**

```bash
git add -A && git commit -m "ci: add GitHub Actions build and test workflow"
```

---

### Task 13: 本地验证（能在无 Xcode 环境完成的部分）+ 交付说明

**Step 1: 跑所有纯 Swift 单元测试**

```bash
cd "/Users/danglei/Documents/vibe coding/iOS/Deeplog"
swift test --package-path Packages/DeeplogCore
swift test --package-path Packages/DeeplogData
xcodegen generate --spec project.yml
```
Expected: Core/Data 全部 tests PASS；xcodeproj 生成成功。

**Step 2: 写 README 交付说明（含真机/Xcode 待办清单）**

内容：如何打开工程、如何填 DEVELOPMENT_TEAM / bundle id、如何跑测试、真机验证清单（后台计时/Widget/CloudKit/StoreKit 沙盒）、上架待办。

**Step 3: Commit + 更新规划文件**

```bash
git add -A && git commit -m "docs: add README and mark local verification"
```
更新 `progress.md` 与 `task_plan.md` Phase 4 状态。

---

## 执行交接

计划保存于 `docs/plans/2026-11-27-deeplog-implementation.md`。共 13 个 Task，Task 1-6、12-13 可在本机完整执行（纯 Swift + 文件生成），Task 7-11 产出源码但需 Xcode 编译验证。

两种执行方式：
1. **本会话 subagent-driven**：每个 Task 派发独立 subagent，任务间 code review，快速迭代
2. **新会话 executing-plans**：开新会话按计划批量执行，带检查点
