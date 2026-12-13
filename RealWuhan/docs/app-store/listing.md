# App Store Listing — RealWuhan

Copy for App Store Connect. Character limits noted per field.

## Name (30)

```
RealWuhan: Offline Wuhan
```
23 characters. Keeps the brand plus the single most important keyword.

## Subtitle (30)

```
Wuhan guide that works offline
```
30 characters.

## Promotional text (170)

```
101 local stories, 40 places, metro, phrases and a day planner — all inside the app. No signal, no account, no roaming bill.
```

## Keywords (100)

```
wuhan,china travel,offline guide,hubei,yellow crane tower,metro,street food,itinerary,chinese phrases
```
99 characters, comma separated, no spaces after commas.

## Description

```
Wuhan is a city of two rivers, three towns and a breakfast culture that starts at five in the morning. RealWuhan is a guide written from the street, and it works with the phone in airplane mode.

Everything is inside the app. There is no download step, no account, no subscription, and no data charge when you land.

WHAT IS INSIDE

101 stories about the city — what guo zao actually costs, how to order hot dry noodles, why Hankou looks the way it does, where to go when it rains for a week.

40 places with the details that matter on the ground: opening hours, ticket prices, which metro exit, how long to allow, whether English is spoken, and what locals actually pay with.

A metro map that does not need a connection.

A phrasebook with the characters you can point at, plus pinyin for the ones you want to say.

An offline map of central Wuhan, drawn from open data bundled in the app.

A day planner: build a trip, add places to each day, then share it as plain text with whoever you are travelling with.

Practical guides — arrival, SIM cards and payment apps, weather month by month, what to eat, what to avoid.

WHO IT IS FOR

First-time visitors who want to understand the city rather than tick off a list. Long-stay travellers who are tired of guessing. Anyone who has stood in a queue with no signal, trying to remember whether the museum closes on Mondays.

A NOTE ON ACCURACY

Prices and opening hours change. Every story carries the date it was last checked on the ground, and marks what is a personal observation rather than an official figure. The app is honest about what it does not know.

No tracking. No advertising. No account.
```

## URLs

| Field | Value |
|---|---|
| Support URL | `https://realwuhan.com/about.html` |
| Marketing URL | `https://realwuhan.com` |
| Privacy Policy URL | `https://rocktier.github.io/realwuhan-app/privacy.html` |

Use the GitHub Pages URL for submission: it is live and states the app collects
no personal data. `https://realwuhan.com/app-privacy.html` is the long-term
home for the same page (source in the site repo), but the site deploy is
blocked on an expired Vercel CLI token; switch the ASC URL once it is live.
The site-wide `/privacy-policy.html` covers the website (analytics and ads)
and must not be used for the app.

## Category and rating

- Primary category: Travel
- Secondary: Reference
- Age rating: 4+ (no objectionable content, no user-generated content, no ads)

## Screenshots

App Store requires at least three per device size. CI already produces the
content, but App Store screenshots must be composed with captions rather than
raw simulator dumps.

| Order | Screen | Caption |
|---|---|---|
| 1 | Home with featured story | "101 stories from the street" |
| 2 | Article body with photo | "Written on the ground, checked in person" |
| 3 | Places list | "40 places with hours, tickets and metro exits" |
| 4 | Offline map | "The whole city, no signal required" |
| 5 | Place detail | "What locals actually pay with" |
| 6 | Plan tab | "Build a trip, share it as text" |

Required sizes: 6.9" (1320×2868) and 6.5" (1284×2778). The CI screenshot job
now boots a Pro Max device, so `simctl` captures land at 1320×2868 and can be
uploaded as-is. Raw captures still carry no captions — if a composed set is
wanted later, the same files only need a caption band on top.

## Review notes

Paste `docs/app-review-notes.md` into App Review Information → Notes.
