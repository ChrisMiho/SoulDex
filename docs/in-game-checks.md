# SoulDex: what only the game can check

Anything that needs the game client. When a change depends on one of these, finish what
the tests can cover, then give the user the exact checks below (and any new ones) with
what they should see. Keep this list current: add a check with each player-visible
change, and drop checks for behaviour that no longer exists.

Before testing: enable Lua errors, build with `scripts/build.sh`, then **fully restart
the game** when files were added (new textures and new `.lua` files only load at a full
restart; `/reload` is enough otherwise). With the diagnostic log on, the log after a
`/reload` is in `WTF/Account/<account>/<realm>/<character>/SavedVariables/SoulDex.lua`.

## Start-up

- No Lua errors and no chat spam after `/reload`; no "blocked from an action only
  available to the Blizzard UI". If "The game refused some events (...)" appears, report
  which.
- One line: "SoulDex v<version> loaded. <Rank>, <score> pts. Type /souldex or /dex to
  open." ("dev" only in an unbuilt checkout). Untick "Login message in chat", `/reload`:
  no line.
- With shards in the bags, `/reload` and wait a second: no popups, and named shards keep
  their tooltips.

## Claiming

- Drain Soul a mob to death: the popup ("SOUL CLAIMED", name in rarity colour, "<zone> ·
  Soul #N", "+N"), a sound, 4 s hold, fade; a second quick kill replaces it. The first
  claim after a fresh login has no hitch and no sound plays at login. The mob is under
  the right place.
- The same mob again: no popup. The same mob in another zone: listed there, no popup.
- The score after a run of claims (mobs, a rare on a new day, a player, a raid creature,
  a dungeon boss) is the same before and after `/reload`; the Me tab, the minimap
  tooltip and the Friends leaderboard agree. A big dex claims with no hitch.
- A kill that gives two shards: both read "Soul of <name>", one popup, the count goes up
  by one.
- Chain-cast in a dungeon pack (start the next Drain Soul the moment a mob dies, keep
  the second alive a few seconds): the first shard reads "Soul of <name>" about 3 s after
  it lands; the second is named once it dies.
- Two low mobs in a dungeon pack, Drain Soul each for under 2 s so both die within a
  second or so of each other: both shards are named, one "Soul of <first>" and one
  "Soul of <second>", and both souls are in the dex.
- Drain Soul A, break it, Drain Soul B to death more than 3 s later: only B. Start B
  within 3 s of breaking A and kill it fast: the shard may stay unnamed, never A's name.
- Shadowburn a mob that dies within 5 s and gives a shard: it is claimed (never seen in
  game yet). Shadowburn one mob, Drain Soul another at once, let the first die: its shard
  is unnamed, not the second mob's name.
- With the bank, mailbox, trade or vendor open, or an item on the cursor: a kill's shard
  stays unnamed, and a shard taken from mail or trade a moment later too. Close the
  mailbox (or walk away), then kill: named again. Same after the bank and a vendor.
- A raid creature: it fills its slot in the Raids tab, not under Mobs; its card shows its
  rarity and "Lv 60 Humanoid" if the game gave a level. A PvP kill appears under the
  player's class with class, race and guild.
- Best day counts by local calendar day: claim a few souls before and after UTC midnight
  (evening in the Americas) and the Me tab's Best day keeps them as one day; after local
  midnight the day's count starts again. Right after updating, the old Best day stays.

## Hidden names (dungeons and raids)

- Drain Soul a mob out of combat and mid-pull: the popup names it (after combat at the
  latest), no red "Interface action failed" error, no `SDX1:` line in chat.
- A raid marker on the mob: the dex and tooltip show the plain name, no `{rt8}`.
- While the name is pending the shard reads "Unknown soul" with "<zone> · name pending",
  then "Soul of <name>".
- With "I don't use mouseover macros" off, the mouse resting on another mob: Unknown soul.
  Tick it and do the same: named. The choice survives `/reload`. Its (i) shows a short
  tooltip with an orange warning line.
- A mouseover-macro Drain Soul while targeting a different mob: Unknown soul, never the
  target's name.
- Press Drain Soul and Tab to another mob at once: Unknown soul, never the second mob.
- Drain the same mob twice (let the first channel end): its shard gets the name.
- A boss that starts an encounter, drained so it dies during your channel, **kept
  targeted** for a few seconds after: "name pending" then the popup names it, no red
  error. Again, but Tab right after it dies: Unknown soul, never another name.
- `/reload` within a few seconds of a drain: that shard is one Unknown soul afterwards.
- After a drain, and after its popup, `/r` still targets whoever last whispered you.
- In a listed raid, drain trash out of a boss fight: after the popup it is in that raid's
  list, not under Mobs > Raids.
- In a dungeon, drain three different mobs within a few seconds (an AoE pull): no
  `SDX1:` line and no "message hidden, Show Message" line in chat. The first two are
  named; the third is named if you kept it targeted for about 10 seconds, else it is
  an Unknown soul. The log has `held: too soon after the last asks` for the third. If
  the log ever has a `flagged whisper:` line, report it with the lines around it.
- If "Soul names in dungeons are off for this session" ever appears, report what you
  were doing.

## Tooltips

- A named shard's top line is "Soul of <name>" (coloured), the box wide enough, "<zone> ·
  <date>" last. Old shards keep "Soul Shard". Move it, sort bags, bank it, relog: the name
  stays on that shard.
- Put named shards in the bank, in the main slots and in a bank bag. Hover them there:
  each still reads "Soul of <name>". With the log on (`/souldex log on`), `/reload` with
  the bank shut, then open it and hover again: still named, and no errors. Take one back
  out: named in the bags, and a kill straight after closing the bank is named as usual.
- Hover a mob claimed once: a lavender "Soul collected" last line; three times: "×3".
  Never claimed: nothing. A claimed player and a claimed raid boss too, in and out of the
  raid. In combat and instances: no errors, at worst no line. The line appears once while
  the tooltip refreshes. Untick the switch: no line, shard tooltips unchanged.

## Window

- `/souldex` opens the window with the rank emblem, title, rank chip, totals, gear and ×,
  and the six tabs; `/souldex`, Escape or × closes it. The gear is a flat cog in the
  theme's muted header colour (not a grey metal icon), reads as a cog at window size 60%
  and 160%, and turns white under the pointer.
- Hover any row in a left or right list, a selected one too: it lightens a little and
  its text, count and accent marker stay readable. Drag it, `/reload`, reopen: same
  place and tab.
- Mobs: "All zones" first, then headers and places with counts; elites gold with a star,
  rares silver, bosses orange with a skull. The wheel scrolls; clicking a place keeps the
  left scroll and resets the right; a new claim moves neither.
- Mobs folding: click "- EASTERN KINGDOMS": its places vanish and it reads "+ EASTERN
  KINGDOMS"; click again to open. Fold one, `/reload`, reopen: still folded. Click a
  place, then All zones: every mob on the right, folds unchanged. All zones again: every
  header folded; again: every header open; again: your own folds back. Neither scroll
  jumps on a fold.
- Show menu (own Mobs tab): click Show: a menu under it lists All, Named, Rares, Rare
  elites, Elites, Bosses, Mastered, Not mastered with counts that match the list for the
  place on screen. Pick Named: rares, bosses and named creatures (Bellygrub, Hogger,
  Ruklar the Trapper if claimed) stay, generic mobs go. Click Show again: the menu
  closes. Right-click Show: steps back without the menu. The menu sits above the lists,
  nothing shows through, and it closes on a tab switch or when typing in search.
- Kinds: claim a name you already have as another kind (a normal Defias Pillager in
  Westfall, then an elite one in The Deadmines): a new-soul popup with elite points,
  two rows in All zones, each with its own count; the elite's card says Elite. Hover a
  normal one: "Soul collected ×N" with the normal count only. With the log on, the log
  has `rec known name, new kind`.
- A mob's card slides in: tinted header, icon (the rank emblem, whole, for unknown
  types), name and line, points badge, flavour line with its bar, stars with "N / M to
  next star", the four cells, "« Back" bottom right. A
  player: crossed swords, the same star row, Sharded / Guild / First / Last, places
  below.
