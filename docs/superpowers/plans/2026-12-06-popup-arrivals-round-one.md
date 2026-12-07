# Popup arrivals, round one: implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ship the two-tab options panel, the Capture arrival, drifting motes and
`/souldex test <1-8>`, with the groundwork the other three arrivals will reuse.

**Architecture:** A new pure module, `ToastFx`, decides what plays at which rank and
where every light, glow and mote is at time `t`; it is fully tested with busted. A new
game-facing module, `ToastDraw`, owns the textures and places them from `ToastFx`'s
answers each frame. `Toast` keeps its `OnUpdate` clock and asks both; `Options` gains a
tab strip and the Look controls.

**Tech Stack:** Lua 5.1, WoW frames and textures, busted, luacheck, headless Chrome and
Pillow for generated art.

**Spec:** `docs/superpowers/specs/2026-12-06-popup-arrivals-design.md`. Read it first.
This plan covers its round one; round two is outlined at the end.

## Global Constraints

- No comments in Lua (`spec/Source_spec.lua` fails on one). Reasons go in
  `docs/technical.md`.
- Every file starts with `local addonName, ns = ...` or `local _, ns = ...`; share through
  `ns`, no new globals. Tabs for indentation.
- `ToastFx` calls no WoW API. Frames, textures and `OnUpdate` stay in `ToastDraw`,
  `Toast` and `Options`.
- New `src/` files go in `SoulDex.toc` above `src\Init.lua` and must be `git add`ed.
- Any new WoW global goes in `.luacheckrc` `read_globals`.
- `art/*.tga` is generated: change `scripts/art/`, run `scripts/art/render.sh`, never
  hand-edit.
- Defaults: `arrival = "plain"`, `motes = false`. A player who changes nothing sees
  today's popup exactly.
- Rank 1 is always plain. Effects use the soul's colour (`Toast.accent`'s second value);
  bright cores are white.
- No new sounds; sound timing is unchanged.
- Any drawing call the client lacks means the plain popup, without an error.
- Player-facing text: no trademarked names; public copy says what players get, not how.
- `luacheck .` and `busted` pass before each commit. Commit with the GitHub no-reply
  address. Do not tag or push.
- Bar geometry used throughout: 330 wide, 54 tall, origin top-left, y downward; the
  emblem's centre is (31, 27).

## Review Focus

1. A saved `arrival` this build does not know (`"vortex"` from a later build, a number,
   `nil`): the popup is plain and the picker shows Plain. Tests in Tasks 1 and 3.
2. `/souldex test 0`, `test 9`, `test 5.5`, `test abc`: the help is printed and no popup
   shows. Test in Task 3.
3. A second soul while a popup is on screen or still arriving: no arrival replays; the
   new name shows at once on an open bar. Test in Task 5.
4. A client without frame clipping or additive blending: Capture is chosen, the popup is
   plain, nothing errors. Test in Task 5.
5. A rank-up on the same claim as a Capture arrival: the rank-up bar shows at once, and
   stays on screen after the soul bar's longer arrival. Test in Task 5.

---

### Task 1: `ToastFx`, what plays and when

**Files:**
- Create: `src/ToastFx.lua`, `spec/ToastFx_spec.lua`
- Modify: `SoulDex.toc` (add `src\ToastFx.lua` above `src\Toast.lua`)

**Interfaces:**
- Produces:
  - `ToastFx.ARRIVALS = { "plain", "capture" }`, `ToastFx.NAMES = { plain = "Plain", capture = "Capture" }`
  - `ToastFx.arrival(value) -> id` (anything not in `ARRIVALS` gives `"plain"`)
  - `ToastFx.name(id) -> string`, `ToastFx.next(id, by) -> id` (wraps, like `Themes.next`)
  - `ToastFx.rank(value) -> integer 1..8 | nil` (accepts a number or numeric text; a
    fraction, anything outside 1 to 8 or non-numeric gives `nil`)
  - `ToastFx.capture(rank) -> plan | nil` (`nil` below rank 2)
  - `ToastFx.plan(arrival, rank, showing) -> plan | nil`
  - `ToastFx.holdStart(plan) -> seconds`
  - `ToastFx.motes(rank) -> count, zone`

- [ ] **Step 1: Write the failing tests** in `spec/ToastFx_spec.lua`, loading with
  `LoadAddonFile("src/ToastFx.lua").ToastFx` and comparing numbers with a 1e-9 tolerance:

