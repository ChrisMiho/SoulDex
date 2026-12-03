---
paths:
  - "docs/**"
  - "README.md"
  - "CHANGELOG.md"
  - ".github/release-intro.md"
---

# Docs

- `docs/product.md`, `look-and-feel.md` and `technical.md` describe what is built now.
  No change history ("changed after 1.4.0", "we tried X"): that is what git and
  `CHANGELOG.md` are for.
- Player-facing text (README, CHANGELOG, `docs/curseforge/`, the release intro) says what
  players get, never how a workaround works: the soul-name whisper is never described
  there.
- Write for a reader who hasn't seen the code: plain sentences, exact names of settings,
  commands and chat lines as players see them.
- When behaviour changes, update `product.md` and `in-game-checks.md` in the same change.
