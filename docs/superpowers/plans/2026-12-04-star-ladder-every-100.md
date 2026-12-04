# Star Ladder Every 100 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Mastery stars keep coming one per 100 claims after 200, with no jump to 250, and the points slide shows the ladder in three bands instead of thirteen cells.

**Architecture:** `src/Points.lua` already handles "fixed steps, then one star every N": only its four ladder constants change. The slide's lower half is rewritten in `docs/curseforge/source/feature-5-points.html` and re-rendered. Docs and page text follow the new numbers.

**Tech Stack:** Lua 5.1, busted, luacheck; HTML rendered to PNG by `docs/curseforge/source/render.sh` (headless Chrome).

**Spec:** No spec file. The request (2026-12-04): keep a star per 100 claims after 200 and never widen to 250; show the stars on the points slide more concisely; leave the slide's top half (the six soul rows) untouched.

**Not in this plan:** the second pass over the window mockups (title-bar gear and anything else that differs from the game). It needs the user's in-game screenshots and gets its own plan.

## Global Constraints

- The ladder: stars at 5, 10, 25, 50, 100, 150 and 200 claims, then one every 100 claims with no end (300, 400, 500, 600, ...).
- Star points (x1): 2, 3, 8, 12, 25, 25, 25 for the first seven; every later star 50. Elites, rares and dungeon bosses x5, unchanged.
- Totals at 500 claims (10 stars, 250 points) and at 1,000 claims (now 15 stars, 500 points) are the same as today.
- `Points.SCORING` stays 2: the old ladder shipped only in `v1.9.0-alpha.1`, and the rescore line's wording still fits every 1.8.2 player. Scores come from counts, so no saved data changes.
- The trophy card's star row stays twelve stars with "+N" past them (`F.CARD_STARS`); twelve is now reached at 700 claims.
- No comments in Lua. Tabs. No Pokémon names. Player-facing text says what players get.
- No new `CHANGELOG.md` line: the `[Unreleased]` stars line names no numbers and still holds.
- Do not tag, push or cut a release.

## Review Focus

- A count just under and on a 100 boundary far up the ladder (599, 600, 2,999, 3,000): star count and span must not drift. Pinned in Task 1.
- A x5 soul's star payout past the seventh star: 250 per star, never 625. Pinned in Task 1; `docs/technical.md` corrected in Task 3.
- A mob between 750 and 999 claims saved under the alpha: it had 11 stars (375 points), now 12 to 14 (350 to 450). No migration; its score simply follows the new ladder. Stated in Task 3's hand-off.
- The slide at 1280x720: the three bands must fit the sheet's 650 px width with no wrapped or clipped text. Checked by eye in Task 2.
- Any other place that still says "250" or "12 stars by 1,000". Grep in Task 3.

---

### Task 1: The ladder constants

**Files:**
- Modify: `src/Points.lua` (the four `STAR_*` constants, lines 37-40)
- Test: `spec/Points_spec.lua` (the `repeat claims` block, lines 65-91), `spec/UIFormat_spec.lua` (the mob card tests, around lines 430-450)

**Interfaces:**
- Produces: `Points.STAR_STEPS = { 5, 10, 25, 50, 100, 150, 200 }`, `Points.STAR_EVERY = 100`. `Points.stars`, `Points.starSpan` and `Points.starPoints` keep their signatures.

- [ ] **Step 1: Rewrite the three tests**

