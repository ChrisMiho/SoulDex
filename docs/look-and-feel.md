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
  `MASTERY: 3 STARS`, `RANK UP`, `BOUNTY CLAIMED`, `YOUR BOUNTY CLAIMED`,
  `MOST WANTED CLAIMED`.
- Empty states are in character: "No souls claimed yet. Go drain something.", "Roster
  still sealed: 9 bosses wait inside. Every soul you claim here is kept."
- **Flavour lines** on mob cards are short and silly, built from templates ("A Wolf of
  Elwynn. Bites first, howls later."). Fixed per mob. Players get none.
- **Guild announcements** read "[SoulDex] <name>: <what was done>. <tail>": a plain
  statement, no exclamation marks, no brackets around the goal. They are never in the
  first person: the line is sent under the player's name, so it must not put words in
  their mouth.
- **Guild tails** end every guild announcement: one dry, dark sentence about that kind
  of news, never a generic one. Each kind (mobs, players, mastery, dungeons, raids,
  rank) has its own four to six in `Flavour.GUILD_TAILS`, picked by the message so the
  same news always reads the same. Players: "They all respawned. Their souls did not."
  Mobs: "The bag whispers at night now." Mastery: "Practice makes permanent." Raids:
  "Nothing left in there but echoes." Rank: "The imp has stopped talking back."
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
     PvP buttons and on Friends All / Mobs / PvP / Bounties (48 px each, 3 px apart from
     the left: 201 px for four; each tab with its own saved choice). On the Black Book
     tab the same place holds **Wanted** (64 px) and **My claims** (100 px, 3 px to its
     right: 167 px, inside the 201 px the four view buttons use), the chosen one drawn
     like a chosen view button. A chosen view button, and a chosen compare chip, takes
     the chosen tab's fill, edge and text colour, so it matches the tabs along the
     bottom in every theme. Show opens a menu under it (16 px rows, the
     choice on the left, its count muted on the right, the current one marked like a
     selected row) in the button's colours, on top of the lists.
  4. The body: a compact **left list** (124 px wide, draggable to 200 px) and a **right
     list** of names with `×count`. Friends uses 164 px on the left.
  5. Tabs along the bottom (18 px): **Me · Mobs · Players · Raids · Milestones · Friends
     · Black Book**, 2 px apart. Tab labels take the theme's tab text colour; the active tab
     is drawn in the theme's chosen-tab fill, edge and text with an accent underline. Each tab is its
     label plus 14 px (at least 34 px); when the row would run past 349 px (it stops short
     of the resize grip in the corner, as when the Me tab carries a browsed friend's
     name) every tab loses padding together, a pixel at a time, down to 6 px.
- **Rows:** 16 px on the left, 17 px on the right. The selected left row has a 2 px
  accent marker on its left edge. A soul's row has a 2 px stripe in its rarity colour
  (dull purple for ordinary mobs). Unfinished goals carry a 2 px accent progress line
  along the bottom of the row over a dark track.
- **Markers are textures,** because the game font lacks ★ ☠ ✓ ◀ ✕: the elite star, the
  boss skull, the done tick. Back and close are plain "«" and "×", and "Leaderboard ›
  Bounties" uses the plain "›". A Mobs continent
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

## The Black Book

A tab of its own, after Friends. It uses the Friends tab's split,
164 px on the left and 197 px on the right. The right side does one job at a time:
posting, one player, or one claim's story.

- **Left, top to bottom, both views:** the list (16 px rows, scrolls), then at the
  bottom a thin rule and two lines in `MUTED`: "Posted by you" with "3 of 15" and "Added
  automatically" with "0 of 200" (37 px in all). Headers are in `HEADER` with their
  count on the right in `MUTED`. A right text that holds a name is cut to 12 characters
  with "…", so the name on the left keeps its room; a left text still too long for what
  is left ends in "...".
  - **Wanted:** "WANTED" with "N players" ("1 player"), then one row per listed player:
    the name in its class colour (`TEXT` when the class is not known) with, on the right,
    "Most Wanted" in `ACCENT`, else "yours" in `ACCENT`, else the poster or "N warlocks"
    in `MUTED`. The selected row has the accent marker.
  - **My claims:** "BOUNTIES YOU POSTED" with "N claimed", the rows (name in class colour,
    the claimer on the right in `MUTED`, "you" in `ACCENT`), a 6 px gap, "BOUNTIES YOU
    CLAIMED" with N, the rows ("for <poster>" in `MUTED`).
- **Right, Wanted, nothing selected (the add panel):** the header "ADD A BOUNTY"; the
  name box (hint "Name or target") with **Post** (38 px) beside it;
  the **Reason (optional)** box at full width under it (the boxes 16 px high, 4 px in from
  each side, in the Friends add box's colours `PANE_BG` and `DIVIDER`); then a list that
  scrolls: "Whoever takes their soul with a Soul Shard claims the bounty." in `MUTED`,
  wrapped, a rule, "SUGGESTIONS" with "click twice to post", and the suggestions (16 px
  rows): the name in class colour with the reason muted on the right, cut to 22
  characters with "…" when longer. A clicked suggestion turns into "Post a bounty on
  <name>?" with "click again", both in `ACCENT` and marked like a selected row. While
  Post is asking about your target, the name box's hint reads "Post <name>? Click again"
  in `ACCENT`. A box's hint ends in "..." rather than run past the box. At the bottom,
  wrapped in `MUTED`: "Everyone's claims are ranked on Leaderboard › Bounties."
- **Right, Wanted, a player selected:** a fixed 20 px top row with **« Back** (48 px)
  at the left and "open" or "Most Wanted" in `ACCENT` at the right, which stays put; under
  it the lines (15 px, scroll): the name large in class colour (white when unknown); "Level 38 Orc Rogue · <Guild>" in
  `MUTED`, wrapped; for Most Wanted "Killed 3 warlocks, 7 times in all" in `MUTED`; a
  rule; "WANTED BY"; per poster, newest first, "You · <date>" or "<name> · <date>" in
  `TEXT` with "killed you ×3" or "killed ×2" in `MUTED` on the right, and that poster's
  reason under it in `FLAVOUR`, wrapped; a rule; "In your dex" with "×3" in `GOOD` or
  "not yet" in `DIM`. At the bottom, 2 px up: **Edit reason** (70 px) and **Withdraw**
  (64 px, 3 px to its right) when you have an open bounty on the name. Editing swaps
  them for a box at full width less **Save** (38 px) at the right.
- **Right, My claims:** "Pick one to see its story." in `MUTED`, or the story of the
  selected claim; at the bottom the same "Everyone's claims…" line as the add panel.
- **The story of a claim:** the name large in class colour with "claimed" in `DIM` at the
  right (on the leaderboard, "claimed" sits on the fixed 20 px top row instead, beside the **«
  <warlock>** button); the "Level …" line; a rule; "CLAIMED BY", then the claimer in
  `TEXT` ("You" in `ACCENT`) with the date in `MUTED`; a rule; "WAS WANTED BY" and the
  poster lines as under WANTED BY; a rule; "In your dex".
- **Suggestion reasons**, exactly: "killed you ×3" (SoulDex's own), "Spy: killed you
  ×3", "Spy: Kill on Sight", "Spy KoS: <reason>", "Naughty or Nice list", "Naughty:
  <note>", "Kill on Sight list", "KoS: <reason>". Every reason from another addon starts
  with that addon's name or short name, so the row says where it came from. Order: your
  own killers, then Spy's killers, then the lists; newest first within each.
- **Words:** bounties are **posted**, **withdrawn** and **claimed**; a claimed bounty is
  a trophy. Chat lines, exactly: "Bounty posted: the soul of <name>.", "Bounty
  withdrawn: <name> walks free.", "Bounty reason changed: <name>.", "Black Book: <name>
  killed you. Added.", "<Poster> wants the soul of <name>. It's in the Black
  Book.", "<Poster> added N names to the Black Book.", "Bounty claimed: you took the soul
  of <name>, wanted by <poster>." (or "wanted by A and B.", "wanted by N warlocks.",
  "your own bounty."), "Bounty claimed: <claimer> took the soul of <name>.", "Bounty
  claimed: <claimer> took the soul of <name>, as you asked.", "N of <Poster>'s bounties
  were claimed.", "You already have a bounty
  on <name>.", "You can't put a bounty on yourself.", "That isn't a character name.",
  "Your Black Book is full: 15 open bounties. Withdraw one first.", "Type a name,
  or target an enemy player whose name you can read first."
- **Nearby alert line:** "Black Book: <name> is near. " plus one of "Killed 3 warlocks
  ×7." (Most Wanted), "Killed you ×2." (your own bounty with kills), "Killed <poster>
  ×2." (a friend's bounty with kills), "Wanted by <poster>." or "Your bounty." (your own
  bounty alone, without kills). "you" never follows "Wanted by".
- **Empty states:** "No names in the Black Book yet. Someone out there has it coming.",
  "Nobody has killed you lately. As if mortals could.", "None of your bounties has been
  claimed yet, and you have claimed none.", "Pick one to see its story."
- **Tooltip line:** "Black Book: bounty posted by <name>", or "Black Book: Most Wanted"
  for a Most Wanted player, in the boss orange (`ff9a5a`), the same in every theme.
- **Bounties view** of the Friends leaderboard: the header "BOUNTY HUNTERS" with "N
  claimed", rows "1. <name>" in `TEXT` with "×3" in `MUTED`, your own "N. <name> (you)" in
  `TITLE`, as on the other views. The add box and **Clean up** are hidden here. The right
  pane: "Pick a warlock to see the souls they took." in `MUTED` until one is clicked; then
  the name large in white (`ACCENT` for yours), "N bounties claimed" in `MUTED`, a rule,
  "SOULS TAKEN" with "click one for its story", and each soul in class colour (`TEXT`
  when unknown) with its date in `MUTED`; a clicked soul shows its story with a **«
  <warlock>** button (as wide as its name) at the top left. Empty: "No bounty claimed
  yet. The first name crossed out could be yours." in `TEXT`, wrapped, then "A warlock
  appears here after taking the soul of a player in the Black Book." in `MUTED`; on the
  right "Nothing to show until a bounty is claimed."

## The trophy card

Clicking a soul slides a card in from the right over the names list (0.2 s, eased);
the left list stays visible. Top to bottom:

- A header band tinted in the soul's colour (rarity or class), fading down. In it: an
  icon with a border in that colour (the game's icon for the creature type; the rank
  emblem, whole and on a dark backing, for unknown types and other client languages;
  crossed swords for players), the name in that colour, a line "Elite · Lv 11 Humanoid
  · Gnoll" (players: "Lv 38 Orc Rogue", or "Lv 38 Female Orc Rogue" when the sex is
  known), and the points as a badge at the top right.
