# Players tab: group by guild — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A "Group: Class / Guild" button on your own Players tab that switches the left list from classes to guilds.

**Architecture:** Pure logic (guild rows, players of a guild, the group choices) goes in `View` and `Browse`; row text and colours in `UIFormat`; the button, its state and the list switch in `UI`. It follows the existing Show button: not saved, reset when the window closes or another dex is shown.

**Tech Stack:** Lua 5.1 (WoW addon), busted, luacheck.

**Spec:** `docs/superpowers/specs/2026-12-02-players-by-guild-design.md` (short design); the owning spec is `docs/superpowers/specs/2026-11-10-souldex-design.md` (5.3, 5.9, section 9).

## Global Constraints

- Every file starts with `local _, ns = ...`; nothing new in globals.
- Pure modules (`View`, `Browse`, `UIFormat`) call no WoW API; test them through `LoadAddonFile`.
- Tabs for indentation.
- Lint (`luacheck .`) and tests (`busted`) pass before work is called done.
- The build (`scripts/build.sh`) does not work in a git worktree; don't run it here.
- No Pokémon names anywhere players see.

## Review Focus

1. A player saved with no `guild`, or with `guild = ""`, goes under "No guild", never under a blank row. (Task 1 test.)
2. Grouping by Guild and then browsing a friend: no Group button, and the left list is classes. (Task 3 test.)
3. Searching while grouped by Guild hides the Group button; ending the search returns to the guild list. (Task 3 test.)
4. Switching Guild → Class → Guild returns to the class and guild that were selected. (Task 3 test.)
5. Closing the window resets the button to Class. (Task 3 test.)

---

### Task 1: Guild rows and the group choices (pure)

**Files:**
- Modify: `src/View.lua` (after `View.playersOf`)
- Modify: `src/Browse.lua`
- Test: `spec/View_spec.lua`, `spec/Browse_spec.lua`

