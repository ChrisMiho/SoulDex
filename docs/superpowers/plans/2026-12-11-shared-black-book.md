# Shared Black Book Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Turn the Black Book into the warlocks' shared kill-on-sight list: bounties carry details, fill themselves from open-world deaths, merge per target, mark Most Wanted, and warn when a listed player is near.

**Architecture:** The bounty row gains optional detail fields that travel on the wire. The timed whole-book broadcast is replaced by single-row messages plus a fingerprint that lets a copy ask one poster for their book. Pure logic stays in `BlackBook`, `BookView` and `Comm` with busted tests; `BookNet`, `UIBook`, `FightWatch` and `Capture` hold the game calls.

**Tech Stack:** Lua 5.1, WoW addon API (Interface 16001), AceComm-3.0, busted, luacheck.

**Spec:** `docs/superpowers/specs/2026-12-11-shared-black-book-design.md`. Read it with `docs/technical.md` sections "Black Book", "Friends" and "Who killed you".

## Global Constraints

- No comments in Lua (`spec/Source_spec.lua` fails on one). Tabs for indentation.
- Every file starts with `local _, ns = ...`; share through `ns`, no new globals.
- Pure modules (`BlackBook`, `BookView`, `Comm`, `Foes`) call no WoW API.
- Every WoW API used is declared in `.luacheckrc` `read_globals`.
- Every API value is checked with `ns.Capture.readable` / `plainString` / `plainNumber` before use; an unreadable value takes the safe side.
- Wire numbers are whole numbers 0 to 999,999,999; times are seconds since `Comm.EPOCH`.
- All sends go through `Net.sendTo` / `Net.broadcast`; check `Net.locked()` first and `Net.sendOutcome` in the callback.
- Never record a wrong name: when in doubt, add nobody.
- Player messages only through `ns.Print`.
- Each task updates `docs/product.md`, `docs/technical.md`, `docs/look-and-feel.md` (when words or layout change) and `docs/in-game-checks.md`, and adds a line under `## [Unreleased]` in `CHANGELOG.md` for a player-facing change. Docs describe what is built now, with no history. Changelog lines say what players get, never how.
- Each task ends with `luacheck .` and `busted` both clean.
- Limits: 15 hand-posted open rows (`MAX_OPEN`), 200 automatic (`MAX_AUTO`), reason 40 bytes, name and guild 48 bytes, alert gap 300 s, ask gap 60 s per poster, answer gap 30 s per asker, dirty whole-book broadcast gap 300 s, ask window 120 s.
- Do not tag, push or build a release. `scripts/build.sh` must run from the main checkout, not a worktree.

## Review Focus

1. Two copies that can never agree on one poster's rows (a row ahead of the receiver's clock): the receiver asks once per `H` value, never every minute. Test in Task 5.
2. A battleground death whose killer is named after leaving: nobody is added. Test in Task 6.
3. An automatic list where every row is protected: the new killer is not added and nothing is dropped. Test in Task 6.
4. A book from an older copy (6-field lines) and a 13-field line with empty optional fields: both merge, no field becomes an empty string or 0 in the stored row. Tests in Tasks 1 and 2.
5. One soul claiming a Most Wanted target with three posters: one popup, not three, and it shows although the target stops being Most Wanted after the first claim is applied. Test in Task 9.

---

### Task 1: Detail fields on the row

**Files:**
- Modify: `src/BlackBook.lua`
- Test: `spec/BlackBook_spec.lua`

**Interfaces:**
- Produces: row fields `class` (upper-case token), `level` (1..255), `race` (letters and single spaces, 32 bytes), `guild` (cleaned like a reason, 48 bytes), `kills` (whole, >= 1), `last` (positive time), `auto` (`true` or absent).
- Produces: `BlackBook.cleanDetails(t) -> table` holding only the valid fields above.
- Produces: `BlackBook.post(book, me, target, now, reason, details)`; `details` is a table or nil and replaces the old `class` argument.
- Produces: `mergeBook` result gains `updated` (count of rows whose reason or details changed).

- [ ] **Step 1: Failing tests**