- The flavour line, set off by a bar on its left (`QUOTE_BAR`), no quote marks, in
  `FLAVOUR`.
- Mastery, on every soul's card (mobs, raid creatures and players): twelve stars, lit ones in the accent, "+N" past
  twelve, a 3 px bar under it, and "12 / 25 to next star" right-aligned under the bar.
- Four cells in a 2 × 2 grid, small caps label over value. Mobs: Claimed, First, Where,
  Last. Players: Sharded, Guild, First, Last. A missing value is a dash.
- Players: a list below the cells (scrolls), 15 px lines with the label in `HEADER` on
  the left and the value on the right. A line is shown only when its value is known,
  in this order and with exactly these words:
  - "Rank": "First Sergeant · rank 5"; "First Sergeant" or "rank 5" alone when only one
    is known.
  - "Title": the PvP title ("the Insane"), left out when it equals the rank's title.
  - "Guild rank": "Officer".
  - "Fights": "×7  4 won · 2 lost".
  - "Killing blows": "×3".
  - "Killed you": "×2".
  - Then the places: the zone in `TEXT`, coordinates and "×count" on the right.

  A browsed friend's card has none of the six lines: they are not sent.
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
- **Bounty:** the new-soul popup's bar, in the bounty colour (`ff2d46`) in every theme:
  border, left bar, the fade behind the icon, the title and every effect. For the
  warlock who took the soul: "BOUNTY CLAIMED", the name in class colour (white when not
  known), then exactly one of "Posted by <name>", "Your own bounty" or "N bounties",
  with " · Soul #N" added for a first claim or " · N stars" (" · 1 star") for a mastery
  star, and the claim's points on the right ("+10" over "PTS"; nothing when the claim
  earned none). For the poster: "YOUR BOUNTY CLAIMED", the name, "Claimed by <name>",
  no points. For anyone else when the player was Most Wanted: "MOST WANTED CLAIMED",
  the name, "Claimed by <name>", no points. Icon: your rank emblem.