```lua
it("normalises the saved arrival", function()
	assert.equal("capture", Fx.arrival("capture"))
	for _, bad in ipairs({ "vortex", "", 3, true, {} }) do
		assert.equal("plain", Fx.arrival(bad))
	end
	assert.equal("plain", Fx.arrival(nil))
end)
it("steps through the arrivals and wraps", function()
	assert.equal("capture", Fx.next("plain", 1))
	assert.equal("plain", Fx.next("capture", 1))
	assert.equal("capture", Fx.next("plain", -1))
	assert.equal("Capture", Fx.name("capture"))
	assert.equal("Plain", Fx.name("gone"))
end)
it("reads a rank from a command argument", function()
	assert.equal(5, Fx.rank("5"))
	assert.equal(8, Fx.rank(8))
	for _, bad in ipairs({ "0", "9", "5.5", "abc", "", -1 }) do
		assert.is_nil(Fx.rank(bad))
	end
end)
it("scales Capture with rank", function()
	local p = Fx.capture(8)
	near(32, p.lights) near(0.25, p.launch) near(0.4, p.spread)
	near(1.1, p.glowPeak) near(106, p.glowSize)
	near(1.2, p.open) near(0.34, p.openTime) near(3.8, p.edge)
	near(24, p.embers) assert.is_true(p.innerGlow)
	assert.equal("capture", p.kind) assert.equal(8, p.rank)
	p = Fx.capture(2)
	near(8, p.lights) near(0.8, p.glowPeak) near(70, p.glowSize)
	near(0.9, p.open) near(0.46, p.openTime) assert.is_false(p.innerGlow)
	assert.is_nil(Fx.capture(1))
end)
it("plays an arrival only when one is chosen, earned and nothing is showing", function()
	assert.equal("capture", Fx.plan("capture", 8, false).kind)
	assert.is_nil(Fx.plan("capture", 8, true))
	assert.is_nil(Fx.plan("capture", 1, false))
	assert.is_nil(Fx.plan("plain", 8, false))
	assert.is_nil(Fx.plan("vortex", 8, false))
	assert.is_nil(Fx.plan("capture", nil, false))
end)
it("starts the hold when the bar is fully open", function()
	near(0.3, Fx.holdStart(nil))
	near(1.54, Fx.holdStart(Fx.capture(8)))
end)
it("counts motes by rank", function()
	local counts = {}
	for rank = 1, 8 do counts[rank] = (Fx.motes(rank)) end
	assert.same({ 0, 2, 3, 5, 7, 9, 12, 16 }, counts)
	assert.equal(1 / 3, select(2, Fx.motes(3)))
	assert.equal(1, select(2, Fx.motes(4)))
	assert.equal(0, (Fx.motes(nil)))
end)
```

- [ ] **Step 2: Run** `busted spec/ToastFx_spec.lua`. Expected: FAIL, the file does not
  exist.

- [ ] **Step 3: Implement the functions above in `src/ToastFx.lua`.** `capture(r)`
  returns `{ kind = "capture", rank = r, lights = 4r, launch = 0.25, spread = 0.05r,
  flightMin = 0.3, flightMax = 0.5, emblemIn = 0.3, glowPeak = 0.7 + 0.05r,
  glowSize = 58 + 6r, open = 0.8 + 0.05r, openTime = 0.5 - 0.02r, edge = 1 + 0.35r,
  embers = 3r, innerGlow = r >= 7 }`. `holdStart(plan)` is `plan.open + plan.openTime`.
  Add the toc line.

- [ ] **Step 4: Run** `busted spec/ToastFx_spec.lua` and `luacheck .`. Expected: PASS,
  0 warnings.

- [ ] **Step 5: Commit** `feat: popup arrival rules by rank (ToastFx)`.

---

### Task 2: `ToastFx`, where everything is at time `t`

**Files:**
- Modify: `src/ToastFx.lua`, `spec/ToastFx_spec.lua`

**Interfaces:**
- Consumes: `ToastFx.capture(rank)`, `ToastFx.motes(rank)`.
- Produces (every `random` is a function returning a number in `[0, 1)`; pass
  `math.random` in game, a fixed sequence in tests):
  - `ToastFx.lights(plan, random) -> { { start, time, y, length, width } }`
  - `ToastFx.firstArrival(lights) -> seconds`
  - `ToastFx.lightAt(light, t) -> x, y, alpha | nil`
  - `ToastFx.glowAt(plan, first, t) -> size, alpha | nil`
  - `ToastFx.openAt(plan, t) -> fraction 0..1`
  - `ToastFx.embers(plan, random) -> { { x, y, dx, dy, time, born } }`
  - `ToastFx.emberAt(ember, t) -> x, y, alpha | nil`
  - `ToastFx.moteList(rank, random) -> { { x, size, time, offset, drift, alpha } }`
  - `ToastFx.moteAt(mote, t) -> x, y, alpha`

- [ ] **Step 1: Write the failing tests.** Use `local function fixed(v) return function() return v end end`.