- Players: "All classes" first; "Group: Class" → "Group: Guild" lists "All guilds", your
  guilds by count, "No guild" last; a guild lists its players in class colours; reopening
  the window returns to Class.
- Raids: The Barrow Deeps and Hyjal Summit first, in muted text with a bar: Hyjal
  untouched reads `0/12`; The Barrow Deeps reads its claimed souls over 9 plus the
  non-boss souls claimed there (15 elites: `15/24`). A boss claimed inside adds to the
  first number only. Clicking one shows the "Roster still sealed" note (9 / 12 bosses).
  The header's raid total and the Raids tile leave both out. Other raids show claimed/total with a bar, or
  a tick when done; `? ? ?` rows do nothing on click.
- **New in this version:** the first login after updating prints "New milestones: N were
  already yours. See the Milestones tab." once (not after `/reload`), with no popup and
  no guild line; those milestones show as earned with today's date. A new character
  does not see the line.
- **New in this version:** Milestones lists five groups, MOBS / PLAYERS / MASTERY /
  DUNGEONS / RAIDS; the title reads "N/48". PLAYERS runs to 1000. DUNGEONS lists 19
  "<Dungeon> Conquered" rows with "claimed/total" bosses and "Dungeon Master" last, and
  the list scrolls to RAIDS.
- **New in this version:** claim the last unclaimed boss of a dungeon inside it: chat
  prints "Milestone earned: <Dungeon> Conquered (every boss)", no guild line. A boss's
  name claimed outside its dungeon does not move the count.
- Milestones: MOBS / PLAYERS / MASTERY / DUNGEONS / RAIDS with "N of M"; unearned first with bars; "N earned"
  opens and closes the earned ones.
- Me: the crest, six tiles, records, without scrolling; All / Mobs / PvP buttons switch
  the tiles and records and the choice survives `/reload`. Labels and the longest record
  ("Rarest creature type") fit.
- Toolbar: search with two letters lists mobs, players and raid creatures; a result
  opens its card; Escape clears the box first, then closes the window; typing never
  triggers key bindings; `|` and `%` cause no error. Sort steps (right-click back) and is
  kept after `/reload`; Show resets to All when the window closes.
- Drag the column line: "Drag to resize columns", more room for names up to a limit,
  kept after `/reload`, restored by Reset window. On a large dex (500+ mobs) no hitch.
- The size grip: drag it to zoom 60%–160% with the top-left corner fixed; kept after
  `/reload`.
- Report anything that overlaps, is cut off, or shows as a solid green square (a
  missing texture).

## Popups

- "Test popup" and `/souldex test`: "ELITE SOUL CLAIMED", Hogger, "+5", with the sound
  when on; nothing added to the dex. `/souldex test <1-8>` does the same as that rank.
- A coloured bar on the left, the points large on the right, a band of light crossing
  once. A rank-up shows "RANK UP" just under it with a different sound; a boss plays a
  different sound too; the two popups never overlap, also at 160% popup size.
- Options > Look tab, Arrival `>` to Capture: a silent sample plays. The bare emblem
  appears, lights fly into it from beyond the bar's right end and are gone before the bar
  unrolls, a round glow starts only when the first light lands and is never cut flat, the
  emblem flares, and the bar unrolls left to right behind a bright edge. The name is
  readable for as long as on a plain popup.
- Arrival `>` through all six: Plain, Capture, Cast and reel, Trace and pull, Vortex,
  Circle and dive, then Plain again; each sample shows its own arrival with nothing left over from the
  one before, and every name fits between the arrows.
- Cast and reel at rank 8 (`/souldex test 8`): the emblem's square tile fades in with no
  bare emblem; the bar unrolls from it behind a bright edge that sheds embers; at the far
  end the edge sparks, cut cleanly at the bar's top and bottom borders; the soul, a bright
  light with a tail and thinner lights behind it, is pulled back across the open bar,
  over the text, and lands in the emblem, which flares; a ring expands from the emblem
  and is cut cleanly at the bar's borders, never drawn outside the bar. The name stays up
  for 4 seconds from the moment the soul lands.
- Cast and reel at rank 7 or 8: as the soul lands the bar's background brightens briefly
  in the soul's colour and stays see-through; a flat opaque block of colour over the bar
  is wrong. Rank 8 is brighter than rank 7.
- Trace and pull at rank 8: the tile fades in with no bare emblem; thin lines run along
  the bar's top and bottom borders, bright end leading right, just ahead of the edge of
  the fill that grows at a steady pace; they grow out of the tile and shrink into the far
  end as the fill completes; there are no embers and no bright edge. Where they meet at
  the far end a spark flashes, cut cleanly at the borders, and the soul is pulled back
  into the emblem, clearly visible over the open bar, which flares; a ring expands from
  the emblem and the bar's inside edge glows once as it lands.
- Cast and reel and Trace and pull at `/souldex test 8` and `/souldex test 2`: the
  returning soul forms at the bar's far end and never shows a streak past the bar's right
  border.
- Cast and reel and Trace and pull: the tile standing alone at the start has no right
  border.
- Cast and reel and Trace and pull at rank 5 or above: a ring expands from the emblem and
  is cut cleanly at the bar's top and bottom borders. At rank 1 to 4 there is no ring; at
  ranks 1 and 2 the soul is a single light with none following, and it still lands in the
  emblem.
- Vortex at rank 8: the bare emblem and four arcs appear together with no box; lights
  curve in from the right and hook into the emblem, which flares as the bar unrolls from
  behind it. The arcs turn smoothly round the emblem's centre with no corners of a square
  showing, evenly spaced, until the popup fades with them. At rank 5 and 6 there are
  three arcs, at rank 1 to 4 two; the ring turns faster and is brighter at higher ranks.
