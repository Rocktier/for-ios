# Internet Guide Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add an offline Internet Guide section to the Survival tab, helping foreign tourists get online in China

**Architecture:** Static JSON data bundled in the app, loaded by a ViewModel following the existing Metro/Phrasebook pattern. No network dependency. Integrated into SurvivalView as a new section.

**Tech Stack:** SwiftUI, Codable, Foundation

---

### Task 1: Create Internet Guide Data Model + JSON

**Files:**
- Create: `Sources/RealWuhan/Models/InternetGuide.swift`
- Create: `content/v2026.08.08/internet-guide.json`

- [ ] **Step 1: Create the Swift data model**

Write to `Sources/RealWuhan/Models/InternetGuide.swift`:

```swift
import Foundation

struct InternetGuideSection: Codable, Identifiable, Equatable {
    let id: String
    let title: String
    let icon: String
    let items: [GuideItem]
}

struct GuideItem: Codable, Identifiable, Equatable {
    let id: String
    let title: String
    let subtitle: String?
    let body: String
    let steps: [String]?
}

struct InternetGuideData: Codable {
    let sections: [InternetGuideSection]
}
```

- [ ] **Step 2: Create the JSON data file**

Write to `content/v2026.08.08/internet-guide.json`:

```json
{
  "sections": [
    {
      "id": "getting-connected",
      "title": "Getting Connected",
      "icon": "antenna.radiowaves.left.and.right",
      "items": [
        {
          "id": "sim-card",
          "title": "Buy a Local SIM Card",
          "subtitle": "China Unicom, China Mobile, China Telecom",
          "body": "The most reliable way to stay connected. You'll need your passport to buy a SIM at any carrier store. All three carriers have counters at Wuhan Tianhe Airport arrivals hall.",
          "steps": [
            "Bring your passport to any carrier store or airport counter",
            "Choose a plan (prepaid data plans start from ¥30/month for 10GB)",
            "China Unicom is generally recommended for foreigners due to better English support",
            "Activation takes 10-15 minutes"
          ]
        },
        {
          "id": "esim",
          "title": "eSIM (Recommended for Short Stays)",
          "subtitle": "Airalo, Holafly, Nomad",
          "body": "If you're visiting for 1-3 weeks, an eSIM is the easiest option. Buy and activate online before you arrive. Most include a VPN-friendly data allowance.",
          "steps": [
            "Download an eSIM app (Airalo, Holafly, or Nomad) before arriving in China",
            "Purchase a China data plan (typically $10-30 for 7-15 days)",
            "Install the eSIM profile before your flight",
            "Activate when you land — data works immediately"
          ]
        },
        {
          "id": "pocket-wifi",
          "title": "Pocket WiFi",
          "subtitle": "Rent at the airport or order online",
          "body": "A portable WiFi hotspot you can carry around. Good for groups or if you need multiple devices connected. Can be rented at Wuhan Tianhe Airport or delivered to your hotel.",
          "steps": [
            "Book online in advance (providers like Telecom Square or Visionary)",
            "Pick up at Wuhan Tianhe Airport arrival hall or have it delivered to hotel",
            "Return at the airport before departure",
            "Costs about ¥20-40 per day"
          ]
        }
      ]
    },
    {
      "id": "vpn-guide",
      "title": "VPN Guide",
      "icon": "lock.shield",
      "items": [
        {
          "id": "why-vpn",
          "title": "Why You Need a VPN",
          "subtitle": "The Great Firewall blocks many foreign services",
          "body": "China blocks Google, Gmail, Instagram, Facebook, WhatsApp, Twitter/X, YouTube, and many other foreign websites and apps. You need a VPN to access them while in China.",
          "steps": [
            "Set up a VPN before arriving in China (it's much harder to install inside China)",
            "Download the VPN app and subscribe to a plan while still at home",
            "Test the VPN works before departure",
            "Some eSIMs (like Holafly) include built-in VPN"
          ]
        },
        {
          "id": "vpn-providers",
          "title": "Recommended VPN Providers",
          "subtitle": "These are known to work reliably in China",
          "body": "Not all VPNs work in China. These are commonly recommended by travelers and have proven reliable:",
          "steps": [
            "ExpressVPN — Fast, reliable, expensive ($12/mo)",
            "NordVPN — Good value, works in most regions",
            "Astrill — Popular among expats in China",
            "V2Ray/ShadowSocks — More technical to set up but very reliable"
          ]
        },
        {
          "id": "vpn-tips",
          "title": "VPN Tips for China",
          "subtitle": "What to expect and how to troubleshoot",
          "body": "VPNs can be unpredictable in China. Some days they work perfectly, other days they might be blocked temporarily.",
          "steps": [
            "Have at least 2 VPN providers installed as backup",
            "Use obfuscation protocols if available (they disguise VPN traffic as regular web traffic)",
            "If your VPN stops working, try switching protocols or servers",
            "Download offline maps and content as backup",
            "Hotel WiFi often blocks VPNs — try using mobile data instead"
          ]
        }
      ]
    },
    {
      "id": "essential-apps",
      "title": "Essential Apps",
      "icon": "square.stack.3d.up.fill",
      "items": [
        {
          "id": "wechat",
          "title": "WeChat (微信)",
          "subtitle": "Messaging, payments, mini-programs — the everything app",
          "body": "WeChat is essential in China. It's used for messaging, paying, ordering food, hailing taxis, and much more. Many businesses use WeChat instead of cash or cards.",
          "steps": [
            "Download from the App Store before arriving (or use a VPN to download)",
            "Register with your foreign phone number",
            "Ask a Chinese friend to verify your account (helps with payment setup)",
            "Add a credit card in WeChat Pay (WeChat > Me > Services > Wallet > Cards)"
          ]
        },
        {
          "id": "alipay",
          "title": "Alipay (支付宝)",
          "subtitle": "Payments, Didi ride-hailing, hotel booking",
          "body": "Alipay is the other major payment app. It now supports foreign credit cards directly. It also has Didi (ride-hailing) and Fliggy (hotel/travel) built in.",
          "steps": [
            "Download from the App Store",
            "Register with your phone number",
            "Go to 'Tour Pass' or add your international credit card (Alipay > Me > Bank Cards)",
            "Didi is available inside Alipay as a mini-program"
          ]
        },
        {
          "id": "didi",
          "title": "Didi (滴滴出行)",
          "subtitle": "Ride-hailing, English interface available",
          "body": "Didi is China's Uber. It has an English interface and can add foreign credit cards. Available standalone or inside Alipay/WeChat as a mini-program.",
          "steps": [
            "Download the Didi app (or use mini-program in Alipay/WeChat)",
            "Switch to English in Settings",
            "Register with foreign phone number",
            "Add payment method (credit card or Alipay)",
            "Enter your destination in English or Chinese"
          ]
        },
        {
          "id": "maps",
          "title": "Maps & Navigation",
          "subtitle": "Apple Maps works, others need Chinese",
          "body": "Apple Maps works well in Wuhan with English place names. Google Maps is blocked and unreliable. Amap (高德地图) is the best local option but is Chinese-only.",
          "steps": [
            "Apple Maps — works in English, good for basic navigation",
            "Amap (高德地图) — best for public transit, download before arrival, Chinese only",
            "Baidu Maps (百度地图) — similar to Amap, also Chinese only",
            "Download offline maps of Wuhan in Google Maps (before arriving) as backup"
          ]
        },
        {
          "id": "tripcom",
          "title": "Trip.com (携程)",
          "subtitle": "Train, hotel, and attraction bookings",
          "body": "Trip.com is the international version of Ctrip. It's the best way to book trains, hotels, and attraction tickets in English.",
          "steps": [
            "Download the Trip.com app",
            "Register with your email or phone number",
            "Book high-speed train tickets (they can be picked up at the station with passport)",
            "Hotels, flights, and attraction tickets are also available"
          ]
        }
      ]
    },
    {
      "id": "payments",
      "title": "Payments",
      "icon": "creditcard.fill",
      "items": [
        {
          "id": "mobile-payment",
          "title": "WeChat Pay & Alipay",
          "subtitle": "Most merchants accept QR code payments",
          "body": "China is nearly cashless. Most restaurants, shops, and even street vendors accept WeChat Pay or Alipay QR codes. Cash is accepted but you'll get strange looks for large purchases.",
          "steps": [
            "Link your foreign credit card (Visa/Mastercard) to WeChat Pay or Alipay",
            "To pay: open the app, scan the merchant's QR code, or show your payment QR code",
            "Some merchants only accept one app — having both is wise",
            "International cards work but may have transaction fees (~3%)"
          ]
        },
        {
          "id": "cash",
          "title": "Cash & ATMs",
          "subtitle": "Still useful for small purchases and emergencies",
          "body": "Cash is still accepted everywhere. Useful for street food, small shops, and as backup. ATMs at Bank of China, ICBC, and foreign banks accept international cards.",
          "steps": [
            "ATMs at Wuhan Tianhe Airport arrivals hall dispense RMB",
            "Bank of China ATMs are most reliable for foreign cards",
            "Withdrawal limit is typically ¥2,000-3,000 per transaction",
            "Carry small bills (¥10, ¥20) — merchants often lack change for large notes",
            "Exchange money at the airport, major hotels, or Bank of China branches"
          ]
        },
        {
          "id": "credit-cards",
          "title": "Credit Cards",
          "subtitle": "Limited acceptance outside hotels and international chains",
          "body": "Unlike Western countries, credit cards are not widely accepted in China. Most restaurants, shops, and taxis expect mobile payment or cash. Hotels and international chain stores (Starbucks, McDonald's) accept cards.",
          "steps": [
            "Visa/Mastercard accepted at: major hotels, international chains, some malls",
            "UnionPay is the local standard — widely accepted everywhere",
            "Always carry a backup cash or mobile payment option",
            "Notify your bank before traveling to prevent card blocks"
          ]
        }
      ]
    },
    {
      "id": "quick-tips",
      "title": "Quick Tips",
      "icon": "lightbulb.fill",
      "items": [
        {
          "id": "pre-departure",
          "title": "Pre-Departure Checklist",
          "subtitle": "Do these before you leave home",
          "body": "Once you arrive in China, many foreign websites and services are blocked. Prepare everything before departure.",
          "steps": [
            "Install a VPN and subscribe to a plan",
            "Download WeChat, Alipay, Didi, and Trip.com apps",
            "Download offline maps of Wuhan",
            "Notify your bank and credit card company of travel plans",
            "Download any content you need (Netflix shows, podcasts, etc.)",
            "Save screenshots of key information (hotel address, emergency contacts)",
            "Bring a power bank — you'll use your phone a lot for navigation and payments"
          ]
        },
        {
          "id": "wifi",
          "title": "Free WiFi in Wuhan",
          "subtitle": "Where to find reliable internet access",
          "body": "Many public places in Wuhan offer free WiFi, but quality varies. Some require SMS verification (which needs a Chinese SIM card).",
          "steps": [
            "Wuhan Tianhe Airport — free WiFi, requires SMS or passport scan",
            "Major hotels — free WiFi, usually reliable and fast",
            "Starbucks, McDonald's, KFC — free WiFi, may need SMS verification",
            "Wuhan Metro — free WiFi on some lines, signal is weak",
            "Shopping malls — most offer free WiFi",
            "University areas (Wuhan University, HUST) — guest WiFi available"
          ]
        },
        {
          "id": "power",
          "title": "Power & Charging",
          "subtitle": "China uses Type A/I sockets, 220V",
          "body": "China uses the same plug type as the US (Type A, flat 2-pin) and Type I (angled 3-pin). Voltage is 220V at 50Hz. Most modern chargers are dual-voltage (100-240V).",
          "steps": [
            "Check your charger: 'INPUT 100-240V' means it works in China (just need a plug adapter)",
            "Power bank rental: shared charging stations are everywhere (scan QR code to rent)",
            "USB outlets are common in hotels and cafes",
            "Bring a universal travel adapter if coming from Europe or UK"
          ]
        }
      ]
    },
    {
      "id": "wuhan-wifi",
      "title": "WiFi Hotspots",
      "icon": "wifi",
      "items": [
        {
          "id": "airport-wifi",
          "title": "Wuhan Tianhe Airport (WUH)",
          "subtitle": "Free WiFi available in terminals",
          "body": "Free WiFi is available throughout the airport. Connect to the 'Airport-Free-WiFi' network and follow the portal instructions. You can verify via SMS (Chinese SIM) or passport number scan.",
          "steps": [
            "Select 'Airport-Free-WiFi' network",
            "Open browser to see the login portal",
            "Choose 'Passport verification' or 'SMS verification'",
            "Enter your passport number or Chinese phone number",
            "Connection is valid for 2 hours, then reconnect"
          ]
        },
        {
          "id": "hotel-wifi",
          "title": "Hotel WiFi",
          "subtitle": "Most reliable option for travelers",
          "body": "Hotel WiFi is generally the most reliable and fastest option. International chain hotels (Hilton, Marriott, Sheraton) typically have the best connectivity.",
          "steps": [
            "Login credentials are usually provided at check-in",
            "Some hotels require room number + surname for login",
            "Internet speed varies by hotel — 5-star hotels typically have fast fiber",
            "VPNs often work better on hotel WiFi vs public WiFi"
          ]
        },
        {
          "id": "cafe-wifi",
          "title": "Cafes & Restaurants",
          "subtitle": "Starbucks, McDonald's, KFC, and local chains",
          "body": "International chains offer free WiFi, but some require Chinese SMS verification. Local cafes are increasingly offering free WiFi.",
          "steps": [
            "Starbucks — free WiFi, connect to 'Starbucks' network, accept terms",
            "McDonald's — free WiFi, connect to 'McDonalds-Free', may need SMS",
            "KFC — free WiFi, similar to McDonald's",
            "Local cafes — ask staff for the WiFi password"
          ]
        }
      ]
    }
  ]
}
```