```lua
it("launches every light inside the plan's window", function()
	local p = Fx.capture(8)
	local lights = Fx.lights(p, math.random)
	assert.equal(32, #lights)
	for _, l in ipairs(lights) do
		assert.is_true(l.start >= 0.25 and l.start <= 0.65)
		assert.is_true(l.time >= 0.3 and l.time <= 0.5)
		assert.is_true(l.y >= -2 and l.y <= 56)
		assert.is_true(l.length >= 30 and l.length <= 116)
	end
end)
it("flies a light from the right edge into the emblem", function()
	local l = Fx.lights(Fx.capture(2), fixed(0))[1]
	assert.is_nil(Fx.lightAt(l, l.start - 0.01))
	local x, y = Fx.lightAt(l, l.start)
	near(336, x) near(l.y, y)
	x, y = Fx.lightAt(l, l.start + l.time)
	near(46, x) near(27, y)
	assert.is_nil(Fx.lightAt(l, l.start + l.time + 0.01))
	near(l.start + l.time, Fx.firstArrival({ l }))
end)
it("keeps the glow dark until the first light lands, then peaks and collapses", function()
	local p = Fx.capture(8)
	assert.is_nil(Fx.glowAt(p, 0.56, 0.5))
	local size, alpha = Fx.glowAt(p, 0.56, 0.57)
	assert.is_true(size < 60 and alpha > 0)
	size, alpha = Fx.glowAt(p, 0.56, p.glowPeak)
	near(106, size) near(1, alpha)
	assert.is_nil(Fx.glowAt(p, 0.56, p.open + 0.2))
end)
it("unrolls the bar between open and open + openTime", function()
	local p = Fx.capture(8)
	near(0, Fx.openAt(p, 1.19))
	near(1, Fx.openAt(p, 1.54))
	local mid = Fx.openAt(p, 1.37)
	assert.is_true(mid > 0 and mid < 1)
	near(1, Fx.openAt(nil, 0))
end)
it("sheds each ember as the edge passes it", function()
	local p = Fx.capture(8)
	local embers = Fx.embers(p, math.random)
	assert.equal(24, #embers)
	for _, e in ipairs(embers) do
		assert.is_true(e.x >= 60 and e.x <= 322)
		assert.is_true(e.born >= p.open and e.born <= p.open + p.openTime)
		assert.is_nil(Fx.emberAt(e, e.born - 0.01))
		assert.is_nil(Fx.emberAt(e, e.born + e.time + 0.01))
	end
end)
it("places motes inside the bar's width, and over the left third at low ranks", function()
	assert.equal(0, #Fx.moteList(1, math.random))
	for _, m in ipairs(Fx.moteList(3, math.random)) do
		assert.is_true(m.x >= 0 and m.x <= 110)
	end
	local m = Fx.moteList(8, fixed(0.5))[1]
	assert.is_true(m.time >= 4 and m.time <= 7)
	local _, y0 = Fx.moteAt(m, 0)
	local _, y1 = Fx.moteAt(m, 1)
	assert.is_true(y1 < y0)
	local _, _, alpha = Fx.moteAt(m, 0)
	assert.is_true(alpha >= 0 and alpha <= 0.75)
end)
```

- [ ] **Step 2: Run** `busted spec/ToastFx_spec.lua`. Expected: FAIL on the new tests.

- [ ] **Step 3: Implement.** Values the tests do not pin:
  - A light ends at (46, 27); its position eases in (slow start, fast finish); alpha
    rises over its first 12% and falls over its last 12%; `width` is 1 to `1 + 0.25r`.
  - The glow grows from 40% of `glowSize` at `first` to full at `glowPeak`, holds until
    `open`, and is gone by `open + 0.15`.
  - `openAt` eases out; with a `nil` plan it is 1.
  - An ember is born at `open + openTime * ((x - 54) / 276) ^ 0.8`, lives 0.5 to 1.1 s
    and drifts 6 to 26 px left and between 22 px up and 8 px down.
  - A mote starts just below the bar (y = 59), rises to y = -7 over `time` seconds, then
    repeats; `offset` staggers the motes so they do not rise together; alpha peaks
    between 0.4 and 0.75 a fifth of the way up and fades to 0 at the top; `size` is 1.5
    to 3 px; `drift` is up to 12 px either way.

- [ ] **Step 4: Run** `busted spec/ToastFx_spec.lua` and `luacheck .`. Expected: PASS.

- [ ] **Step 5: Commit** `feat: popup effect positions over time (ToastFx)`.

---

### Task 3: saved settings, the rank passed to the popup, `/souldex test <1-8>`

**Files:**
- Modify: `src/Settings.lua`, `src/Capture.lua:611`, `src/Options.lua:185-196`,
  `src/Init.lua` (HELP and `actions.test`), `src/Toast.lua:207`