- Circle and dive at rank 8 (`/souldex test 8`): the bare emblem appears with no box; six
  souls fly in from beyond the bar's right end and settle into an evenly spaced ring
  around the emblem, turning anticlockwise. Each is a small white skull facing the way
  it flies, with a glow and a short curved trail in the soul's colour; the ones passing
  under the emblem are a little larger and brighter. The ring tightens and spins faster,
  the souls dive into the emblem together, the emblem flares, a ring of light expands
  from it (cut at the bar's borders), and the bar unrolls behind a bright edge; its
  inside edge glows once when open. No skull, glow or trail is left on screen after the
  landing.
- Circle and dive: the skulls read as skulls at 100% popup size, not as plain dots, and
  each turns smoothly with no corners of a square showing. On the way in the trail is
  not a row of separate dots. If any of this is off, note it.
- Circle and dive at rank 1, 4 and 6: three, four and five souls. At rank 1 to 4 there is
  no expanding ring of light.
- Circle and dive: the wait before the name can be read (about 1.6 s at rank 1, 2 s at
  rank 8) does not feel too long.
- Each arrival on a rank-1 character, or `/souldex test 1`: the arrival plays in its
  weakest form over the small grey Initiate emblem, and the flare or landing spark does
  not look wrong on it.
- Vortex at rank 1 and rank 2: two faint, slow arcs, a few lights, no emblem flare; the bar still
  unrolls and the name is readable.
- Vortex at rank 2 and rank 8: every light has landed before the emblem flares and the
  bar unrolls; no light crosses the unrolling bar or its text.
- Vortex: the arcs are visible at all. If they are missing or cut square, note it.
- Vortex at rank 8: the arcs turning through the whole hold are not distracting.
- The ring (Cast and reel and Trace and pull at rank 5 or above) never shows above or
  below the bar, and its line is not blurry or too thick at 100% and 160% popup size.
- The landing spark and ring over the title and name in the first moments of the hold do
  not make the name hard to read.
- `/souldex test 1` through `/souldex test 8` with each arrival: each stronger than the
  last (Capture: more lights, a bigger glow, a brighter edge, more embers; Cast and reel
  and Trace and pull: more following lights and bigger sparks; Vortex: more arcs and
  lights; Circle and dive: more souls and a bigger glow). `/souldex test 9` prints the command
  list. Nothing is added to the dex.
- Drifting motes on: small lights rise under the text in the soul's colour; one at rank 1
  (`/souldex test 1`), few at rank 2, many at rank 8.
- Embers and motes pass behind the text and do not hide the emblem.
- Each arrival at popup size 60% and 160%: nothing is misplaced or cut off, and the ring,
  sparks and lines stay inside the bar.
- Each theme: an ordinary mob's effects take the theme's title colour.
- Two real new souls within a second or two, with each arrival chosen in turn: the second
  replaces the first at once, plain, with no second arrival and no effect left on screen.
- A real soul claimed during Cast and reel, Trace and pull, Vortex and Circle and dive: it
  replaces the arrival at once and none of the ring, sparks, lines, arcs, wash or souls
  stays on screen.
- With an arrival chosen, press the Arrival arrows round to it again, or type
  `/souldex test 8` twice, in quick succession: each sample replays the whole arrival
  from its start.
- With an arrival chosen, a sample that shows plain means the client
  refused the effects: turn the diagnostic log on (`/souldex log on`), show the sample
  again, then read the `pop popup effects fell back` line and its `err=` reason in the
  log.
- Vortex or Circle and dive chosen and the sample shows plain: turn the diagnostic log on, show the sample
  again, and the log's reason reads "no rotation". The other arrivals still play.
- A claim that ranks you up with an arrival on: "RANK UP" shows at once under the bar's
  space and Capture's glow never draws over it.
- A character saved on Plain, after updating: the Look tab shows Arrival Capture and
  Drifting motes ticked, with nothing printed in chat. A character saved on another
  arrival (say Vortex, motes off) keeps both. Pick Plain and untick motes, `/reload`:
  both stay. A brand-new character starts on Capture with motes ticked.
- Arrival back to Plain, motes off: the popup looks as it did before arrivals existed, at
  60%, 100% and 160% popup size, in the same place and with the band of light.

### The bounty popup

Fully restart the game first: `art/fx/seal.tga` is a new file.

- `/souldex test bounty` and the Look tab's "Test bounty": a blood-red popup "BOUNTY
  CLAIMED", "Stabby" in the rogue's yellow, "Posted by Morwen · Soul #N", "+10" over
  "PTS", your rank emblem. Nothing is added to the dex or the Black Book, and nothing is
  sent.
- The arrival, in order: the bare emblem; red lights fly into it from the right; a red
  glow swells behind it; a thorned ring (the seal) drops onto the emblem from large to
  small; the emblem flares white and two rings burst from it, the second just behind the
  first; the bar unrolls left to right behind a bright red edge that sheds embers, and
  washes red for about two seconds while staying see-through. Then embers fall from the
  bar's top edge through the hold and the seal stays on the emblem, slowly brightening and
  dimming. The name is readable for about 5.5 seconds.
- The seal: a ring with thorns pointing inward, the emblem visible through its middle,
  not a solid square (a green or white square is a missing texture), centred on the
  emblem and no wider than the bar is tall once it has landed.
- The rings and the white flare are cut cleanly at the bar's top and bottom borders; the
  wash is never an opaque block; the falling embers pass behind the text.
- It sounds a horn (the battleground-queue horn), once, and not the usual chime. With
  New-soul sound off it is silent. Note if the sound is missing, different or too loud.
- Arrival on Plain, then on each other arrival, and `/souldex test 1` beforehand for
  comparison: the bounty sample is the same every time, on a rank-1 character too.
- Popup size 60%, 100% and 160%: nothing is misplaced or cut off, and the seal sits on
  the emblem at each.
- Each of the five themes: the bounty popup is the same red in all of them, readable on
  each theme's background, and clearly not the Ember theme's own orange-red.
- Drifting motes on: motes rise in red as well.
- `/souldex test bounty` twice in quick succession: the second starts the arrival again
  from the bare emblem with nothing left over. `/souldex test` right after `/souldex
  test bounty`: the elite sample replaces it at once and no seal or red wash stays.
- **A real claim, new soul.** A friend posts a bounty on an enemy player you have never
  claimed; drain them for a shard. One chat line "Bounty claimed: you took the soul
  of ...", then one popup: "BOUNTY CLAIMED", the name in class colour, "Posted by
  <friend> · Soul #N", the points on the right. No "PLAYER SOUL CLAIMED" popup, no
  usual chime: the horn.
- **A real claim, soul already yours.** The same on a player already in your dex: the
  popup reads "Posted by <friend>" with no "Soul #N", and shows the day's points if the
  claim earned any, or no points and no "PTS" at all.
- **Your own bounty.** Post one yourself and claim it: "Your own bounty".
- **Several.** Two friends post the same name; one shard: one popup, "2 bounties".
- **With a rank-up.** A bounty claim that ranks you up: "RANK UP" shows under the bounty
  popup at once, and both the horn and the level-up fanfare are heard.
- **Then a soul.** Claim a new mob soul within a few seconds of a bounty popup: the
  bounty popup stays; when it has faded the mob's popup appears. Its chime played at the
  claim.
- **Named late.** A bounty target drained where names are hidden (a battleground): the
  bounty popup comes when the soul gets its name, not before; none if it stays Unknown.
- **As the poster.** A friend claims a bounty you posted while you are online: "YOUR
  BOUNTY CLAIMED", the name, "Claimed by <friend>", no points, a shorter arrival (a few
  lights, the seal, one ring) and the quest-complete sound. Offline at the time: the
  same at your next login, once; a `/reload` does not repeat it.
- **As a witness.** A friend claims another friend's bounty on a player only one
  warlock listed: the chat line only.
- **Most Wanted, as a witness.** Two warlocks have each killed the same enemy and listed
  them (Most Wanted); a third warlock claims that soul. You see the chat line and one
  "MOST WANTED CLAIMED" popup, "Claimed by <name>", the quest-complete sound, once even
  though both bounties are claimed. A second claim of that player within 10 seconds shows
  no second popup. If one of the two posters is you, the "YOUR BOUNTY CLAIMED" popup
  takes the place of "MOST WANTED CLAIMED" when your bounty's claim arrives second, with
  no second sound.
- **Most Wanted, learned late.** As above, but you are offline at the claim and log in
  more than 10 minutes later: the chat line only, no "MOST WANTED CLAIMED" popup.
- **Switches.** New-soul popup off: no bounty popup for claimer or poster, the sound
  still plays. New-soul sound off: the popup with no sound. Black Book messages in chat
  off: the poster's popup still shows. The Most Wanted popup follows the same switches.
- **Client fallback.** If a bounty sample shows as a plain red popup that slides in:
  turn the diagnostic log on, show it again, and read `pop popup effects fell back` and
  its `err=`. The words and the red colour must still be right.
- With the log on, a real claim writes `pop bounty popup asked for` (with `role=`) and
  `pop bounty popup shown`.

## Options

- `/souldex options` or the gear: the panel opens on the Game tab with ten switches
  ("Add players who kill me to the Black Book" wraps onto two lines inside its row and
  stays inside the panel, its box ticked on a new character),
  then "Reset window". The Look tab holds the Theme row, a POPUP group (Arrival and
  Drifting motes), SIZE with two rows, then "Test popup" and "Test bounty" side by side
  with both labels fitting their buttons. The panel is the same size on
  both tabs, the tab strip sits clear of the first row under it, and the switches' (i)
  icons are where they have always been. Nothing overlaps or is cut off; clicking a SIZE
  row or a button never ticks a switch. The game's Settings page (Options > AddOns >
  SoulDex) has no tabs, shows the same controls in one column under GAME and LOOK
  headings, and each follows a change made on the other.
- Look tab on a rank-1 character: under the POPUP group a muted line "Grows with your
  rank." sits inside the panel, with its (i) at the right edge; hovering the (i) reads "/souldex test 8 shows the top rank." Above rank 1 the line
  is gone.
