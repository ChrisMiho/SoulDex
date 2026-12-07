# SoulDex: look, feel and voice

How SoulDex looks, sounds and talks. What it does is in [product.md](product.md); how it
is built is in [technical.md](technical.md). A change to anything a player sees should
fit this page, or change it.

## The vibe

**Cool, polished, WoW, warlock, premium.** SoulDex is a soul hunter's trophy case, not a
spreadsheet and not a cute collectathon. Every claim is a trophy, the score earns a
rank, and the window feels like part of a warlock's grimoire: dark, dense, purple with
a fel-green edge.

- **Tagline:** "Their souls. Your collection."
- **Small and dense.** The player turned down layouts for being "over complicated",
  having "dead space" and being "too much". Every pixel earns its place; a feature that
  needs room takes it from nothing else.
- **Quiet by default, loud for big moments.** A new soul gets a popup and a chime;
  repeats are silent unless they earn something. Guild chat hears only milestones and
  high ranks.
- **Darker and demonesque, not gold.** An early version had "too much gold". Ranks,
  milestones and rank-ups use the accent (fel green in the default theme); gold is left
  to elites, where the game itself uses it.

## Voice and words

- Souls are **claimed**, never "caught" (the code still says `catch` internally; players
  never read it). "Sharded" is fine for players ("Sharded ×3").
- Popup titles shout in caps: `SOUL CLAIMED`, `ELITE SOUL CLAIMED`, `RARE SOUL CLAIMED`,
  `RARE ELITE SOUL CLAIMED`, `BOSS SOUL CLAIMED`, `PLAYER SOUL CLAIMED`,
  `MASTERY: 3 STARS`, `RANK UP`.
- Empty states are in character: "No souls claimed yet. Go drain something.", "Roster
  still sealed: 8 bosses wait inside. Every soul you claim here is kept."