- **Rank up:** a second popup 8 px under the first: "RANK UP", the rank in the accent,
  "Rank 4 of 8 · next: Reaper at 2,500", the score on the right, the new rank's emblem.
- Both stay the same distance from the top of the screen at every popup size.
- **Arrivals** (Look tab). Plain is the slide and band of light above. The others give
  times in seconds from the moment the popup is shown and `r` for the rank (2 to 8).
  The ring, sparks, border lines, Vortex's arcs, the wash, embers, motes and the
  returning soul are kept inside the bar's space (330 × 54). Capture's glow passes it
  before the bar exists, Capture's and Vortex's lights and Circle and dive's souls fly in from beyond
  the bar's right end before the bar has unrolled, Circle and dive's glow passes the bar as
  Capture's does, and the bright edge's glow can spill a few pixels past
  the right end as it finishes.
- **Capture** tells one story: the bare emblem appears where it will sit in the bar, with
  no box and no glow (0 to 0.3). Lights fly in from the right through the space the bar
  will occupy and into the emblem: `4r` of them, launched from 0.25 over a spread of
  `0.05r`, each taking 0.3 to 0.5. A round glow behind the emblem starts when the first
  light lands, swells as the rest land, peaks at `0.7 + 0.05r` and is `58 + 6r` px across;
  it is taller than the bar, so it passes the bar's top and bottom. The emblem flares,
  the glow collapses, and the bar unrolls left to right from behind the emblem from
  `0.8 + 0.05r`, taking `0.5 - 0.02r`, behind a bright vertical edge (`1 + 0.35r` px
  wide) that sheds `3r` embers. From rank 7 the bar's inside edge glows once as soon as
  the bar is fully open, rising in 0.1 s and fading over 0.3 s. The 4-second hold starts
  once the bar is fully open. Embers may still be fading for up to about a second after
  that.
