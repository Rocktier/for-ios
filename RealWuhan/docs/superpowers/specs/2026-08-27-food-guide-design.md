# Food Guide — Design Spec

## Overview

Add a Food Guide section to the Survival tab, providing offline-accessible information about Wuhan's food scene for foreign tourists. Covers signature dishes, street food, recommended restaurants, and dining tips.

## Architecture

### Data Model

Use the same model structure as Internet Guide (reuse `GuideItem` pattern or create a new model):

```swift
struct FoodSection: Codable, Identifiable, Equatable {
    let id: String
    let title: String
    let icon: String
    let items: [FoodItem]
}

struct FoodItem: Codable, Identifiable, Equatable {
    let id: String
    let title: String
    let subtitle: String?
    let body: String
    let tips: [String]?
    let priceRange: String?       // e.g. "¥5-15"
    let spiceLevel: String?       // e.g. "Mild", "Medium", "Spicy"
}
```

### Data Source

Static JSON bundled in the app, no network dependency. 5 sections, ~20 items total.

### Integration

- **No new tab** — integrated into **Survival** tab as a new section between Internet Guide and Tips
- Uses DisclosureGroup or NavigationLink pattern (same as Internet Guide)
- Consistent with existing Survival design patterns

## Content Outline

### 1. Wuhan Signature Dishes
- **Hot Dry Noodles (热干面)** — Wuhan's iconic breakfast dish, sesame paste noodles
- **Doupi (豆皮)** — Tofu skin wrap with sticky rice and meat
- **Wuchang Fish (武昌鱼)** — Steamed Wuchang fish, a local specialty
- **Spicy Duck Neck (鸭脖)** — Famous Wuhan snack, spicy and addictive
- **Mianwo (面窝)** — Crispy deep-fried rice ring
- **Soup Dumplings (汤包)** — Juicy pork soup dumplings

### 2. Street Food & Snacks
- **Hubu Alley (户部巷)** — Famous breakfast street
- **Jiqing Street (吉庆街)** — Night food street
- **Egg Pancake (蛋饼)** — Popular street breakfast
- **Stinky Tofu (臭豆腐)** — Love it or hate it

### 3. Recommended Restaurants
- **Hubu Alley food stalls** — Dozens of authentic options
- **Various local favorites** — Known spots for specific dishes

### 4. Dining Tips
- How to order when there's no English menu
- Tipping culture (no tipping in China)
- Using QR code menus
- Payment methods accepted
- Peak meal times

### 5. Dietary Notes
- Common allergens (peanuts, sesame, gluten)
- Vegetarian options
- Halal food availability
- Spice levels and how to request mild

## Files to Create

| File | Purpose |
|------|---------|
| `Sources/RealWuhan/Models/FoodGuide.swift` | Data models |
| `Sources/RealWuhan/ViewModels/FoodGuideViewModel.swift` | ViewModel for loading data |
| `Sources/RealWuhan/Views/FoodGuideView.swift` | Food guide section view |
| `content/v2026.08.08/food-guide.json` | Static JSON data |

## Files to Modify

| File | Change |
|------|--------|
| `Sources/RealWuhan/Views/SurvivalView.swift` | Add Food Guide section between Internet Guide and Tips |

## Non-Goals

- Real-time restaurant availability
- User reviews or ratings
- Online ordering or reservations
- Dynamic menu updates