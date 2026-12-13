# Content Generation

This app ships with a fully offline content package under `content/v2026.08.08/`.
The website is the editorial source; generated text is bundled into the app binary.

> The sync generator now parses post frontmatter more carefully, so quoted descriptions, tag arrays,
> and multiline fields no longer truncate the article list. Regenerate after changing website copy.

## Regenerate Bundled Content

This project includes one self-contained content generator.

### Node.js

```bash
cd "/Users/danglei/Documents/vibe coding/iOS/realwuhan-app"
npx tsx scripts/generate-content-package.ts
```

### TypeScript

```bash
cd "/Users/danglei/Documents/vibe coding/iOS/realwuhan-app"
npx tsx scripts/generate-content-package.ts
```

The command rewrites:

- `content/v2026.08.08/articles/`
- `content/v2026.08.08/articles.json`
- `content/v2026.08.08/places.json`
- `content/v2026.08.08/tips.json`
- `content/v2026.08.08/content-manifest.json`
- `content/v2026.08.08/images/` (compressed WebP per post)

The generator shells out to `cwebp` (Homebrew: `brew install webp`). Covers are
written at 720px/q68, inline shots at 620px/q58; a missing `cwebp` skips the
image rather than shipping a broken reference.

The generator pulls article markdown from the local website repo at `/Users/danglei/Documents/vibe coding/武汉对外/src/content/posts/`.
It preserves `canonicalURL`, description text, tags, and dates from post frontmatter when present; otherwise it falls back to `https://realwuhan.com/posts/<slug>.html`.
Article bodies are split into typed blocks (`heading` with `level`, `paragraph`,
`list` / `listOrdered` with `items`, `quote`, `table` with `items`, `image` with a
bundled path plus `caption`, `code`, `divider`). Rendering a 20k-character post as
one `text` block cost a full SwiftUI layout pass and dropped every heading, list
and table, so do not collapse the blocks back.

Internal links (`/posts/...`, `realwuhan.com/...`) are reduced to their label
because they cannot be opened offline. External links keep their markdown.

An editor's `_Last checked: YYYY-MM-DD_` opener becomes the `lastChecked` field
and is shown in the article header; the disclaimer text that follows it stays in
the body.

`content-manifest.json` carries index metadata only. It must not inline article
bodies: that duplicated ~1MB already present under `articles/`.

## Rebuild the App

1. Run the generator above after changing website copy.
2. Open `RealWuhan.xcodeproj` in Xcode.
3. Build and run. All content comes from the bundle.

## Content Contracts

- `canonicalURL` is the single source of truth for external links.
- `website` stays `https://realwuhan.com`.
- Keep article detail text in offline-ready form; do not require media downloads for MVP reading.