- **Cast and reel**: the emblem's square tile (the bar's left 54 px) fades in over 0.2,
  with no bare emblem. From 0.2 the bar unrolls from it over `0.5 - 0.015r`, behind a
  bright edge (`1 + 0.35r` px wide) that sheds `2r` embers. As the edge reaches the far
  end it sparks (`20 + 7r` px, 0.4 s). Then the soul, a bright light with a tail, is
  pulled back across the open bar, over the text, and lands in the emblem 0.47 s after
  the bar is open; `2(r - 2)` thinner lights follow it (none at ranks 1 and 2). On landing the emblem flares
  (`44 + 12r` px, 0.55 s). From rank 5 a ring expands from the emblem, from 30 to 260 px
  across over 0.7 s, and is cut at the bar's top and bottom borders. From rank 7 the bar
  washes in the soul's colour for 0.6 s, peaking at 16% (rank 7) or 28% (rank 8) and
  staying see-through. The 4-second hold starts when the soul lands.
- **Trace and pull**: the tile fades in over 0.2, as in Cast and reel. From 0.2 two
  lights run the top and bottom borders from the tile, thin lines with the bright end
  leading right and up to `(0.08 + 0.03r) × 303` px long, and the bar fills in behind
  them at a steady pace over `0.62 - 0.02r`. The lines run just ahead of the fill's edge:
  they grow out of the tile, run at full length, and shrink into the meeting point as the
  fill completes. There is no bright edge and there are no embers. Where the lights meet
  at the far end there is a spark (`22 + 8r` px), and the soul formed there is pulled
  back into the emblem 0.05 s after the bar is open, with
  `2(r - 2)` thinner lights following (none at ranks 1 and 2), and the emblem flares as in Cast and reel. The
  ring from rank 5 and the inside-edge glow from rank 7 are as above. The short vertical
  run to the meeting point is not drawn; the spark is the meeting. The 4-second hold
  starts when the soul lands.
