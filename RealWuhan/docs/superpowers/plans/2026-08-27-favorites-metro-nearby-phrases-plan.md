# Favorites, Metro, Nearby Places, Phrasebook — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Add four offline-friendly features for foreign tourists in Wuhan, integrated into the existing 5-tab structure.

**Architecture:** Each feature is self-contained — FavoritesStore (UserDefaults), Metro/Phrasebook (bundled JSON), LocationService (CoreLocation). All integrate into existing views without adding new tabs.

**Tech Stack:** SwiftUI, iOS 17.0+, MapKit, CoreLocation, AVSpeechSynthesizer

---

## Files to Create

| # | File | Purpose |
|---|------|---------|
| 1 | `Sources/RealWuhan/Services/FavoritesStore.swift` | UserDefaults-backed favorites persistence |
| 2 | `Sources/RealWuhan/ViewModels/FavoritesViewModel.swift` | Favorites business logic |
| 3 | `Sources/RealWuhan/Models/Metro.swift` | MetroLine, MetroStation models |
| 4 | `Sources/RealWuhan/ViewModels/MetroViewModel.swift` | Metro data loading + search |
| 5 | `Sources/RealWuhan/Models/Phrasebook.swift` | Phrase, PhraseCategory models |
| 6 | `Sources/RealWuhan/ViewModels/PhrasebookViewModel.swift` | Phrasebook data loading |
| 7 | `Sources/RealWuhan/Services/LocationService.swift` | CoreLocation wrapper |
| 8 | `content/v2026.08.08/metro.json` | Wuhan metro data |
| 9 | `content/v2026.08.08/phrases.json` | Chinese phrasebook data |

## Files to Modify

| # | File | Change |
|---|------|--------|
| 1 | `Views/HomeView.swift` | Add bookmarks section below offline package |
| 2 | `Views/PlacesView.swift` | Add "Nearest" sort, distance badge, location permission |
| 3 | `Views/SurvivalView.swift` | Add "Transport" and "Phrases" sections |
| 4 | `Views/ArticleListView.swift` | Add star button on article cards |
| 5 | `Views/ArticleDetailView.swift` | Add star button on detail page |

---

### Task 1: FavoritesStore + FavoritesViewModel

**Files:**
- Create: `Sources/RealWuhan/Services/FavoritesStore.swift`
- Create: `Sources/RealWuhan/ViewModels/FavoritesViewModel.swift`

**Step 1: Create FavoritesStore**

```swift
// Sources/RealWuhan/Services/FavoritesStore.swift
import Foundation

struct FavoriteItem: Codable, Identifiable, Equatable {
    let id: String
    let type: FavoriteType
    let title: String
    let summary: String
    let dateSaved: Date

    enum FavoriteType: String, Codable {
        case article, place, tip
    }
}

@MainActor
final class FavoritesStore: ObservableObject {
    static let shared = FavoritesStore()
    @Published private(set) var items: [FavoriteItem] = []

    private let defaults = UserDefaults.standard
    private let key = "favorites_items"

    private init() {
        load()
    }

    func isSaved(_ id: String) -> Bool {
        items.contains { $0.id == id }
    }

    func toggle(_ item: FavoriteItem) {
        if let index = items.firstIndex(where: { $0.id == item.id }) {
            items.remove(at: index)
        } else {
            items.insert(item, at: 0)
        }
        save()
    }

    func remove(_ id: String) {
        items.removeAll { $0.id == id }
        save()
    }

    var recentItems: [FavoriteItem] {
        Array(items.prefix(5))
    }

    private func save() {
        if let data = try? JSONEncoder().encode(items) {
            defaults.set(data, forKey: key)
        }
    }

    private func load() {
        guard let data = defaults.data(forKey: key),
              let decoded = try? JSONDecoder().decode([FavoriteItem].self, from: data) else {
            items = []
            return
        }
        items = decoded
    }
}
```

**Step 2: Create FavoritesViewModel**

```swift
// Sources/RealWuhan/ViewModels/FavoritesViewModel.swift
import Foundation

@MainActor
final class FavoritesViewModel: ObservableObject {
    @Published var savedArticles: [FavoriteItem] = []
    @Published var savedPlaces: [FavoriteItem] = []
    @Published var savedTips: [FavoriteItem] = []

    private let store = FavoritesStore.shared

    func load() {
        let all = store.items
        savedArticles = all.filter { $0.type == .article }
        savedPlaces = all.filter { $0.type == .place }
        savedTips = all.filter { $0.type == .tip }
    }

    var isEmpty: Bool {
        store.items.isEmpty
    }

    var totalCount: Int {
        store.items.count
    }

    func remove(_ id: String) {
        store.remove(id)
        load()
    }
}
```

**Step 3: Commit**

```bash
git add Sources/RealWuhan/Services/FavoritesStore.swift Sources/RealWuhan/ViewModels/FavoritesViewModel.swift
git commit -m "feat: add FavoritesStore and FavoritesViewModel"
```

---

### Task 2: Star button integration on article/place/tip cards

