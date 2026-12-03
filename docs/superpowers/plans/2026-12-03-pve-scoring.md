# PvE scoring rebalance Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Repeat PvE claims score in the same range as PvP. That means a 12-star mastery
ladder, ×5 stars for elites, rares and dungeon bosses, and a new dungeon boss tier of 15
first, then +10 on a later day. Everyone's past claims are rescored on update.

**Architecture:**
- A generated `src/DungeonData.lua` lists each vanilla dungeon's bosses.
- A pure `src/Dungeons.lua` answers "is this soul a dungeon boss?" from the soul's name
  and the zone names its claims are saved under.
- `src/Points.lua` asks it while scoring, so old claims rescore with no migration.
- Everything else reads scores through `Points`, so the UI, Friends and ranks follow.

**Tech Stack:** Lua 5.1 (WoW: Forever, Interface 16001), busted, luacheck, LuaJIT for
the generator.

**Spec:** `docs/superpowers/specs/2026-12-03-pve-scoring-design.md`

## Global Constraints

- First-claim values are unchanged: normal/minus 1, elite 5, rare/rareelite 10, world
  boss and raid boss 25, player 10. Dungeon boss: 15.
- On a later UTC day: rares and dungeon bosses +10, players +3, stored in
  `entry.bonus`. Bonuses already saved stay as they are.
- Raid and world bosses: +25 on every claim, and no stars.
- Star steps: `5, 10, 25, 50, 100, 150, 200, 300, 400, 500, 750, 1000`, then one every
  `250`.
- Star points (×1): `2, 3, 8, 12, 25, 25, 25, 50, 50, 50, 125, 125`, then `125` each.
- Star weight: ×5 for elite, rare, rareelite and dungeon boss; ×1 for every other soul.
- When rules overlap, the higher worth wins. A soul's worth never goes down.
- Repeat claims stay silent: a popup only for a new soul or a new star.
- A dungeon boss's first-claim popup title is exactly `DUNGEON BOSS SOUL CLAIMED`.
- No comments in Lua; the "why" goes in `docs/technical.md`. Tabs for indentation.
- Pure modules call no WoW API and are tested through `LoadAddonFile`.
- New `src/` files go in `SoulDex.toc` above `src\Init.lua` and must be `git add`ed.
- A behaviour change updates `docs/product.md`, `docs/in-game-checks.md` and
  `CHANGELOG.md` `## [Unreleased]` in the same change.
- Souls are "claimed", never "caught", in player text. No Pokémon names.
- `src/DungeonData.lua` is generated: never hand-edit it.
- Commit with the GitHub no-reply address; no local paths or emails in the repo.
- `luacheck .` and `busted` pass after every task.

## Review Focus

1. **A whispered name with odd case or spaces** (`"lord roccor "`) still matches a
   boss. Test in Task 1.
2. **A boss name outside its dungeon** (a mob with the same name in the open world)
   scores by its classification, not as a dungeon boss. Tests in Tasks 1 and 3.
3. **A star that pays 25 or more** (a ×5 star pays up to +625) must not play the
   legendary boss sound. That sound stays for a new soul worth 25 or more. Test in
   Task 4.
4. **A friend's dex** (`db.flat`) is still scored at face value, even when it holds a
   dungeon boss. Test in Task 3.
5. **A dungeon boss first claimed with no classification**, then filled in as elite
   later, keeps 15 and never drops to 5. Test in Task 3.

---

## Before Task 1

The 1.8.2 CurseForge image refresh is uncommitted on `main`. Ask the user whether to
commit it on its own first. Then create the branch `pve-scoring` from `main`.

## Task 1: Dungeon boss lookup

**Files:**
- Create: `src/Dungeons.lua`
- Create: `spec/Dungeons_spec.lua`
- Modify: `SoulDex.toc`: add `src\DungeonData.lua` and `src\Dungeons.lua` after
  `src\Raids.lua`, before `src\Points.lua`. Create `src/DungeonData.lua` now as
  `local _, ns = ...` plus `ns.DungeonData = ns.DungeonData or {}`; Task 5 replaces it
  with generated data.