```lua
it("keeps valid details and drops bad ones", function()
	local d = B.cleanDetails({ class = "ROGUE", level = 38, race = "Night Elf", guild = "Some|Guild", kills = 2, last = T, auto = true })
	assert.same({ class = "ROGUE", level = 38, race = "Night Elf", guild = "SomeGuild", kills = 2, last = T, auto = true }, d)
	assert.same({}, B.cleanDetails({ class = "rogue", level = 0, race = "Orc1", guild = "", kills = 0, last = -1, auto = "yes" }))
end)
it("posts with details", function()
	local b = B.post(book, "Me", "Stabby", T, nil, { class = "ROGUE", level = 38 })
	assert.equal("ROGUE", b.class)
	assert.equal(38, b.level)
end)
it("normalise keeps the detail fields", function() ... assert.equal(38, book.list["Me:1"].level) end)
it("a merged book row keeps class and details", function()
	B.mergeBook(book, "Ann", { { id = 5, target = "Stabby", posted = T, class = "ROGUE", guild = "Bad" } }, T + 1)
	assert.equal("ROGUE", book.list["Ann:5"].class)
end)
it("the poster's later book replaces reason and details", function()
	-- merge once with reason "a", level 30; merge again with reason "b", level 31
	assert.equal("b", row.reason); assert.equal(31, row.level); assert.equal(1, result.updated)
end)
it("a claim learned from someone else keeps no details", function() ... end)
```

- [ ] **Step 2:** `busted spec/BlackBook_spec.lua`, expect the new tests to fail.
- [ ] **Step 3:** Implement. `cleanRow` copies `cleanDetails(row)` into its output; `FIELDS` gains the six new names; `post` takes `details`; `mergeBook` stops clearing `class` and, for an existing open row with the same `target` and `posted`, copies `reason` and every detail field from the incoming row (absent incoming field clears it) and counts `updated`. `applyClaim` with `allowNew` still stores no details.
- [ ] **Step 4:** Update callers of `B.post` (`BookNet.post` passes `details` through; `UIBook.clickSuggestion` passes `{ class = row.class }`; `BookNet.postTarget` passes `{ class = info.class }`). Run `luacheck .` and `busted`, expect clean.
- [ ] **Step 5:** Commit `feat: bounty rows hold class, level, race, guild and kill count`.

### Task 2: Wire lines carry the details

**Files:**
- Modify: `src/Comm.lua`
- Test: `spec/Comm_spec.lua`

**Interfaces:**
- Produces: a book line of 13 tab-separated fields: `id, target, posted, reason, claimer, claimedAt, class, level, race, guild, auto, kills, last`. Absent text is empty, absent numbers and `auto` are `0`; `auto` true is `1`; `last` is a wire time.
- Produces: `Comm.bookLine(row) -> string | nil` (exported; nil when the row cannot be encoded).
- Produces: `Comm.decodeBook` accepts lines of 6 or 13 fields; any other count makes the book unreadable. Empty text and `0` decode to absent fields.

- [ ] **Step 1: Failing tests**

```lua
it("round-trips a row with details", function()
	local row = { id = 5, target = "Stabby", posted = T, reason = "camper", class = "ROGUE", level = 38, race = "Night Elf", guild = "Bad", auto = true, kills = 3, last = T - 60 }
	assert.same({ row }, Comm.decodeBook(Comm.encodeBook({ row })))
end)
it("a row without details decodes with no empty fields", function()
	local rows = Comm.decodeBook(Comm.encodeBook({ { id = 5, target = "Stabby", posted = T } }))
	assert.same({ id = 5, target = "Stabby", posted = T }, rows[1])
end)
it("still reads a 6-field line", function()
	assert.equal("Stabby", Comm.decodeBook("B\t1\n5\tStabby\t" .. (T - Comm.EPOCH) .. "\t\t\t0")[1].target)
end)
it("refuses a 7-field line", function() assert.is_nil(Comm.decodeBook("B\t1\n5\tStabby\t9\t\t\t0\tROGUE")) end)
```