- [ ] **Step 3: Commit**

```bash
git add Sources/RealWuhan/Models/InternetGuide.swift content/v2026.08.08/internet-guide.json
git commit -m "feat: add Internet Guide data model and content"
```

---

### Task 2: Create InternetGuideViewModel

**Files:**
- Create: `Sources/RealWuhan/ViewModels/InternetGuideViewModel.swift`

- [ ] **Step 1: Create the ViewModel**

Write to `Sources/RealWuhan/ViewModels/InternetGuideViewModel.swift`:

```swift
import Foundation

@MainActor
final class InternetGuideViewModel: ObservableObject {
    @Published var sections: [InternetGuideSection] = []
    @Published var isLoading = false
    @Published var errorMessage: String?

    func load() {
        isLoading = true
        errorMessage = nil
        guard let url = Bundle.main.url(forResource: "internet-guide", withExtension: "json", subdirectory: "content/v2026.08.08") else {
            errorMessage = "Internet guide not available."
            isLoading = false
            return
        }
        do {
            let data = try Data(contentsOf: url)
            let decoded = try JSONDecoder().decode(InternetGuideData.self, from: data)
            sections = decoded.sections
        } catch {
            errorMessage = "Could not load internet guide."
            sections = []
        }
        isLoading = false
    }
}
```

