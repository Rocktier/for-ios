# Third-Party Notices — md4ai

md4ai 1.0 ships with **no GPL / AGPL dependencies** and **no third-party runtime libraries**.
All code under `Packages/All2MDCore/Sources/All2MDCore/`, `Packages/All2MDData/Sources/All2MDData/`,
`Packages/All2MDUI/Sources/All2MDUI/` and the iOS app / Share Extension targets is original Rocktier
implementations. The core modules are ported from the HarmonyOS `all2md` core authored by Rocktier;
the ZIP reader used for DOCX/XLSX/PPTX extraction (`Packages/All2MDData/Sources/All2MDData/ZipArchive.swift`)
is a repo-local pure Swift implementation.

## Dependency policy

- Allowed licenses: MIT, BSD-2/3-Clause, Apache-2.0.
- Forbidden: GPL-2.0 / GPL-3.0 / AGPL-3.0 (e.g. Pandoc, MinerU, Marker).
- Any added dependency must be registered here with its license text and usage site.

## Third-party dependencies in 1.0

None. There are no third-party runtime dependencies in the app, Share Extension, or shared packages.
