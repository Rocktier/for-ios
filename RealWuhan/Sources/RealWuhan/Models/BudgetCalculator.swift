import Foundation

struct BudgetCategory: Identifiable, Equatable {
    let id: String
    let name: String
    let icon: String
    let description: String
    let defaultAmount: Double
    let range: ClosedRange<Double>
    let step: Double
}

struct BudgetResult {
    let dailyTotal: Double
    let weeklyTotal: Double
    let categories: [BudgetCategoryResult]
}

struct BudgetCategoryResult: Identifiable {
    let id: String
    let name: String
    let icon: String
    let amount: Double
}

let BudgetCategories: [BudgetCategory] = [
    BudgetCategory(
        id: "accommodation",
        name: "Accommodation",
        icon: "bed.double.fill",
        description: "Hostel dorm to 4-star hotel",
        defaultAmount: 200,
        range: 50...800,
        step: 10
    ),
    BudgetCategory(
        id: "food",
        name: "Food",
        icon: "fork.knife",
        description: "Street food to restaurant meals",
        defaultAmount: 150,
        range: 50...500,
        step: 10
    ),
    BudgetCategory(
        id: "transport",
        name: "Transportation",
        icon: "bus.fill",
        description: "Metro, bus, taxi, rideshare",
        defaultAmount: 80,
        range: 20...300,
        step: 10
    ),
    BudgetCategory(
        id: "attractions",
        name: "Attractions",
        icon: "ticket.fill",
        description: "Museums, temples, tours",
        defaultAmount: 100,
        range: 0...400,
        step: 10
    ),
    BudgetCategory(
        id: "shopping",
        name: "Shopping",
        icon: "bag.fill",
        description: "Souvenirs, snacks, gifts",
        defaultAmount: 100,
        range: 0...500,
        step: 10
    ),
    BudgetCategory(
        id: "misc",
        name: "Miscellaneous",
        icon: "ellipsis.circle.fill",
        description: "SIM card, tips, unexpected",
        defaultAmount: 50,
        range: 0...300,
        step: 10
    )
]