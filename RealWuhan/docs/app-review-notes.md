# App Store Review Notes

Paste this into App Store Connect -> App Review Information -> Notes for every
submission.

---

## Response to Guideline 5.6 (build 1.1 (29))

We re-audited RealWuhan against Guideline 5.6 and fixed the issues we could
identify.

1. **Nothing is hidden or review-specific.** The shipping binary has no debug
   launch arguments, no reviewer detection, no unlock codes, no remote flags,
   and no feature that unlocks after approval. Every screen is reachable from
   the five tabs on a normal launch. The release pipeline now scans the binary
   and fails the build if any UI-test identifier remains.
2. **All displayed content is verifiable.** We removed one unverifiable place
   listing (吉灵街夜市 / Jiling Street night market) that was not a fixed,
   checkable destination, and re-checked the remaining 39 places. There are no
   placeholder or fabricated listings. All 345 photographs are bundled in the
   app.
3. **The map shows the provider logo and OpenStreetMap attribution.** Nothing
   in the map view hides those elements.
4. **Screenshots match the shipping app.** They show the same five-tab UI and
   the default Plan screen (empty trip list with route templates) as seen on a
   fresh launch, with no pre-seeded private state.
5. **No environment-based differences and no hidden monetisation.** Behaviour
   is identical across regions and supported devices. There is no in-app
   purchase, subscription, promo code, account or gated content.

If a specific screen or behaviour still looks concealed, please tell us the
screen or send a screenshot and we will fix or explain it. We are happy to walk
through the app live.

---

## Notes for the reviewer

RealWuhan is a fully offline city guide for travellers in Wuhan. Nothing
requires a network connection, an account, a purchase or an unlock code.

**No hidden or reviewer-only behaviour.** Every `-UITest*` path is wrapped in
`#if DEBUG` and compiled out of the App Store binary. The release pipeline fails
the build if any UI-test identifier is found in the executable. There are no
environment switches, reviewer-only modes or per-user content.

**No network access or server gating.** The app makes no HTTP requests. Every
article, place, phrase, metro line, tip and photo is compiled into the bundle
and loaded from disk. There is no download, refresh or sync path, and no
content becomes available after approval.

**No account, purchase or subscription.** There is no sign-in, in-app purchase,
subscription or advertising SDK.

**Location, if allowed.** The Places tab offers "Nearest first". With When In
Use permission the app reads a single location fix to compute distances; it
never requests continuous location, never records history and never transmits
anything. Declining leaves all screens usable.

**External link.** Article detail has an "Open on realwuhan.com" button. It
opens the same public article in Safari via `openURL`; it is not an account
portal, store or unlock mechanism. The app is complete without it.

**Suggested test path.** Launch normally with no arguments. Walk Home, Stories,
Places, Survival and Plan. Open a story, then create a trip on Plan. Airplane
Mode changes nothing except that the optional realwuhan.com link stops loading.

---

## Build metadata to verify before upload

- `CFBundleVersion` equals `CURRENT_PROJECT_VERSION` in `project.yml`.
- `CFBundleShortVersionString` equals `MARKETING_VERSION` (`1.1`).
- `RealWuhan/PrivacyInfo.xcprivacy` is in the bundle (UserDefaults CA92.1 and
  file-timestamp C617.1 required-reason APIs).
- `ITSAppUsesNonExemptEncryption = false` is in the plist.
