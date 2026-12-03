# PvE scoring rebalance

## Intent

PvP outscores PvE by a wide margin. On Forever's battlegrounds nearly every enemy is a
new player, so a Warsong Gulch match pays about 100 points (10 per new player). Repeat
PvE claims pay almost nothing: 1,000 claims of one mob earn 38 points of mastery stars,
and a dungeon boss scores as a plain elite. Endgame warlocks farm dungeons such as
Blackrock Depths for pre-raid gear for hours, and that grind should keep pace with
PvP.

The user is happy for PvE players to catch up, and for everyone's score to rise when
they update. They call that "a potential win".

## Goals

- Repeat PvE claims (stars, rares and dungeon bosses) pay in the same range as PvP.
- Dungeon bosses become their own tier, above rares and below raid bosses.
- More stars along the mastery road, starting earlier, each paying more.
- The rule for repeat claims fits on the points slide in one plain line.

## Non-goals

- No change to first-claim values for mobs, elites, rares, raid or world bosses, or
  players (1 / 5 / 10 / 25 / 10).
- No change to player repeats (+3 on a later day), or to raid and world boss repeats
  (+25 every claim, "a kill is a kill").
- No change to the rank thresholds (Initiate 0 … Lord of Souls 25,000). Revisit after
  play.
- No change to milestones; they count souls, not points.

## Anti-goals

- A wrong name in the dex. The boss list never names a mob in the dex: it only adds
  points to a soul that was already named correctly.
- A rule players can't follow from the popup and the slide.
- Repeated boss kills on the same day paying the daily bonus more than once.
- Noise: the change in score shows in at most one chat line, once.

## The scoring (decided)

| Soul | First claim | Claimed again on a later day | Mastery stars |
|---|---|---|---|
| Mob (normal, minus) | 1 | — | ×1 |
| Elite | 5 | — | ×5 |
| Rare, rare elite | 10 | +10 | ×5 |
| Dungeon boss | 15 | +10 | ×5 |
| Raid boss, world boss | 25 | +25 on every claim, same day too | none |
| Player | 10 | +3 | none |

- "A later day" works as it does today: the claim's UTC calendar day comes after the
  day of the soul's previous claim. Several runs in one day pay the +10 once, but every
  kill still counts towards stars.
- The +10 for rares and dungeon bosses is kept in `entry.bonus`, as the daily rare bonus
  is today. Bonuses already earned stay as they are, at +2 each, because the days of
  past claims are not saved.
- Rares get stars for the first time.
- The elite star multiplier rises from ×2 to ×5, matching the 1:5 first-claim ratio.

### The star ladder

| Claims | 5 | 10 | 25 | 50 | 100 | 150 | 200 | 300 | 400 | 500 | 750 | 1,000 | every 250 more |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| ×1 | +2 | +3 | +8 | +12 | +25 | +25 | +25 | +50 | +50 | +50 | +125 | +125 | +125 |
| ×5 | +10 | +15 | +40 | +60 | +125 | +125 | +125 | +250 | +250 | +250 | +625 | +625 | +625 |

From 50 claims on, a ×1 soul has earned half a point per claim in stars. A ×1 soul at
1,000 claims has 500 star points; a ×5 soul has 2,500. There are 12 stars up to 1,000
claims (8 today), then one star per 250 claims (500 today).

### What a session earns (for checking the numbers)

| Session | Today | New |
|---|---|---|
| Warsong Gulch match, about 10 new players | ~100 | ~100 |
| 100 claims of one new normal mob | 8 | 51 |
| A known dungeon run on a new day: 60 elites, 4 bosses | ~5 | ~190 |
| A full Blackrock Depths run on a new day (about 20 bosses) | small | ~200 from bosses, plus elite stars |

## Rescoring

Stars are worked out from saved claim counts, so the new ladder and multipliers apply to
every past claim when a player updates. Dungeon bosses already claimed are recognised by
name (below) and rescored: 15 base instead of 5, and ×5 stars, which elites already get.

- No rank-up popup or guild announcement fires for the jump. `rankGained` compares the
  score before and after a single claim, so the jump passes silently. Keep it that way:
  announcing ranks a player reached long ago in their history would be noise.
- **My call:** one chat line at the first login after the update, saying the points
  were reworked and giving the new score and rank. A saved scoring version makes sure it
  is shown only once. A new character, with no claims yet, gets no line.
- Friends running an older version keep sending scores worked out the old way. The
  leaderboard mixes old and new scores until everyone has updated. This is acceptable
  and not handled.

## Dungeon bosses: the list (approach B, the user's pick)

**Approaches considered**

- **A. A boss name list kept by hand.** Simple, but nothing checks it against the game's
  data.
- **B. Generate the list from game data, as `scripts/gen_raids.lua` does for raids.**
  The user picked this. The data for every vanilla dungeon is available now, and the
  same pipeline will cover Forever's raids and dungeons as their data comes out.
- **C. Detect bosses in game** (boss frames, encounter events). Rejected: it can't
  rescore past claims, it needs API checks on the Forever client, and it builds on
  dungeon claiming, which is the least proven part of SoulDex.

**Sources.** NPC ids, names and dungeon membership come from the Questie Classic NPC
database the raid generator already reads, with the same safe text-only parsing. The
boss flag comes from creature rank 3 plus a hand-kept boss list in the generator, as
for raids. The user points to the in-game Dungeon Journal and the Atlas or AtlasLoot
addons as references for which NPCs are bosses. Use them to build and check the
hand-kept list. If data is copied rather than only checked against, credit the source
and check its licence first, as Questie is credited.

