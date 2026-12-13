# RealWuhan — Favorites, Metro, Nearby Places, Phrasebook

## Overview

Add four offline-friendly features for foreign tourists visiting Wuhan, without adding new tabs. All features integrate into the existing 5-tab structure (Home, Stories, Places, Survival, Settings).

## 1. Favorites (Bookmarks)

### Data Model
- `FavoritesStore` — singleton wrapping `UserDefaults` + `Codable`
- `FavoriteItem` struct with: `id`, `type` (article/place/tip), `title`, `summary`, `dateSaved`
- No new model file needed; stored inline in `FavoritesStore.swift`

### UI
- **Star button** on each card: `ArticleSummary` in lists, `Place` card, `Tip` card
- **Home section**: Add a "Bookmarks" section below the offline package section, showing up to 5 recent bookmarks with "View all" link
- **Bookmarks detail page**: A `NavigationLink` destination showing all saved items grouped by type, with swipe-to-delete

### Data Flow
`FavoritesViewModel` → `FavoritesStore.save/load/remove` → `UserDefaults`

## 2. Metro (Wuhan Metro)

### Data
- Static JSON bundled as `content/v2026.08.08/metro.json`
- Contains: lines (name, colorHex, stations[]), stations (nameEn, nameZh, lines[], isInterchange)
- ~150 KB text data, negligible size impact

### UI
- New "Transport" section in **Survival** tab, with a "Wuhan Metro" card
- **Metro line list**: Shows all lines with color indicators
- **Line detail**: Scrollable list of stations in order, highlight interchange stations
- **Station search**: Integrated into Survival's existing search

### Model
- `MetroLine`, `MetroStation` structs, Codable
- `MetroViewModel` loads from bundled JSON

## 3. Nearby Places

### Technical Approach
- `CoreLocation` `CLLocationManager` with `whenInUse` authorization
- Distance calculation: `CLLocation.distance(from:)` — no network needed
- Graceful handling: show "Location unavailable" instead of crashing

### UI
- **Sort/filter toolbar** in Places tab: add "Nearest" button alongside category chips
- **Distance badge** on each place card: "1.2 km away"
- Tapping "Nearest" sorts `filteredPlaces` by distance from user location
- Shows location permission prompt if not granted

### Data Flow
`PlacesViewModel` gains `userLocation: CLLocation?` → `LocationService` (simple wrapper) → sorted places

## 4. Phrasebook

### Data
- Static JSON: `content/v2026.08.08/phrases.json`
- 40-50 phrases across 6 categories: Greetings, Dining, Transport, Shopping, Emergencies, Numbers
- Each entry: `english`, `chinese`, `pinyin`, `category`

### UI
- New "Phrases" section in **Survival** tab
- Category list → tap to expand phrase list
- Each phrase shows: English sentence, Chinese characters, Pinyin pronunciation
- TTS playback via `AVSpeechSynthesizer` (tap to hear pronunciation)

### Model
- `Phrase`, `PhraseCategory` structs, Codable
- `PhrasebookViewModel` loads from bundled JSON

## Architecture Changes

### Files to Create
| File | Purpose |
|------|---------|
| `Sources/RealWuhan/Services/FavoritesStore.swift` | UserDefaults-backed favorites persistence |
| `Sources/RealWuhan/ViewModels/FavoritesViewModel.swift` | Favorites business logic |
| `Sources/RealWuhan/Models/Metro.swift` | MetroLine, MetroStation models |
| `Sources/RealWuhan/ViewModels/MetroViewModel.swift` | Metro data loading + search |
| `Sources/RealWuhan/Models/Phrasebook.swift` | Phrase, PhraseCategory models |
| `Sources/RealWuhan/ViewModels/PhrasebookViewModel.swift` | Phrasebook data loading |
| `Sources/RealWuhan/Services/LocationService.swift` | CoreLocation wrapper |
| `content/v2026.08.08/metro.json` | Wuhan metro data |
| `content/v2026.08.08/phrases.json` | Chinese phrasebook data |

### Files to Modify
| File | Change |
|------|--------|
| `Views/HomeView.swift` | Add "Bookmarks" section |
| `Views/PlacesView.swift` | Add "Nearest" sort, distance badge, location permission |
| `Views/SurvivalView.swift` | Add "Transport" and "Phrases" sections |
| `Views/ArticleListView.swift` | Add star button on articles |
| `Views/ArticleDetailView.swift` | Add star button |
| `Models/ContentManifest.swift` | May need minor updates for new bundled content paths |

### No Changes
- `ContentView.swift` — tab structure stays the same
- `RealWuhanApp.swift` — no change needed
- `Project.yml` — no new targets needed
- `ci.yml` — no change needed

## Error Handling

- **Favorites**: Save failures are silent (UserDefaults rarely fails); show alert on load failure
- **Metro**: If JSON is missing/corrupt, show "Transport info unavailable" — never crash
- **Nearby**: Denied location → show "Enable location in Settings" with link; no location → show "Nearby unavailable"
- **Phrasebook**: If JSON is missing/corrupt, show "Phrasebook unavailable"
- **TTS**: Fail silently if `AVSpeechSynthesizer` can't speak

## Testing

- FavoritesStore: save/load/remove/duplicate/empty states
- LocationService: permission denied, authorized, unavailable
- MetroViewModel: load JSON, search stations
- PhrasebookViewModel: load JSON, filter by category