- **Flavour lines** on mob cards are short and silly, built from templates ("A Wolf of
  Elwynn. Bites first, howls later."). Fixed per mob. Players get none.
- **Guild tails** follow every guild announcement, picked by the message so the same
  news always reads the same: "They always look so surprised.", "They never learn.",
  "The shards keep coming.", "A shard for every one of them.", "Soul Shards don't farm
  themselves.", "The bags grow heavier.", "Somewhere, a demon is taking notes.", "No soul
  goes to waste."
- **Rank names** (score from): Initiate 0, Acolyte 50, Soul Thief 250, Shardbinder
  1,000, Reaper 2,500, Soul Harvester 5,000, Soul Tyrant 10,000, Lord of Souls 25,000.
- **Milestone names.** Unique mobs: 10 First Harvest, 50 Soul Collector, 100 A Hundred
  Voices, 250 Shard Hoarder, 500 Soul Baron, 1000 A Thousand Souls. Unique players: 1
  First Blood, 10 Headhunter, 25 Menace, 50 Dreaded, 100 Nemesis. Raids: "<Raid>
  Drained" each, and "Raid Reaper" for all. A milestone always reads "<name> (<goal>)"
  in chat, "<name> · <goal>" in the list.
- Chat lines are plain sentences with the addon's name in front, and never more than
  one per event. Personal lines go to the player's own chat frame only.
- **No Pokémon names or art** anywhere a player sees (CurseForge trademark rules). "Dex"
  alone is fine.
- The public page, README and changelog say what players get, never how a workaround
  works (the soul-name whisper is never described there).

## The window

- **380 × 300**, movable, Escape closes it. Scales as a whole (text and all) from 60% to
  160%: SIZE in the options, `/souldex scale`, or the size grip in the bottom-right
  corner. Zoom, not more room: the layout never reflows.
- Background shades from a lighter top (`SHADE_TOP`) to near-black (`SHADE_BOTTOM`), a
  flat fill where the client lacks gradients. 1 px border in `BORDER`.
- **Top to bottom:**
  1. Title bar (20 px): the rank emblem of the dex on screen (14 px), "SoulDex · <tab>",
     the rank chip (rank name in the accent, in a small dark box), the tab's total and
     the score, the gear and ×. The gear is a flat 12 px cog in `HEADER`, white under
     the pointer.
  2. A 2 px rank progress line in place of a rule: dark track, accent fill.
  3. The toolbar strip (20 px): search box, Sort, Show or Group; on Me the All / Mobs /
     PvP buttons. Show opens a menu under it (16 px rows, the choice on the left, its
     count muted on the right, the current one marked like a selected row) in the
     button's colours, on top of the lists.
  4. The body: a compact **left list** (124 px wide, draggable to 200 px) and a **right
     list** of names with `×count`. Friends uses 164 px on the left.
  5. Tabs along the bottom (18 px): **Me · Mobs · Players · Raids · Milestones · Friends**.
     The active tab has an accent underline.
- **Rows:** 16 px on the left, 17 px on the right. The selected left row has a 2 px
  accent marker on its left edge. A soul's row has a 2 px stripe in its rarity colour
  (dull purple for ordinary mobs). Unfinished goals carry a 2 px accent progress line
  along the bottom of the row over a dark track.
- **Markers are textures,** because the game font lacks ★ ☠ ✓ ◀ ✕: the elite star, the
  boss skull, the done tick. Back and close are plain "«" and "×". A Mobs continent
  header starts "- " when open and "+ " when folded, for the same reason.
- **Mastery stars** in rows read "7★ ×212", the star tinted in the accent so it is never
  mistaken for the elite's gold star.
- **Browsing a friend** turns the window's edge, the tabs and the chosen tab's underline
  **blue** (`5fb4ff`, tabs not chosen `2f5a80`, the same in every theme), adds a blue
  banner over the tabs ("Browsing <name>'s dex · pick a tab"), and makes the window
  14 px taller for the banner and 18 px for the compare chips (332 in all). The Me tab
  takes the friend's first name, cut to nine letters and "…" past ten.
- **Compare colours** (the same in every theme): **Missing** (they have it, you don't)
  is green (`GOOD`); **Only mine** is amber `ffb84d` and not clickable; **Shared** keeps
  its own colour.

## The trophy card

Clicking a soul slides a card in from the right over the names list (0.2 s, eased);
the left list stays visible. Top to bottom:

- A header band tinted in the soul's colour (rarity or class), fading down. In it: an
  icon with a border in that colour (the game's icon for the creature type; the rank
  emblem, whole and on a dark backing, for unknown types and other client languages;
  crossed swords for players), the name in that colour, a line "Elite · Lv 11 Humanoid
  · Gnoll" (players: "Lv 38 Orc Rogue"), and the points as a badge at the top right.
- The flavour line, set off by a bar on its left (`QUOTE_BAR`), no quote marks, in
  `FLAVOUR`.
- Mastery, on every soul's card (mobs, raid creatures and players): twelve stars, lit ones in the accent, "+N" past
  twelve, a 3 px bar under it, and "12 / 25 to next star" right-aligned under the bar.
- Four cells in a 2 × 2 grid, small caps label over value. Mobs: Claimed, First, Where,
  Last. Players: Sharded, Guild, First, Last. A missing value is a dash.
- Players: their places listed below the cells (scrolls).
- "« Back" at the bottom right.

## The Me tab

A **rank crest** on the left (emblem, rank name in the accent, "RANK N OF 8", score, a
4 px bar, "<points> pts to <rank>"), **six tiles** in two rows of three on the right
(number over a small label, `TILE_BG` / `TILE_EDGE`), and a **records** list under
them. Everything fits without scrolling.

## The popups

- **New soul:** 330 × 54, slides down near the top of the screen (0.3 s), holds 4 s,
  fades 0.5 s. A 3 px bar on its left edge and a fade of the same colour behind the
  icon (the soul's colour; the accent for a mastery star). Icon: your rank emblem after
  the claim. Title in caps (above), the name, "<zone> · Soul #N", and the points large
  on the right ("+25" over "PTS"). As it lands a band of light crosses it once (0.45 s).
  Border and title take the soul's colour; an ordinary mob's use the theme's.
- **Rank up:** a second popup 8 px under the first: "RANK UP", the rank in the accent,
  "Rank 4 of 8 · next: Reaper at 2,500", the score on the right, the new rank's emblem.
- Both stay the same distance from the top of the screen at every popup size.
- **Sounds:** the usual loot chime for a claim, the heavier legendary chime for a boss
  (a new creature soul worth 25 points or more; a star never plays it), the level-up
  fanfare for a rank-up.

## Colours

### Fixed in every theme

| Use | Hex |
|-----|-----|
| Elite | `ffd25a` (gold) |
| Rare, rare elite | `c0c0c0` (silver) |
| Boss | `ff9a5a` (orange) |
| Players | the game's class colours |
| Browsing a friend | `5fb4ff`, tabs not chosen `2f5a80` |
| Only mine (compare) | `ffb84d` |

A theme must never change what a colour means in a list.

### Themes

Four themes, each a whole look: chrome, text tones, accent and its own rank emblems.
**Soul Shard** is the default and the branding look. Every theme defines every slot.

| Slot | Used for | Soul Shard | Fel | Shadow | Ember |
|------|----------|-----------|-----|--------|-------|
| TEXT | ordinary text | e8e0f0 | e4f0dc | e0e0f5 | f2e4dc |
| WHITE | emphasis | ffffff | ffffff | ffffff | ffffff |
| TITLE | title, buttons | c9a8ff | b8f07a | a9b4ff | ffb08a |
| MUTED | secondary text | 9a8fb0 | 94a886 | 8c8cb0 | b09a8f |
| HEADER | section heads, card edge | 8a72b8 | 76a050 | 6e74b8 | c06a50 |
| UNKNOWN | not-yet-claimed names | 4d4360 | 3e4d34 | 3e3e5c | 5c3e36 |
| DIM | offline, done goals | 6e6385 | 66785a | 5f5f85 | 85665c |
| FLAVOUR | the card's quote | b9a6d9 | a9c890 | a3a8d9 | d9b4a3 |
| GOOD | new, done, score, Missing | 7dff6a | 7dff6a | 8ad8ff | ffe9a8 |
| ACCENT | rank, stars, markers, underline | 9dff3a | ccff33 | c18cff | ff7a1a |
| BG | window, popup, options | 14101c | 0f140b | 0c0c18 | 160d0b |
| PANE_BG | trophy card, Friends panes | 0d0a14 | 0a0e07 | 08080f | 0e0807 |
| SHADE_TOP | window shading, top | 241835 | 1a2612 | 181a33 | 2e1410 |
| SHADE_BOTTOM | window shading, bottom | 0b0812 | 060904 | 050509 | 090504 |
| BORDER | borders, scroll thumb | 6b4fa0 | 4f8a2a | 4b4a8f | 9a3022 |
| DIVIDER | dividers, rules, button hover | 3d2d5c | 2d4a1c | 2a2a52 | 4f1d16 |
| TAB_BG | tabs, buttons | 251b36 | 1a2a12 | 17172e | 2a1410 |
| BUTTON_EDGE | button border | 5a4486 | 437a24 | 3f3e7a | 7f2a1d |
| TRACK | bar tracks | 2d2240 | 22351a | 1f1f3d | 351a14 |
| SELECTED | selected row | 3a2a55 | 2c4a1e | 2a2a55 | 52221a |
| HOVER | hovered row | 2a2040 | 1f3216 | 1c1c38 | 3a1913 |
| ROW_LINE | line under a row | 1d1629 | 141f0e | 121224 | 1f100c |
| TILE_BG | Me tiles, card cells | 151020 | 111a0c | 0f0f1f | 1a0f0c |
| TILE_EDGE | their border | 231a35 | 1e2e15 | 1c1c36 | 301a14 |
| QUOTE_BAR | bar beside the quote | 4a3470 | 3a6324 | 34336b | 6b2a1c |
| CHIP_BG | rank chip, card badge | 0a1404 | 0a1404 | 120f26 | 1f0e04 |
| CHIP_EDGE | their border | 3d6b1f | 5f8f1f | 4a3d8f | 7a3d12 |

`src/Themes.lua` is the source of truth for these values. Chat lines and the game's own
tooltips keep their colours in every theme.

## Rank emblems

Original art, one per rank, shipped as 64 × 64 32-bit uncompressed TGA in `art/`
(Soul Shard) and `art/<theme>/` (the others). Each rank builds on the one below:

| Rank | Emblem |
|------|--------|
| 1 Initiate | The shard alone at 60% scale, faces greyed, no glow: a dull grey sliver |
| 2 Acolyte | Full-size violet shard on a soft violet glow |
| 3 Soul Thief | + a dark disc and a thin plain iron band (no rivets) |
| 4 Shardbinder | + the full band (keyline, bevel, lit and shadowed rims) with eight rivets |
| 5 Reaper | + three ring spikes: bottom and both sides |
| 6 Soul Harvester | + five spikes, a fel-lit inner rim and fel light on the shard's lower edges |
| 7 Soul Tyrant | + fel bolts crackling off the shard; eight spikes evenly round the ring |
| 8 Lord of Souls | + arcs across the shard's face, an outer fel aura, the top three spikes taller as a crown |

Per theme, the violet family takes the theme's main hue and the fel family its accent
(Fel: green shard, yellow-green bolts; Shadow: indigo shard, violet lightning; Ember:
blood-red shard, orange fire). Emblems must read at 14 px in the title bar. They are
generated (`scripts/art/`), never hand-edited, and never replaced by game art.

The addon-list entry and the minimap button use the top rank's emblem.