```lua
it("counts stars at the seven steps, then one every 100", function()
	local want = { [0] = 0, [4] = 0, [5] = 1, [9] = 1, [10] = 2, [25] = 3, [50] = 4, [100] = 5, [150] = 6,
		[200] = 7, [299] = 7, [300] = 8, [400] = 9, [500] = 10, [599] = 10, [600] = 11, [700] = 12,
		[750] = 12, [1000] = 15, [2999] = 34, [3000] = 35 }
	for count, stars in pairs(want) do
		assert.equal(stars, Points.stars(count), count)
	end
end)

it("knows where the current star began and the next comes", function()
	assert.same({ 0, 5 }, { Points.starSpan(0) })
	assert.same({ 5, 10 }, { Points.starSpan(7) })
	assert.same({ 150, 200 }, { Points.starSpan(199) })
	assert.same({ 200, 300 }, { Points.starSpan(200) })
	assert.same({ 500, 600 }, { Points.starSpan(599) })
	assert.same({ 900, 1000 }, { Points.starSpan(999) })
	assert.same({ 1000, 1100 }, { Points.starSpan(1000) })
end)

it("adds up star points, times the weight", function()
	local want = { [0] = 0, [1] = 2, [2] = 5, [3] = 13, [4] = 25, [5] = 50, [7] = 100, [8] = 150,
		[10] = 250, [12] = 350, [15] = 500 }
	for stars, points in pairs(want) do
		assert.equal(points, Points.starPoints(stars), stars)
	end
	assert.equal(10, Points.starPoints(1, 5))
	assert.equal(1750, Points.starPoints(12, 5))
	assert.equal(250, Points.starPoints(9, 5) - Points.starPoints(8, 5))
end)
```

Then pin the trophy card in `spec/UIFormat_spec.lua`. The card reads its stars from the claim count (`Dex:stars` → `View.mobDetail` → `F.mobCard`), so it follows the ladder with no code change; these tests prove it. In "shows stars past the row of twelve as +N", change the fixture to numbers the new ladder produces: `mastery = { stars = 14, count = 950, from = 900, to = 1000 }` (assertions unchanged). Next to the test that builds a card from a real dex (the one that ends with `"Where | Westfall +1"`), add:

```lua
it("draws the card's stars from the ladder of one per 100 claims", function()
	-- build a dex the way the neighbouring test does, then claim "Wolf" 650 times in one zone
	local card = ns.UIFormat.mobCard(ns.View.mobDetail(dex, "Wolf", nil, true), os.date)
	assert.equal(11, card.stars.lit)
	assert.is_nil(card.stars.extra)
	assert.equal("650 / 700 to next star", card.stars.text)
	assert.equal(0.5, card.stars.bar)
	-- 350 more claims, 1,000 in all
	card = ns.UIFormat.mobCard(ns.View.mobDetail(dex, "Wolf", nil, true), os.date)
	assert.equal(12, card.stars.lit)
	assert.equal(3, card.stars.extra)
	assert.equal("1000 / 1100 to next star", card.stars.text)
end)
```

The two `--` lines are instructions, not code to keep (no comments in Lua): write the setup and the claim loop in their place.

- [ ] **Step 2: Run and see them fail**

Run: `busted spec/Points_spec.lua spec/UIFormat_spec.lua`
Expected: FAIL in the three Points tests (for example `[600]` gives 10, wanted 11) and in the new card test (lit 10, wanted 11).

- [ ] **Step 3: Change the constants in `src/Points.lua`**

```lua
Points.STAR_STEPS = { 5, 10, 25, 50, 100, 150, 200 }
Points.STAR_EVERY = 100
local STAR_POINTS = { 2, 3, 8, 12, 25, 25, 25 }
local STAR_POINTS_AFTER = 50
```

No function body changes.

- [ ] **Step 4: Run everything**

Run: `busted && luacheck .`
Expected: all pass, 0 warnings. If another spec fails on a star count past 500 claims, fix its expected value from the ladder in Global Constraints.

- [ ] **Step 5: Commit**

```bash
git add src/Points.lua spec/Points_spec.lua spec/UIFormat_spec.lua
git commit -m "feat: a mastery star every 100 claims after 200"
```

### Task 2: The points slide

**Files:**
- Modify: `docs/curseforge/source/feature-5-points.html` (the `.ladder` block, its CSS, and the first `<li>`)
- Regenerate: `docs/curseforge/images/feature-5-points.png`

Everything above `.ladder` in the sheet (the `cols` header and six `row`s) stays as it is.

- [ ] **Step 1: Replace the first bullet in `.copy`**

```html
<li>A star every <b>100 claims</b>, with no end</li>
```

- [ ] **Step 2: Replace the thirteen `.steps` cells with three bands**