**Files:**
- Modify: `Sources/RealWuhan/Views/ArticleListView.swift`
- Modify: `Sources/RealWuhan/Views/ArticleDetailView.swift`
- Modify: `Sources/RealWuhan/Views/PlacesView.swift`
- Modify: `Sources/RealWuhan/Views/SurvivalView.swift`

**Step 1: Add star button helper to ArticleListView**

In `ArticleListView.swift`, add a star button to each article card. Insert after the share link or in the trailing position of the card:

```swift
// Add to the card content, at the trailing edge of the title row
HStack {
    Text(article.title)
        .font(DesignSystem.Typeface.headline)
        .foregroundStyle(DesignSystem.textPrimary)
    Spacer()
    Button {
        FavoritesStore.shared.toggle(FavoriteItem(
            id: article.id.uuidString,
            type: .article,
            title: article.title,
            summary: article.summary,
            dateSaved: Date()
        ))
    } label: {
        Image(systemName: FavoritesStore.shared.isSaved(article.id.uuidString) ? "star.fill" : "star")
            .foregroundStyle(FavoritesStore.shared.isSaved(article.id.uuidString) ? DesignSystem.warmAmber : DesignSystem.textTertiary)
    }
    .buttonStyle(.plain)
}
```

Wait, this has a problem — `FavoritesStore.shared.isSaved()` won't reactively update the UI. I need to observe it. Let me use `@StateObject` or a different approach.

Better approach: Add a `FavoritesStore` binding through the environment or observe it directly.

Actually, the simplest approach is to use `@ObservedObject` or have the ViewModel reference the store. But since we're adding to existing views, let me use a simpler approach: make the views re-evaluate when the store changes.

Let me use a different approach — add a `@StateObject` for the store in the view:

```swift
// In each view that needs star buttons:
@StateObject private var favoritesStore = FavoritesStore.shared
```

Then use `favoritesStore.isSaved(...)` and `favoritesStore.toggle(...)`.

**Actual implementation for ArticleListView:**

The article card in ArticleListView needs to be modified. Let me first read the current article card structure to know exactly what to change.

I'll modify the article card to add a star button in the trailing position of the title row.

**Step 2: Add star button to ArticleDetailView**

Add a toolbar button or inline button at the top of the detail view.

**Step 3: Add star button to place cards in PlacesView**

Add a star button to the place card, similar to article cards.

**Step 4: Add star button to tip cards in SurvivalView**

Add a star button to the tip card.

---

### Task 3: HomeView bookmarks section

**Files:**
- Modify: `Sources/RealWuhan/Views/HomeView.swift`

Add a "Bookmarks" section below the offline package section, showing up to 5 recent bookmarks. If empty, show nothing.

---

### Task 4: Metro models + JSON data

**Files:**
- Create: `Sources/RealWuhan/Models/Metro.swift`
- Create: `content/v2026.08.08/metro.json`

**Step 1: Create Metro models**

```swift
// Sources/RealWuhan/Models/Metro.swift
import SwiftUI

struct MetroLine: Codable, Identifiable {
    let id: String
    let name: String
    let nameZh: String
    let colorHex: String
    let stations: [MetroStation]
    
    var color: Color {
        Color(hex: colorHex) ?? .gray
    }
}

struct MetroStation: Codable, Identifiable {
    let id: String
    let name: String      // English name
    let nameZh: String    // Chinese name
    let lines: [String]   // Line IDs this station belongs to
    let isInterchange: Bool
    let landmarks: [String]  // Nearby landmarks/attractions
}

struct MetroData: Codable {
    let lines: [MetroLine]
}
```

**Step 2: Create metro.json**

```json
{
  "lines": [
    {
      "id": "line1",
      "name": "Line 1",
      "nameZh": "1号线",
      "colorHex": "#E3002A",
      "stations": [
        {"id": "l1-1", "name": "Jinghe", "nameZh": "径河", "lines": ["line1"], "isInterchange": false, "landmarks": []},
        {"id": "l1-2", "name": "Sandian", "nameZh": "三店", "lines": ["line1"], "isInterchange": false, "landmarks": []},
        ... (all stations)
      ]
    }
  ]
}
```

I'll include all major Wuhan metro lines with key stations.

---

### Task 5: MetroViewModel + SurvivalView transport section

**Files:**
- Create: `Sources/RealWuhan/ViewModels/MetroViewModel.swift`
- Modify: `Sources/RealWuhan/Views/SurvivalView.swift`

---

### Task 6: Phrasebook models + JSON data

**Files:**
- Create: `Sources/RealWuhan/Models/Phrasebook.swift`
- Create: `content/v2026.08.08/phrases.json`

---

### Task 7: PhrasebookViewModel + SurvivalView phrases section

**Files:**
- Create: `Sources/RealWuhan/ViewModels/PhrasebookViewModel.swift`
- Modify: `Sources/RealWuhan/Views/SurvivalView.swift`

---

### Task 8: LocationService (CoreLocation wrapper)

**Files:**
- Create: `Sources/RealWuhan/Services/LocationService.swift`

---

### Task 9: PlacesView nearby sort

**Files:**
- Modify: `Sources/RealWuhan/Views/PlacesView.swift`