# Internet Guide — Design Spec

## Overview

Add an Internet Guide section to the Survival tab, providing offline-accessible information for foreign tourists about how to get online in China. Covers SIM cards, VPN, essential apps, payments, and practical tips.

## Architecture

### Data Model

```swift
struct InternetGuideSection: Codable, Identifiable {
    let id: String
    let title: String
    let icon: String        // SF Symbol name
    let items: [GuideItem]
}

struct GuideItem: Codable, Identifiable {
    let id: String
    let title: String
    let subtitle: String?
    let body: String
    let steps: [String]?    // Ordered steps, optional
}
```

### Data Source

Static JSON bundled in the app, no network dependency. 6 sections, ~30 items total.

### Integration

- **No new tab** — integrated into **Survival** tab as a new section
- Uses `DisclosureGroup` for expandable/collapsible sections
- Consistent with existing Survival design pattern (Transport, Phrasebook sections)

## UI Layout

### Survival View Changes

Add a new section in SurvivalView between Transport and Phrasebook:

```
┌─ Survival ──────────────────────────┐
│  Emergency                            │
│  ├─ Police 110  │ Fire 119  │ ...     │
│                                       │
│  Transport                            │
│  ├─ Line 1  │ Line 2  │ ...           │
│                                       │
│  Internet Guide ◄── NEW SECTION       │
│  ├─ Getting Connected                 │
│  ├─ VPN Guide                         │
│  ├─ Essential Apps                    │
│  ├─ Payments                          │
│  ├─ Quick Tips                        │
│  └─ WiFi Hotspots                     │
│                                       │
│  Phrasebook                           │
│  ├─ Greetings  │ Dining  │ ...        │
└───────────────────────────────────────┘
```

### Internet Guide View

Each section is a `DisclosureGroup` with SF Symbol icon. Tapping expands to show items with body text and optional ordered steps.

```swift
List(sections) { section in
    DisclosureGroup {
        ForEach(section.items) { item in
            GuideItemView(item: item)
        }
    } label: {
        Label(section.title, systemImage: section.icon)
    }
}
```

## Files to Create

| File | Purpose |
|------|---------|
| `Sources/RealWuhan/Models/InternetGuide.swift` | Data models + bundled static JSON data |
| `Sources/RealWuhan/Views/InternetGuideView.swift` | Main view with DisclosureGroup sections |
| `Sources/RealWuhan/Views/GuideItemDetailView.swift` | Individual item detail view |

## Files to Modify

| File | Change |
|------|--------|
| `Sources/RealWuhan/Views/SurvivalView.swift` | Add "Internet Guide" section between Transport and Phrasebook |

## Content Outline

### 1. Getting Connected
- SIM Card options (China Unicom, China Mobile, China Telecom)
- eSIM providers (Airalo, Holafly)
- Pocket WiFi rental at Wuhan Tianhe Airport
- Which option is best for short vs long stays

### 2. VPN Guide
- Why VPN is needed (Great Firewall blocks Google, Instagram, WhatsApp, etc.)
- Set up VPN BEFORE arriving in China
- Recommended VPN providers
- Alternative: eSIM with built-in VPN

### 3. Essential Apps
- WeChat — messaging, payments, mini-programs
- Alipay — payments, Didi (ride-hailing), hotel booking
- Didi — taxi/ride-hailing (available in English)
- Gaode Maps / Apple Maps — navigation
- Trip.com — train/hotel booking
- Meituan — food delivery, movie tickets

### 4. Payments
- WeChat Pay vs Alipay — how to link foreign credit card
- Cash — where to exchange money, ATM availability
- UnionPay acceptance
- Credit card acceptance (mostly hotels and international chains)

### 5. Quick Tips
- Pre-departure checklist (download apps, set up VPN, notify bank)
- Free WiFi at Wuhan Tianhe Airport, major hotels, Starbucks
- Power bank rental (shared charging stations everywhere)
- Useful Chinese phrases for internet/cafe scenarios

### 6. WiFi Hotspots
- Wuhan Tianhe Airport WiFi
- Major hotel chains
- Starbucks, McDonald's, KFC
- Wuhan Metro (partial coverage)
- University areas

## Non-Goals

- Real-time VPN/proxy testing
- Dynamic WiFi hotspot map
- User-submitted updates
- Online booking or purchase

## Data Flow

All content is bundled as static JSON in the app binary. No network requests, no caching logic. Zero online dependency.