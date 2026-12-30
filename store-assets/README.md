# Store screenshot workflow (annotated, v2)

Derived from `商店标注式截图设计准则.md` for the Rocktier iOS apps.

## Pipeline

1. **Raw screenshots** — CI `screenshots` job (`workflow_dispatch`) boots a 6.9" simulator, runs the app's `*ScreenshotUITests`, and uploads `*-screenshots`. Raw files live in `store-assets/<slug>/raw/`.
2. **Manifest** — `manifest.json` is the single source of truth. Per app: `mark`, `brand`, `slogan`, `footer`, `accent`, optional `logo` (image path used instead of the text `mark`), `ring` / `ring_width` / `ring_glow` / `on_accent` / `num_ink` / `background` / `ink` / `secondary` / `stage_border` / `stage_shadow`, and `annot_style` (`"rings"` default; `"text"` drops all rings/tags and renders the numbered legend at the top-left, under the headline). Per shot:
   - `file`, `source` (raw path relative to `store-assets/`),
   - `crop: [x, y, w, h]` — a close-up of the raw capture in raw pixels (never the whole screen unless it earns it),
   - `title` — two lines, `<mark>…</mark>` highlights the keyword (keep the trailing period inside the mark),
   - `caption` — one supporting line, only claims the pixels can prove,
   - `anns: [{box: [x, y, w, h], label, shape?, at?, tag?}]` — boxes in the same raw-pixel space as `crop`; `shape: "circle"` for round UI; `at: "tl|tr|bl|br"` picks the corner the numbered badge sits on; `tag: [x, y]` pins the badge at an exact raw coordinate when every corner would cover UI. Under `annot_style: "text"` the `box`/`tag` are ignored and only `label` is used.
3. **Render** — `python3 store-assets/render.py <slug>` composes 1320×2868 PNGs with `template.html` through Edge headless: crops each raw, scales the stage to fit 1140×2120, converts boxes to stage percentages, and lays out numbered ring + legend + caption + `NN / NN` footer. It refuses crops or annotations that cross the crop edge.
4. **Self-check** — verify 1320×2868, every ring hugs the element it names, no ring crosses text, title/caption match what the UI actually shows, no platform names, no trial-day counts, no offline/cloud claims the app does not make; re-read uploaded assets after ASC upload.

## Apps

- `boneandink` (5): brand mark is the app icon (`boneandink/logo.png`). 01 Explore, 02 Glyph detail, 03 Radicals, 04 Share, 05 Paywall preview + unlock. Thin 4px rings so the red annotation does not read as app UI. `paywall-review.png` is the raw 6.9" Paywall capture for IAP review.
- `longown` (5): brand mark is the app icon (`longown/logo.png`). 01 Items, 02 Item detail (coffee equivalent, decay curve), 03 Share (hide price, 3:4/9:16), 04 Insights (daily burn, milestones), 05 Paywall. `annot_style: text` — numbered legend top-left, no rings.
- `deeplog` (6): brand mark is the app icon (`deeplog/logo.png`). 01 Home ring, 02 Timer + ambient sound, 03 Project detail, 04 Insights (annual rings, 30-day free heatmap), 05 Session poster, 06 Paywall. `annot_style: text` — numbered legend top-left, no rings.
- `realwuhan` (6): brand mark is the app icon (`realwuhan/logo.png`, cropped from AppIcon-1024). 01 Home (SOS card, Yangtze sunset card), 02 Place detail (Show to driver, Visited / Stamp), 03 Driver card (Chinese name, tap-to-hear phrases, Speak/Copy), 04 Plan (Wuhan Passport, classic routes), 05 Survival (start-here guides, metro lines), 06 Map (pinned places).

## Commands

```bash
python3 store-assets/render.py boneandink
python3 store-assets/render.py longown --shots 02-detail.png,03-share.png
python3 store-assets/render.py realwuhan
```

Raw screenshots arrive from each app's CI artifact; do not fabricate UI states or numbers in the template.
