# Store screenshot workflow (annotated)

Derived from `商店标注式截图设计准则.md` for the Rocktier iOS apps.

## Pipeline

1. **Raw screenshots** — CI `screenshots` job (`workflow_dispatch`) boots a 6.9" simulator, runs the app's `*ScreenshotUITests`, and uploads `*-screenshots`.
2. **Manifest** — `manifest.json` is the single source of truth: per-app accent/background/brand, and per-shot `file`, `source`, two-line `title` (`<mark>` highlights the keyword), `caption`, `badge`, optional `ring` and `badgePos`.
3. **Render** — `python3 store-assets/render.py boneandink` composes 1320×2868 PNGs with `template.html` through Edge headless:
   - crops the top status bar / bottom home indicator from raw shots,
   - light paper canvas, one accent colour, huge two-line headline, real UI close-up, ≤2 annotations,
   - shot 05 is the shared black/white family promise card (also copied to `family/05-family.png`).
4. **Self-check** — verify 1320×2868, title/number matches the UI state, no test/temp strings, no platform names, no trial-day counts; re-read uploaded assets after ASC upload.

## Apps

- `boneandink`: 01 Explore, 02 Glyph detail, 03 Radicals, 04 Share, 05 Family promise; `paywall-review.png` is the raw 6.9" Paywall capture for IAP review.
- `md4ai`: 01 Home, 02 Reader, 03 Audit, 04 Paywall, 05 Family promise; `paywall-review.png` is the raw 6.9" Paywall capture for IAP review.
- Add Longown / Deeplog / RealWuhan by adding entries under `manifest.json` and copying their raw shots to `store-assets/<slug>/raw/`; `accent` drives the single highlight colour.

## Commands

```bash
python3 store-assets/render.py boneandink
python3 store-assets/render.py boneandink --shots 01-explore.png,05-family.png
```

Raw screenshots arrive from each app's CI artifact; do not fabricate UI states or numbers in the template.