- Test: `spec/Settings_spec.lua`, `spec/Init_spec.lua`, `spec/UI_spec.lua`,
  `spec/Capture_spec.lua`

**Interfaces:**
- Consumes: `ToastFx.arrival`, `ToastFx.rank`.
- Produces:
  - `Settings.DEFAULTS.arrival = "plain"`, `Settings.DEFAULTS.motes = false`
  - `Settings.parseCommand("test 5") -> "test", "5"`; `parseCommand("test") -> "test"`
  - `Toast.show(result, info, ctx, color, emblem, rank)` (a sixth argument; unused until
    Task 5)
  - `Options.testPopup(quiet, rank)`: `rank` nil means the player's own; a given rank
    uses `Ranks.emblem(rank)` and passes that rank on.

- [ ] **Step 1: Write the failing tests.**

```lua
-- Settings_spec, with Themes and ToastFx loaded into the same ns
it("keeps a known arrival and drops an unknown one", function()
	assert.equal("plain", ns.Settings.normalise({}).arrival)
	assert.equal("capture", ns.Settings.normalise({ arrival = "capture" }).arrival)
	assert.equal("plain", ns.Settings.normalise({ arrival = "vortex" }).arrival)
	assert.equal("plain", ns.Settings.normalise({ arrival = "ember" }).arrival)
	assert.equal("ember", ns.Settings.normalise({ theme = "ember", arrival = "capture" }).theme)
	assert.is_false(ns.Settings.normalise({}).motes)
	assert.is_true(ns.Settings.normalise({ motes = true }).motes)
end)
it("reads test with and without a rank", function()
	assert.same({ "test" }, { Settings.parseCommand("test") })
	assert.same({ "test", "5" }, { Settings.parseCommand("test 5") })
end)

-- Init_spec, in the block that stubs ns.Options, with ns.ToastFx loaded
it("shows the sample popup at a given rank, and the help for a bad one", function()
	ns.Options.testPopup = function(quiet, rank) calls[#calls + 1] = "test " .. tostring(rank) end
	ns.OnSlash("test 5")
	ns.OnSlash("test")
	assert.same({ "test 5", "test nil" }, calls)
	for _, bad in ipairs({ "test 0", "test 9", "test 5.5", "test abc" }) do
		printed = {}
		ns.OnSlash(bad)
		assert.equal(2, #calls)
		assert.truthy(printed[1]:find("commands:", 1, true))
	end
end)

-- UI_spec
it("the sample popup can be shown as another rank", function()
	loadDb()
	local got
	ns.Toast = { show = function(_, _, _, _, emblem, rank) got = { emblem, rank } end }
	ns.Options.testPopup(true, 5)
	assert.equal(ns.Ranks.emblem(5), got[1])
	assert.equal(5, got[2])
	ns.Options.testPopup(true)
	assert.equal(ns.Ranks.of(ns.dex:score()).index, got[2])
end)

-- Capture_spec, beside the existing emblem test near line 1092
-- assert Toast.show's sixth argument equals ns.Ranks.of(dex:score()).index
```

- [ ] **Step 2: Run** `busted`. Expected: the new tests FAIL.

- [ ] **Step 3: Implement.** In `Settings.normalise`, `arrival` is normalised with
  `ns.ToastFx.arrival` (and is `"plain"` when `ns.ToastFx` is absent) before the generic
  string branch, which still handles `theme`. Move `test` so it is accepted both bare
  and with an argument. In `Init.lua`, pull the help printing into one local function
  used by both the fallback and a bad `test` rank, and add the HELP line
  `"/souldex test <1-8> - the sample as that rank would see it"` under the existing
  `/souldex test` line.

- [ ] **Step 4: Run** `busted` and `luacheck .`. Expected: PASS.

- [ ] **Step 5: Commit** `feat: arrival and motes settings, /souldex test <1-8>`.

---

### Task 4: effect textures

**Files:**
- Create: `scripts/art/fx.html`, `art/fx/glow.tga`, `art/fx/light.tga`, `art/fx/edge.tga`
- Modify: `scripts/art/render.sh`, `spec/Art_spec.lua`

**Interfaces:**
- Produces: three 64 × 64, 32-bit, white-on-transparent textures at
  `Interface\AddOns\SoulDex\art\fx\<name>.tga`:
  - `glow`: a soft round disc, opaque white at the centre fading to nothing at the rim.
    Used for the glow, flares, motes and embers.
  - `light`: a horizontal streak across the middle rows, brightest at the left end and
    fading to nothing at the right (lights travel leftward).
  - `edge`: a vertical bar down the middle columns, white core with a soft falloff to
    either side.