**Interfaces:**
- Consumes: `ns.DungeonData`, a list of
  `{ key, name, zone, instanceID, bosses = { { id, name }, ... } }`.
- Produces:
  - `ns.Dungeons.bossIn(zone: string?, name: string?) -> boolean`
  - `ns.Dungeons.isBoss(entry: table) -> boolean`: true when `entry.name` is a boss
    in any zone key of `entry.places`.
  - `ns.Dungeons.reset()`: drops the cached index (used by specs).

- [ ] **Step 1: Write the failing tests** in `spec/Dungeons_spec.lua`. Use a fake
  `ns.DungeonData` with Blackrock Depths (zone `"Blackrock Depths"`, bosses
  `Lord Roccor`, `Emperor Dagran Thaurissan`) and a dungeon listing `Twin` twice.
  - `bossIn("Blackrock Depths", "Lord Roccor")` is true.
  - `bossIn("Blackrock Depths", "  lord roccor ")` is true.
  - `bossIn("Searing Gorge", "Lord Roccor")` is false.
  - `bossIn("Blackrock Depths", "Dark Iron Guard")` is false.
  - `bossIn` with the duplicated name is false.
  - `bossIn(nil, "Lord Roccor")` and `bossIn("Blackrock Depths", nil)` are false, and
    so is a table passed for either argument.
  - `isBoss({ name = "Lord Roccor", places = { ["Blackrock Depths"] = { count = 1 } } })`
    is true.
  - The same entry with places only in `"Searing Gorge"` is false; an entry with no
    `places` is false.
- [ ] **Step 2: Run them to see them fail:** `busted spec/Dungeons_spec.lua`. Expected:
  FAIL, `src/Dungeons.lua` not found.
- [ ] **Step 3: Implement `src/Dungeons.lua`.** On first use, build an index
  `lowerZone -> { lowerTrimmedName -> count }` from `ns.DungeonData`. A name counts
  only when its count is 1. Normalise names the way `Raids.idByName` does: lower case,
  trimmed.
- [ ] **Step 4: Run** `busted spec/Dungeons_spec.lua && luacheck .`. Expected: PASS,
  0 warnings.
- [ ] **Step 5: Commit:**
  `git add src/Dungeons.lua src/DungeonData.lua spec/Dungeons_spec.lua SoulDex.toc && git commit -m "feat: dungeon boss lookup"`

## Task 2: The new scoring rules

**Files:**
- Modify: `src/Points.lua` (the whole module)
- Test: `spec/Points_spec.lua`

**Interfaces:**
- Consumes: `ns.Dungeons.isBoss(entry)` (Task 1). If `ns.Dungeons` is nil, no soul is
  a dungeon boss.
