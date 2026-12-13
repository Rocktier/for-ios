# RealWuhan

A fully offline iOS companion for travelers in Wuhan. All articles, places, tips and guides ship inside the app bundle. `https://realwuhan.com` is only used for optional links opened in Safari.

## Current Status

- SwiftUI app with Home, Stories, Places, Survival, Plan, and Settings.
- Offline content is bundled in the app and seeded into a local cache on launch.
- Article detail renders typed body blocks (heading, paragraph, list, quote, table, photo) from bundled JSON, with all 345 photographs compressed into the app.
- No network requests are made by the app; there is no download, refresh, or sync code path.
- Trip planner ships on the Plan tab: create multi-day itineraries, add places per day, persisted locally.
- Content generation scripts rebuild the bundled package from the website repo.
- CI builds unit and UI tests with xcodebuild on every push, then produces a Release IPA and light/dark simulator screenshots as artifacts.

## Requirements

- macOS with Xcode installed.
- The project targets iOS 17.0 and compiles in Swift 5 language mode.
- For simulator runs, install an iOS Simulator runtime in Xcode first if no destination is available.

## Quick Start

1. Open `RealWuhan.xcodeproj` in Xcode.
2. Install an iOS Simulator runtime if Xcode says no destinations are available.
3. Select an iOS 17.0 simulator or connected device.
4. Press Run to launch the app.

If you see only "No destination," use Xcode > Settings/Preferences > Platforms to install a simulator runtime, then rerun.

## Content

Bundled content lives in `content/v2026.08.08/`. The directory name is only a bundle path and is kept stable; the real package version is `contentVersion: 20261202` in `content-manifest.json`.

- `content-manifest.json` lists the current package, version, and latest articles.
- `articles.json`, `places.json`, and `tips.json` provide offline-ready data.
- `articles/<slug>.json` stores typed body blocks, bundled photo paths and a `canonicalURL` used only for Safari links.
- `images/` holds compressed WebP derivatives of the website photography, flattened into the bundle at build time.

To refresh bundled content from the website repo, see `CONTENT_SYNC.md`.

## Content First Principles

- Fully offline by design; no connectivity is required after installation.
- `canonicalURL` is the single source of truth for external links.
- `website` stays `https://realwuhan.com`.
- Keep article detail text offline-readable without depending on images, maps, or remote downloads.

## Docs

- `SETUP.md` — local open/run steps and simulator notes.
- `CONTENT_SYNC.md` — how to regenerate bundled content from the website repo.
- `PLAN.md` — implementation roadmap and verification checklist.