- **Vortex**: the bare emblem and a ring of arcs around it fade in together, with no box
  (0 to 0.45). The ring has 2 arcs (3 from rank 5, 4 from rank 7), evenly spaced, about
  44 px across just outside the emblem; it turns once every `3.1 - 0.3r` seconds and is
  `0.3 + 0.085r` opaque, so it is faster and brighter at higher ranks. `3r` lights curve
  in from the right and hook into the emblem, each taking 0.35 to 0.5, and all have
  landed 0.1 s before the bar unrolls. From rank 4 the emblem flares (`36 + 10r` px) just
  before the bar unrolls from behind it, from `0.8 + 0.03r` over `0.5 - 0.015r`, behind
  a bright edge that sheds `2r` embers. The ring keeps turning around the emblem until
  the popup fades, and the 4-second hold starts once the bar is fully open.
- **Circle and dive**: the bare emblem scales in with no box (0 to 0.3), as in Capture.
  Souls fly in from beyond the bar's right end: 3 at ranks 1 to 3, 4 at ranks 4 and 5, 5
  at ranks 6 and 7, 6 at rank 8. They launch from 0.2, spread evenly over 0.45, and each
  takes 0.5 to reach its place, on a slightly bent path. Their places are evenly spaced
  on a ring 21 px from the emblem's centre that turns anticlockwise, the way Vortex's
  arcs turn, at 5.2 radians a second. A soul is a small white skull (about 12 px) facing
  the way it flies, with a soft glow in the soul's colour behind it (about 20 px) and a
  short trail of fading soft dots that curves with the ring. Souls passing under the
  emblem are a little larger and brighter than those passing over it, so the ring reads
  as tilted. A round glow behind the emblem starts at 0.7 and swells until the landing
  (`62 + 6r` px across). The dive starts at `1.15 + 0.06r` and takes 0.3: the ring
  shrinks to nothing while it spins faster, and the souls land together. The emblem
  flares (`44 + 12r` px, 0.55 s), the glow collapses, and the bar unrolls from 0.05 after
  the landing over `0.5 - 0.02r`, behind a bright edge (`1 + 0.35r` px wide) that sheds
  `2r` embers. From rank 5 a ring of light expands from the emblem as in Cast and reel;
  from rank 7 the bar's inside edge glows once when it is open. The 4-second hold starts
  once the bar is fully open.
