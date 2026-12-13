# Trip Planner — Design Spec

## Overview

Add a trip planner feature for foreign tourists visiting Wuhan. Users can create trips, add places from the Places list to each day, and view their itinerary offline.

## Architecture

### Data Model

```swift
struct Trip: Codable, Identifiable, Equatable {
    let id: String
    var name: String
    var startDate: Date
    var endDate: Date
    var days: [TripDay]
}

struct TripDay: Codable, Identifiable, Equatable {
    let id: String
    var date: Date
    var items: [TripItem]
}

struct TripItem: Codable, Identifiable, Equatable {
    let id: String
    var placeId: String
    var title: String
    var note: String
    var order: Int
}
```

### Storage
- `TripStore` — singleton wrapping `UserDefaults` + `Codable` (same pattern as `FavoritesStore`)
- All data persists offline, no network dependency

### Navigation
- New **Plan** tab added to `ContentView.swift` (6th tab, between Survival and Settings)
- Tab icon: `map` (SF Symbol)

## UI Flow

### Tab 1: Trip List (PlanTabView)
- Shows all saved trips as a list
- Each row: trip name, date range, number of days
- "New Trip" button in toolbar
- Swipe to delete trip
- Empty state: "No trips yet. Create your first Wuhan itinerary!"
- Tap trip → Trip Detail

### Tab 2: Trip Detail (TripDetailView)
- Header: trip name (editable), date range
- Scrollable day-by-day itinerary
- Each day section: date header, list of items
- Each item: title, note (optional), drag to reorder within day
- Swipe to delete item from day
- "Add Place" button at bottom of each day
- Add Place → shows a searchable list of all places → tap to add

### Tab 3: New Trip Sheet (NewTripSheet)
- Trip name text field
- Start date picker, end date picker
- Number of days auto-calculated from date range
- "Create" button

### Tab 4: Add Place Sheet (AddPlaceSheet)
- Searchable list of all places
- Each row: place name, category, district
- Tap to add to current day

## Files to Create

| File | Purpose |
|------|---------|
| `Sources/RealWuhan/Models/Trip.swift` | Trip, TripDay, TripItem models |
| `Sources/RealWuhan/Services/TripStore.swift` | UserDefaults-backed persistence |
| `Sources/RealWuhan/ViewModels/TripViewModel.swift` | Trip list business logic |
| `Sources/RealWuhan/Views/PlanTabView.swift` | Trip list tab |
| `Sources/RealWuhan/Views/TripDetailView.swift` | Day-by-day itinerary view |
| `Sources/RealWuhan/Views/NewTripSheet.swift` | Create trip sheet |
| `Sources/RealWuhan/Views/AddPlaceSheet.swift` | Add place to day sheet |

## Files to Modify

| File | Change |
|------|--------|
| `Sources/RealWuhan/Views/ContentView.swift` | Add Plan tab (6th tab) |

## Error Handling

- **TripStore**: Save failures silent (UserDefaults); load failures return empty list
- **Empty states**: Each view shows appropriate empty state
- **Date validation**: End date must be >= start date; min 1 day trip
- **Duplicate items**: Same place can be added multiple times (user may revisit)

## Data Flow

```
TripStore.save/load/delete
  ↕
TripViewModel (CRUD operations)
  ↕
PlanTabView / TripDetailView / NewTripSheet / AddPlaceSheet
```

- `TripStore` is the single source of truth
- `TripViewModel` mediates between store and views
- Views observe `@Published` changes via `@StateObject`