- [ ] **Step 1: Write the failing test** in `spec/Art_spec.lua`:

```lua
it("has 64x64 32-bit white effect textures", function()
	for _, name in ipairs({ "glow", "light", "edge" }) do
		local path = "art/fx/" .. name .. ".tga"
		local data = bytes(path)
		assert.is_truthy(data, path .. " is missing")
		assert.equal(2, data:byte(3))
		assert.equal(64, data:byte(13) + data:byte(14) * 256)
		assert.equal(64, data:byte(15) + data:byte(16) * 256)
		assert.equal(32, data:byte(17))
		assert.equal(0, data:byte(18 + 4), path .. ": first pixel's alpha")
		local drawn = 0
		for pixel = 0, 64 * 64 - 1 do
			local at = 18 + pixel * 4
			if data:byte(at + 4) > 0 then
				drawn = drawn + 1
				assert.same({ 255, 255, 255 }, { data:byte(at + 1, at + 3) }, path)
			end
		end
		assert.is_true(drawn > 100, path .. " is empty")
	end
end)
```

- [ ] **Step 2: Run** `busted spec/Art_spec.lua`. Expected: FAIL, files missing.

- [ ] **Step 3: Draw `scripts/art/fx.html`** with a `?fx=<name>` parameter, each drawing
  256 × 256 from the top-left on a transparent page, pure white with alpha only (as
  `gear.html` does). Add a loop to `render.sh` after the cog that shoots each and writes
  `art/fx/<name>.tga` through `to_tga.py`, and list them in the script's header comment.

- [ ] **Step 4: Run** `scripts/art/render.sh`, then `busted spec/Art_spec.lua`.
  Expected: PASS. `git add art/fx scripts/art`.

- [ ] **Step 5: Commit** `feat: white glow, light and edge textures for popup effects`.

---

### Task 5: draw Capture and the motes

**Files:**
- Create: `src/ToastDraw.lua`, `spec/Toast_spec.lua`
- Modify: `src/Toast.lua`, `SoulDex.toc` (add `src\ToastDraw.lua` above `src\Toast.lua`),
  `docs/technical.md`

**Interfaces:**
- Consumes: everything `ToastFx` produces; `art/fx/*.tga`; `Toast.accent`;
  `ns.db.settings.arrival`, `.motes`.