- **The bounty arrival** belongs to the bounty popup only; it is not in the Arrival list
  and does not change with rank. For the warlock who took the soul: the bare emblem
  appears (0 to 0.25). 24 lights fly in from the right into it, launched from 0.15 over
  0.3, each taking 0.3 to 0.45, and a round glow 96 px across swells behind the emblem to
  its peak at 0.85. At 0.9 **the seal is stamped**: a thorned ring (two circles, eight
  studs between them, eight thorns pointing in) drops onto the emblem from three times
  its size in 0.16 s and lands 46 px across, the emblem flares white (110 px, 0.55 s),
  a ring bursts from it (30 to 260 px over 0.7 s) with a second, slower ring 0.18 s
  behind it (0.9 s), and the bar washes red, peaking at 34% and fading over 1.8 s. The
  bar unrolls from behind the emblem from 0.95 over 0.4, behind a bright edge 3.8 px
  wide that sheds 12 embers, and its inside edge glows once when it is open (1.35).
  Through the hold 28 embers fall from the bar's top edge, a few at a time, and the seal
  stays on the emblem, settling to half strength in 0.6 s and then smouldering: it
  brightens and dims by 15% every 1.6 s. The hold is 5.5 s from 1.35, then the usual
  0.5 s fade. For the poster it is lighter: 8 lights, a 70 px glow, the stamp at 0.7,
  a 70 px flare, one ring, a wash peaking at 18% over 0.8 s, an edge 2.4 px wide
  shedding 6 embers, the seal steady at 35%, no second ring, no falling embers, no
  inside-edge glow, and the usual 4 s hold from 1.15. The glow passes the bar's top and
  bottom before the bar exists and the dropping seal is larger than the bar for a
  moment; the rings, the flare, the wash and the embers stay inside the bar.
- **Drifting motes** (any arrival, Plain included): small motes rise slowly through the
  bar (4 to 7 s each) and fade, under the text. Count by rank 1 to 8: 1, 2, 3, 5, 7, 9,
  12, 16. At ranks 1 to 3 they rise only over the left third of the bar.
- **One colour:** every effect is the soul's own colour, the one the popup's border and
  title use: the theme's title colour for an ordinary mob, the accent for a mastery star.
  The heads of the lights and tracers, the sparks and the centre of a flare are white.
  The bounty popup is the exception: all of it is the bounty colour, whoever the soul.
- The rank-up popup is never animated. If the client cannot draw an arrival, the popup
  is plain; if it cannot rotate textures, only Vortex is.
- **Sounds:** the usual loot chime for a claim, the heavier legendary chime for a boss
  (a new creature soul worth 25 points or more; a star never plays it), the level-up
  fanfare for a rank-up. A claimed bounty plays the battleground-queue horn for the
  warlock who took the soul (in place of the claim's chime; a rank-up's fanfare plays
  as well) and the quest-complete sound for the poster.

## The options panel

- A small panel, 200 px wide. Two tabs sit under the title, drawn like the window's
  tabs, in the same tab colours, the chosen one with an accent underline. It opens on **Game**. The
  panel is as tall as the taller tab, so its edges stay put when the tab changes.
- **Game:** the ten switches, then Reset window. A switch label too long for the panel
  wraps onto a second line inside its row. **Look:** Theme, a POPUP group
  (Arrival and Drifting motes), SIZE, then Test popup and Test bounty side by side, each
  half the row. Group headings (POPUP, SIZE) are small
  caps with a rule above.
- At rank 1 a muted line under the POPUP group, "Grows with your rank.", keeps its (i)
  at the right edge.
- The game's Settings page has no tabs: the same controls in one column under GAME and
  LOOK headings.

## Colours

### Fixed in every theme

| Use | Hex |
|-----|-----|
| Elite | `ffd25a` (gold) |
| Rare, rare elite | `c0c0c0` (silver) |
| Boss | `ff9a5a` (orange) |
| Bounty (the bounty popup and its effects) | `ff2d46` (blood red) |
| Players | the game's class colours |
| Browsing a friend | `5fb4ff`, tabs not chosen `2f5a80` |
| Only mine (compare) | `ffb84d` |

A theme must never change what a colour means in a list.

### Themes

Five themes, each a whole look: chrome, text tones, accent, tabs and its own rank emblems.
**Soul Shard** is the default and the branding look. Every theme defines every slot.