- Arrival `>` steps Plain, Capture, Cast and reel, Trace and pull, Vortex and wraps;
  each step and each click on Drifting motes plays a silent sample. With the New-soul
  popup switch off, both can still be changed.
- "Trace and pull" sits on one line between the arrows, on the panel's Look tab and on
  the game's Settings page, and the Theme row still looks right (label, arrows and theme
  name clear of each other).
- Untick each switch, `/reload`: still unticked, and its behaviour stops.
- SIZE: `+` on Window grows the window where it stands; `-` down to 60% dims; `+` on Popup
  shows a silent sample at the new size, the same distance from the top. "Reset" appears
  once a size isn't 100% and puts both back.
- `/souldex scale 130` and the SIZE row agree, also with the options open;
  `/souldex scale 50%` gives 60%; `/souldex scale huge` explains itself. Reset window
  (or `/souldex reset`) brings the window back to the middle at 100%.
- Theme: `>` steps Soul Shard → Fel → Shadow → Ember → Neon Mall → Soul Shard. Each repaints the
  window, tabs, rank chip, progress line, rows, marker, title emblem, cards, Me, Friends
  and options at once (check the scroll thumb, row hover, × and gear hover), with a
  silent sample popup. Rarity and class colours never change; in Ember a boss row is
  still told apart from the accent. Pick Shadow, `/reload`: still Shadow, popups too.
  Each theme's emblems read at 14 px.
- Neon Mall: the bottom tabs' labels are pink; the chosen tab is a dark teal box with a
  cyan edge and cyan text, like the rank chip in the title bar, with the cyan underline.
  The options' Game and Look tabs match, and so do the chosen view button on Me and
  Friends (All / Mobs / PvP / Bounties), the chosen Wanted or My claims on the Black
  Book, and the chosen compare chip when browsing a friend. Browse a friend: the chosen tab's edge turns
  blue as in every theme. The emblems are a pink shard, cyan lightning from rank 7.
- Keybindings > AddOns > SoulDex: "Open or close SoulDex" works.
- Addon list by the minimap and the minimap button: the emblem; hover shows version,
  rank and score; click opens and closes; right-click opens the options. Drag the button,
  `/reload`: same place. Untick "Minimap button": it goes at once and stays gone.
- `/souldex find <part of a name>`: a heading and lines with count and zone;
  `/souldex find zzzz`: "No soul matching". An accented name ("Æ...") is found from its
  lower-case start. `/souldex help` and `/dex ...` forms work.

## Guild announcements

- Earning an announced milestone in a guild prints "Milestone earned: ..." and one guild
  line such as "[SoulDex] Menace: 25 player souls claimed." followed by one warlock line
  that fits the news (a player line for players, a raid line for a raid); the same
  milestone always gets the same line. A rank-up from Reaper on reads "[SoulDex] Rank 5
  of 8: Reaper." and its own line; rank-ups below Reaper are not announced.
- `/console addonChatRestrictionsForced 1`, earn an announced milestone (or complete a
  raid in a boss fight): only the chat line. `/console addonChatRestrictionsForced 0` (or
  the boss dies): the guild line appears once. Held across a `/reload`: still goes out
  once.

## Friends

Two players on a packaged build, same realm.

- Same guild: within about 5 s of login both list each other by score, you marked
  "(you)". Alone: the help text, your row hidden. Grouped instead: each appears within
  30 s.
