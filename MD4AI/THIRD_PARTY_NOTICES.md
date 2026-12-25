# Third-Party Notices — md4ai

md4ai 1.0 ships with **no GPL / AGPL dependencies** and no third-party code copied into `All2MDCore`.
The core modules under `Packages/All2MDCore/Sources/All2MDCore/` are original Rocktier implementations ported
from the HarmonyOS `all2md` core authored by Rocktier.

## Dependency policy

- Allowed licenses: MIT, BSD-2/3-Clause, Apache-2.0.
- Forbidden: GPL-2.0 / GPL-3.0 / AGPL-3.0 (e.g. Pandoc, MinerU, Marker).
- Any added dependency must be registered here with its license text and usage site.

## Planned dependencies (to be registered when integrated)

| Dependency | License | Usage | Status |
|---|---|---|---|
| weichsel/ZIPFoundation | MIT | ZIP extraction for DOCX/XLSX/PPTX on the Phase 2 platform layer (Phase 1 sample tests use a repo-local pure Swift ZIP reader) | Planned for Phase 2 |
