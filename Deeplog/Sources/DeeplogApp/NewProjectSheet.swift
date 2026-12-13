import SwiftUI
import DeeplogUI

/// 新建项目 sheet（goal 在此录入；免费版第 2 个活跃项目触发付费墙）。
struct NewProjectSheet: View {
    @Environment(AppModel.self) private var app
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss

    @State private var title = ""
    @State private var goal = ""
    @State private var targetText = ""
    @State private var accentKey = "sage"

    private let presets = ["Language", "Instrument", "Writing", "Coding", "Fitness"]

    private var trimmedTarget: String {
        targetText.trimmingCharacters(in: .whitespaces)
    }

    private var parsedTargetHours: Double? {
        guard !trimmedTarget.isEmpty else { return nil }
        guard let value = Double(trimmedTarget), value > 0 else { return nil }
        return value
    }

    private var isTargetInvalid: Bool {
        !trimmedTarget.isEmpty && parsedTargetHours == nil
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Name") {
                    TextField("e.g. Piano", text: $title)
                }
                Section {
                    TextField("I want to play Chopin's Nocturnes", text: $goal, axis: .vertical)
                        .lineLimit(2...3)
                } header: {
                    Text("Goal (optional)")
                } footer: {
                    Text("Your why — shown under the title on Home")
                }
                Section {
                    TextField("e.g. 100", text: $targetText)
                        .keyboardType(.decimalPad)
                } header: {
                    Text("Target hours (optional)")
                } footer: {
                    if isTargetInvalid {
                        Text("Enter a positive number of hours.")
                            .foregroundStyle(.red)
                    }
                }
                Section("Accent") {
                    HStack(spacing: 14) {
                        ForEach(ProjectAccent.allCases, id: \.self) { accent in
                            Button {
                                accentKey = accent.rawValue
                            } label: {
                                Circle()
                                    .fill(accent.color)
                                    .frame(width: 32, height: 32)
                                    .overlay(
                                        Circle().stroke(
                                            accentKey == accent.rawValue
                                                ? Color.accentColor : .clear,
                                            lineWidth: 2.5
                                        )
                                    )
                                    .frame(width: 44, height: 44)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                Section {
                    Menu("Start from a template…") {
                        ForEach(presets, id: \.self) { preset in
                            Button(preset) {
                                title = preset
                            }
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(theme.background)
            .navigationTitle("New Project")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create") {
                        Task {
                            let created = await app.createProject(
                                title: title.trimmingCharacters(in: .whitespaces),
                                goal: goal,
                                targetHours: parsedTargetHours,
                                accentKey: accentKey
                            )
                            if created { dismiss() }
                        }
                    }
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty || isTargetInvalid)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
