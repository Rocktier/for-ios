import SwiftUI

struct BudgetCalculatorView: View {
    @State private var amounts: [String: Double] = {
        Dictionary(uniqueKeysWithValues: BudgetCategories.map { ($0.id, $0.defaultAmount) })
    }()
    @State private var tripDays: Double = 3

    private var dailyTotal: Double {
        amounts.values.reduce(0, +)
    }

    private var tripTotal: Double {
        dailyTotal * tripDays
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Space.sm) {
            DesignSystem.sectionLabel("Budget Calculator")

            VStack(alignment: .leading, spacing: DesignSystem.Space.md) {
                Text("Estimate your daily spending in Wuhan. Adjust the sliders to match your travel style.")
                    .font(DesignSystem.Typeface.subheadline)
                    .foregroundStyle(DesignSystem.textSecondary)

                ForEach(BudgetCategories) { category in
                    budgetRow(category)
                }

                Divider()

                tripDaysRow

                Divider()

                summaryRow
            }
            .padding(DesignSystem.Space.lg)
            .nothingCard()
        }
    }

    @ViewBuilder
    private func budgetRow(_ category: BudgetCategory) -> some View {
        VStack(alignment: .leading, spacing: DesignSystem.Space.xs) {
            HStack {
                Image(systemName: category.icon)
                    .font(.subheadline)
                    .foregroundStyle(DesignSystem.accent)
                    .frame(width: 24)
                Text(category.name)
                    .font(DesignSystem.Typeface.subheadline.weight(.medium))
                    .foregroundStyle(DesignSystem.textPrimary)
                Spacer()
                Text("¥\(Int(amounts[category.id, default: category.defaultAmount]))")
                    .font(DesignSystem.Typeface.headline)
                    .foregroundStyle(DesignSystem.accent)
            }

            Text(category.description)
                .font(DesignSystem.Typeface.caption2)
                .foregroundStyle(DesignSystem.textTertiary)
                .padding(.leading, 28)

            Slider(
                value: Binding(
                    get: { amounts[category.id, default: category.defaultAmount] },
                    set: { amounts[category.id] = $0 }
                ),
                in: category.range,
                step: category.step
            )
            .tint(DesignSystem.accent)
            .padding(.leading, 28)
        }
    }

    private var tripDaysRow: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Space.xs) {
            HStack {
                Image(systemName: "calendar.day.timeline.left")
                    .font(.subheadline)
                    .foregroundStyle(DesignSystem.accent)
                    .frame(width: 24)
                Text("Trip Duration")
                    .font(DesignSystem.Typeface.subheadline.weight(.medium))
                    .foregroundStyle(DesignSystem.textPrimary)
                Spacer()
                Text("\(Int(tripDays)) day\(Int(tripDays) > 1 ? "s" : "")")
                    .font(DesignSystem.Typeface.headline)
                    .foregroundStyle(DesignSystem.accent)
            }

            Slider(value: $tripDays, in: 1...14, step: 1)
                .tint(DesignSystem.accent)
                .padding(.leading, 28)
        }
    }

    private var summaryRow: some View {
        VStack(spacing: DesignSystem.Space.sm) {
            HStack {
                Text("Daily Budget")
                    .font(DesignSystem.Typeface.body)
                    .foregroundStyle(DesignSystem.textSecondary)
                Spacer()
                Text("¥\(Int(dailyTotal))")
                    .font(DesignSystem.Typeface.title2.weight(.bold))
                    .foregroundStyle(DesignSystem.textPrimary)
            }

            HStack {
                Text("Trip Total (\(Int(tripDays)) days)")
                    .font(DesignSystem.Typeface.body)
                    .foregroundStyle(DesignSystem.textSecondary)
                Spacer()
                Text("¥\(Int(tripTotal))")
                    .font(DesignSystem.Typeface.title2.weight(.bold))
                    .foregroundStyle(DesignSystem.accent)
            }
        }
        .padding(.top, DesignSystem.Space.xs)
    }
}