- Produces:
  - `ToastDraw.supported(frame) -> boolean`
  - `ToastDraw.attach(holder, body)`: called once per popup, builds the effect layers
  - `ToastDraw.start(holder, plan, hex, rank, motesOn)`: `plan` may be `nil` (motes only)
  - `ToastDraw.update(holder, t)`, `ToastDraw.stop(holder)`
  - `Toast.state()` gains `arrival` (`"plain"` or the plan's kind) and `holdStart`.

**Frame structure** (this replaces the single backdrop frame in `Toast.lua`'s `build`):
- `holder`: plain frame at the popup's position; carries scale, alpha, the `OnUpdate`
  clock and the slide. Not clipped.
- `holder.glow`: a frame one level below `holder`, holding Capture's glow texture, so
  the glow can pass the bar's space and still sit beneath the rank-up bar.
- `holder.reveal`: child of `holder`, anchored `TOPLEFT`, clips its children; its width
  is `330 * ToastFx.openAt(plan, t)`. Hidden while that is 0 (a texture or frame can't
  be 0 px wide).
- `holder.body`: child of `reveal`, 330 × 54, the `BackdropTemplate` frame with every
  texture and font string today's popup has.
- `holder.ghost`: an emblem texture on `holder` at the emblem's place, shown from the
  start of an arrival until the bar is fully open.
- Lights, the edge and the flare before opening are textures on `holder`; embers, the
  inside-edge glow and motes are on `body`, under the text.

- [ ] **Step 1: Write the failing tests** in `spec/Toast_spec.lua`. Copy the frame stub
  from `spec/UI_spec.lua` (its `stub`, `methods` and `CreateFrame` set-up), add
  `SetClipsChildren`, `SetBlendMode`, `SetVertexColor` and `SetTexture` as recording
  methods, load `Themes`, `Settings`, `Rarity`, `Ranks`, `UIFormat`, `UIList`, `ToastFx`,
  `ToastDraw`, `Toast`, and set `ns.db = { settings = ns.Settings.normalise({}) }`. Drive
  time with `local function run(frame, seconds)` calling `frame.scripts.OnUpdate(frame, 0.05)`
  repeatedly. `result`, `info`, `ctx` are `{ isNew = true, points = 5, total = 1 }`,
  `{ name = "Hogger", classification = "elite" }`, `{ zone = "Elwynn Forest" }`.

```lua
it("is today's popup when nothing is chosen", function()
	ns.Toast.show(result, info, ctx, "ffd25a", "emblem", 8)
	assert.equal("plain", ns.Toast.state().arrival)
	near(0.3, ns.Toast.state().holdStart)
end)
it("plays Capture at rank 8 and holds for 4 s after the bar is open", function()
	ns.db.settings.arrival = "capture"
	ns.Toast.show(result, info, ctx, "ffd25a", "emblem", 8)
	local s = ns.Toast.state()
	assert.equal("capture", s.arrival)
	near(1.54, s.holdStart)
	run(holder(), 5.4)
	assert.is_true(ns.Toast.state().shown)
	run(holder(), 0.8)
	assert.is_false(ns.Toast.state().shown)
end)
it("is plain at rank 1 whatever is chosen", function()
	ns.db.settings.arrival = "capture"
	ns.Toast.show(result, info, ctx, "ffd25a", "emblem", 1)
	assert.equal("plain", ns.Toast.state().arrival)
end)
it("does not replay an arrival over a popup already on screen", function()
	ns.db.settings.arrival = "capture"
	ns.Toast.show(result, info, ctx, "ffd25a", "emblem", 8)
	run(holder(), 0.5)
	ns.Toast.show(result, { name = "Wolf" }, ctx, nil, "emblem", 8)
	local s = ns.Toast.state()
	assert.equal("plain", s.arrival)
	assert.is_true(s.shown)
	near(0, s.t)
end)
it("falls back to plain where the client cannot clip or blend", function()
	missing.SetClipsChildren = true
	ns.db.settings.arrival = "capture"
	assert.has_no.errors(function() ns.Toast.show(result, info, ctx, "ffd25a", "emblem", 8) end)
	assert.equal("plain", ns.Toast.state().arrival)
end)
it("shows the rank-up bar at once beside a Capture arrival", function()
	ns.db.settings.arrival = "capture"
	ns.Toast.show(result, info, ctx, "ffd25a", "emblem", 8)
	ns.Toast.showRank({ index = 8, count = 8, name = "Lord of Souls", score = 25000 })
	assert.is_true(rankFrame().shown)
end)
it("colours the effects by the soul, and by the theme for an ordinary mob", function()
	ns.db.settings.motes = true
	ns.Toast.show(result, info, ctx, "ffd25a", "emblem", 8)
	assert.equal("ffd25a", ns.Toast.state().fxColor)
	ns.Toast.show(result, { name = "Wolf" }, ctx, nil, "emblem", 8)
	assert.equal("c9a8ff", ns.Toast.state().fxColor)
end)
it("turns motes on with their switch, at any arrival, and never at rank 1", function()
	ns.db.settings.motes = true
	ns.Toast.show(result, info, ctx, "ffd25a", "emblem", 8)
	assert.equal(16, ns.Toast.state().motes)
	ns.Toast.show(result, info, ctx, "ffd25a", "emblem", 1)
	assert.equal(0, ns.Toast.state().motes)
end)
```

  The copied stub answers every unknown method with a no-op, so a missing client call
  has to be modelled: keep a `missing` table, reset in `before_each`, and have the stub's
  `__index` return `nil` for any name in it. `holder()` and `rankFrame()` are the two frames `Toast.prepare` builds, found in the
  stub's `created` list; `Toast.state()` gains `fxColor` and `motes` for these tests.

- [ ] **Step 2: Run** `busted spec/Toast_spec.lua`. Expected: FAIL.

- [ ] **Step 3: Implement `src/ToastDraw.lua` and rework `src/Toast.lua`.**
  - `Toast.show` computes `showing = holder:IsShown()`, then
    `plan = ToastDraw.supported(holder) and ToastFx.plan(settings.arrival, rank, showing)`.
  - The `OnUpdate` clock: with a plan there is no slide and no band of light; alpha is 1
    from the start; the hold runs from `ToastFx.holdStart(plan)` for the same 4 s, then
    the same 0.5 s fade. Without a plan the timeline is exactly today's (0.3 slide, band
    of light, 4 s, 0.5 fade).
  - Effect textures use `SetBlendMode("ADD")` and `SetVertexColor` from the hex; the
    textures are created once per popup and reused (32 lights, 24 embers, 16 motes is
    the most any rank needs). `ToastDraw.stop` hides them all; `start` calls it first.
  - `supported` is false when the frame lacks `SetClipsChildren` or a texture lacks
    `SetBlendMode`; every `ToastDraw` entry point runs under `pcall` in `Toast`, and a
    failure hides the effects and shows the open bar.
  - The rank-up frame is built as today and is not given effects.
  - `Toast.rescale` and `Toast.offsets` keep working: scale goes on `holder`.
  - Record the frame structure and the reasons (clipping, the 0 px rule, the glow's
    level, why a second popup skips the arrival) in `docs/technical.md` under a new
    "Popup effects" heading, and add `ToastFx` and `ToastDraw` to its module table.

- [ ] **Step 4: Run** `busted` and `luacheck .`. Expected: PASS, including every
  existing `Toast` and `Capture` test.

- [ ] **Step 5: Commit** `feat: Capture arrival and drifting motes on the popup`.

---

### Task 6: the Game and Look tabs

**Files:**
- Modify: `src/Options.lua`, `spec/UI_spec.lua`

**Interfaces:**
- Consumes: `ToastFx.next`, `ToastFx.name`, `Options.testPopup(quiet, rank)`,
  `Settings.DEFAULTS.arrival`, `.motes`.
- Produces:
  - `Options.TABS = { "Game", "Look" }`
  - `Options.LOOK_ITEMS = { { key = "motes", label = "Drifting motes" } }`
  - `Options.stepArrival(by)`: steps `settings.arrival`, plays a silent sample, syncs
  - `Options.selectTab(name)`

- [ ] **Step 1: Write the failing tests** in `spec/UI_spec.lua`, using its `button`,
  `nth` and `find` helpers:

```lua
it("the options open on Game and switch to Look", function()
	loadDb()
	ns.Options.toggle()
	local game, look = button("Game"), button("Look")
	assert.is_truthy(game) assert.is_truthy(look)
	assert.is_true(game.underline.shown) assert.is_false(look.underline.shown)
	assert.is_true(button("Reset window").shown) assert.is_false(button("Test popup").shown)
	look.scripts.OnClick()
	assert.is_true(look.underline.shown)
	assert.is_false(button("Reset window").shown) assert.is_true(button("Test popup").shown)
end)
it("the Arrival arrows step, save, wrap and play a silent sample", function()
	local db = loadDb()
	local shows, sounds = 0, 0
	local playSound = _G.PlaySound
	_G.PlaySound = function() sounds = sounds + 1 end
	ns.Toast = { show = function() shows = shows + 1 end, rescale = function() end }
	ns.Options.toggle()
	ns.Options.stepArrival(1)
	assert.equal("capture", db.settings.arrival)
	assert.equal(1, shows)
	ns.Options.stepArrival(1)
	assert.equal("plain", db.settings.arrival)
	assert.equal(0, sounds)
	_G.PlaySound = playSound
end)
it("Drifting motes saves and plays a silent sample", function()
	local db = loadDb()
	local shows = 0
	ns.Toast = { show = function() shows = shows + 1 end, rescale = function() end }
	ns.Options.toggle()
	local check = find("CheckButton", function(f) return f.label and f.label.text == "Drifting motes" end)
	check.checked = true
	check.scripts.OnClick(check)
	assert.is_true(db.settings.motes)
	assert.equal(1, shows)
end)
it("tells an Initiate that arrivals grow with rank", function()
	local db = loadDb()
	ns.Options.toggle()
	local hint = find("Frame", function(f) return f.hint and f.hint.text == "Grows with your rank. Initiate is plain." end)
	assert.equal(ns.Ranks.of(ns.dex:score()).index == 1, hint.shown)
end)
```

  The existing options tests (`nth("+", 1)`, `button("Reset")`, the Settings page test)
  must keep passing unchanged.

- [ ] **Step 2: Run** `busted spec/UI_spec.lua`. Expected: the new tests FAIL.

- [ ] **Step 3: Implement.**
  - Tab strip: two buttons across the panel's width under the title rule, painted like
    the main window's tabs (`UI.backdrop` with `DIVIDER` / `TAB_BG`, a 2 px `ACCENT`
    `underline` texture shown on the chosen one, label `WHITE` / `TEXT`). The tab is not
    saved; the panel opens on Game.
  - Each tab's controls live in their own child frame; `selectTab` shows one and hides
    the other. Game: the eight `Options.ITEMS` switches, then Reset window. Look: the
    Theme row, a `POPUP` heading, the Arrival row (`<`, name, `>`, built like the Theme
    row), the Drifting motes switch, the hint frame (a muted line with an (i) whose tip
    is "`/souldex test 8` shows the top rank."), the `SIZE` group, then Test popup.
  - The panel's height is the taller tab's, fixed.
  - The game Settings page shows both groups in one column under `GAME` and `LOOK`
    headings; `fill` is split so the panel and the page share the row builders.
  - `sync()` also sets the Arrival name, the motes switch and the hint's visibility.
  - A switch in `LOOK_ITEMS` plays `Options.testPopup(true)` after saving.