- [ ] **Step 2: Commit**

```bash
git add Sources/RealWuhan/ViewModels/InternetGuideViewModel.swift
git commit -m "feat: add InternetGuideViewModel"
```

---

### Task 3: Create InternetGuideView UI

**Files:**
- Create: `Sources/RealWuhan/Views/InternetGuideView.swift`

- [ ] **Step 1: Create the view**

Write to `Sources/RealWuhan/Views/InternetGuideView.swift`:

```swift
import SwiftUI

struct InternetGuideView: View {
    @StateObject private var viewModel = InternetGuideViewModel()

    var body: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Space.sm) {
            DesignSystem.sectionLabel("Internet Guide")

            if viewModel.isLoading {
                HStack {
                    ProgressView().tint(DesignSystem.accent)
                    Text("Loading guide…")
                        .font(DesignSystem.Typeface.caption)
                        .foregroundStyle(DesignSystem.textSecondary)
                }
                .padding(.vertical, DesignSystem.Space.sm)
            } else if let error = viewModel.errorMessage {
                Text(error)
                    .font(DesignSystem.Typeface.caption)
                    .foregroundStyle(DesignSystem.warmRed)
                    .padding(.vertical, DesignSystem.Space.sm)
            } else {
                VStack(alignment: .leading, spacing: DesignSystem.Space.sm) {
                    ForEach(viewModel.sections) { section in
                        NavigationLink {
                            internetGuideSectionDetail(section)
                        } label: {
                            HStack {
                                Image(systemName: section.icon)
                                    .font(.subheadline)
                                    .foregroundStyle(DesignSystem.accent)
                                    .frame(width: 28)
                                Text(section.title)
                                    .font(DesignSystem.Typeface.subheadline.weight(.medium))
                                    .foregroundStyle(DesignSystem.textPrimary)
                                Spacer()
                                let count = section.items.count
                                Text("\(count)")
                                    .font(DesignSystem.Typeface.caption2)
                                    .foregroundStyle(DesignSystem.textTertiary)
                                Image(systemName: "chevron.right")
                                    .font(.caption2)
                                    .foregroundStyle(DesignSystem.textTertiary)
                            }
                            .padding(.vertical, 6)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(DesignSystem.Space.lg)
                .nothingCard()
            }
        }
        .task { viewModel.load() }
    }

    @ViewBuilder
    private func internetGuideSectionDetail(_ section: InternetGuideSection) -> some View {
        List {
            ForEach(section.items) { item in
                VStack(alignment: .leading, spacing: DesignSystem.Space.sm) {
                    Text(item.title)
                        .font(DesignSystem.Typeface.headline)
                        .foregroundStyle(DesignSystem.textPrimary)

                    if let subtitle = item.subtitle {
                        Text(subtitle)
                            .font(DesignSystem.Typeface.caption)
                            .foregroundStyle(DesignSystem.textTertiary)
                    }

                    Text(item.body)
                        .font(DesignSystem.Typeface.subheadline)
                        .foregroundStyle(DesignSystem.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)

                    if let steps = item.steps, !steps.isEmpty {
                        VStack(alignment: .leading, spacing: DesignSystem.Space.xs) {
                            Text("Steps:")
                                .font(DesignSystem.Typeface.subheadline.weight(.semibold))
                                .foregroundStyle(DesignSystem.textPrimary)
                            ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                                HStack(alignment: .top, spacing: DesignSystem.Space.sm) {
                                    Text("\(index + 1).")
                                        .font(DesignSystem.Typeface.subheadline)
                                        .foregroundStyle(DesignSystem.accent)
                                        .frame(width: 20, alignment: .leading)
                                    Text(step)
                                        .font(DesignSystem.Typeface.subheadline)
                                        .foregroundStyle(DesignSystem.textSecondary)
                                }
                            }
                        }
                        .padding(.top, DesignSystem.Space.xs)
                    }
                }
                .padding(.vertical, DesignSystem.Space.sm)
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(section.title)
    }
}
```