Keep the `.lt` title line, with its `<em>` now reading `claims of one mob`. Under it, one row of three boxes in the existing cell style (`#151020` fill, `#231a35` edge), widths in the ratio 4 : 3 : 3, the last with the dashed `#3d2d5c` edge the old "more" cell had. Each box has three lines: stars (`#9dff3a`, glow), the claims (`#ece4f7`, 13 px), the points (`#7dff6a`, 13 px).

| Band | Stars line | Claims line | Points line |
|---|---|---|---|
| 1 | ★★★★ | `5 · 10 · 25 · 50` | `+2 · +3 · +8 · +12` |
| 2 | ★★★ | `100 · 150 · 200` | `+25 each` |
| 3 | ★ `+` | `every 100 after` | `+50 each, no end` |

Delete the CSS rules that only the old cells used (`.steps` 13-column grid, `.more`).

- [ ] **Step 3: Render**

Run: `docs/curseforge/source/render.sh`
Expected: prints `feature-5-points.png (1280x720)` among the others. `git status` should show only `feature-5-points.png` changed under `images/`; if other PNGs differ by a few bytes with no visible change, restore them with `git checkout -- <file>`.

- [ ] **Step 4: Look at the image**

Open `docs/curseforge/images/feature-5-points.png`. Expected: the six soul rows are pixel-for-pixel where they were; the three bands sit inside the sheet with no wrapped or clipped text; the sheet is shorter or the same height, still vertically centred against the copy.

- [ ] **Step 5: Commit**

```bash
git add docs/curseforge/source/feature-5-points.html docs/curseforge/images/feature-5-points.png
git commit -m "docs: points slide shows the star ladder in three bands"
```

### Task 3: Docs and page text

**Files:**
- Modify: `docs/product.md:279-282`, `docs/technical.md:130`, `README.md:65`, `docs/curseforge/description.md:51-52`

- [ ] **Step 1: `docs/product.md`, the Mastery bullet**

Replace its first two sentences with:

> claims of the same mob (all zones together) earn stars at 5, 10, 25, 50, 100, 150 and 200 claims, then one every 100 with no end. The first seven pay 2, 3, 8, 12, 25, 25 and 25 points; each later star 50.

The rest of the bullet stays. Line 328 ("holds twelve stars; more show as "+N"") stays.

- [ ] **Step 2: `docs/technical.md:130`**

"a ×5 star can pay up to 625" becomes "a ×5 star pays up to 250".

- [ ] **Step 3: `README.md:65` and `docs/curseforge/description.md:51-52`**

README: "The mobs you farm earn **mastery stars**: seven by 200 claims, then one every 100 (elites, rares and dungeon bosses earn them five times over)."

description.md: "- **Mastery stars** for the mobs you farm: seven by 200 claims, then one every 100 more. Elites, rares and dungeon bosses earn stars five times over."

- [ ] **Step 4: Check nothing still names the old ladder**

Run: `grep -rnE "every 250|by 1,000 claims|750 and 1,000|up to 625" README.md CHANGELOG.md docs src spec --exclude-dir=plans`
Expected: no output.

- [ ] **Step 5: Lint, test, commit**

Run: `busted && luacheck .`
Expected: all pass.

```bash
git add docs/product.md docs/technical.md README.md docs/curseforge/description.md
git commit -m "docs: star ladder is one per 100 claims after 200"
```

- [ ] **Step 6: Hand-off to the user**

Tell the user: build with `scripts/build.sh`, then in game open the trophy card of the most-farmed mob. The right of the star row should read "N / M to next star" with M the next multiple of 100 once past 200 claims (docs/in-game-checks.md, the trophy card check, already covers the row itself). A mob that had between 750 and 999 claims under the alpha gains one to three stars and its score moves a little; nothing else changes. The new `feature-5-points.png` has to be uploaded to CurseForge in place of the old one (`docs/curseforge/SUBMISSION.md`).

- [ ] **Step 7: Delete this plan**

Per `CLAUDE.md`, once built and folded into the docs: `git rm docs/superpowers/plans/2026-12-04-star-ladder-every-100.md` and commit.