**Which NPCs are bosses (decided).** Two sources, the Dungeon Journal and
Atlas/AtlasLoot, are compared so the list is right. A creature both sources call a
boss goes on the list. Where they disagree, the generator's hand-kept list decides,
with a one-line reason for each entry, as the raid generator's `HAND_BOSSES` and
`EXCLUDED` lists do. The generator or its spec reports every disagreement, so none
slips through unseen. Where an encounter names several creatures (The Seven, the Ring
of Law), each creature is a boss.

Rares need no list: the game's classification (`rare`, `rareelite`) tells SoulDex at
the claim, and it stays readable inside instances. Rare spawns stay off the boss
list.

**When rules overlap (my call): the higher worth wins**, so a soul's points never go
down:

- A listed boss that is also a rare scores as a dungeon boss: 15 first, then the same
  +10 and stars.
- A dungeon creature the game classifies as `worldboss` stays a world boss: 25 on every
  claim.

**Blackrock Spire (my call).** Lower and Upper Blackrock Spire share instance 229 and
are one dungeon entry, as Scarlet Monastery and Dire Maul are. Matching goes by
instance ID whatever instance type the client reports, so UBRS bosses are dungeon
bosses even if the game calls UBRS a raid. The same goes for any other instance the
client reports as a raid that isn't in `RaidData`.

**Output.** A generated `src/DungeonData.lua` (never hand-edited), with one entry per
vanilla dungeon:

- its name as the game shows it in the zone text, so a saved place can be matched;
- its instance ID;
- its bosses: NPC id and exact name.

Only bosses are listed, not trash. Forever-only dungeons, when known, are hand-kept in
`src/ForeverData.lua`, as the Forever raids are. Regenerate the data with
`luajit scripts/gen_dungeons.lua <path>`, or the raid generator can write both files;
the builder decides.

**Matching.** Inside instances the game hides names and NPC ids, and a soul's name
arrives later through the soul-name whisper (`docs/technical.md`, claim pipeline). A
mob counts as a dungeon boss when:

- its exact name (case and spaces aside) is a boss of the dungeon it was claimed in,
  told by the zone name its claims are saved under. That works the same for new and
  old claims, and it needs no new saved data;
- and the name appears only once in that dungeon's list.

This mirrors `Raids.idByName`. The list never changes a soul's name: it only decides
its points.

- The lists are English, as the raid lists are. On a non-English client a dungeon boss
  doesn't match and scores as the elite the game says it is. This is accepted, the same
  limit as for raid creatures (`docs/backlog.md`).
- Multi-wing dungeons that share one instance (Scarlet Monastery, Dire Maul) are one
  entry whose boss list covers every wing.
- Whether "dungeon boss" is worked out at scoring time or saved on the entry at claim
  time is the builder's call. Either way, a soul claimed before this change must be
  rescored without a new claim.

## UI and words

- The trophy card's star row shows 12 stars instead of 8. Check that it fits at every
  window size; if it doesn't, the builder picks the smallest fix (smaller stars, or two
  lines).
- **Repeat claims stay silent (decided).** A repeat claim shows a popup only when it
  earns a star, as today. The +10 and +3 later-day bonuses and the +25 raid boss
  repeats add to the score without a popup or a chat line. When one claim earns a star
  and a bonus together, the star popup and the "Mastery: … reached N stars (+P pts)"
  line show everything that claim earned (my call; `result.points` already holds the
  sum).
- The first star now comes at 5 claims.
- **A dungeon boss's first-claim popup says "DUNGEON BOSS SOUL CLAIMED" (decided)**,
  where the game's classification would say "ELITE". This gives the tier its own status.
  Nothing else changes for dungeon bosses: their colour, the filters, "rarest soul" and
  friends' dexes stay as they are, still by the game's classification. A full tier is
  left for later.
- The Points table in `docs/product.md` gets a Dungeon boss row and the new repeat and
  star rules.
- Player wording for repeats: "+10 when you claim them again on a new day" for rares and
  dungeon bosses, "+3 …" for players. This replaces "once a day", which read as a limit
  on claiming.

## Done means

- `src/Points.lua` and its callers implement the tables above. `spec/Points_spec.lua`
  covers:
  - every row;
  - the star ladder past 1,000 claims;
  - the later-day rule for dungeon bosses;
  - rescoring an old elite entry that turns out to be a dungeon boss.

  `luacheck .` and `busted` pass.
- A `DungeonData` spec, like the raid data spec, checks that:
  - every dungeon has bosses;
  - no name appears twice in one dungeon;
  - a few known bosses are flagged, such as Edwin VanCleef and Emperor Dagran
    Thaurissan.
- The docs are updated:
  - `docs/product.md` (Points);
  - `docs/technical.md` (the new data file, its generator and the matching rule);
  - `docs/in-game-checks.md` (see below);
  - `CHANGELOG.md` under `[Unreleased]`.
- In-game checks:
  - claim a dungeon boss: the popup says "DUNGEON BOSS SOUL CLAIMED" and shows +15;
  - claim it again on a later day: no popup, and the score rises by 10;
  - claim the same boss again that day: no bonus, but stars still count;
  - the trophy card shows 12 stars at the smallest and largest sizes;
  - the one-time rescore line appears at the first login after the update, then never
    again.
- The public page follows the new rules:
  - the points slide (`docs/curseforge/source/feature-5-points.html`) is re-rendered;
  - `docs/curseforge/description.md` and `README.md` are updated;
  - the brand PNGs are restored after rendering.

## Left to the builder

- Whether the dungeon boss flag is worked out at scoring time or saved on the entry.
- Whether dungeons get their own generator or share the raid generator.
- The exact wording of the one-time rescore line, in the brand voice
  (`docs/look-and-feel.md`).
- How the star row fits on the trophy card.