- [ ] **Step 2: Commit**

```bash
git add Sources/RealWuhan/Views/InternetGuideView.swift
git commit -m "feat: add InternetGuideView UI"
```

---

### Task 4: Integrate into SurvivalView

**Files:**
- Modify: `Sources/RealWuhan/Views/SurvivalView.swift`

- [ ] **Step 1: Add InternetGuideView to SurvivalView body**

In `SurvivalView.swift`, add `@StateObject private var internetVM = InternetGuideViewModel()` and add `internetSection` between `phrasesSection` and `tipsSection`:

Add the state object after line 85 (`@StateObject private var favStore = FavoritesStore.shared`):
```swift
    @StateObject private var internetVM = InternetGuideViewModel()
```

Add the section in the body VStack (after `phrasesSection` at line 94, before `tipsSection` at line 95):
```swift
                    internetSection
```

Add the task to load data (after `.task { phraseVM.load() }` at line 112):
```swift
            .task { internetVM.load() }
```

- [ ] **Step 2: Add the internetSection view builder**

Add this method after the `phrasesSection` (before `tipsSection`):

```swift
    // MARK: - Internet Guide section

    @ViewBuilder
    private var internetSection: some View {
        VStack(alignment: .leading, spacing: DesignSystem.Space.sm) {
            DesignSystem.sectionLabel("Internet Guide")

            if internetVM.isLoading {
                HStack {
                    ProgressView().tint(DesignSystem.accent)
                    Text("Loading guide…")
                        .font(DesignSystem.Typeface.caption)
                        .foregroundStyle(DesignSystem.textSecondary)
                }
                .padding(.vertical, DesignSystem.Space.sm)
            } else if let error = internetVM.errorMessage {
                Text(error)
                    .font(DesignSystem.Typeface.caption)
                    .foregroundStyle(DesignSystem.warmRed)
                    .padding(.vertical, DesignSystem.Space.sm)
            } else {
                VStack(alignment: .leading, spacing: DesignSystem.Space.sm) {
                    ForEach(internetVM.sections) { section in
                        NavigationLink {
                            internetGuideSectionDetail(section)
                        } label: {
                            HStack {
                                Image(systemName: section.icon)
                                    .font(.subheadline)
                                    .foregroundStyle(DesignSystem.accent)
                                    .frame(width: 28)
                                Text(section.title)
                                    .font(DesignSystem.Typeface.subheadline.weight(.medium))
                                    .foregroundStyle(DesignSystem.textPrimary)
                                Spacer()
                                let count = section.items.count
                                Text("\(count)")
                                    .font(DesignSystem.Typeface.caption2)
                                    .foregroundStyle(DesignSystem.textTertiary)
                                Image(systemName: "chevron.right")
                                    .font(.caption2)
                                    .foregroundStyle(DesignSystem.textTertiary)
                            }
                            .padding(.vertical, 6)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(DesignSystem.Space.lg)
                .nothingCard()
            }
        }
    }

    @ViewBuilder
    private func internetGuideSectionDetail(_ section: InternetGuideSection) -> some View {
        List {
            ForEach(section.items) { item in
                VStack(alignment: .leading, spacing: DesignSystem.Space.sm) {
                    Text(item.title)
                        .font(DesignSystem.Typeface.headline)
                        .foregroundStyle(DesignSystem.textPrimary)

                    if let subtitle = item.subtitle {
                        Text(subtitle)
                            .font(DesignSystem.Typeface.caption)
                            .foregroundStyle(DesignSystem.textTertiary)
                    }

                    Text(item.body)
                        .font(DesignSystem.Typeface.subheadline)
                        .foregroundStyle(DesignSystem.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)

                    if let steps = item.steps, !steps.isEmpty {
                        VStack(alignment: .leading, spacing: DesignSystem.Space.xs) {
                            Text("Steps:")
                                .font(DesignSystem.Typeface.subheadline.weight(.semibold))
                                .foregroundStyle(DesignSystem.textPrimary)
                            ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                                HStack(alignment: .top, spacing: DesignSystem.Space.sm) {
                                    Text("\(index + 1).")
                                        .font(DesignSystem.Typeface.subheadline)
                                        .foregroundStyle(DesignSystem.accent)
                                        .frame(width: 20, alignment: .leading)
                                    Text(step)
                                        .font(DesignSystem.Typeface.subheadline)
                                        .foregroundStyle(DesignSystem.textSecondary)
                                }
                            }
                        }
                        .padding(.top, DesignSystem.Space.xs)
                    }
                }
                .padding(.vertical, DesignSystem.Space.sm)
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(section.title)
    }
```

- [ ] **Step 3: Commit**

```bash
git add Sources/RealWuhan/Views/SurvivalView.swift
git commit -m "feat: integrate Internet Guide into Survival tab"
```

---

### Task 5: Push and trigger CI

**Files:**
- Push to remote

- [ ] **Step 1: Push to remote**

```bash
git push
```

- [ ] **Step 2: Wait for CI to complete**

Check GitHub Actions at https://github.com/old-Dang/realwuhan-app/actions

Expected: Both Test (SPM) and Build (xcodegen) jobs pass.