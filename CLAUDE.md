# SoulDex

World of Warcraft: Forever addon (Lua 5.1, Interface 16001) for warlocks: every Soul
Shard claims the soul it came from for a collection dex. Saved per character in
`SoulDexDB`.

## Docs

Read the one that fits the task before changing code. A behaviour change is not done
until the docs and the code agree.

- `docs/product.md`: what SoulDex does (the owning description of behaviour).
- `docs/look-and-feel.md`: layout, colours, themes, voice and player-facing words.
- `docs/technical.md`: modules, saved data, the client's restrictions, the claim
  pipeline, the Friends protocol, build gotchas. The code has no comments; the "why"
  lives here.
- `docs/in-game-checks.md`: what only the game can check.
- `docs/backlog.md`: open problems and unbuilt ideas.
- Work in progress may use `docs/superpowers/specs|plans/`; once built, fold it into the
  docs above and delete it.

## Commands

Run from the repo root. On Windows, `.sh` scripts need Git Bash; on macOS the build
needs `brew install bash`.

| Task | Command |
|------|---------|
| Install tools (once) | `luarocks --lua-version 5.1 install luacheck` and `... install busted` |
| Lint | `luacheck .` |
| Unit tests | `busted` |
| One test file | `busted spec/Dex_spec.lua` |
| Build, zip and install into the game | `scripts/build.sh` |
| Build and zip only | `scripts/build.sh --no-install` |
| Redraw the rank emblems | `scripts/art/render.sh` (Chrome, Python 3 with Pillow) |
| Regenerate raid data | `luajit scripts/gen_raids.lua <path to classicNpcDB.lua>` |
| Regenerate dungeon data | `luajit scripts/gen_dungeons.lua <path to classicNpcDB.lua>` |
| Regenerate the named list | `luajit scripts/gen_named.lua <classicNpcDB.lua> <classicQuestDB.lua> <classicItemDB.lua>` |

Lint and tests must pass before work is done; the Stop hook (`.claude/hooks/check.sh`)
runs both when Lua files changed, and CI runs them on `main`, pull requests and tags.

## Conventions

- No comments in Lua code (`spec/Source_spec.lua` fails on one; `luacheck:` directives
  are allowed). Put the "why" in `docs/technical.md`.
- Every file starts with `local addonName, ns = ...` (or `local _, ns = ...`); share
  through `ns`, never new globals.
- Pure modules call no WoW API and are tested through `LoadAddonFile`; frames, events,
  timers, chat and every WoW call stay in game-facing files.
- Declare every WoW API used in `.luacheckrc` `read_globals`, every global created in
  `globals`.
- New `src/` files go in `SoulDex.toc` above `src\Init.lua`, and are left out of builds
  until `git add`ed.
- Player messages go to the player's own chat frame (`ns.Print`) only; the exceptions
  are guild announcements and the hidden `SDX1:` self-whispers.
- Never record a wrong name in the dex: when in doubt, record nothing or an Unknown soul.
- Tabs for Lua indentation (`.editorconfig`).
- Add a line under `## [Unreleased]` in `CHANGELOG.md` for each player-facing change.

## Gotchas

- The client blocks the combat log and returns secret values: never register
  `COMBAT_LOG_EVENT_UNFILTERED`; check every API value with `ns.Capture.readable` /
  `plainString` / `plainNumber` first.
- The packager replaces the version token `@project-version@` in every file: never
  write it in `src/`.
- `src/RaidData.lua`, `src/DungeonData.lua`, `src/NamedData.lua` and `art/*.tga` are generated: never hand-edit them.
- Libraries come only from `.pkgmeta` externals and `embeds.xml`; never commit `Libs/`.
  The build needs `svn` (LibDBIcon).
- `scripts/build.sh` fails inside a git worktree ("No Git, SVN, or Hg checkout found");
  build from the main checkout.
- `scripts/probe/` is a throwaway diagnostic addon, never shipped or linted.

## Players and the public page

- No Pokémon names or art anywhere players see it (CurseForge trademark rules); "dex"
  alone is fine.
- Anything that needs the game client: finish what tests cover, then give the user the
  exact checks from `docs/in-game-checks.md` (add new ones there) and what they should
  see.

## Releases

- Do not tag or push unless asked. Steps and conditions are in the `/release` skill.
- The tag's name decides who gets the build: `-alpha.N` GitHub only, `-beta.N` also
  CurseForge beta, a plain version everyone. Nothing reaches CurseForge that the user
  has not played, so cut a beta or release only when they say they have. Everyday
  testing is `scripts/build.sh`, no tag.
- Commit with the GitHub no-reply address; write no local paths or emails into the repo.
