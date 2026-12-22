import DeeplogCore
import SwiftUI
import DeeplogUI

/// Projects 列表：活跃（长按拖拽排序）+ 底部归档折叠分组（R1Q8/Q9）。
struct ProjectsView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.theme) private var theme

    @State private var showNewProject = false
    @State private var showArchived = false
    @State private var selectedProject: Project?
    /// 排序必须进 EditMode 才生效：List 的 onMove 在 iOS 上只承认编辑态的拖拽，
    /// 改为普通 Button + navigationDestination，避免 NavigationLink 吞掉长按手势。
    @State private var editMode: EditMode = .inactive

    var body: some View {
        Group {
            if app.activeProjects.isEmpty {
                EmptyStateView { showNewProject = true }
            } else {
                projectList
            }
        }
        .background(theme.background)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if editMode.isEditing {
                    Button("Done") {
                        withAnimation { editMode = .inactive }
                    }
                    .accessibilityIdentifier("projects-reorder-done")
                } else {
                    Button {
                        showNewProject = true
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityIdentifier("new-project")
                }
            }
        }
        .sheet(isPresented: $showNewProject) {
            NewProjectSheet()
                .applyTheme(theme)
        }
    }

    private var projectList: some View {
        List {
            Section {
                ForEach(app.activeProjects) { project in
                    Button {
                        guard !editMode.isEditing else { return }
                        selectedProject = project
                    } label: {
                        HStack(spacing: 8) {
                            ProjectRow(project: project, hours: app.totalHours(of: project))
                            if !editMode.isEditing {
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.tertiary)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    // UI 测试钩子：Button(label:) 会把 ProjectRow 的可访问性合并成
                    // 「Piano, 25.3 h」这种拼接标签，按纯标题找元素会落空。
                    .accessibilityIdentifier("project-row-\(project.title)")
                    .contextMenu {
                        if app.activeProjects.count > 1, !editMode.isEditing {
                            Button {
                                withAnimation { editMode = .active }
                                Haptics.selectionTick()
                            } label: {
                                Label("Reorder projects", systemImage: "arrow.up.arrow.down")
                            }
                        }
                    }
                }
                .onMove { from, to in
                    Haptics.selectionTick()
                    Task { await app.moveProject(activeAt: from.first ?? 0, to: to) }
                }
            } header: {
                HStack {
                    Text("ACTIVE")
                    Spacer()
                    if app.activeProjects.count > 1, !editMode.isEditing {
                        Button("Reorder") {
                            withAnimation { editMode = .active }
                            Haptics.selectionTick()
                        }
                        .buttonStyle(HeaderActionStyle(tint: theme.accentText))
                        .textCase(nil)
                        .accessibilityIdentifier("projects-reorder-toggle")
                    }
                }
            } footer: {
                if app.activeProjects.count > 1 {
                    Text("Press and hold a project or tap Reorder to sort")
                }
            }

            if !app.archivedProjects.isEmpty {
                Section {
                    if showArchived {
                        ForEach(app.archivedProjects) { project in
                            HStack {
                                ProjectRow(project: project, hours: app.totalHours(of: project))
                                Spacer()
                                Button("Restore") {
                                    Task { await app.setArchived(project, false) }
                                }
                                .font(.caption)
                                .buttonStyle(.bordered)
                                .tint(theme.accentText)
                            }
                        }
                    }
                } header: {
                    Button {
                        withAnimation { showArchived.toggle() }
                    } label: {
                        HStack {
                            Text("ARCHIVED (\(app.archivedProjects.count))")
                            Spacer()
                            Image(systemName: showArchived ? "chevron.down" : "chevron.right")
                                .font(.caption2)
                        }
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .environment(\.editMode, $editMode)
        .navigationDestination(item: $selectedProject) { project in
            ProjectDetailView(project: project)
        }
    }
}

/// 项目行：强调色点 + 名称 + 累计时长。
struct ProjectRow: View {
    let project: Project
    let hours: Double

    var body: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(ProjectAccent.resolved(project.accentKey).color)
                .frame(width: 10, height: 10)
            VStack(alignment: .leading, spacing: 2) {
                Text(project.title)
                    .font(.body.weight(.medium))
                if let goal = project.goal {
                    Text(goal)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            Text(Format.naturalDuration(hours: hours))
                .font(.subheadline)
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
    }
}