- [ ] **Step 4: Run** `busted` and `luacheck .`. Expected: PASS.

- [ ] **Step 5: Commit** `feat: options panel split into Game and Look tabs`.

---

### Task 7: docs, checks, changelog, build

**Files:**
- Modify: `docs/product.md`, `docs/look-and-feel.md`, `docs/in-game-checks.md`,
  `CHANGELOG.md`

- [ ] **Step 1: `docs/product.md`.** In the popup section: the Arrival choice (Plain,
  Capture), that it and the motes grow with rank and Initiate is plain, that a soul
  claimed while a popup is up shows at once with no arrival. In the commands table:
  `/souldex test <1-8>`. Rewrite the options paragraph for the two tabs, listing each
  tab's controls in order and the Settings page's two headings.

- [ ] **Step 2: `docs/look-and-feel.md`.** Under "The popups": Capture's sequence and
  the motes, in the spec's words and numbers, and the one-colour rule. Add the options
  tabs to the layout notes.

- [ ] **Step 3: `docs/in-game-checks.md`.** Add under Popups:
  - Look tab, Arrival `>` to Capture: a silent sample. The bare emblem appears, lights
    fly into it, a round glow starts only when the first light lands and is never cut
    flat, the emblem flares, the bar unrolls left to right. The name is readable for as
    long as a plain popup's.
  - `/souldex test 2` through `/souldex test 8`: each stronger than the last; `test 1`
    is the plain slide; `test 9` prints the help.
  - Drifting motes on: motes rise under the text, in the soul's colour; none at rank 1.
  - Arrival and motes at popup size 60% and 160%: nothing is misplaced or cut off.
  - Each theme: an ordinary mob's effects take the theme's title colour.
  - Two new souls within a second or two: the second replaces the first at once, no
    second arrival.
  - A claim that ranks you up with Capture on: "RANK UP" shows at once under the bar's
    space and the glow never draws over it.
  - Arrival back to Plain, motes off: the popup is exactly as before this change.
  And under Options: the Game and Look tabs, what each holds, that the panel does not
  change size between them, that the Settings page has both groups, and the Initiate
  hint on a rank-1 character.