- Friends toolbar: All / Mobs / PvP buttons where the Me tab has them. All ranks by
  score, Mobs by unique mobs, PvP by players; each row shows that number (it matches the
  person's Score, Unique mobs or Players on the right), your "(you)" row moves with the
  ranking, a person with 0 is at the bottom. The choice is kept after `/reload` and does
  not change the Me tab's view; the Me tile "Among friends" stays the score rank. A
  guildmate on an older version is ranked in all three.
- `/souldex add <full two-part name>` (or the add box): listed at once ("Not heard from
  yet."), score shown once they're online, × removes them. A misspelt or offline name
  causes no "No player named..." spam.
- Hover a person: full name in a tooltip, a × that stays while hovered. Clean up asks,
  then removes only people outside your guild and group (or says nobody was removed).
- A non-warlock guild member running SoulDex never appears; adding a guild mage says
  "<name> isn't a warlock."; a non-warlock logged in sees warlocks and no errors.
- Browse dex: "Asking B..." then B's dex opens on B's Me tab, titled with B's name, a
  "« Friends" button, the window blue with "Browsing <name>'s dex · pick a tab", the Me
  tab reading B's first name; all six tabs fit. "« Friends" returns to your own dex at
  its usual size and colours. Closing while browsing reopens on your own dex.
- Compare chips on Mobs, Players, Raids: Theirs / Missing (green) / Only mine (amber) /
  Shared with counts; both lists follow the chip; amber rows do nothing; empty chips say
  why; an empty friend's dex still offers Only mine. During a search the chips hide and
  results are uncoloured.
- Saved copies: browse B once, then again: opens at once titled B's full name, nothing
  sent. B claims something: within about 30 s the pane shows a date; Browse opens the copy
  ("<first name> · saved today") and the fresh one replaces it. B offline: the copy opens
  with no chat lines. Remove B: the copy is gone.
- Offline person: after 60 s "No answer from X yet, asking again...", after 90 s "No
  answer from X.". Browse A then quickly B: only B's dex opens.
- A large dex: "Receiving X's dex... ~N min" and no "asking again". Close the window
  meanwhile: it stays closed and one chat line says it arrived.
- **New in this version:** B starts sending a large dex to A, then B pulls a boss (or
  runs `/console addonChatRestrictionsForced 1`) so the transfer stops. After the time
  A's tab showed, A presses Browse dex again: B is asked again and, once B's restriction
  is off, the dex arrives. Meanwhile a third player can still get B's dex.
- **New in this version:** a dex with accented names (a soul like "Ruthléss" or
  "Mílk") and one over about 20,000 bytes. With the log on, A browses B: B's log shows
  `send ... kind="D" pieces=<n>` and later `sent ... kind="D" result="ok"`; A's log shows
  `recv ... kind="D" result="ok"` with `bytes` equal to `announced`, and the dex opens.
  While B's dex is going out, B's own summaries and requests still go out (`sent ...
  kind="S" result="ok"` lines between the start and end of the dex), and a friend on the
  previous version can still read B's dex.
- **New in this version:** if a dex still fails, A's log says why: `recv ... kind="D"
  result="unreadable"` with `announced`, `bytes`, `pieces`, `line`, `record` and
  `broken`, or `dex late` with the pieces that came. B's log shows how far the send got
  (`sent ... sent=<bytes> bytes=<total>`).
- B claims something: A sees the new score within about 30 s (guild or group) or 60 s
  (added only). B logs out: about 10 minutes later dimmed, "Last seen <date>".
- With two versions in one guild: the older prints "A newer SoulDex is out: ..." once.
- While B browses A's dex, nothing shows in A's chat, even if B logs off mid-transfer.
- During a lockdown, with the log on: `/console addonChatRestrictionsForced 1`,
  `/reload`, wait 15 s, `/console addonChatRestrictionsForced 0`, wait a minute,
  `/reload`. The log shows `announce held why="login"` and no `send` while locked, then
  an `announce why="retry"` with `send ... locked=false` and `result="ok"` within a
  minute, and your own message back (`result="own"`).
- **New in this version:** A has added B. B runs `/console addonChatRestrictionsForced 1`
  (or pulls a boss). With the log on, B's log shows `answer owed name="A"` within a
  minute and no `send` lines; A's tab doesn't update. B turns it off with
  `/console addonChatRestrictionsForced 0` (or the boss ends): within a minute A sees
  B's current score, and B's log shows the `S` whisper to A with `result="ok"`. No red
  "Interface action failed" appears for B at any point.

## Black Book

Two warlocks, A and B, on this build, same guild or group, each with an enemy player
(E) they can reach. Turn the diagnostic log on for both.

- **Tabs.** Seven tabs along the bottom, **Black Book** last after Friends, all on one
  row, none overlapping each other or the resize grip in the corner, every label whole.
  Browse a friend with a long first name (nine letters and "…"): the row still fits,
  the tabs a little tighter. A copy that was closed on the old Friends-tab Black Book
  reopens on the Black Book tab.
- **Layout.** Friends tab: the toolbar shows All / Mobs / PvP / Bounties on the left
  ("Bounties" fits its button), with no Leaderboard or Black Book buttons. The Me tab
  shows only All / Mobs / PvP. Click the Black Book tab: the title reads "SoulDex · Black
  Book", the view buttons give way to **Wanted** (lit) and **My claims**, both inside the
  space the four view buttons used. A friend's new bounty shows on the Black Book tab
  without clicking anything. The left side shows "WANTED" with "0 players", "No names in the Black Book
  yet. Someone out there has it coming.", and at the bottom under a thin rule "Posted by
  you 0 of 15" and "Added automatically 0 of 200". The right side shows "ADD A BOUNTY",
  the name box reading "Name or target" (whole, not cut, not under
  Post) with **Post** beside it, the box "Reason (optional)" under it, "Whoever takes
  their soul with a Soul Shard claims the bounty.", a rule, "SUGGESTIONS" with "click
  twice to post", the suggestions, and at the bottom "Everyone's claims are ranked on
  Leaderboard › Bounties." (the "›" drawn as a character, not a box). Nothing is cut
  off or overlaps at 60% and at 160% window size, and in each of the five themes. Close
  and reopen the window, `/reload`: it is still on the Black Book and on the same view.
  Leaderboard goes back. `/souldex bounty` with My claims chosen: the Wanted view.
- **Typing.** Type a name in the name box, a reason in "Reason (optional)", press Enter:
  "Bounty posted: the soul of <name>.", the boxes empty, the bounty selected with "yours"
  beside it, "Posted by you 1 of 15", and the right side shows only that player: **«
  Back** and "open" on the top row, the name large, WANTED BY with "You · <date>" and the
  reason under it, "In your dex", and **Edit reason** and **Withdraw** at the bottom. No
  posting boxes and no suggestions. Escape in a box empties it without closing the
  window; with no box focused Escape closes the window.
- **Selecting.** Open the Black Book with bounties in it: none is selected and the right
  side is ADD A BOUNTY. Click a name: only that player on the right. Click **« Back**:
  ADD A BOUNTY is back and the row is no longer marked. Click the name, then the same
  name again: the same. Withdraw the only bounty on a selected name: ADD A BOUNTY is
  back. Claimed bounties are not in the Wanted list.
- **My claims.** After a claim of A's bounty by B, and one by A of B's bounty: A's **My
  claims · 2**; click it: "BOUNTIES YOU POSTED 1 claimed" with E and B's name on the
  right, a small gap, "BOUNTIES YOU CLAIMED 1" with the other name and "for <B>", the two
  limit lines at the bottom; on the right "Pick one to see its story." and the
  Everyone's-claims line. Click a row: the name large with "claimed" at the right,
  "Level …" when known, CLAIMED BY with the claimer and the date, WAS WANTED BY with each
  poster, their kills and reason, "In your dex"; no Back button. Click the row again:
  "Pick one to see its story." A character with no claims: "None of your bounties has
  been claimed yet, and you have claimed none." and no headers. A long name on the right
  (a two-part name) ends in "…" and the name on the left stays readable.
- **Two-digit counts.** With 10 or more trophies of your own in My claims: "My claims ·
  1N" stays inside its 100 px button, and "BOUNTIES YOU POSTED" with "1N claimed" fits
  the 164 px left side on one line, the header not cut, at 60% and 160%.
- **Fixed top row.** Select a name three warlocks listed, each with a reason (or a Most
  Wanted name), so the right side scrolls. Scroll it with the mouse wheel: **« Back** and
  "open" / "Most Wanted" stay where they are, the lines scroll under them and none shows
  behind the button. The same on Leaderboard › Bounties with a soul three warlocks
  wanted: **« <warlock>** and "claimed" stay put. At 60% and 160%.
- **Two posters on one name.** A and B both post E (by name or from target). On both:
  one row for E, "yours" beside it; a third warlock sees "2 warlocks". Select E: one
  line per poster under WANTED BY, newest first, "<name> · <date>" ("You · <date>" for
  your own), each poster's reason under their line in the flavour colour. A presses
  **Edit reason**: the buttons give way to a box holding A's reason and **Save**; Enter
  changes only A's (B's line unchanged). A presses **Withdraw**: E stays listed with
  "<B>" beside it and stays selected, Edit reason and Withdraw go. B sees the same with
  A's line gone.
- **Most Wanted.** E kills A and B in the open world (each gets "Black Book: <E> killed
  you. Added." or a bumped count). On both: E is at the top of WANTED with "Most Wanted"
  in the accent colour; selected, "Most Wanted" at the top right beside **« Back** and
  "Killed 2 warlocks, N times in all" under the "Level …" line, your own line with
  "killed you ×<your kills>" and the other with "killed ×<their kills>". Hovering E reads
  "Black Book: Most Wanted". "Added automatically" counts the automatic entries ("1 of
  200").
- **Bounties leaderboard.** After claims by two warlocks, Leaderboard, then **Bounties**:
  "BOUNTY HUNTERS" with "N claimed", "1. <name>" with "×N", most claims first, your own
  row "<name> (you)" as on All. No add box and no **Clean up** at the bottom left. None is
  selected: the right side reads "Pick a warlock to see the souls they took." Click a
  warlock: their name, "N bounties claimed", SOULS TAKEN with "click one for its story",
  each soul with its date, newest first (a soul claimed for two warlocks once). Click a
  soul: **« <warlock>** at the top left (its name whole inside the button) and "claimed"
  at the right, then the soul's story as on My claims. Click the button: the warlock's
  souls again. Click your own row: your souls. No Browse dex button and no × on hover.
  `/reload`: still on Bounties. Click All: the score leaderboard, with Browse dex, the add
  box and Clean up. On a book with no trophies: "BOUNTY HUNTERS 0 claimed", "No bounty
  claimed yet. The first name crossed out could be yours." and "A warlock appears here
  after taking the soul of a player in the Black Book." on the left, "Nothing to show
  until a bounty is claimed." on the right.
- **Refusals.** Post the same name again: "You already have a bounty on <name>.". Your
  own name: "You can't put a bounty on yourself.". "abc123": "That isn't a character
  name.".
- **Sharing.** Within a few seconds B sees A's bounty under WANTED with A's name beside
  it, and one chat line "<A> wants the soul of <name>. It's in the Black Book.". B's
  **Withdraw** is hidden on it. A's log has `row sent what=post`, B's `row heard
  result=added`; neither has `book sent`. B unticks "Black Book messages in chat", A posts
  another: B gets no line, the bounty still appears.
- **Posting your target.** With the name box empty, A targets E out in the world and presses
  Post: nothing is posted, the box reads "Post <E>? Click again" in the accent colour
  and fits the box with a 12-letter name. Post again: posted, the name in E's class
  colour, the box back to "Name or target". Ask again, then each of
  these takes the question back with nothing posted: typing in the name box, clicking a
  bounty or a suggestion,
  changing tab, closing the window. Ask about E, target another enemy, Post: the box
  asks about the new one. With a friendly player, an NPC or nothing targeted: "Type a
  name, or target an enemy player whose name you can read first." and nothing posted.
  A typed name still posts on the first click.
- **Details.** A has a recap death at E's hands (or E in the dex). A targets E and posts.
  B sees E's name in class colour under WANTED, and selected "Level <level> <race>
  <class> · <guild>" under the name and "killed ×N" beside A's line (A sees "killed you
  ×N"), without E being in B's dex. A bounty typed by name for a stranger shows no
  "Level" line and nothing beside the poster.
- **Tooltip.** Both hover E: "Black Book: bounty posted by <A>" in orange (A sees "by
  you"); a Most Wanted E reads "Black Book: Most Wanted". With "Soul collected" on
  tooltips unticked the line is gone.
- **Slash.** `/souldex bounty Somename` posts; `/souldex bounty` opens the window on the
  Black Book from any tab; `/souldex help` lists both. Search for a soul, open its card,
  then `/souldex bounty`: the Black Book shows with no card over it and the search box
  empty. Browse a friend's dex, then `/souldex bounty`: your own Black Book, the title
  "SoulDex · Black Book", no friend's name and no "« Friends" button.
- **Focus.** Click into the name box, then click a bounty row, a suggestion, **« Back**
  or Withdraw: the cursor leaves the box and movement keys move the character again.
- **Poster popup.** When a friend claims your bounty, the popup's name line runs to the
  popup's right edge (no points beside it) and a long name is cut there, not past it;
  the next ordinary soul popup has its points on the right as before.
- **Suggestions.** Let E kill A while A fights only E, then open the Black Book: E is
  under SUGGESTIONS with "killed you ×1". Click it: the row reads "Post a bounty on
  <E>?" and "click again"; click another row or a bounty: the question is gone and
  nothing was posted. Click E twice with "Reason (optional)" empty: posted with no
  reason (the line shows "killed you ×1" beside "You · <date>" and nothing under it),
  and E no longer suggested. Type a reason first and the bounty has it. An older bounty
  whose reason was saved as "killed you ×1" shows no reason line; one saved as "killed
  you ×2 - boat" shows "boat".
- **Claim.** B kills E with Drain Soul and gets the shard: B sees the usual popup and
  one line "Bounty claimed: you took the soul of <E>, wanted by <A>."; A sees "Bounty
  claimed: <B> took the soul of <E>, as you asked."; a third warlock sees "Bounty
  claimed: <B> took the soul of <E>.". On all three E leaves the Wanted list; A sees it
  under My claims › BOUNTIES YOU POSTED with "<B>", B under BOUNTIES YOU CLAIMED with
  "for <A>"; every copy shows it on Leaderboard › Bounties under B, its story with
  CLAIMED BY "<B>" and the date. E's tooltip line is gone. A kill of E without a shard
  changes nothing.
- **Enemy lists.** With Spy installed and one enemy on its Kill on Sight list (with a
  reason typed in), open the Black Book: that player is under SUGGESTIONS with "Spy
  KoS: <reason>" (or "Spy: Kill on Sight" without one), the name spelled as SoulDex
  spells it ("Stab Knives", not "Stab-Knives"). A player Spy says killed you reads
  "Spy: killed you ×N". Add someone to the list while the window is open: they appear
  within 30 seconds of the next redraw. Click twice: posted with that reason; Spy's own
  list is unchanged afterwards. A player who is both on Spy's list and has killed you by
  SoulDex's count is listed once, with "killed you ×N". The same with Naughty or Nice
  (an enemy on the naughty list: "Naughty or Nice list" or "Naughty: <note>") and Kill
  on Sight ("Kill on Sight list" or "KoS: <reason>") if installed. With none of them
  installed nothing changes. With more suggestions than fit, the list scrolls with the
  mouse wheel, and a long reason ends in "…" with the name still readable. The log has
  `book enemy list read addon=spy rows=<n> ok=true`.
- **Again.** A posts E again: E is back under WANTED, the trophy still under My claims.
- **Withdraw.** A selects a name with an open bounty of their own, presses Withdraw: "Bounty
  withdrawn: <name> walks free."; within a few seconds it is gone on B too (A's log
  `row sent what=withdraw`, B's `gone heard result=removed`).
- **Change the reason.** A selects an open bounty of their own: **Edit reason** shows
  beside **Withdraw**, and not on a friend's bounty. Press it: both give way to a box
  holding the reason as shown, with the cursor blinking in it (type at once without
  clicking: the letters go in the box), and **Save**; an empty box reads "Reason
  (optional)"; it takes 40 letters at most. On an old bounty whose reason was saved as
  "killed you ×2" the box opens empty, and Save with it empty removes the reason; one
  saved as "killed you ×3 - camper" opens holding "camper". Type another, press Enter:
  "Bounty reason changed: <name>." and the line shows it; within a few seconds B sees it
  too. The same with **Save**. Empty the box and Save: the reason is gone. Each of
  these leaves the reason as it was and brings the buttons back: Escape, **« Back**,
  clicking another name, **My claims**, another tab, closing the window. A reason typed
  in "Reason (optional)" before is still there after an edit.
- **Offline poster.** A posts E and logs out. B claims E. A logs in: within about a
  minute A sees the line "..., as you asked." once and the bounty under My claims. A
  `/reload`s: no second line. Do it once with A and B in the same guild and neither on
  the other's Friends list with `/souldex add`: B's log has `book` `gossip` with
  `to=WHISPER`, and A's `claim heard`.
- **Quick return.** A posts E and logs out. B claims E; A logs back in within a minute
  or two: A still gets the "..., as you asked." line (B's log has `gossip`).
- **Withdrawn before a relog.** C is an added friend outside the guild and group. A
  posts E, C sees it, C logs out, A withdraws E and `/reload`s. C logs in: within about
  a minute E's bounty is gone from C's board (A's log has `hash whispered` and then
  `book whispered` with `rows=0`; C's has `hash heard ... result="ask"`).
- **A friend who logs in later.** B logs out for more than 6 minutes. A posts two names,
  withdraws one and changes the other's reason. B logs in: within a few seconds B's
  board shows the one
  open bounty with the new reason and nothing of the withdrawn one, with no chat line
  for it if it is older than 10 minutes. B's log has one `hash heard ... result="ask"`
  for A and one `merge` from A; at A's next summary (up to 5 minutes) B's log has
  `hash heard ... result="same"` and no second ask. A's log has one `book whispered`.
- **A full book catching up.** A has a full list (15 posted and many automatic bounties).
  B logs out for more than 6 minutes and A changes one bounty. B logs in: B's board
  catches up within about two minutes, and A's log has one `book whispered` to B, not one
  per minute (later `A`s log `ask heard result="in flight"` or `"answered lately"`).
  Two guildmates who are not on A's Friends list and log in together are answered one
  after the other (`ask heard result="busy"` for the second until the first is done).
- **Dirty book first.** A enters `/console addonChatRestrictionsForced 1`, posts a
  bounty, then enters `/console addonChatRestrictionsForced 0` and stays logged in: within
  a minute A's log has `book sent`, the next `hash sent` comes after it, and no guild
  warlock whispers A an `A` for it (A's log has no `ask heard` then). Do not reload in
  between: a held change is kept in memory only.
- **Login sync.** B has several old bounties. A third warlock logs in: the bounties
  appear, with no chat lines for the old ones.
- **Quiet guild.** With bounties posted and nothing changing, leave both logged in for
  15 minutes: neither log has `book sent` or `book whispered`; each has a `hash sent`
  every 5 minutes and the other a `hash heard ... result="same"`.
- **Limit.** Post 15 names: "Posted by you 15 of 15"; a 16th says "Your Black Book is full: 15 open
  bounties. Withdraw one first.".
- **Added friends.** C is in neither guild nor group; A and C add each other with
  `/souldex add`. Within about a minute each sees the other's open bounties.
- **Removing a friend.** With B offline and outside A's guild and group, A removes B
  from Friends so that B's row is gone: within a minute B's open bounties are gone from
  A's board, the trophies stay.
- **Old version.** A guild member on SoulDex 1.10.1 or older, warlock, with Lua errors
  on, while A posts, withdraws and B claims: they see no error and no new chat line,
  their Friends tab works as before, and their log (if on) shows `recv` lines for kinds
  `B`, `C`, `U`, `X` and `H` with `result="not accepted"`.
- **Chat lock.** A enters `/console addonChatRestrictionsForced 1` (or is in a boss
  fight) and posts a bounty: A's log shows `row held` and B sees nothing. A enters
  `/console addonChatRestrictionsForced 0` (or the boss ends): within a minute B has the
  bounty, and A's log has one `book sent why="retry"`. No red "Interface action failed"
  for A at any point.
- **No strange whispers.** With an added friend offline, post and claim: no "No player
  named ..." line appears.
- **Killed in the open world.** A (log on) dies to an enemy player E outside any
  instance, with E read before (targeted or a nameplate): about a second later chat says
  "Black Book: E killed you. Added.", the Black Book lists E as yours, and selecting it
  shows "killed you ×1" beside "You · <date>" (use an E that has never killed A before).
  A's log has `pvp killed by` with
  `openWorld=true` and `book killed result="added"`; B gets the row within a second and
  no chat line. E kills A again: no chat line, A's line reads "killed you ×2", B's copy
  shows "killed ×2" beside A. A withdraws E's bounty and E kills A once more: "Added."
  again, and the new bounty reads "killed you ×3", not ×1. E kills A again and A gives
  it a reason with **Edit reason**: the reason shows under A's line, "killed you ×4"
  beside it.
- **Killer read late.** A dies to E without having read E (no target, nameplates off),
  then targets E after rezzing within ten minutes: the same "Added." line appears then.
- **Instance deaths.** A dies to an enemy player in a battleground (and, if possible, in
  a world-PvP dungeon or arena): no chat line and no new row; the log's `killed by` line
  has `openWorld=false`. A dies in a battleground to a player whose name was hidden,
  leaves, then reads that player in the open world within ten minutes: still no row.
- **Switch off.** A unticks "Add players who kill me to the Black Book" and dies to E in
  the open world: no chat line, no new row and no change to an existing row's count;
  E still shows under SUGGESTIONS if not listed.
- **First load.** A character whose dex already holds deaths at players' hands (a
  player card's "Killed you", or a death-recap killer with no soul), with an open bounty
  of its own on one of them and none on the others, logs in on this build for the first
  time: no chat line, no hitch at login; nobody new is in the Black Book (the others are
  still under SUGGESTIONS); the bounty already open shows "killed you ×N" beside A's
  line; A's log has `book backfill` with `updated=1` and, at A's first summary, one `book
  sent` before its `hash sent`; B gets the new count with no chat line. `/reload`: no
  second `backfill` line. Do it once with a dex of a few thousand players: the login is
  no slower than without SoulDex's Black Book.
- **Nearby alert.** A has an open bounty on E (A's own, or a friend's), E an enemy
  player, in the open world. Target E: one chat line "Black Book: E is near. ..." with the
  right wording (Most Wanted "Killed 2 warlocks ×N.", own with kills "Killed you ×N.", a
  friend's "Killed <friend> ×N." or "Wanted by <friend>.", an own plain bounty "Your
  bounty.") and one short sound. Untarget and target E again, hover E, and let E's
  nameplate appear again within 5 minutes: nothing more. After 5 minutes, one more line. A
  battleground or dungeon: stand near a listed enemy there, nothing. A friendly player on
  the list (a faction-mate, or a duel partner): nothing. Untick "Black Book alert when a
  listed player is near" (the label wraps onto two lines): nothing, and the log has no new
  `book near` line. With "New-soul sound" off the line still prints and no sound plays.
  The log has one `book near result=alert` line per alert and none for held-back
  sightings.
- **Filling in.** A posts a bounty on E by typing the name, with E never read (no class,
  level, race, guild on the row). A then targets E: selected, E now shows "Level N Race
  Class · <guild>", and B (a friend) sees the same after a moment; the
  log has `book filled`. Targeting E again within 5 minutes does not send again.
- **Log.** After the above, `SoulDex.lua` has `book` lines for `post`, `row sent`,
  `row heard`, `gone heard`, `hash sent`, `hash heard`, `book whispered`, `merge`,
  `claim`, `claim sent`, `claim heard` and, for the offline-poster check, `gossip`.

## PvP fights

With the diagnostic log on (`/souldex log on`), in the open world:

- Target an enemy player and fight them (either side attacks). Log: `pvp fight starts
  who=<Name-Realm>`. Leave combat: `pvp fight ends ... kept=pending` (never claimed) or
  `kept=dex` (claimed before).
- Kill a claimed player: their card shows "Fights ×1  1 won · 0 lost"; the log shows
  `pvp enemy died` or `pvp honor kill ... how=live|late`.
- Die to a claimed player alone: their card's lost count goes up; log `pvp you died
  to=<Name-Realm>`. Die with two or more enemies fought: `to=nobody named`.
- Fight someone unclaimed, `/reload`, then Drain Soul them: their new card already
  counts the earlier fights; log `pvp pending fights kept with the soul`.
- A duel with a guildmate, or an enemy who is not in combat and not targeting you:
  nothing is kept (`skip:` lines in the log).
- Me tab, PvP view: Rival, Most beaten and Toughest foe name claimed players you have
  fought; a dash before any fight.
- In a battleground: no fights start (`skip: name hidden`), no errors.
- If `pvp events refused` appears in the log, report which events (`PARTY_KILL`,
  `UPDATE_MOUSEOVER_UNIT`, `NAME_PLATE_UNIT_ADDED`, `PLAYER_ALIVE` and `PLAYER_UNGHOST`
  are registered here too).

### Player card, killing blows and killers

None of this has run in the game. Do the probe first: it tells which of the checks
below can work at all. Install `scripts/probe/SoulDexProbe` by hand, restart the game,
and after each step `/reload` and read `SoulDexProbeLog` in
`WTF/.../SavedVariables/SoulDexProbe.lua`.

- **Probe, unit reads.** Target an enemy player in the open world and type
  `/sdprobe pvp`. The `pvp(target):` line should show readable `sex` (2 or 3), `race`
  (two values, the second in English), `faction`, `pvpName`, `honorLevel`, `guild`
  (name, rank name, rank number) and `rankTitle`. Note which read `<secret>`, `nil` or
  `<error ...>`, whether `pvpName` holds both parts of the name, whether `honorLevel`
  is above 0 for a ranked enemy, and whether `infoByGUID` gives a name. Repeat on
  yourself (`pvp(player):`), on a player of your own faction, and inside a battleground
  or dungeon (everything is expected to be `<secret>` there).
- **Probe, killing blow.** Kill an enemy player with your own last hit: a `PARTY_KILL`
  line with `[1]` your GUID (the same as `playerGuid`) and `[2]` theirs. Let your pet
  land the last hit: note whose GUID `[1]` is. The `CHAT_MSG_COMBAT_HONOR_GAIN` line
  shows the text and both format strings: note how a two-part name is written.
- **Probe, death.** Let an enemy player kill you: `PLAYER_DEAD`, then `recap(+0)`,
  `(+0.3)`, `(+1)`, `(+2)`, `(+4)`. Note from which line on `link` carries a new
  `death:<id>` and `row1{...}` shows this death; whether `timestamp` is near
  `serverTime`; `sourceGUID`, `sourceFlags` (1352 or similar: 0x400 and 0x40 set),
  `overkill` on row 1 and on rows 2 and 3, `hideCaster`, and whether `sourceName` is
  the full name. Then die to a creature, to a fall, and to a player's damage over time
  after they left. Resurrect: a `PLAYER_UNGHOST recap(...)` line.

Then SoulDex itself, diagnostic log on, in the open world:

- **Card fields.** Drain Soul an enemy player who has a guild and an honour rank. Their
  card reads "Lv <n> Male|Female <Race> <Class>" under the name, and under the four
  cells "Rank" ("<title> · rank <n>"), "Title" if they show one, and "Guild rank".
  Nothing overlaps; a field the game hid is simply not there. A player claimed before
  this version shows the old card until claimed again. Claim one whose guild rank you
  know and compare.
- **Honor line rank.** Kill a claimed, ranked enemy for honour: the log has `pvp honor
  kill ... rank=<title> sharded=true`, and a card without a Rank line now has one.
- **Honor line unread.** If the log has `pvp honor kill unread` instead, the line shows
  `text=` (the honor line as the game wrote it, at most 200 characters) and `formats=`
  (the game's own patterns it was tried against): report both.
- **Killing blow.** Land the killing blow on a claimed player: their card shows
  "Killing blows ×1" under Fights; log `pvp killing blow who=<Name-Realm> kept=dex`. On
  an unclaimed player you have targeted: `kept=pending`; Drain Soul them within the
  day and the new card shows the blow. A friend's or pet's last hit adds nothing.
- **Killed you, claimed player.** Die to a player whose soul you have and whom you
  targeted first: within about 5 s the log has `pvp recap read ... decision=<Name-Realm>
  why=named` and `pvp killed by ... kept=dex how=recap`; their card shows "Killed you
  ×1". If you fought only them, the Fights line's lost count is up by one as well; the
  Black Book suggests them with "killed you ×1", not ×2.
- **Killed you, stranger.** Die to a player you targeted but never claimed: `kept=
  remembered`, nothing new on the Players tab, and the Black Book's SUGGESTIONS lists
  them with "killed you ×1" in their class colour. Drain Soul them later: the new card
  shows "Killed you ×1" and the log `pvp remembered deaths kept with the soul`.
- **Killer never seen.** Die to a player you never targeted or hovered and whose
  nameplate was off: `why=killer never read`, nothing counted. Resurrect and target
  them within ten minutes: `pvp killed by ... how=read later`.
- **Nobody.** Die to a creature (`why=not a player`), a fall (`why=no source`), and
  twice in a row to the same player (each death counted once; the second read may log
  `why=stale recap again=true` before `why=named`). After a `/reload` while dead, the
  log has `pvp recap baseline` and no `killed by`.
- **The right blow.** Let two enemy players hit you, one early and one for the kill:
  the `recap read` line's `row` is the row whose `overkill` is above 0 and the decision
  is the player who landed it, never the earlier one. Die, resurrect, and die again to
  someone else within a minute: the second death names the second killer. The line's
  `died` and `diedLocal` are both shown; `why=old recap` on every death means neither
  clock matches the recap's `stamp`.
- **Titles.** A player whose name is the start of their title ("Sergeant Ser") shows the
  whole title on their card, or none; never a cut word.
- **Dashed list names.** With Naughty or Nice or Kill on Sight holding a name written
  "Name-YourRealm", the suggestion is "Name"; a name with any other dash is not
  suggested.
- **Battleground.** Die and kill in a battleground: no `killed by`, no `killing blow`,
  no Lua error; `recap read` lines name nobody.

## Diagnostic log

- In an alpha build `/souldex log` says on, with a line count that grows with casts and
  target changes; no lag while targeting or hovering.
- `/souldex log mark test`, `/reload`: the file holds a `MARK "test"` line and a
  `---- session start ----` line.
- A dungeon drain logs `cast`, `ask`, `bag`, `shard`, `rec` in order; a hidden name shows
  as `<secret>`. A new soul with popups on logs `pop popup asked for`, `shown` and
  `1 s later`.
- `net start` with `inGuild=true` in a guild; each announce is a `send` of kind `S` then
  `V`; a guildmate's messages are `recv ... result="ok"` and within 5 minutes their
  version appears.
- In a beta or release the switch is off; ticking it keeps it on across `/reload`, and
  `/souldex log off` unticks it while the options are open. `/souldex log clear`
  empties it.
- `/souldex log perf` prints two lines: a claim's totals in ms with the KB of garbage
  and the dex's mob, raid and player counts, then SoulDex's memory in KB. Run it before
  and after an update to compare; the numbers vary a little between runs.

## Raid data

- In a raid, `/dump UnitGUID("target")`: the sixth dash-separated field must match that
  creature's ID in `src/RaidData.lua`, for a boss and a trash mob.
- In each Forever raid (open from 2026-12-09): `/dump GetInstanceInfo()` (first value the
  raid's name as listed, second `"raid"`, the eighth 3052 for The Barrow Deeps and 2981
  for Hyjal Summit). Claim a soul:
  popup, listed under that raid (not under Mobs > Raids), row `1 / ?`, still there after
  `/reload`. Claim the same creature again: one row with `×2`, not two. For each boss
  and a few trash mobs note the name and the GUID's sixth field, and the boss achievement
  names: these fill `src/ForeverData.lua`.

## Dungeon data

- Inside The Deadmines, The Stockade and the Sunken Temple, `/run print(GetRealZoneText())`
  must print exactly "The Deadmines", "The Stockade" and "The Temple of Atal'Hakkar", the
  `zone` values in `src/DungeonData.lua`. If one differs, that dungeon's bosses score as
  elites: report the printed text so the generator's zone can be fixed. Any other dungeon
  you visit can be checked the same way against its `zone`.
- Mobs tab: Maraudon, Alcaz Prison, City of Dalaran, Krol'dok Stronghold (and every
  other dungeon you have souls in) are under DUNGEONS, not KALIMDOR or EASTERN KINGDOMS,
  even in a dex whose first Maraudon claim was outside the instance.
- Claim a hand-listed boss (one of The Seven in Blackrock Depths, or Hamhock in The
  Stockade): popup "DUNGEON BOSS SOUL CLAIMED", +15.
- On General Drakkisath in Upper Blackrock Spire, `/dump UnitClassification("target")`
  shows `worldboss`, yet his claim popup is "DUNGEON BOSS SOUL CLAIMED" with +15, and a
  second claim the same day adds nothing.

## Points

- First login with a dex that holds claims: one chat line "Points reworked: ..." with the
  new score and rank; `/reload` does not print it again. A brand-new character does not
  see it.
- Claim a dungeon boss inside its dungeon (for example Lord Roccor in Blackrock Depths):
  popup "DUNGEON BOSS SOUL CLAIMED", +15. Claiming the same name outside the dungeon is
  an ordinary soul.
- The next UTC day, claim that dungeon boss again: no popup, and the score rises by 10. A
  second claim the same day adds nothing to the score but counts towards stars. A
  player claimed again on a new day: +3; a rare: +10; a raid boss: +25 every claim.
- The 5th claim of a new normal mob shows "MASTERY: 1 STAR" and "+2", with a chat line;
  its row reads "1★ ×5" with a small accent-coloured star on the text line.
- **New in this version:** the first login after updating prints "Points reworked: raid
  bosses, world bosses and players now earn mastery stars. ..." once, and the score is
  higher than before for a dex with a raid boss or a player claimed 5 times or more.
- **New in this version:** the 5th claim of one player, same day or not, shows
  "MASTERY: 1 STAR" and "+10" (or "+13" on a new day), with the chat line. Their row on
  the Players tab reads "1★ ×5", by class and by guild, and their card shows the star
  row with "5 / 10 to next star" above the four cells, the places still readable below.
- **New in this version:** the 5th claim of one raid boss shows "MASTERY: 1 STAR" and
  "+35" (25 for the claim, 10 for the star) and plays the usual sound, not the boss one.
  Its row on the Raids tab reads "1★ ×5" and its card has the star row. A raid boss
  claimed fewer than 5 times shows an empty star row with "N / 5 to next star".
- **New in this version:** Me tab, All view: Mastery counts players' stars too; Mobs
  view: Mastery leaves them out.
- The trophy card of a mob with 12 or more stars fits 12 stars (and "+N" past them) at
  popup-and-window size 60% and 160%. "N / M to next star" sits under the progress bar,
  right-aligned, clear of the stars and of the four cells below it, also on a card whose
  flavour line runs to three lines. A star that pays 25 or more plays the usual sound,
  not the boss one; a new raid or world boss plays the boss sound.
- The trophy card of a mob with 200 or more claims reads "N / M to next star" with M the
  next multiple of 100 (a mob at 650 claims: 11 stars, "650 / 700 to next star"); the
  star that lands there pays +50, or +250 for anything but a normal mob.