- Produces (all used by Tasks 3 and 4):
  - `Points.DUNGEON_BOSS = 15`, `Points.DAILY = 10` (replaces `DAILY_RARE`),
    `Points.DAILY_PLAYER = 3`, `Points.BOSS = 25`, `Points.SCORING = 2` (the
    scoring version, used by Task 3's rescore notice).
  - `Points.STAR_STEPS` (the 12 steps), `Points.STAR_EVERY = 250`.
  - `Points.forMob(classification, isRaidBoss, isDungeonBoss) -> number`: raid boss
    25; otherwise the classification value, raised to 15 for a dungeon boss.
  - `Points.isDungeonBoss(entry) -> boolean`.
  - `Points.base(entry, flat) -> number`: `entry.points`, raised to 15 when not flat
    and the entry is a dungeon boss.
  - `Points.rule(entry, flat) -> "boss" | "daily" | "mastery"`: `"boss"` for
    `worldboss`, or for points ≥ 25 when not flat; `"daily"` for rare, rareelite or a
    dungeon boss; otherwise `"mastery"`.
  - `Points.starWeight(entry) -> 1 | 5`.
  - `Points.starPoints(stars: number, weight: number?) -> number`. The weight defaults
    to 1; this replaces the classification argument.
  - `Points.mobWorth(entry)`:
    - boss: base × count;
    - daily: base + bonus + star points;
    - mastery: base + star points.
  - `Points.again(entry, before, prevLast, now, isPlayer) -> points, newStars?`:
    - boss: base;
    - player: +3 on a later day;
    - daily: +10 on a later day plus any star gain;
    - mastery: the star gain.

- [ ] **Step 1: Rewrite the tests in `spec/Points_spec.lua`** with these values. Load
  `src/Dungeons.lua` with a fake `ns.DungeonData` (Blackrock Depths, `Lord Roccor`)
  before `src/Points.lua`.
  - `Points.stars`:
    - 0 → 0, 4 → 0, 5 → 1, 9 → 1, 10 → 2, 25 → 3, 50 → 4, 100 → 5, 150 → 6;
    - 200 → 7, 300 → 8, 400 → 9, 500 → 10, 750 → 11, 999 → 11, 1000 → 12;
    - 1249 → 12, 1250 → 13, 1500 → 14, 3000 → 20.
  - `Points.starSpan`: 0 → (0, 5), 7 → (5, 10), 999 → (750, 1000),
    1000 → (1000, 1250), 1499 → (1250, 1500).
  - `starPoints(n)`:
    - 0 → 0, 1 → 2, 2 → 5, 3 → 13, 4 → 25, 5 → 50, 8 → 150, 10 → 250;
    - 12 → 500, 14 → 750.
  - `starPoints(1, 5)` = 10, and `starPoints(12, 5)` = 2500.
  - `forMob`:
    - keep the existing cases;
    - `forMob("elite", false, true)` = 15, `forMob("rare", false, true)` = 15 and
      `forMob(nil, false, true)` = 15;
    - `forMob("worldboss", false, true)` = 25, `forMob("elite", true, true)` = 25.
  - `starWeight`: normal, minus and nil → 1; elite, rare and rareelite → 5; a
    normal-classified Lord Roccor in Blackrock Depths → 5.
  - `rule`:
    - keep the existing cases;
    - Lord Roccor (elite, points 5, BRD place) → `"daily"`;
    - Lord Roccor with classification `worldboss` → `"boss"`.
  - `mobWorth`:
    - old elite Lord Roccor (points 5, 10 claims in BRD) = 15 + 25 = 40;
    - a rare with points 10, bonus 4 and count 5 = 10 + 4 + 10 = 24;
    - a normal mob at 1000 claims = 501; an elite at 1000 claims = 2505;
    - the same Lord Roccor entry with places only in Searing Gorge = 5 + 25 = 30.
  - `again`:
    - a rare (count 3, previous claim on day 10, now day 11) → 10, and `entry.bonus`
      is 10;
    - the same day → 0;
    - an earlier day → 0;
    - a rare going from 4 to 5 claims on a later day → 20 with 1 star;
    - a player on a later day → 3;
    - an elite going from 9 to 10 claims → 15 with 2 stars.
- [ ] **Step 2: Run them to see them fail:** `busted spec/Points_spec.lua`. Expected:
  FAIL on the star values and the dungeon boss cases.
- [ ] **Step 3: Implement the interfaces above in `src/Points.lua`.** `starSpan` past
  1,000 claims steps by `STAR_EVERY`, as it does today.
- [ ] **Step 4: Run** `busted spec/Points_spec.lua && luacheck .`. Expected: PASS.
  Other specs may now fail on old numbers; Task 3 fixes them.
- [ ] **Step 5: Commit:**
  `git add src/Points.lua spec/Points_spec.lua && git commit -m "feat: new star ladder, x5 stars, dungeon boss tier"`

## Task 3: Claims and the dex use the new rules

**Files:**
- Modify: `src/Dex.lua`:
  - `recordMob` (81–136) and its fill-gaps path (105–117);
  - `methods:stars` (324–332);
  - a new `methods:takeRescoreNotice`.
- Modify: `src/Init.lua`, the `PLAYER_LOGIN` handler (192–198).
- Test: `spec/Dex_spec.lua`. Fix old numbers in `spec/Browse_spec.lua`,
  `spec/View_spec.lua` and `spec/Capture_spec.lua` where they fail.
- Docs: `docs/product.md` (the Points section, about 265–286), and `CHANGELOG.md`
  under `## [Unreleased]`.

**Interfaces:**
- Consumes: Task 2's `Points.*` and Task 1's `Dungeons.bossIn(zone, name)`.
- Produces:
  - The `recordMob` result gains `dungeonBoss = true` when the soul is a dungeon boss.
  - `methods:stars(entry)` returns nil only for the `"boss"` rule, or a flat raid
    entry. Rares and dungeon bosses now get stars.
  - `methods:takeRescoreNotice() -> boolean`. It returns true
    once, when the dex holds claims and `db.scoring ~= Points.SCORING`. It always sets
    `db.scoring = Points.SCORING`.

- [ ] **Step 1: Update the failing tests in `spec/Dex_spec.lua`.** Load `src/Dungeons.lua`
  with a fake `ns.DungeonData` (Blackrock Depths, Lord Roccor) in `before_each`.
  - Rewrite "earns a mob mastery stars at 10, 25…":
    - claims 1–4 pay 0;
    - claim 5 pays 2 with 1 star;
    - claim 10 pays 3 with 2 stars;
    - the score after 10 claims is 1 + 5 = 6;
    - `dex:stars` after 25 claims returns `{ 3, 25, 25, 50 }`.
  - "elites earn ×5 stars": 10 claims of an elite = 5 + 25 = 30.
  - "credits claims made before the update": a Boar with 1,050 claims has 12 stars and
    a score of 1 + 500; adding Lucifron with 4 claims at 25 gives 501 + 100.
  - "pays a rare +10 on a later day and stars it":
    - the claims pay 10 (day 10), 0 (same day), 10 (day 11), 0 (same day), and then
      20 for the 5th claim on day 14 (+10 for the new day, plus the first star, 2 × 5);
    - the score is 10 + 20 (bonus) + 10 (stars) = 40;
    - `dex:stars` is 1.
  - "stars raid trash but not raid bosses": 10 Core Hound claims = 5 + 25 = 30.
  - A friend's dex (flat) keeps its face-value total, even with a Lord Roccor entry
    whose places are in Blackrock Depths.
  - "a dungeon boss scores 15, then +10 on a later day":
    - the first claim (elite, zone Blackrock Depths) pays 15, with
      `result.dungeonBoss == true`;
    - again the same day pays 0, and on the next day 10;
    - a claim with a clock that went backwards pays 0.
  - "the same name outside its dungeon is a plain elite": a first claim in Searing
    Gorge pays 5, and `result.dungeonBoss` is nil.
  - "rescores an old dungeon boss": a saved elite Lord Roccor (points 5, 10 claims in
    BRD) → `dex:score()` is 40.
  - "a dungeon boss claimed with no classification keeps 15": the first claim has
    classification nil and pays 15; a later claim with `elite` leaves
    `entry.points >= 15`, and the score never drops.
  - "takes the rescore notice once":
    - a db with one mob and no `scoring` → true, then false;
    - a new empty db → false, and `db.scoring == 2`.
- [ ] **Step 2: Run them to see them fail:** `busted spec/Dex_spec.lua`. Expected: FAIL
  on the dungeon boss, rare-star and notice tests.
- [ ] **Step 3: Implement in `src/Dex.lua`.**
  - In `recordMob`, work out `ns.Dungeons and ns.Dungeons.bossIn(ctx.zone, info.name)`
    once.
  - Pass it as the third argument to both `Points.forMob` calls.
  - Set `dungeonBoss` on the result.
  - Change `methods:stars` and add `takeRescoreNotice` as in Interfaces.
- [ ] **Step 4: Print the notice in `src/Init.lua`.** At `PLAYER_LOGIN`, after the
  greeting, and whatever the greeting setting: when `ns.dex:takeRescoreNotice()` is
  true, `Print` one line:
  `"Points reworked: mastery stars pay more and dungeon bosses count. Your hunt is now worth |cff9dff3a<score> pts|r (<rank>)."`
  `<rank>` is `ns.Ranks.of(score).name`. Wrap the call in `pcall`, as the other login
  work is.
- [ ] **Step 5: Run `busted`** and fix only old expected numbers in the Browse, View and
  Capture specs. Change no behaviour there.
- [ ] **Step 6: Update `docs/product.md` Points.**
  - Replace the table with the spec's scoring table, adding a Dungeon boss row.
  - Rewrite the Mastery bullet with the new steps, the points and ×5.
  - Add the dungeon boss rule: it is matched by exact name in the dungeon its claims
    are saved under, and a repeat claim stays silent.
  - Add the one-time login line.
- [ ] **Step 7: Add `CHANGELOG.md` `## [Unreleased]` lines**, saying what players get:
  - Mastery stars come sooner (the first at 5 claims) and pay far more. Elites, rares
    and dungeon bosses earn five times as much. Your past claims count straight away.
  - Dungeon bosses are their own tier: 15 for the first claim, then +10 when you claim
    them again on a new day.
  - Rares pay +10 when claimed again on a new day (was +2), and now earn stars.
- [ ] **Step 8: Run** `luacheck . && busted`. Expected: all pass.
- [ ] **Step 9: Commit:**
  `git add src/Dex.lua src/Init.lua spec docs/product.md CHANGELOG.md && git commit -m "feat: claims score with the new rules; one-time rescore line"`

## Task 4: Popup title, sound and star row

**Files:**
- Modify: `src/Toast.lua`, `Toast.title` (30–43) and `Toast.show` (209).
- Modify: `src/Capture.lua`, `Capture.soundFor` (546–554).
- Modify: `src/UIFormat.lua`, `F.CARD_STARS` (402): set it to 12.
- Test: `spec/Capture_spec.lua` (the sound test at 1039, and the title tests near
  2651) and `spec/UIFormat_spec.lua` (402, 446–450).
- Docs: `docs/product.md` (Popups and sounds), `docs/in-game-checks.md` (Popups).

**Interfaces:**
- Consumes: `result.dungeonBoss` (Task 3).
- Produces: `Toast.title(info, stars, dungeonBoss) -> string`.

- [ ] **Step 1: Write the failing tests.**
  - `Toast.title({ classification = "elite" }, nil, true)` is
    `"DUNGEON BOSS SOUL CLAIMED"`, and a star title still wins:
    `Toast.title({ classification = "elite" }, 2, true)` is `"MASTERY: 2 STARS"`.
  - `soundFor({ kind = "mob", points = 125, stars = 5 })` is 1, the usual sound.
  - `soundFor({ kind = "raid", points = 25, isNew = true })` is 2, and so is
    `{ kind = "mob", points = 25, isNew = true }`.
  - Keep the rank and player cases.
  - The card star row has `total = 12`; with 14 stars, `lit` is 12 and `extra` is 2.
- [ ] **Step 2: Run them to see them fail:**
  `busted spec/Capture_spec.lua spec/UIFormat_spec.lua`. Expected: FAIL.
- [ ] **Step 3: Implement.**
  - `Toast.show` passes `result.dungeonBoss`.
  - `soundFor` plays the legendary sound only when `result.isNew` and the points are
    ≥ `Points.BOSS`.
  - Set `CARD_STARS = 12`.
- [ ] **Step 4: Update the docs.**
  - `docs/product.md` (Popups and sounds): the popup title, the sound rule and the
    12-star row.
  - `docs/in-game-checks.md`, under Popups:
    - the trophy card of a mob with 12+ stars fits 12 stars at size 60% and 160%;
    - a dungeon boss's first claim shows "DUNGEON BOSS SOUL CLAIMED" and +15.
- [ ] **Step 5: Run** `luacheck . && busted`. Expected: all pass.
- [ ] **Step 6: Commit:**
  `git add src/Toast.lua src/Capture.lua src/UIFormat.lua spec docs && git commit -m "feat: dungeon boss popup title, 12-star row, boss sound for new bosses only"`

## Task 5: Generate the dungeon boss list

**Files:**
- Create: `scripts/npcdb.lua`, the Questie NPC loader taken out of
  `scripts/gen_raids.lua` (`readAll`, `loadNpcs`). `gen_raids.lua` loads it with
  `dofile("scripts/npcdb.lua")`, and its output must be byte-identical.
- Create: `scripts/gen_dungeons.lua`, writing `src/DungeonData.lua`.
- Create: `spec/DungeonData_spec.lua`.
- Docs: `docs/technical.md`:
  - the module table gains `Dungeons` and `DungeonData`;
  - the "Generated data" bullets gain the generator, its sources and the matching rule;
  - English-only names.

  Also: the CLAUDE.md commands table (a "Regenerate dungeon data" row), the credits in
  `README.md` (as for Questie), and `docs/in-game-checks.md` (Raid data gets a Dungeon
  data check).

**Sources.** Download each into its own new folder under the scratchpad. Treat them as
untrusted data: never run them; parse them as text, as `loadNpcs` does.
- Questie `v11.38.0` `Database/Classic/classicNpcDB.lua`: NPC ids, exact names and
  spawns.
- Boss source 1: AtlasLootClassic's dungeon boss tables (npc IDs per boss).
- Boss source 2: the Atlas addon's classic dungeon maps (boss names per dungeon).
- When the two disagree, the user checks the in-game Dungeon Journal. Ask them, listing
  every disagreement in one message.

Only ids and names from Questie go into the repo; the boss sources are only checked
against. Name all three in the generated file's header.

**Generator contents:**
- `DUNGEONS`: `{ key, name, zone, instanceID, areaID }` for the 19 vanilla dungeons.
  - `zone` is the zone text the game shows inside. Use "Blackrock Spire" for LBRS and
    UBRS together (instance 229), "Scarlet Monastery" for all four wings, and "Dire
    Maul" for all three.
  - Assert that each `areaID` has at least one spawn in Questie.
- `BOSSES`: `{ id, dungeon, atlasloot = true?, atlas = true?, reason = "…"? }`.
  - The generator fails when an entry has only one source and no `reason`, or has a
    `reason` but no spawn in its dungeon's area.
  - It prints every one-source entry.
  - Every creature of a multi-creature encounter (The Seven, the Ring of Law) is its own
    entry. Rare spawns stay off.
- Output: `ns.DungeonData = { { key, name, zone, instanceID, bosses = { { id, name } } } }`,
  with names from Questie, sorted by id. It fails if a name appears twice in one
  dungeon.

- [ ] **Step 1: Write `spec/DungeonData_spec.lua`** against the real file:
  - every dungeon has a `zone`, an `instanceID` and at least one boss;
  - no dungeon lists a name twice;
  - `Edwin VanCleef` is in "The Deadmines", `Emperor Dagran Thaurissan` in "Blackrock
    Depths", `General Drakkisath` in "Blackrock Spire" and `Darkmaster Gandling` in
    "Scholomance";
  - `Dungeons.bossIn` (with the real data) agrees for all four.
- [ ] **Step 2: Run it to see it fail:** `busted spec/DungeonData_spec.lua`. Expected:
  FAIL, because the placeholder data is empty.
- [ ] **Step 3: Move the loader to `scripts/npcdb.lua`.** Rerun
  `luajit scripts/gen_raids.lua <classicNpcDB.lua>`; `git diff src/RaidData.lua` must
  show no changes.
- [ ] **Step 4: Assemble the boss list from the two sources**, and bring the user the
  disagreements in one message. Write `BOSSES` with their answers as the `reason`
  lines.
- [ ] **Step 5: Run** `luajit scripts/gen_dungeons.lua <classicNpcDB.lua>`. Expected: one
  line per dungeon with its boss count (Blackrock Depths about 20), then the
  one-source list.
- [ ] **Step 6: Update the docs** listed under Files.
- [ ] **Step 7: Run** `luacheck . && busted`. Expected: all pass.
- [ ] **Step 8: Commit:**
  `git add scripts/npcdb.lua scripts/gen_raids.lua scripts/gen_dungeons.lua src/DungeonData.lua spec/DungeonData_spec.lua docs CLAUDE.md README.md && git commit -m "feat: generated dungeon boss list"`

## Task 6: The points slide, the page text and the in-game checks

**Files:**
- Modify: `docs/curseforge/source/feature-5-points.html`, `docs/curseforge/description.md`
  (the "The score" section) and `README.md` (the matching section).
- Modify: `docs/in-game-checks.md` (a new `## Points` section).
- Render: `docs/curseforge/source/render.sh`, then
  `git checkout -- docs/curseforge/images/banner* docs/curseforge/images/logo* docs/curseforge/images/icon*`
  to restore the brand PNGs. Check `git status` shows only the feature PNGs changed.

- [ ] **Step 1: Update the slide's table** to these rows (soul, example, first,
  again):

  | Soul | Example | First | Again |
  |---|---|---|---|
  | Mob | Young Wolf | +1 | ★ Mastery stars |
  | Elite | Hogger | +5 | ★ Stars ×5 |
  | Rare | Mor'Ladim | +10 | +10 on a new day, plus stars |
  | Dungeon boss | Emperor Thaurissan | +15 | +10 on a new day, plus stars |
  | Raid boss | Ragnaros | +25 | +25, every single claim |
  | Player | Stabbyface | +10 | +3 on a new day |

  - The ladder shows the 12 steps and the ×1 points, ending "+250 / +125 each".
  - Bullets: "**12 stars** by 1,000 claims, then one every 250"; "Elites, rares and
    dungeon bosses earn stars **×5**".
  - Keep the paragraph's voice. Drop "once a day".
- [ ] **Step 2: Render**, restore the brand PNGs, and look at
  `docs/curseforge/images/feature-5-points.png`. All six rows and the ladder must fit,
  with nothing clipped.
- [ ] **Step 3: Update the score bullets** in `description.md` and `README.md` to the
  same rules. Use "on a new day" wording; no "once a day".
- [ ] **Step 4: Add `## Points` to `docs/in-game-checks.md`:**
  - a dungeon boss's first claim shows +15;
  - the next UTC day, a repeat claim shows no popup and the score rises by 10;
  - a second claim that day adds nothing, but counts towards stars;
  - the 5th claim of a new normal mob shows "MASTERY: 1 STAR" and +2;
  - the first login after the update prints the "Points reworked" line once, and not
    again after `/reload`.
- [ ] **Step 5: Commit:**
  `git add docs/curseforge README.md docs/in-game-checks.md && git commit -m "docs: points slide and page text for the new scoring"`

## After Task 6

- Delete the spec and this plan; their content now lives in `docs/product.md` and
  `docs/technical.md` (CLAUDE.md: fold specs into the docs once built).
- Build with `scripts/build.sh` and hand the user the in-game checks from Tasks 4–6.
- No tag and no push unless the user asks.