- [ ] **Step 2:** Run, expect fail.
- [ ] **Step 3:** Implement with the existing `clean`, `int`, `wireTime`, `readTime`, `text` helpers.
- [ ] **Step 4:** `luacheck .` and `busted`, expect clean. Update the wire section of `docs/technical.md`.
- [ ] **Step 5:** Commit `feat: Black Book lines carry the target's details`.

### Task 3: Capture details when posting, and show them

**Files:**
- Modify: `src/BlackBook.lua`, `src/BookNet.lua`, `src/BookView.lua`, `src/UIBook.lua`
- Test: `spec/BlackBook_spec.lua`, `spec/BookNet_spec.lua`, `spec/BookView_spec.lua`

**Interfaces:**
- Produces: `BlackBook.killsOn(db, target) -> n, last`: recap-pinned deaths only, the sum over entries whose cleaned name is `target` of `deaths` (dex, time `died`) and `count` (`db.killers`, time `last`); `0, nil` when none.
- Produces: `BookNet.details(target, info) -> table`: `class`, `level`, `race`, `guild` from `info` (a `Capture.readUnit` result) when given, else from `B.dexEntry` (`class`, `lastLevel`, `race`, `guild`); `kills`, `last` from `killsOn`. Passed through `B.cleanDetails`.
- Changes: `BookNet.post(text, reason, extra)` merges `extra` (for a suggestion: `{ class = row.class }`) under `BookNet.details`.
- Changes: `BookView.detailLines(b, me, entry, fmt, classColors, classNames)` takes level, race, class and guild from the bounty first, then `entry`; adds a line "Killed <poster>" / "Killed you" with `×N` on the right when `b.kills`.

- [ ] **Step 1: Failing tests**

```lua
it("counts recap deaths from the dex and killers", function()
	local db = { players = { ["Stabby-R"] = { name = "Stabby", deaths = 2, losses = 5, died = T } }, killers = { ["Other-R"] = { name = "Other", count = 1, last = T - 5 } } }
	assert.same({ 2, T }, { B.killsOn(db, "Stabby") })
	assert.same({ 1, T - 5 }, { B.killsOn(db, "Other") })
	assert.same({ 0 }, { B.killsOn(db, "Nobody") })
end)
it("a typed post takes details from the dex", function() ... assert.equal("ROGUE", bounty.class); assert.equal(2, bounty.kills) end)
it("shows a friend's bounty details without a dex entry", function()
	local lines = V.detailLines({ target = "Stabby", poster = "Ann", posted = T, class = "ROGUE", level = 38, race = "Orc", guild = "Bad", kills = 2 }, "Me", nil, fmt, colors, names)
	-- expect a line "Lv 38 Orc Rogue" with right "<Bad>", and a line "Killed Ann" with right "×2"
end)
```

- [ ] **Step 2:** Run, expect fail.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** `luacheck .` and `busted`. Docs: product "Right side, a bounty selected" and "Left list" (class colour now comes from the poster); in-game check "A posts from a target; B sees the name in class colour and Lv/race/class/guild".
- [ ] **Step 5:** Commit `feat: friends see a bounty's class colour and details`.

### Task 4: Edit the reason of your own bounty

**Files:**
- Modify: `src/BlackBook.lua`, `src/BookNet.lua`, `src/BookView.lua`, `src/UIBook.lua`
- Test: `spec/BlackBook_spec.lua`, `spec/BookNet_spec.lua`, `spec/UIBook_spec.lua`

**Interfaces:**
- Produces: `BlackBook.setReason(book, me, key, reason) -> bounty | nil` (own open row only; nil or blank reason removes it; returns nil when unchanged).
- Produces: `BookNet.setReason(key, text) -> bounty | nil`; prints "Bounty reason changed: <name>." and sends the change.
- Produces: `BookView.reasonChanged(b) -> string`.
- UI: a **Reason** button (48 px) right of **Withdraw**, shown when `V.canWithdraw`. Click: put the bounty's reason in `parts.reason`, focus it, set `state.editing = key`. While editing, Enter in the reason box calls `BookNet.setReason`; Escape or any other Black Book click clears `state.editing` and the box. The reason box hint reads "Reason (optional)...".