- [ ] **Step 4: `CHANGELOG.md`.** Under `## [Unreleased]`, in the file's voice:
  - A new look for the new-soul popup, if you want it: pick the Capture arrival and
    drifting motes on the options' new Look tab. Both grow with your rank.
  - `/souldex test <1-8>` shows the sample popup as any rank would see it.
  - The options are split into Game and Look tabs.

- [ ] **Step 5: Run** `luacheck .` and `busted`. Expected: 0 warnings, all pass. Then
  `scripts/build.sh` from the main checkout. Expected: a zip is built and installed.

- [ ] **Step 6: Commit** `docs: popup arrivals round one`. Then give the user the checks
  from Step 3 to run in game. Round one is done when they have.

---

## Round two (after the user has played round one)

Not planned in detail until round one's in-game results are in; they may change the
numbers and the drawing approach. It adds, on the same groundwork:

- `ToastFx.ARRIVALS` grows to `plain, capture, reel, trace, vortex`, with names "Cast and
  reel", "Trace and pull" and "Vortex", and a plan function for each from the spec's
  formulas.
- `ToastFx` motion for the returning soul, the border tracers, the ring's arcs and the
  curved lights; `ToastDraw` layers for the square-tile start, the ring and the tracers
  (a ring-arc texture joins `art/fx/`).
- Docs, in-game checks and a changelog line for the three, then the spec and both plans
  are folded into the docs and deleted, as `CLAUDE.md` asks.

### Carried over from round one's reviews

Small items the reviews raised and left for round two. None affects the default popup.

- `Toast`: after a drawing error part-way through an arrival the clock is not reset, so
  the band of light can show part-way or the popup can fade early (error path only).
- `Toast.launch` sets the ghost emblem's texture; that belongs in `ToastDraw.start`.
- `ToastDraw`: embers and motes sit on texture sublevels above the emblem icon; settle
  after the in-game check.
- `ToastFx.edgeAt` hardcodes 330, duplicating `ToastDraw`'s width; `glowAt` assumes a
  plan has at least one light; `ToastFx.rank` accepts hex and exponent text.
- `Options`: the `track` / `untracked` per-control show and hide exists only because the
  test stub does not hide a hidden frame's children. Make the stub do that and remove
  the mechanism. `fillLook` is long; the Theme rule is drawn inline.
- `Options`: the hint row keeps its 26 px above rank 1, leaving a gap over SIZE; the tab
  strip ends where the first row starts; the game Settings page is about 518 px tall
  with no scroll frame.
- Tests: no assertion on light, edge or mote anchor coordinates; none for `sync()`
  updating the Arrival name, the Settings page headings, or the popup switch being off.
- Docs: `technical.md` says the edge crop is columns 19 to 45; two lines in
  `look-and-feel.md` run past the wrap width.