| Slot | Used for | Soul Shard | Fel | Shadow | Ember | Neon Mall |
|------|----------|-----------|-----|--------|-------|-----------|
| TEXT | ordinary text | e8e0f0 | e4f0dc | e0e0f5 | f2e4dc | f4e6ff |
| WHITE | emphasis | ffffff | ffffff | ffffff | ffffff | ffffff |
| TITLE | title, buttons | c9a8ff | b8f07a | a9b4ff | ffb08a | ff71ce |
| MUTED | secondary text | 9a8fb0 | 94a886 | 8c8cb0 | b09a8f | a990c8 |
| HEADER | section heads, card edge | 8a72b8 | 76a050 | 6e74b8 | c06a50 | b967ff |
| UNKNOWN | not-yet-claimed names | 4d4360 | 3e4d34 | 3e3e5c | 5c3e36 | 5a4580 |
| DIM | offline, done goals | 6e6385 | 66785a | 5f5f85 | 85665c | 7a62a0 |
| FLAVOUR | the card's quote | b9a6d9 | a9c890 | a3a8d9 | d9b4a3 | 9fd9ff |
| GOOD | new, done, score, Missing | 7dff6a | 7dff6a | 8ad8ff | ffe9a8 | 05ffa1 |
| ACCENT | rank, stars, markers, underline | 9dff3a | ccff33 | c18cff | ff7a1a | 01cdfe |
| BG | window, popup, options | 14101c | 0f140b | 0c0c18 | 160d0b | 1a0f2e |
| PANE_BG | trophy card, Friends panes | 0d0a14 | 0a0e07 | 08080f | 0e0807 | 110a20 |
| SHADE_TOP | window shading, top | 241835 | 1a2612 | 181a33 | 2e1410 | 3b1460 |
| SHADE_BOTTOM | window shading, bottom | 0b0812 | 060904 | 050509 | 090504 | 0c0618 |
| BORDER | borders, scroll thumb | 6b4fa0 | 4f8a2a | 4b4a8f | 9a3022 | b967ff |
| DIVIDER | dividers, rules, button hover | 3d2d5c | 2d4a1c | 2a2a52 | 4f1d16 | 3e2466 |
| TAB_BG | tabs, buttons | 251b36 | 1a2a12 | 17172e | 2a1410 | 26164a |
| BUTTON_EDGE | button border | 5a4486 | 437a24 | 3f3e7a | 7f2a1d | 7a3fb8 |
| TRACK | bar tracks | 2d2240 | 22351a | 1f1f3d | 351a14 | 2e1c50 |
| SELECTED | selected row | 3a2a55 | 2c4a1e | 2a2a55 | 52221a | 3f2270 |
| HOVER | hovered row | 2a2040 | 1f3216 | 1c1c38 | 3a1913 | 2c1950 |
| ROW_LINE | line under a row | 1d1629 | 141f0e | 121224 | 1f100c | 1e1236 |
| TILE_BG | Me tiles, card cells | 151020 | 111a0c | 0f0f1f | 1a0f0c | 170d2a |
| TILE_EDGE | their border | 231a35 | 1e2e15 | 1c1c36 | 301a14 | 2c1b4a |
| QUOTE_BAR | bar beside the quote | 4a3470 | 3a6324 | 34336b | 6b2a1c | ff71ce |
| CHIP_BG | rank chip, card badge | 0a1404 | 0a1404 | 120f26 | 1f0e04 | 06202a |
| CHIP_EDGE | their border | 3d6b1f | 5f8f1f | 4a3d8f | 7a3d12 | 01a0c8 |
| TAB_TEXT | tab labels | ff71ce | ff71ce | ff71ce | ff71ce | ff71ce |
| TAB_ON_BG | chosen tab | 06202a | 06202a | 06202a | 06202a | 06202a |
| TAB_ON_EDGE | its border | 01a0c8 | 01a0c8 | 01a0c8 | 01a0c8 | 01a0c8 |
| TAB_ON_TEXT | its label | 01cdfe | 01cdfe | 01cdfe | 01cdfe | 01cdfe |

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
blood-red shard, orange fire; Neon Mall: hot-pink shard, cyan lightning). Emblems must read at 14 px in the title bar. They are
generated (`scripts/art/`), never hand-edited, and never replaced by game art.

The addon-list entry and the minimap button use the top rank's emblem.
