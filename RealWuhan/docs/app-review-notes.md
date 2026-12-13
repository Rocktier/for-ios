# App Store Review Notes

Paste the section below into App Store Connect → App Review Information → Notes
for every submission. This version directly addresses the Guideline 5.6 rejection
of build 23 (and the earlier 5.6 rejections of builds 2 and 21).

---

## Response to Guideline 5.6 (build 1.0 (24))

We have re-audited the app specifically against Guideline 5.6.

1. **Nothing is hidden or review-specific.** The App Store binary contains no
   debug launch arguments, no reviewer detection, no unlock codes, no remote
   flags and no feature that appears only after approval. Every screen in the
   app is reachable from the five tabs with a normal launch.
2. **The map now shows the provider logo as well as the required OpenStreetMap
   attribution.** The previous build hid the MapLibre logo; that was the only
   view hidden anywhere in the UI, and it is now visible. Nothing else in the
   interface is hidden or conditionally suppressed.
3. **Screenshots match the shipping app.** They are captured from the same
   five-tab UI, with no pre-seeded private state: Home, Stories, Places
   (including the offline map), Survival, Plan and Settings are all reachable in
   a normal run. A trip shown on the Plan tab is created in the app itself.
4. **No environment-based differences.** The app behaves identically in every
   offered region and on every supported device. There is no different content
   for reviewers, new users, or specific locales.
5. **No hidden monetisation.** There is no in-app purchase, subscription, promo
   code, account or gated content of any kind.

If a specific screen or behavior still looks intentionally concealed, please
name the screen or send a screenshot and we will remove or clarify it
immediately. We are also glad to join a call and walk through the app live.

---

## Notes for the reviewer

RealWuhan is a fully offline city guide for travellers in Wuhan. Nothing in the
app requires a network connection, an account, a purchase or an unlock code.

**No hidden or reviewer-only behavior.** The previous build kept debug launch
arguments in the App Store binary. They were used only to capture CI screenshots,
but one of them pre-filled the Plan tab. That was a mistake. In this build every
`-UITest*` path is wrapped in `#if DEBUG` and is compiled out of the App Store
binary. The release pipeline now fails the build if any `-UITest*` string is found
in the shipped executable. There are no environment switches, unlock codes,
reviewer-only modes, or different content for different users.

**No network access.** The app makes no HTTP requests. Every article, place,
phrase, metro line, tip and photo is compiled into the app bundle at build time
and loaded from disk. There is no download, refresh, sync or "restore" code
path, and no server-side gating: what you see on first launch is the complete
product.

**No server-gated functionality.** Content is not fetched per user and there is
no feature that becomes available after approval. Place data, article bodies and
all 345 photographs ship inside the binary.

**No account, no purchase, no subscription.** The app has no sign-in, no in-app
purchase, no subscription and no advertising SDK.

**Location, if you allow it.** The Places tab offers a "Nearest first" sort. If
you grant When In Use permission the app reads a single location fix to compute
distances; it never requests continuous location, never records a location
history and never transmits anything. Declining the prompt leaves every screen
fully usable.

**External link.** Article detail has an "Open on realwuhan.com" button. It opens
the same article in Safari for readers who want the full web version with
comments and updates. It is a plain `openURL` call to a public web page, not an
account portal, store, or unlock mechanism. The app remains complete without it.

**Suggested test path.** Launch the app normally, with no launch arguments or
special setup. Walk the five tabs: Home, Stories, Places, Survival, Plan. Open
any story from Stories to check body rendering and photography, then visit Plan
and create a trip to check the local itinerary planner. Enabling Airplane Mode
changes nothing except that the optional realwuhan.com link stops loading.

---

## Build metadata to verify before upload

- `CFBundleVersion` must equal the value of `CURRENT_PROJECT_VERSION` in
  `project.yml`. XcodeGen rewrites `RealWuhan/Info.plist`, so the plist must
  reference `$(CURRENT_PROJECT_VERSION)` rather than a literal number.
- `RealWuhan/PrivacyInfo.xcprivacy` must be present in the app bundle. It
  declares the UserDefaults (CA92.1) and file-timestamp (C617.1) required-reason
  APIs. Missing it produces ITMS-91053 on upload.
- Export compliance is already answered in the plist
  (`ITSAppUsesNonExemptEncryption = false`).