- [ ] **Step 1: Failing tests** for `setReason` (changes, removes, refuses another poster's row, refuses a claimed row, nil when same), for `BookNet.setReason` (prints the line, one send), and for the UI (button shown only on own open bounty; Enter while editing changes the reason and does not post).
- [ ] **Step 2:** Run, expect fail.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** `luacheck .` and `busted`. Docs: product "Posting" and "Withdrawing"; look-and-feel button widths and the new chat line; in-game check; changelog.
- [ ] **Step 5:** Commit `feat: change the reason of your own bounty`.

### Task 5: Single-row messages and the fingerprint

**Files:**
- Modify: `src/Comm.lua`, `src/Net.lua`, `src/BlackBook.lua`, `src/BookNet.lua`
- Test: `spec/Comm_spec.lua`, `spec/Net_spec.lua`, `spec/BlackBook_spec.lua`, `spec/BookNet_spec.lua`

**Interfaces:**
- Produces: `Comm.encodeRow(row) -> "U\t1\t<13 fields>" | nil`, `Comm.encodeGone(id) -> "X\t1\t<id>"`, `Comm.encodeHash(count, sum) -> "H\t1\t<count>\t<sum>"`, `Comm.encodeRequest("A")`; `Comm.decode` returns `"U", row`, `"X", id`, `"H", { count =, sum = }`, `"A"`.
- Produces: `Comm.bookHash(rows) -> count, sum`: over rows with no `claimedBy` whose `Comm.bookLine` is not nil. Per line `s = sum of byte(i) * ((i % 251) + 1)`, taken mod 999999937; `sum` is the total of the per-line values mod 999999937, so order does not matter.
- Produces: `BlackBook.openRows(book, poster) -> rows`; `BlackBook.mergeRow(book, poster, row, now) -> "added" | "updated" | "same" | "stale" | nil` (nil: refused, ahead, or over the poster's limit; stale: held here as claimed); `BlackBook.removeRow(book, poster, id) -> bounty | nil` (open rows only).
- Changes: `Net.accepts(kind, distribution, added, requested, asked)`: `H`, `U`, `X` as `S`; `A` as `Q`; `B` also on `WHISPER` when `asked`.
- Produces: `Net.expect(name, seconds)`; `OnCommReceived` passes `asked = true` while the window is open.
- `BookNet` behaviour:
  - a post, reason change or details change sends `U` by `Net.broadcast`; a withdrawal sends `X`;
  - a `U` or `X` held by `Net.locked()` or refused sets `state.dirty`; on `Net.hooks.unlocked` and `tick`, a dirty book goes out once as `B` by `Net.broadcast`, at most every 300 s;
  - `H` is broadcast in `Net.hooks.announce` for every `why`, and whispered in `Net.hooks.answered`; count 0 is sent too;
  - on `H` from `name`: if `Comm.bookHash(B.openRows(book, name))` differs, `state.settled[name]` is not this `H`'s `count:sum`, and 60 s have passed since the last ask of `name`: `Net.expect(name, 120)` and whisper `A`;
  - on a whispered `B` from `name`: merge as today, then `state.settled[name] =` the last `H` heard from them;
  - on `A` from `name`: whisper `Comm.encodeBook(B.ownRows(...))`, at most once per asker per 30 s;
  - on `U`: `mergeRow`; "added" and not `auto` and under 10 minutes old prints `V.friendPosted`; "stale" starts gossip as a stale book row does today;
  - on `X`: `removeRow`.
- Removed: `BOOK_HEARTBEAT`, `GROUP_GAP`, `WHISPER_GAP`, `NEWCOMER_SPREAD`, `BookNet.bookDue`, `BookNet.whisperDue`, `BookNet.newcomerDelay`, the newcomer and login book, the book whispered after every `Q` answer.

- [ ] **Step 1: Failing tests.** Comm: round trips of `U`, `X`, `H`, `A`; `bookHash` equal for two orders of the same rows, different when one reason differs, skips claimed and unencodable rows. Net: `accepts` table for the four kinds and for `B` with `asked`. BlackBook: `mergeRow` and `removeRow` results. BookNet:

```lua
it("a post sends one U and no B", ...)
it("a withdrawal sends one X", ...)
it("a matching H asks nobody", ...)
it("a different H whispers A once, and not again within 60 s", ...)
it("after a B that still differs, the same H asks nobody again", ...)   -- Review Focus 1
it("a new H value after that asks again", ...)
it("an A is answered with a whispered B, once per 30 s", ...)
it("a U held under chat lock goes out later as one B", ...)
it("H with count 0 removes nothing but a B answer with no rows removes the open bounty", ...)
it("a U for a row held as claimed is answered with gossip", ...)
```

- [ ] **Step 2:** Run, expect fail.
- [ ] **Step 3:** Implement. Delete the tests of the removed functions.
- [ ] **Step 4:** `luacheck .` and `busted`. Docs: technical "Wire", "Sending" table, "Trust", the Friends kinds table and accept rules; product "Who sees what"; in-game checks for post, withdraw and a friend who logs in later.
- [ ] **Step 5:** Commit `feat: Black Book sends changes and catches up on demand`.

### Task 6: Automatic entries

**Files:**
- Modify: `src/BlackBook.lua`, `src/BookNet.lua`, `src/BookView.lua`, `src/FightWatch.lua`, `src/Capture.lua`, `src/Settings.lua`, `src/Options.lua`, `.luacheckrc`
- Test: `spec/BlackBook_spec.lua`, `spec/BookNet_spec.lua`, `spec/FightWatch_spec.lua`, `spec/Settings_spec.lua`

**Interfaces:**
- Produces: `BlackBook.MAX_AUTO = 200`; `openCount(book, poster)` counts hand-posted rows only; `BlackBook.autoCount(book, poster)`.
- Produces: `BlackBook.wanted(book) -> { [target] = { posters = n, kills = total } }` over open rows with `kills >= 1`, one per poster; `BlackBook.isWanted(book, target) -> boolean` (`posters >= 2`).
- Produces: `BlackBook.killed(book, me, target, now, details) -> bounty | nil, how, dropped`. `how` is `"bumped"` (own open row: `kills + 1`, `last = now`), `"added"` (new `auto` row, `kills = 1`), `"full"` (every automatic row protected; nothing changed) or `"name"`. When full, `dropped` is the removed row: not Most Wanted, fewest `kills`, oldest `last`.
- Produces: `BlackBook.backfill(book, me, db, now) -> added, updated`: sets `kills`/`last` on own open rows from `killsOn`; adds automatic rows for every name with `killsOn >= 1` and no own open row, most kills first, up to `MAX_AUTO`.
- `mergeBook` and `mergeRow` take at most 15 hand-posted and `MAX_AUTO` automatic open rows per poster.
- Produces: `Capture.openWorld() -> boolean`: true only when `IsInInstance` reads plainly as not in an instance.
- Produces: hook list `ns.onKilled`, run by `FightWatch` as `(killer, at, openWorld)` wherever `killedBy` records a death. The held `unnamed` entries store `open` at the death and pass it on.
- Setting `bookAuto` (default true), option label "Add players who kill me to the Black Book".
- `BookNet`: on `ns.onKilled` with `openWorld` and `bookAuto`: `B.killed` with `BookNet.details`; "added" prints `V.autoAdded(b)` = "Black Book: <name> killed you. Added."; sends `U` for the row and `X` for a dropped one. At start, when `db.blackBook.backfilled` is not true: `B.backfill`, set the flag, mark the book dirty when anything changed.
- `BookNet.onBook`: automatic rows in `result.added` never print `V.friendPosted` (test: a merged book with one fresh automatic row prints nothing).
- `BookView`: a row with no reason shows "killed you ×N" (own) or "killed <poster> ×N".

- [ ] **Step 1: Failing tests**

```lua
it("a first kill adds an automatic row", ...)                 -- how == "added", auto, kills 1
it("a second kill bumps the same row", ...)                   -- kills 2, last = now, one row
it("a kill bumps a hand-posted row instead of adding", ...)
it("hand-posted and automatic limits are separate", ...)      -- 15 manual full, auto still added
it("a full list drops the fewest kills, oldest first", ...)
it("a Most Wanted row is never dropped", ...)
it("with every row protected nothing is added or dropped", ...) -- Review Focus 3, how == "full"
it("backfill adds recap deaths once and ignores fight losses", ...)
it("a death in an instance adds nobody", ...)
it("a battleground death named after leaving adds nobody", ...) -- Review Focus 2: unnamed entry with open = false
it("with bookAuto off a death adds nobody", ...)
it("an unreadable IsInInstance is not open world", ...)
```

- [ ] **Step 2:** Run, expect fail.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Measure in the test for `Comm.encodeBook`: 215 rows with full details must stay under 20,000 bytes (about 30 s at `Net.transferTime`'s rate plus slack); if not, lower `MAX_AUTO` and say so in the commit. `luacheck .` and `busted`.
- [ ] **Step 5:** Docs: product "Black Book" (posting, limits, suggestions, chat lines, the switch in Options), "Who killed you"; technical model, hooks, saved data (`blackBook.backfilled`, `settings.bookAuto`); in-game checks (die to an enemy in the open world; die in a battleground; switch off); changelog.
- [ ] **Step 6:** Commit `feat: players who kill you go in the Black Book by themselves`.

### Task 7: One row per target, and Most Wanted

**Files:**
- Modify: `src/BookView.lua`, `src/UIBook.lua`, `src/BookNet.lua`, `src/Tooltip.lua`
- Test: `spec/BookView_spec.lua`, `spec/UIBook_spec.lua`

**Interfaces:**
- Produces: `BookView.targets(book, me, db) -> list` of `{ target, rows (newest first), mine (own row or nil), posters, kills, wanted, class, newest }`, ordered: wanted first (more posters, then more kills), then `newest` descending, then name.
- Changes: `BookView.listRows(book, me, selected, db, classColors)`: one row per open target, `value = target`; right text "Most Wanted" (ACCENT), else "yours", else the single poster, else "N warlocks". The OPEN header's right text is `V.countText(manual, auto)` = "3 / 15 · 41 / 200". Claimed trophies keep `value = B.key(...)`.
- Changes: `BookView.pick(book, selected, me, db)` returns a target group for a target name, or a claimed bounty for a key.
- Produces: `BookView.groupLines(group, me, entry, fmt, classColors, classNames)`: name with "open" or "Most Wanted"; "Lv 38 Orc Rogue" and guild from the newest row that has them, else `entry`; for a wanted target "killed 3 warlocks ×7"; per poster a line with poster and date, `×N` on the right when `kills`, and that poster's reason under it; "In your dex".
- `UIBook`: `state.selected` is a target name or a trophy key; **Withdraw** and **Reason** act on `group.mine`.
- `Tooltip` line unchanged in words; a wanted target reads "Black Book: Most Wanted".
- Close: `UIBook` shows a 16 px "×" button at the top right of the detail side while anything is selected; click sets `state.selected = nil` and redraws. A second click on the row still deselects.
- Produces: `BookView.summaryRows(book, me, db, fmt)`, shown on the right when nothing is selected, replacing `hunterRows` there: "Open bounties" / "Most Wanted" / "Bounties claimed" each with its number on the right (targets, wanted targets, trophies); header LATEST CLAIMS; the five newest trophies as target with `who(claimer) · date` on the right. With no trophies, the two notes `hunterRows` shows today when empty follow the three counts instead.
- Bounties view of the Friends leaderboard (files also: `src/UI.lua`, `src/Net.lua` or wherever the leaderboard rows are built; `spec/UI_spec.lua`, `spec/Net_spec.lua`): `db.window.friendsView` accepts `"bounties"`; a fourth view button **Bounties** shows on the Friends tab only. Its rows come from `BookView.hunters(book)` ("1. <name>" with "×N", your own row marked as the other views mark it). Selecting a row shows `BookView.hunterLines(book, name, me, fmt)`: the name, "Bounties claimed ×N", then each soul they claimed, newest first, with its date. Empty: "No bounty claimed yet. The first name crossed out could be yours." `hunterRows` is removed once nothing calls it. The Me tab keeps three buttons and never saves `"bounties"` to `meView`.

- [ ] **Step 1: Failing tests** for the close button (shown only with a selection; click deselects), `summaryRows` (counts, five newest, empty state), the Bounties view (button only on Friends, rows and order, `hunterLines`, empty state, `meView` never "bounties"), and for `targets` (merging two posters, order, wanted with two killers but not with one killer plus a plain bounty), `listRows` right texts and header, `groupLines`, and UIBook selection and withdraw through a group.
- [ ] **Step 2:** Run, expect fail.
- [ ] **Step 3:** Implement. Keep every row within the existing widths; `V.shortReason` cuts as today.
- [ ] **Step 4:** `luacheck .` and `busted`. Docs: product "Left list", "Right side", "Limits"; look-and-feel "The Black Book"; in-game checks with two posters on one name; changelog.
- [ ] **Step 5:** Commit `feat: the Black Book lists each player once and marks Most Wanted`.

### Task 8: Nearby alert

**Files:**
- Modify: `src/BookView.lua`, `src/BookNet.lua`, `src/FightWatch.lua`, `src/Settings.lua`, `src/Options.lua`
- Test: `spec/BookView_spec.lua`, `spec/BookNet_spec.lua`, `spec/FightWatch_spec.lua`

**Interfaces:**
- Produces: hook list `ns.onSeen`, run by `FightWatch.see` as `(row, unit)` after a successful read.
- Produces: `BookView.nearLine(group, me) -> string`: "Black Book: <name> is near. " plus "Killed 3 warlocks ×7." (wanted), "Killed you ×2." (own row with kills), "Killed <poster> ×2." (newest row with kills), else "Wanted by <poster>." ("you" never appears here; an own plain bounty reads "Your bounty.").
- Produces: `BookNet.near(name, unit) -> boolean`: true when it alerted. Needs `bookNear` on, `Capture.openWorld()`, `UnitCanAttack("player", unit)` plainly true, an open group for `B.cleanName(name)`, and 300 s since the last alert for that name. Prints the line and plays one sound through the same sound path the bounty horn uses, with a different stock kit.
- Setting `bookNear` (default true), option label "Black Book alert when a listed player is near".
- Produces: `BlackBook.fill(book, me, target, details) -> bounty | nil`: sets `class`, `level`, `race`, `guild` on the own open row for `target` only where the row lacks them; nil when nothing changed. On `ns.onSeen`, for an enemy unit with an own open row lacking a field, `BookNet` reads the unit with `Capture.readUnit`, calls `fill` and sends the row as `U`, at most once per row per 300 s. This runs with `bookNear` off too. Tests: fills only missing fields; one send, none within 300 s; nothing for a row that is complete.
- Log `book` / `near` with `name`, `unit`, `result` (`alert`, `gap`, `off`, `instance`, `friendly`).

- [ ] **Step 1: Failing tests:** each `nearLine` wording; alert once then silent for 300 s; silent in an instance, with the switch off, for a friendly unit, for an unlisted name; alert again after 300 s.
- [ ] **Step 2:** Run, expect fail.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** `luacheck .` and `busted`. Docs: product (new "Nearby alert" bullet under Black Book, Options list), technical (hook, limits, log), look-and-feel (the line), in-game checks (target, hover and nameplate of a listed enemy; nothing in a battleground), changelog.
- [ ] **Step 5:** Commit `feat: a chat line and sound when a Black Book player is near`.

### Task 9: Most Wanted claim popup for everyone

**Files:**
- Modify: `src/BookNet.lua`, `src/Capture.lua`, `src/Toast.lua` (the bounty popup's heading text)
- Test: `spec/BookNet_spec.lua`, `spec/Capture_spec.lua`, `spec/Toast_spec.lua`

**Interfaces:**
- Changes: `ns.onBounty` hooks are called as `(bounty, role, wanted)`. `BookNet` reads `B.isWanted(book, target)` before applying a claim (`onClaim`, `onCatch`, a merged book) and remembers `state.wantedAt[target] = GetTime()` for 10 s so later rows of the same soul still count as wanted.
- Changes: `Capture.onBounty(bounty, role, wanted)`: role `"witness"` with `wanted` shows the bounty popup with the heading "MOST WANTED CLAIMED", at most once per target per 10 s. Other witness claims show nothing, as today. It follows the New-soul popup and sound switches like the other bounty popups.

- [ ] **Step 1: Failing tests**

```lua
it("a witness gets a popup for a Most Wanted claim", ...)
it("a witness gets no popup for an ordinary claim", ...)
it("three claims of one Most Wanted target show one popup", ...)   -- Review Focus 5
it("the second and third rows still count as wanted after the first is applied", ...)
```

- [ ] **Step 2:** Run, expect fail.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** `luacheck .` and `busted`. Docs: product "After a claim" and "Popups and sounds"; look-and-feel popup wording; in-game check; changelog.
- [ ] **Step 5:** Commit `feat: everyone sees the popup when a Most Wanted soul is claimed`.

### Task 10: Popup defaults move away from Plain

Asked for by the user on 2026-12-11; independent of the Black Book.

**Files:**
- Modify: `src/Settings.lua`, and the file that calls `Settings.normalise` on load (find it; `src/Init.lua` or `src/Options.lua`)
- Test: `spec/Settings_spec.lua`

**Interfaces:**
- Changes: `Settings.DEFAULTS.arrival` is the Capture arrival's key (read the arrival list for its exact key) and `Settings.DEFAULTS.motes = true`.
- Produces: `Settings.movePlain(t) -> changed`: once per character, for saved settings that exist. When `t.lookMoved` is not true: if `t.arrival` is the Plain key, set `arrival` to Capture and `motes = true`; any other arrival and its `motes` value are left alone; then set `t.lookMoved = true`. Returns true when it changed arrival. Run before `normalise` at load, and `normalise` must keep `lookMoved`.
- After the move the player's own later choice of Plain, or of motes off, stays: the flag stops a second move.

- [ ] **Step 1: Failing tests**

```lua
it("new settings default to Capture with motes", ...)
it("moves a saved Plain to Capture and turns motes on, once", ...)   -- second call changes nothing after the player picks Plain again
it("leaves another arrival and its motes choice alone", ...)          -- e.g. Vortex with motes off stays so
it("keeps Plain with motes already on as Capture with motes on", ...)
```

- [ ] **Step 2:** Run, expect fail.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** `luacheck .` and `busted`. Docs: product "Popups and sounds" and the Look tab (defaults; Drifting motes "on by default"); technical saved data (`settings.lookMoved`); in-game checks (a character on Plain sees Capture and motes after updating; one on another arrival is unchanged; picking Plain again sticks after a reload); changelog line.
- [ ] **Step 5:** Commit `feat: the new-soul popup arrives with Capture and drifting motes by default`.

### Task 11: Fold the design into the docs

**Files:**
- Modify: `docs/backlog.md`, `docs/technical.md`, `docs/product.md`
- Delete: `docs/superpowers/specs/2026-12-11-shared-black-book-design.md`, `docs/superpowers/plans/2026-12-11-shared-black-book.md`

- [ ] **Step 1:** Read the spec against `product.md`, `technical.md`, `look-and-feel.md` and `in-game-checks.md`; add whatever a task left out (the approaches' "why" belongs in `technical.md` under "Sending").
- [ ] **Step 2:** Update "Black Book: what is still open" in `docs/backlog.md`: the README and CurseForge page still do not mention the Black Book; the 200 cap is unproven in a full guild.
- [ ] **Step 3:** Delete the spec and this plan. `luacheck .` and `busted`.
- [ ] **Step 4:** Commit `docs: the shared Black Book`.
- [ ] **Step 5:** Give the user the new checks from `docs/in-game-checks.md` to run with a second warlock, and build with `scripts/build.sh` from the main checkout when they ask.