**Interfaces:**
- Produces:
  - `View.NO_GUILD = "~none"`: the value of the "No guild" row (a WoW guild name can't contain `~`).
  - `View.guilds(dex) -> { { guild = string, count = number }, ... }`: one row per guild name with its count of unique players, most first, ties A–Z; the `View.NO_GUILD` row (players with a nil or `""` guild) always last; no row when nobody is in it.
  - `Browse.groups(tab, browsing) -> { "class", "guild" }` for `tab == "Players"` and not browsing; `{}` otherwise.
  - `Browse.label("class") == "Class"`, `Browse.label("guild") == "Guild"` (new `LABELS` entries).
  - `Browse.guildPlayers(dex, guild) -> rows`: the same row shape as `Browse.players` (`key, name, class, count, last`; no `side`) for every player whose guild is `guild`. `View.NO_GUILD` matches nil or `""`, and `Browse.ALL` matches everyone.

- [ ] **Step 1: Write failing tests**

In `spec/View_spec.lua`, in the `players` describe (its `before_each` players all carry the `player()` helper's guild; check the helper there and pass guilds explicitly):

```lua
it("lists guilds by count then name, No guild last", function()
	local d = ns.Dex.new({})
	local function p(name, guild) return { name = name, realm = "R", level = 30, class = "MAGE", race = "Orc", guild = guild } end
	d:recordPlayer(p("A", "Zeal"), ctx("Elwynn Forest"))
	d:recordPlayer(p("B", "Zeal"), ctx("Elwynn Forest"))
	d:recordPlayer(p("C", "Ashen"), ctx("Elwynn Forest"))
	d:recordPlayer(p("D", "Bold"), ctx("Elwynn Forest"))
	d:recordPlayer(p("E", nil), ctx("Elwynn Forest"))
	d:recordPlayer(p("F", ""), ctx("Elwynn Forest"))
	d:recordPlayer(p("G", nil), ctx("Elwynn Forest"))
	d:recordPlayer(p("H", nil), ctx("Elwynn Forest"))
	assert.same({
		{ guild = "Zeal", count = 2 },
		{ guild = "Ashen", count = 1 },
		{ guild = "Bold", count = 1 },
		{ guild = View.NO_GUILD, count = 4 },
	}, View.guilds(d))
end)

it("has no No guild row when everyone has a guild", function()
	local d = ns.Dex.new({})
	d:recordPlayer({ name = "A", realm = "R", class = "MAGE", guild = "Zeal" }, ctx("Elwynn Forest"))
	assert.same({ { guild = "Zeal", count = 1 } }, View.guilds(d))
end)
```

(No guild stays last even though its count of 4 is the highest.)

In `spec/Browse_spec.lua`, a new `describe("guilds", ...)`:

```lua
it("offers Class and Guild on your own Players tab only", function()
	assert.same({ "class", "guild" }, Browse.groups("Players", false))
	assert.same({}, Browse.groups("Players", true))
	assert.same({}, Browse.groups("Mobs", false))
	assert.equal("Class", Browse.label("class"))
	assert.equal("Guild", Browse.label("guild"))
end)

it("lists the players of one guild, of no guild, or of all", function()
	local p1 = player("Anna", "MAGE")                 -- guild "Guildies"
	local p2 = player("Bob", "WARRIOR"); p2.guild = nil
	local p3 = player("Cy", "ROGUE"); p3.guild = "Other"
	for _, p in ipairs({ p1, p2, p3 }) do dex:recordPlayer(p, ctx("Elwynn Forest")) end
	assert.same({ "Anna" }, names(Browse.guildPlayers(dex, "Guildies")))
	assert.same({ "Bob" }, names(Browse.guildPlayers(dex, ns.View.NO_GUILD)))
	assert.equal(3, #Browse.guildPlayers(dex, Browse.ALL))
	local row = Browse.guildPlayers(dex, "Other")[1]
	assert.equal("Cy-Realm", row.key)
	assert.equal("ROGUE", row.class)
	assert.equal(1, row.count)
	assert.is_nil(row.side)
end)
```

- [ ] **Step 2: Run them and see them fail**

Run: `busted spec/View_spec.lua spec/Browse_spec.lua`
Expected: FAIL (`View.guilds`, `Browse.groups` and `Browse.guildPlayers` are nil).

- [ ] **Step 3: Implement** `View.NO_GUILD`, `View.guilds`, `Browse.groups`, `Browse.guildPlayers` and the two labels as the Interfaces block says. In `View.guilds`, sort the named guilds and then append the No guild row.

- [ ] **Step 4: Run them and see them pass**

Run: `busted spec/View_spec.lua spec/Browse_spec.lua && luacheck src spec`
Expected: all pass, 0 warnings.

- [ ] **Step 5: Commit**

```bash
git add src/View.lua src/Browse.lua spec/View_spec.lua spec/Browse_spec.lua
git commit -m "feat: guild rows and group choices for the Players tab"
```

### Task 2: Guild rows on screen (UIFormat)

**Files:**
- Modify: `src/UIFormat.lua` (next to `F.classRows`, `F.playerRows`, `F.toolLabel`)
- Test: `spec/UIFormat_spec.lua`

**Interfaces:**
- Consumes: `View.NO_GUILD`, `Browse.ALL`, `Browse.label` (Task 1).
- Produces:
  - `F.guildRows(rows, selected, total) -> list rows`: when `rows` isn't empty, first `allRow("All guilds", total, selected)`, then per row `{ text = guild, color = C.TEXT, right = tostring(count), value = guild, selected = guild == selected }`. The `View.NO_GUILD` row has `text = "No guild"` and `color = C.MUTED`.
  - `F.playerRows(rows, classColors)`: a new optional second argument. When given, an ordinary row's colour is `F.classHex(row.class, classColors) or C.TEXT`; without it, rows are coloured as they are now (`C.TEXT`). Compare-side colours still win (`sideStyle`).
  - `F.toolLabel("group", id) == "Group: " .. Browse.label(id)`.

- [ ] **Step 1: Write failing tests** in `spec/UIFormat_spec.lua`:

```lua
it("guild rows: All guilds first, No guild muted", function()
	local rows = F.guildRows({ { guild = "Zeal", count = 2 }, { guild = ns.View.NO_GUILD, count = 1 } }, "Zeal", 3)
	assert.equal("All guilds", rows[1].text)
	assert.equal("3", rows[1].right)
	assert.equal("*", rows[1].value)
	assert.is_false(rows[1].selected)
	assert.same({ text = "Zeal", color = F.COLORS.TEXT, right = "2", value = "Zeal", selected = true }, rows[2])
	assert.equal("No guild", rows[3].text)
	assert.equal(F.COLORS.MUTED, rows[3].color)
	assert.equal(ns.View.NO_GUILD, rows[3].value)
	assert.same({}, F.guildRows({}, nil, 0))
end)

it("player rows take class colours when given them", function()
	local colors = { ROGUE = { colorStr = "fffff569", r = 1, g = 0.96, b = 0.41 } }
	local row = F.playerRows({ { key = "Stab-R", name = "Stab", class = "ROGUE", count = 1 } }, colors)[1]
	assert.equal(F.classHex("ROGUE", colors), row.color)
	assert.equal(F.COLORS.TEXT, F.playerRows({ { key = "Stab-R", name = "Stab", class = "ROGUE", count = 1 } })[1].color)
end)

it("labels the Group button", function()
	assert.equal("Group: Class", F.toolLabel("group", "class"))
	assert.equal("Group: Guild", F.toolLabel("group", "guild"))
end)
```

(Match the `colors` table's shape to what `ns.Rarity.classHex` reads. Check `src/Rarity.lua` and the existing `classRows` tests at `spec/UIFormat_spec.lua:156`.)

- [ ] **Step 2: Run** `busted spec/UIFormat_spec.lua`. Expected: FAIL.
- [ ] **Step 3: Implement** the three as the Interfaces block says.
- [ ] **Step 4: Run** `busted && luacheck .`. Expected: all pass.
- [ ] **Step 5: Commit**

```bash
git add src/UIFormat.lua spec/UIFormat_spec.lua
git commit -m "feat: guild list rows, class-coloured player rows, Group label"
```

### Task 3: The Group button in the window, and the docs

**Files:**
- Modify: `src/UI.lua` (state, `selectLeft`, `drawLists`, `drawToolbar`, `buildToolbar`, `OnHide`, `UI.showDex`)
- Modify: `docs/superpowers/specs/2026-11-10-souldex-design.md` (5.3, 5.9, section 9 "Dex toolbar" checks)
- Modify: `CHANGELOG.md` (`## [Unreleased]`)
- Test: `spec/UI_spec.lua`

**Interfaces:**
- Consumes: everything from Tasks 1 and 2.
- Produces (UI-internal):
  - `state.group`: nil or `"class"`/`"guild"`, read through `Browse.valid(Browse.groups(tab, browsing), state.group)`. Set to nil in `OnHide` and `UI.showDex`, as `state.filter` is.
  - A `groupButton` built in `buildToolbar` like `showButton` (`SHOW_W` wide, left- and right-click step it with `Browse.step`, then `closeDetail(true)` and `draw("select")`).
  - The left-list selection key: `state.sel.Players` under Class and `state.sel.PlayersGuild` under Guild. `selectLeft` writes the key that matches the current grouping.

Behaviour:
- `drawToolbar`: the Group button shows when `#Browse.groups(tab, browsing) > 0` and there's no search. It sits in the Show slot (anchored to the right edge); Show is never on screen with it, because your own Players tab has no Show choices. Sort anchors to whichever of the two is shown.
- `drawLists`, Players, grouped by Guild (and not browsing): `guilds = View.guilds(dex)`, `guild = pickOrAll(guilds, "guild", state.sel.PlayersGuild)`, left rows `F.guildRows(guilds, guild, Browse.size(dex, "Players"))`, right rows `F.playerRows(Browse.apply(Browse.guildPlayers(dex, guild), "all", sort), RAID_CLASS_COLORS)`. When there are no players, the right list shows the existing "No player souls yet." note. Grouped by Class, nothing changes.

- [ ] **Step 1: Write failing tests** in `spec/UI_spec.lua`, in the toolbar section. Use `toolButton`/`shownRow`; `loadDb()`'s Stab has no guild, so add `ns.dex:recordPlayer({ name = "Vex", realm = "R", class = "MAGE", race = "Orc", guild = "Zeal" }, ctx)` in the test:

```lua
it("the Group button switches the Players list to guilds; closing resets it", function()
	loadDb()
	ns.dex:recordPlayer({ name = "Vex", realm = "R", level = 30, class = "MAGE", race = "Orc", guild = "Zeal" },
		{ time = 1100, myLevel = 20, zone = "Elwynn Forest", group = "Eastern Kingdoms", x = 1, y = 2 })
	ns.UI.toggle()
	ns.UI.selectTab("Players")
	local group = toolButton("Group:")
	assert.equal("Group: Class", group.label.text)
	assert.is_truthy(shownRow("All classes"))
	group.scripts.OnClick(group, "LeftButton")
	assert.equal("Group: Guild", group.label.text)
	assert.is_truthy(shownRow("All guilds"))
	assert.is_truthy(shownRow("Zeal"))
	assert.is_truthy(shownRow("No guild"))
	local frame = _G.SoulDexFrame
	frame:Hide(); frame.scripts.OnHide(frame)
	ns.UI.toggle()
	assert.equal("Group: Class", group.label.text)
end)

it("the Group button is only on your own Players tab, and hides during a search", function()
	loadDb()
	ns.UI.toggle()
	ns.UI.selectTab("Players")
	local group = toolButton("Group:")
	assert.is_true(group.shown)
	ns.UI.selectTab("Mobs");    assert.is_false(group.shown)
	ns.UI.selectTab("Players")
	ns.UI.setSearch("st");      assert.is_false(group.shown)
	ns.UI.setSearch("");        assert.is_true(group.shown)
	group.scripts.OnClick(group, "LeftButton") -- Guild
	ns.UI.showDex(ns.Dex.new({}), "Morwen")
	ns.UI.selectTab("Players")
	assert.is_false(group.shown)
end)
```

Add a test for Review Focus 4: select a class row (call the left row button's `OnClick`, or `selectLeft` through a shown row), switch to Guild, select "Zeal", switch back to Class and check that the class row is still `selected`, then switch to Guild again and check that "Zeal" is. Ending a search grouped by Guild should show "All guilds" again (Review Focus 3).

- [ ] **Step 2: Run** `busted spec/UI_spec.lua`. Expected: FAIL (no "Group:" button).
- [ ] **Step 3: Implement** the UI changes described above.
- [ ] **Step 4: Run** `busted && luacheck .`. Expected: all pass, 0 warnings.
- [ ] **Step 5: Docs.**
  - Spec 5.3: add a line saying the left list can be grouped by guild, pointing to 5.9.
  - Spec 5.9: add a **Group** bullet with the design's behaviour (own Players tab only; Class default; not saved; All guilds / guilds by count / No guild last; class-coloured names; separate remembered selection; hidden while searching or browsing) and the "(changed after 1.8.0-beta.1, user's call)" **[user]** tag style used there.
  - Section 9 "Dex toolbar" list: add in-game checks: the Group button reads "Group: Class" on your own Players tab; one click lists your guilds with counts and No guild last; picking a guild lists its players in class colours; closing the window brings back Class; no Group button while browsing a friend.
  - CHANGELOG under `## [Unreleased]`: "Players tab: a Group button switches the list between classes and guilds, to see which guilds you've been claiming souls from."
- [ ] **Step 6: Commit**

```bash
git add src/UI.lua spec/UI_spec.lua docs/superpowers/specs/2026-11-10-souldex-design.md CHANGELOG.md docs/superpowers/specs/2026-12-02-players-by-guild-design.md docs/superpowers/plans/2026-12-02-players-by-guild.md
git commit -m "feat: Group button on the Players tab lists souls by guild"
```
