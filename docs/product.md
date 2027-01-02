# SoulDex: what it does

SoulDex is a World of Warcraft: Forever addon for warlocks. It turns collecting Soul
Shards into a collection game: every time a shard lands in your bags, the mob or player
it came from is **claimed** and recorded in your dex. Warlocks farm shards anyway;
SoulDex gives the chore a collector's goal, a record of where your souls came from, and
something to compare with other warlocks.

This page is the owning description of behaviour: a change to what SoulDex does is not
done until this page and the code agree. The look and voice are in
[look-and-feel.md](look-and-feel.md), the internals in [technical.md](technical.md),
what to try in game in [in-game-checks.md](in-game-checks.md), and open problems in
[backlog.md](backlog.md).

## Goals, non-goals, anti-goals

**Goals**

- Every shard you collect records its source: a mob or a player.
- Three collections, each with its own tab: **Mobs** (open world and dungeons, by
  place), **Players** (by class or guild) and **Raids** (a fixed, completable list of
  every raid creature).
- The shard in your bag names whose soul it holds; a creature or player you have
  claimed says so on its own tooltip.
- A game layer: points, mastery stars, ranks, milestones, a popup and sound for new
  souls, and guild announcements for big moments.
- Social: see other SoulDex warlocks in your party, raid and guild, plus anyone you add
  by name; compare scores and browse their dex.
- The Black Book: a bounty board shared with those warlocks. Name an enemy player;
  whoever claims that soul with a Soul Shard claims the bounty.

**Non-goals**

- No master list of open-world mobs and no "X / Y" for zones: the Mobs and Players
  collections show only what you have, never `???` blanks. Only Raids is completable.
- No 3D model portraits.
- No change to the shard item, its icon or how bags look: tooltip text only.
- No content past vanilla raids except WoW: Forever's own (The Barrow Deeps, Hyjal
  Summit). Forever's new 5-player dungeons are not listed; their souls go under
  Mobs > Dungeons.
- No other WoW clients (Retail, other Classic versions).

**Anti-goals** (a failure even if it works)

- **A wrong name in the dex.** A shard SoulDex can't tie to one kill for certain records
  nothing, or an Unknown soul. Never a guess.
- **A busy UI.** The window stays small and dense.
- **Lists you can never finish** outside raids.
- **Noise you can't turn off.** Popup, sound and guild announcements each have a switch.
- **Chat spam.** Guild chat hears big moments only; the player's own chat gets at most
  one line per event.

## Settled by the user

These were the user's own calls. Change them only when the user asks:

- Claims count only when a shard appears; no shard, no claim.
- One mob entry per name and kind (normal, elite, rare, rare elite, boss), filed under
  every place it was claimed: a normal Defias Pillager and an elite one are two souls.
  One player entry per character; raid creatures by NPC ID, listed only under Raids.
- Only first claims made a soul "new"; repeats score as in Points below ("a kill is a
  kill" for bosses, kept even though it outpaces PvP long term).
- Unknown souls are kept and shown, not dropped.
- The detail card slides in from the right; Back is easy to find without standing out.
- Friends lists warlocks only. Anyone may request your dex (it makes no chat line for
  you).
- Black Book: a bounty is claimed only by a Soul Shard claim of that player, by any
  friend, the poster included; a claimed bounty stays as a trophy and the name can be
  posted again; 15 open bounties a warlock, and only the poster withdraws; nothing is
  posted without a click.
- Mouseover and focus casts on hidden names stay Unknown unless the player ticks "I
  don't use mouseover macros". Casts through other macro targets (`@targettarget`,
  unit-frame click-casting) can be misnamed; accepted.
- The public page never describes how hidden names are read.
- Data is per character: each warlock has their own dex, score and milestones.

## Claiming a soul

- A claim happens when a Soul Shard (item 6265) appears in your bags and SoulDex can tell
  which kill it came from: a target you were channelling **Drain Soul** on (while the
  channel runs or up to 3 s after it stops) or hit with **Shadowburn** (within 8 s).
  Mobs give shards only if they give XP or honour, so grey mobs never count.
- One kill is one claim. When Forever's Drain Soul drops a second shard on a damage tick,
  every shard of that kill is named after it and the soul is counted once.
- Chain-casting through a pack works: a shard that lands just after the next Drain Soul
  began is named after the earlier kill about 3 s later, once SoulDex can tell.
- Two quick kills whose shards show up together are both claimed: each shard takes one
  of the two souls. Which of the two shards carries which name is not known.
- A shard SoulDex can't tie to one kill for certain stays soulless: two kills that could
  both own it, the bank, mailbox, trade or vendor window open, an item on the cursor,
  bag slots it can't read, or shards already in your bags at login.
- Recorded with each claim: date and time, your level, the zone (and subzone), and your
  own map coordinates (the creature's position isn't available).
- **Hidden names.** In dungeons and raids the game hides the target's name from addons.
  SoulDex still finds the real name (out of combat, mid-pull, and for a boss drained
  during its encounter if you keep it targeted until the fight ends). Until the name
  arrives the shard reads "Unknown soul · name pending"; the popup comes when it does. If
  the name can't be had (you changed target, a mouseover or focus cast, the name never
  came within about a minute of unrestricted time), it becomes an **Unknown soul**.
- **Unknown souls** are counted per zone. They give no points, popup or milestone
  progress, are not unique mobs, and are not sent to friends. A shard still waiting for
  its name at a reload becomes one Unknown soul.
- A creature claimed only in instances is recorded without its creature type and family
  (the game hides them there); a later open-world claim fills them in and tops up its
  points.
- In a raid SoulDex lists, a soul named this way fills its raid slot by name. A raid
  creature the list doesn't have, and any raid creature on a non-English client, is
  filed under Mobs > Raids.
- In a TBD raid (no roster yet) every soul is filed under that raid, kept by its name.
  When the roster ships, each such soul moves to its creature's slot on the next login
  (a boss topped up to boss points); a name the roster lacks, or lists twice, stays as
  it is, still under the raid.

### What is recorded

- **Mob:** name, level (or range), classification, creature type and family; per place:
  claims, first and last date, your level and coordinates at the first claim. A name
  claimed as another kind (an elite Defias Pillager after a normal one) starts its own
  soul: a new-soul popup, first-claim points, its own count and stars. The list shows no
  "(elite)": its colour and marker tell, and its card says the kind. A claim whose kind
  can't be read goes to the name's first soul. An entry saved by an older version holds
  every kind claimed then, under the kind seen first; only later claims split.
- **Player:** name, class, race, guild, level at first and last claim, claims, first and
  last date, and each place with a count. Also, each only when the game lets SoulDex
  read it at the cast: male or female, faction, guild rank, honour rank with its title,
  and the PvP title shown with the name. The latest readable value is kept; a value
  SoulDex can't read at a later claim never erases one it has. When an honorable-kill
  line in chat names a claimed player with a rank, that rank title is kept too. In
  dungeons, raids and battlegrounds the game hides all of these, so they stay as they
  were (blank for a soul only ever claimed there).
- **Fights with a claimed player:** fights, wins (they died while you fought them),
  losses (you died while fighting only them) and the date of the last fight. A fight
  starts when you are in combat with an enemy player you have targeted who is fighting
  too or targeting you, and ends when you leave combat. Fights with someone not yet
  claimed are held for 24 hours: claim their soul in that time and those fights join the
  new entry; otherwise they are forgotten. Nobody enters the dex from a fight alone.
  Fights earn no points and are not shared with Friends. Names hidden in instances and
  battlegrounds mean no fights are kept there.
- **Killing blows:** each time the game reports that you yourself landed the killing blow
  on a player SoulDex has read this session (a soul-shard cast on them, a fight with
  them, or simply targeting, hovering or seeing their nameplate), it is counted for that
  player. For a claimed player it goes on their entry; for anyone else it is held with
  the pending fights for 24 hours and joins the entry if their soul is claimed in that
  time. A pet's or a friend's killing blow is not yours and counts nothing.
- **Who killed you:** when you die, SoulDex reads the game's own death recap. If its
  killing blow came from an enemy player SoulDex has read this session, that player killed
  you. For a claimed player the death is counted on their entry ("Killed you"). Anyone
  else is remembered by name (the 50 most recent, for 30 days) for the Black Book; when
  their soul is claimed the count moves onto the new entry. A killer named for a death in
  the open world also goes into your Black Book by itself (see "Black Book"). Nobody
  enters the dex from a death alone. A killer SoulDex had not read yet is still counted if
  it reads them within ten minutes of the death (you target or hover them, or their
  nameplate shows). A death to a creature, a fall, or anything the recap does not pin on a
  player names nobody, as does any doubt: a recap that could belong to an earlier death,
  or one the game hides.
- **"Killed you" and "lost" are two figures, never added together.** "Lost" (on the
  Fights line) is a death while you fought only that player; "Killed you" is a death the
  recap pinned on them. One death can raise both. Where SoulDex needs a single number
  (Black Book suggestions) it takes the larger of the two.
- None of the above is sent to Friends: a browsed friend's player cards show none of it.
- **Raid creature:** as a mob, keyed by NPC ID, under its raid.
- **Counting:** "unique mobs" counts every mob soul (each kind of a name) across Mobs and
  every claimed raid creature; a raid creature whose name also appears in the open world
  counts once.

## The window

`/souldex` or `/dex` (or the key binding, the addon-list entry, the minimap button)
opens it. Tabs: **Me · Mobs · Players · Raids · Milestones · Friends · Black Book**. Mobs is the
default for a new character; after that the last tab is remembered, as is the window's
position and size. Closing the window while browsing a friend reopens it on your own
dex.

### Mobs

- Left: "All zones" (every mob once), then places under headers in this order:
  **Eastern Kingdoms**, **Kalimdor**, **Other** (no continent, such as battlegrounds),
  **Raids** (raids SoulDex doesn't list), **Dungeons**. Each with its count of unique
  mobs; places with nothing are not shown. A place named exactly like one of the 19
  vanilla dungeons (see Dungeon boss below) or one of Forever's own (Alcaz Prison, City
  of Dalaran, Krol'dok Stronghold) is always under **Dungeons**, even when its first
  claim was outside the instance (Maraudon's outer caves are in Desolace).
- **Folding:** clicking a header folds its places away ("+ KALIMDOR") or opens them
  ("- KALIMDOR"). Folds are saved.
- **All zones** lists every mob on the first click and leaves the folds alone. Clicked
  again while selected it steps: close every header, open every header, then back to
  your own folds, and round again. Close all and Open all are not saved; clicking a
  header during one keeps what is on screen as your folds, then flips that header. Not
  during a search (it ends the search, as before).
- Right: the mobs claimed there with `×count` and mastery stars. Elites, rares and
  bosses in their rarity colour with their markers.
- Unknown souls show as one muted "Unknown soul ×N" row at the end of a single zone's
  list (under the first Show choice); it does nothing on click. A zone with only
  Unknown souls is listed with 0.
- Empty: "No souls claimed yet. Go drain something."

### Players

- Left: "All classes", then each class in class colour with its count of unique players.
- **Group** (your own dex only): "Group: Class" / "Group: Guild". Guild lists "All
  guilds", each guild with its count (most first, ties A–Z; matched by name alone), and
  "No guild" last. Picking a guild lists its players in class colours. The guild picked
  is remembered apart from the class. Not saved: back to Class when the window closes.
- Right: the players with `×count` and mastery stars.

### Raids

- Left: every raid, always listed, with `claimed / total` and a progress line, or a tick
  when complete. WoW: Forever's raids come first.
- Right: **every** creature of the raid. Unclaimed ones read `? ? ?` and do nothing on
  click; bosses carry the skull either way.
- **TBD raids** (Forever's, whose rosters are not published yet): the row reads
  `claimed / known` in muted text with a bar and never a tick. Known is the raid's boss
  count plus every other soul claimed there: The Barrow Deeps with 15 elites claimed
  reads `15/24`, an untouched Hyjal Summit `0/12`. A soul the game calls a world boss
  counts as one of the bosses, and more claimed bosses than the count raise it. A TBD
  raid with no boss count reads `TBD`, or `N / ?` once N souls were claimed. The right side starts
  with "Roster still sealed: 9 bosses wait inside. Every soul you claim here is kept."
  (the raid's boss count) and lists the souls claimed there. A TBD raid is listed but
  not counted: it is left out of the Raids total, the Me tile, its own "Drained"
  milestone and Raid Reaper until its data ships. Forever's two are recognised by instance
  ID on any client; a future TBD raid without one is recognised by its English name the
  first time a soul is claimed inside it.
- Raid data is Classic Era (1.15): Zul'Gurub, Molten Core, Onyxia's Lair, Blackwing Lair,
  AQ20, AQ40 and Naxxramas, covering every creature that can give a shard. A claimed
  raid creature the data lacks is still recorded under its raid.

### The trophy card

Clicking a soul slides its card in over the right list (layout in
[look-and-feel.md](look-and-feel.md)). Mobs: rarity, "Lv 11 Humanoid · Gnoll", the
flavour line, mastery stars, then Claimed, First (date and your level), Where
(coordinates) and Last. Players: level, sex when known, race and class ("Lv 38 Female
Orc Rogue"), mastery stars, then Sharded, Guild, First and Last (with their level). Under
the cells, each line only when there is something to show: Rank (the honour rank's title
and number, "First Sergeant · rank 5"; the title alone when it comes from an
honorable-kill line), Title (the PvP title, when it differs from the rank), Guild rank,
Fights once fought ("×7  4 won · 2 lost"), Killing blows ("×3") and Killed you ("×2").
Then each place with coordinates and a count. Raid creatures
show the same as mobs, Where being the raid. A card opened from "All zones" or a search
shows the soul over every zone: its total, earliest and latest claim, and its
most-claimed zone ("Zone +N"). Clicking a place, a tab or Back closes it.

### Toolbar: search, sort, show

On Mobs, Players and Raids:

- **Search** ("Search all souls"): with 2 or more letters, the right list shows every
  mob, player and raid creature of the dex on screen whose name contains the text (any
  case, accented letters included), names that start with it first, each with where it
  was claimed and `×count`. Clicking a result opens its card. Escape, clearing the box,
  picking a tab or a left-list row ends the search. Nothing found: "No soul matching
  "<text>"."
- **Sort** (Mobs and Players; click steps forward, right-click back): Mobs A–Z (default),
  Most claimed, Newest, Rarest (world bosses, rares, elites, then the rest); Players
  Most claimed (default), A–Z, Newest. Ties go by name. Saved per tab. Raids keep their
  roster order.
- **Show** (your own Mobs tab): a menu under the button with each choice's count for the
  place on screen: All, Named, Rares, Rare elites, Elites, Bosses, Mastered (1 star or
  more), Not mastered. Click a choice to pick it; click the button again to close the
  menu; right-click the button steps back through the choices without the menu. Not
  saved.
  - **Named:** every rare, rare elite and boss, plus a normal or elite creature with a
    name of its own (Bellygrub, Ruklar the Trapper, Mor'Ladim), from a list of about
    2,800 built from Questie's NPC and quest databases (see
    [technical.md](technical.md)). Generic mobs (Defias Thug, Riverpaw Shaman) are not.
    English names only. It changes no points.
  - **Bosses:** world bosses and the dungeon bosses SoulDex lists (the loot bosses; see
    Points).
- Sort, Show and Group hide during a search; stepping Show or Group closes an open card.
- **Column split:** drag the line between the lists to widen the left list from 124 px
  up to 200 px ("Drag to resize columns"). Saved; Reset window restores it.
- A filter that leaves nothing: "Nothing here matches."
- With the diagnostic log on, a fold, an All zones step and a Show pick each write a
  line (the pick with every choice's count), and a claim that starts a new kind of a
  known name writes one.

### Me

- **Rank crest:** emblem, rank name, "RANK N OF 8", score, a bar and "<points> pts to
  <rank>" ("The highest rank" at the top).
- **Views** (saved): **All**, **Mobs**, **PvP**, as buttons in the toolbar.
  - All: tiles Unique mobs, Players, Raids ("1 / 7" completed), Mastery (every star,
    players' included), Souls taken
    (every claim, Unknown included), Among friends (`#R of N`, a dash when alone; Zones
    while browsing). Records: Most claimed, Nemesis (the player claimed most), Hunting
    ground (zone with most claims), Rarest trophy (a boss before a rare before an elite;
    the earliest of equals), Latest ("today", "yesterday" or the date, by local calendar
    days), Best day ("41 souls · 9 Nov 26", by local calendar days; days before the version that added it were never counted), Zones hunted,
    Unknown souls (only above 0).
  - Mobs (mobs and raid creatures): tiles Unique mobs, Mastery (their stars only),
    Raids, Mob souls, Zones,
    Rare & elite. Records: Most claimed, Top creature type ("Beast ×212"), Rarest
    creature type (a dash with fewer than two types), Hunting ground, Rarest trophy,
    Latest mob.
  - PvP (players only): tiles Players, Player souls, Classes, Races, Guilds, PvP zones.
    Records: Nemesis, Most and Least claimed class (in class colour; Least needs two
    classes), Most claimed race, Most claimed guild, PvP ground, Latest player, Rival
    (most fights), Most beaten (most wins), Toughest foe (most losses), each over
    claimed players only.
- Ties go to the alphabetically first name. A record with nothing to show is a dash.

### Milestones

Grouped under MOBS, PLAYERS, MASTERY, DUNGEONS and RAIDS, each header with "N of M"
earned (48 in all). Under it the
milestones still to earn (dimmed, with progress and a bar), then one row "N earned" that
opens and closes the earned ones (name in the accent, with the date), newest first.
Groups start closed each session.

- Unique mobs: 10, 50, 100, 250, 500, 1000. Unique players: 1, 10, 25, 50, 100, 250, 500,
  1000 ("Soul Reaver", "Bane of Heroes", "A Thousand Screams" for the last three).
- Mastery stars in total, every soul's together: 10, 50, 100, 250, 500, 1000 ("Practised
  Hand", "Star Gatherer", "Constellation", "Master of Souls", "Grand Master", "A Thousand
  Stars").
- Each of the 19 dungeons with every boss claimed inside it: "<Dungeon> Conquered"
  (every boss). All of them: "Dungeon Master". The bosses are the dungeon boss list of
  the Points section, so names match in English only.
- Each listed raid completed: "<Raid> Drained". All of them: "Raid Reaper".
- Earning one prints "Milestone earned: <name> (<goal>)".
- Announced to the guild: mobs and mastery from 100, players from 25, "Dungeon Master"
  and every raid milestone. A single dungeon is not announced.
- **Milestones added by an update** that a dex has already reached are marked earned at
  the first login, with no popup or guild line, and one chat line: "New milestones: N
  were already yours. See the Milestones tab." 

### Friends

- The Friends tab is the leaderboard. The Black Book is the next tab, described in its
  own section below.
- **Views** (saved, apart from the Me tab's): **All**, **Mobs**, **PvP**, **Bounties**,
  as buttons in the toolbar where the Me tab has its own (the Me tab has no Bounties).
  All ranks by score, Mobs by unique mobs, PvP by unique players claimed. Each row shows
  the number its view ranks by. Equal numbers go in name order, and someone with 0 is
  listed after everyone with more. The Me tile Among friends always ranks by score.
- **Bounties** is where everyone's claims live. Under the header BOUNTY HUNTERS ("N
  claimed": every trophy your copy holds) it ranks every warlock who has claimed a
  bounty in your Black Book, most bounties first (the latest claim first on a tie), as
  "1. <name>" with "×3", your own row "(you)" as on the other views. It counts the
  trophies your copy holds (the 100 newest), so it is a recent ranking and two warlocks'
  lists can differ slightly. Nothing is selected at first: the right side says "Pick a
  warlock to see the souls they took." Click a warlock: their name, "N bounties
  claimed" ("1 bounty claimed"), then SOULS TAKEN ("click one for its story"): one row
  per soul they took, newest first, the name in class colour when known and the date (a
  soul claimed for several warlocks is one row). Click a soul: its story (see "The
  story of a claim" under Black Book), with a **« <warlock>** button at the top left
  that goes back to that warlock's souls. No Browse dex, no remove ×, no add box and no
  **Clean up** here. With no trophies the left side reads "No bounty claimed yet. The
  first name crossed out could be yours." and "A warlock appears here after taking the
  soul of a player in the Black Book.", and the right side "Nothing to show until a
  bounty is claimed."
- Left: a leaderboard of SoulDex warlocks in your party, raid and guild, plus
  anyone added by name (an add box, `/souldex add <name>`; two-part names work). You
  appear in your ranked place, "(you)", once anyone else with a score is listed. Hover a
  row: its full name, and a × that removes them (someone never added comes back if they
  send their score again; an added friend who is online is only un-added). **Clean up**
  asks first, then removes everyone not added who isn't in your guild or group now; if it
  can't tell who is there it removes nobody and says so. People never added and not
  heard from for 30 days are dropped at login. With nobody listed: "Guild and group
  members with SoulDex appear here." and "/souldex add <name>".
- Right, for the selected person: Rank, Score, Unique mobs, Players, Raids completed,
  online or "Last seen <date>" (offline after 10 minutes unheard), "Not heard from yet."
  for an added name with no answer, whether a dex is saved ("up to date" or its date),
  and **Browse dex**.
- **Warlocks only.** A non-warlock running SoulDex sends nothing. Anyone the guild roster
  or group shows as another class is ignored and removed; adding one says "<name> isn't
  a warlock.". Someone whose class can't be read is kept.
- **Boss fights.** While the game locks chat (a boss encounter or Mythic+), SoulDex sends
  nothing: your score update and any answer a friend asked for wait and go out within a
  minute of the fight ending (an answer is dropped if the wait passes 5 minutes), and a
  request for your dex is ignored until then. Ordinary combat doesn't hold anything.
- **Browse dex** opens their dex read-only in the same window, on their Me tab: the
  title is their name, a "« Friends" button goes back. Every tab works on their data. The
  window turns blue with a banner, and the Me tab takes their first name (see
  [look-and-feel.md](look-and-feel.md)). Their dex carries no dates, coordinates or
  guilds, so those show as dashes, their Milestones show nothing earned, Newest isn't
  offered, and Show and Group are replaced by the compare chips.
- **Compare chips** (Mobs, Players, Raids while browsing): "Theirs N" (default),
  "Missing N" (they have it, you don't: green), "Only mine N" (amber, not clickable),
  "Shared N". Mobs count by name and kind over the whole dex, players by key, raid creatures by
  NPC ID. The left list follows the chip (under Only mine it shows your own zones or
  classes); Raids keep their raid list, and a creature only you have shows its name in
  amber. Each chip's empty list says why ("You share no souls here yet." and so on). Not
  saved.
- **Asking for a dex:** "Asking X..."; with no answer after 60 s "No answer from X yet,
  asking again...", after 90 s "No answer from X.". Once the sender announces the size,
  "Receiving X's dex... ~N min" and SoulDex waits as long as that size needs (up to 10
  minutes), then "X's dex didn't arrive in time." Pressing Browse dex again once it
  should have arrived asks again. A dex arriving with the window closed doesn't reopen
  it: one chat line says it is saved.
- **Saved copies:** every dex received is kept. While their score numbers are unchanged
  it is up to date and opens at once with nothing sent. An older copy opens at once
  titled "<first name> · saved <date>" and, if they are online, a fresh one is asked for
  quietly and replaces it if it is still on screen. Offline, the copy opens and nothing
  is sent. Removing the person removes the copy.
- Without AceComm (an unbuilt checkout) Friends is off with one chat line.

### Black Book

A bounty board shared between the SoulDex warlocks who already see each other on
Friends: guild, party or raid, and anyone added by name (each side sees the other's
bounties once it has added them or shares a guild or group). It is the **Black Book**
tab, after Friends; `/souldex bounty` opens it on **Wanted**. A window last left on the
Black Book reopens on it. The title reads "SoulDex · Black Book". It is for who is
wanted, posting, and your own claims; everyone's claims are ranked on the Friends tab's
**Bounties** view. Where the leaderboard has its view buttons, the Black Book has two
(saved): **Wanted** and **My claims** ("My claims · N"
once you have N claimed bounties to show there). While
browsing a friend's dex it is still your own board. `/souldex bounty` ends a search,
closes an open soul card and goes back to your own dex first, so the Black Book is
never under a friend's name or behind a card.

- **A bounty** is an enemy player's name, who posted it, when, and an optional reason of
  up to 40 characters. Names are kept without a realm, in one spelling ("stabby-Realm"
  is "Stabby").
- **Posting.** Nothing is posted unless you click or type the command:
  - type a name in the name box ("Name or target") and press Enter
    or **Post**, or `/souldex bounty <name>`. A typed name posts at once, with no
    question;
  - with the name box empty, **Post** takes your current target if it is an enemy
    player whose name SoulDex can read (not in instances or battlegrounds, where names
    are hidden). It asks first: the box reads "Post <name>? Click again", and only a
    second click on **Post** with the same player still targeted posts. A different
    target is asked about again. Typing a name, any other click in the Black Book, a tab
    change or closing the window takes the question back. With no such target: "Type a
    name, or target an enemy player whose name you can read first.";
  - click a row under **SUGGESTIONS**; the row then reads "Post a bounty on <name>?" and
    "click again", and only a second click on it posts. Any other click, a tab change or
    closing the window takes the question back.
  - The **Reason (optional)** box under the name box adds a reason to whichever of the
    three you use. A suggestion from SoulDex's own records posted with the box empty has
    no reason: its kill count shows beside your name instead. A suggestion from another
    addon's list posted with the box empty takes that list's reason ("Spy: Kill on
    Sight").
- **Players who kill you go in by themselves.** When "Who killed you" names the player
  who killed you, and you died in the open world (not in a dungeon, raid, battleground
  or arena), your Black Book is updated:
  - if you already have an open bounty on that player, posted by you or added by itself,
    its kill count goes up by one;
  - otherwise the player is added as an automatic bounty with the kill count SoulDex
    holds for them (at least 1, this death included), and chat
    says "Black Book: <name> killed you. Added." Friends see it like any of your
    bounties, with no chat line.

  A killer named only later (when SoulDex first reads their nameplate, mouse-over or
  target after your death) counts by where you died: a battleground death named after
  you leave adds nobody. An automatic bounty has no reason of its own: it reads "killed
  you ×N" beside your name ("killed ×N" beside a friend's). You can give it a reason with
  **Edit reason**, or withdraw it; it comes back if that player kills you again. The first time you load
  this version, your own open bounties get the kill counts SoulDex already holds for
  those players (deaths the death recap named, not fights you lost); this prints nothing
  and adds nobody. Players SoulDex remembers as your killers from before stay
  suggestions, because it cannot tell where those deaths happened. The switch **Add
  players who kill me to the Black Book** (on by default) turns automatic bounties off:
  deaths then only make suggestions. A player of your own faction who kills you while
  hostile to you (in a free-for-all area, or under mind control) is listed like any
  other killer, and never triggers the nearby alert.
- **Most Wanted.** A player is Most Wanted when open bounties from two or more warlocks
  each count at least one kill by that player. Every copy works it out from the bounties
  it holds. A Most Wanted player is marked "Most Wanted" in the list, at the top of the
  right side and in the unit tooltip.
- **Nearby alert.** When SoulDex reads a player of the enemy faction whose name has an
  open bounty (as your target, under your mouse or as a nameplate that appears), outside
  any instance, it prints one chat line and plays one short sound: "Black Book: <name> is
  near." and why, such as "Killed 3 warlocks ×7." (Most Wanted), "Killed you ×2.", "Killed
  <poster> ×2." or "Wanted by <poster>." ("Your bounty." for your own bounty alone). It
  does this at most once per name every 5 minutes, and never for a player of your own
  faction (a duel partner, say). The sound follows **New-soul sound**. The switch **Black
  Book alert when a listed player is near** (on by default) turns the chat line and sound
  off. Whatever that switch says, reading the player also fills in what your own open
  bounty on them lacks (class, level, race, guild), and the change goes to your friends
  like any change to a bounty, tried at most once per bounty every 5 minutes.
- **Suggestions** come first from SoulDex itself: players who killed you (see "Who
  killed you") or beat you in a fight SoulDex keeps, each with "killed you ×N", newest
  first. After them come names from other addons' enemy lists, when those addons are
  installed, each saying where it is from:
  - **Spy:** players who killed you by its count ("Spy: killed you ×N") and its Kill on
    Sight list ("Spy: Kill on Sight", or "Spy KoS: <your reason>");
  - **Naughty or Nice:** enemies on its naughty list ("Naughty or Nice list", or
    "Naughty: <your note>");
  - **Kill on Sight:** its entries ("Kill on Sight list", or "KoS: <your reason>").

  SoulDex only reads those lists: it never changes them, never copies them into its own
  saved data, and posts nothing from them without your two clicks. A name appears once,
  with its strongest reason: your own "killed you" before Spy's, Spy's before a list.
  A name with an open bounty, by anyone, is not suggested, nor are you. At most 50 are
  listed; the list scrolls. A reason too long for its row ends in "…"; the bounty gets
  the whole reason.
- **Limits.** At most 15 open bounties you posted yourself, shown at the bottom of the
  left side in both views as "Posted by you" with "3 of 15"; a 16th says "Your Black
  Book is full: 15 open bounties. Withdraw one first.". Automatic bounties have their own
  limit of 200, shown under it as "Added automatically" with "41 of 200". When it is full, a new killer takes the place of the automatic bounty with the
  fewest kills (the oldest last kill among ties); a Most Wanted player's bounty is never
  the one dropped. If every automatic bounty is Most Wanted, the new killer is not added
  and stays a suggestion. One open bounty of yours per name ("You already have a bounty on
  <name>."); not yourself ("You can't put a bounty on yourself."); a name with digits or
  symbols is refused ("That isn't a character name."). Two warlocks may each have a bounty
  on the same name.
- **Withdrawing.** Only the poster can: select a name you have an open bounty on and
  press **Withdraw**. Your bounty disappears for everyone; other warlocks' bounties on
  that name stay, and the name stays selected while any is open.
- **Changing the reason.** Only the poster, and only while the bounty is open: select
  the name and press **Edit reason**. The two buttons give way to a box holding your
  reason as it is shown (empty when none shows), with the keyboard on it (40 characters at most), and **Save**. Enter
  or **Save** stores it (an empty box removes the reason); friends see it at once.
  Escape, **« Back**, selecting another row, changing view or tab, or closing the window
  leaves the reason as it was.
- **Reasons that repeat the kill count.** A reason that begins "killed you ×<number>"
  (older bounties posted from a suggestion stored their kill count that way) shows only
  what follows it, after a "-", "–", ":" or ",", and no reason line at all when nothing
  follows. The saved reason is not changed.
- **Claiming.** A bounty is claimed when a warlock's dex records a claim of that player
  (a Soul Shard from them), at a time after the bounty was posted. Any friend can claim
  it, the poster too. One soul claims every open bounty on that name, whoever posted
  them. A kill without a shard claims nothing.
- **After a claim** the warlock who took the soul gets the bounty popup "BOUNTY CLAIMED"
  and the poster gets "YOUR BOUNTY CLAIMED" (see "Popups and sounds"). When the
  claimed player was Most Wanted, every other warlock who hears of it gets "MOST WANTED
  CLAIMED" too, when the claim is under 10 minutes old (an older one, learned after
  logging in, gets the chat line only); for any other claim everyone else gets the chat
  line only. A soul never gives one warlock two popups: a poster whose own bounty was
  claimed sees only "YOUR BOUNTY CLAIMED". If their own bounty's claim arrives after a
  "MOST WANTED CLAIMED" popup for the same soul, "YOUR BOUNTY CLAIMED" replaces it, with
  no second sound. The bounty leaves the Wanted list and becomes a trophy with who took
  the soul and when: under **My claims** for its poster and for the warlock who claimed
  it, and on the leaderboard's **Bounties** view for everyone. The 100 newest trophies are kept; when older ones go, other people's go
  before the ones you claimed. The same name can be posted again as a new bounty.
- **Wanted, left side:** the header WANTED with "N players" ("1 player"), then one row
  per listed player, however many warlocks listed them: Most Wanted players first (more
  warlocks killed, then more kills), then the rest by their newest bounty, newest first.
  The name is in class colour when any of its bounties carries the class (one posted
  from a target, a suggestion or a known player does, for everyone who sees it) or your
  own dex knows it. On the right: "Most Wanted", else "yours" when one of the bounties
  is yours, else the one poster, else "N warlocks". No trophies here. With no open
  bounty: "No names in the Black Book yet. Someone out there has it coming." Under a
  thin rule at the bottom, the two limit lines (see Limits).
- **Selecting.** Click a name to show only that player on the right; click it again, or
  **« Back** at the top left of the right side, to go back to posting. A name whose
  last open bounty is claimed or withdrawn is no longer selected.
- **Wanted, right side, nothing selected:** ADD A BOUNTY: the name box with **Post**
  beside it, the **Reason (optional)** box under it, and "Whoever takes their soul with
  a Soul Shard claims the bounty."; a rule, then SUGGESTIONS ("click twice to post")
  and the suggestions ("Nobody has killed you lately. As if mortals could." when there
  are none; the list scrolls). At the bottom: "Everyone's claims are ranked on
  Leaderboard › Bounties."
- **Wanted, right side, a player selected:** **« Back** with "open" or "Most Wanted" at
  the right; the name, large, in class colour; "Level 58 Undead Rogue · <Guild>" from
  what is known (the newest bounty that has each part, then your own dex), left out
  when nothing is; for a Most Wanted player "Killed 3 warlocks, 7 times in all"
  (warlocks it killed, kills in all); a rule, WANTED BY, then one line per warlock who
  listed it, newest first: "You · <date>" or "<name> · <date>", with "killed you ×3"
  on your own line or "killed ×2" on another's when that bounty counts kills, and that
  warlock's reason under it; a rule, "In your dex ×3", or "not yet". At the bottom,
  **Edit reason** and **Withdraw** when you have an open bounty on that name. No
  posting boxes and no suggestions here.
- **My claims, left side:** BOUNTIES YOU POSTED ("N claimed"): your bounties that were
  claimed, newest claim first, each the name (class colour when known) with who claimed
  it ("you" when you claimed your own); a small gap, then BOUNTIES YOU CLAIMED (N):
  souls you took for someone else's bounty, each the name with "for <poster>". A header
  whose list is empty still shows ("0 claimed", "0"); with both empty, one line instead:
  "None of your bounties has been claimed yet, and you have claimed none." The two limit
  lines at the bottom as on Wanted. A long name on the right ends in "…".
- **My claims, right side:** "Pick one to see its story." until you click a row, then
  that soul's story; a second click on the row goes back. At the bottom: "Everyone's
  claims are ranked on Leaderboard › Bounties."
- **The story of a claim** (My claims, and a soul on the leaderboard's Bounties view): one
  soul taken by one warlock at one time, with every bounty it claimed. The name, large,
  in class colour, with "claimed"; the "Level … · <Guild>" line as above; a rule, CLAIMED
  BY with the warlock ("You" for yourself) and the date; a rule, WAS WANTED BY with one
  line per warlock whose bounty it claimed, as under WANTED BY; a rule, "In your dex".
- **Chat lines** (your own chat frame, one per event):
  - "Bounty posted: the soul of <name>." and "Bounty withdrawn: <name> walks free." and
    "Bounty reason changed: <name>." for your own, and "Black Book: <name> killed you.
    Added." when a killer is added by itself (a kill counted on a bounty already open
    prints nothing).
  - "<Poster> wants the soul of <name>. It's in the Black Book." when a friend posts a
    bounty you had not seen that is under 10 minutes old (several at once: "<Poster>
    added N names to the Black Book."). Older bounties arriving at login print nothing,
    nor do a friend's automatic bounties.
  - "Bounty claimed: you took the soul of <name>, wanted by <poster>." when you claim
    one ("wanted by A and B", "wanted by N warlocks", or "your own bounty").
  - "Bounty claimed: <claimer> took the soul of <name>." when a friend does, and
    "..., as you asked." when the bounty was yours. Once per bounty; a claim you only
    learn of later is announced if you knew the bounty as open, or the claim is under
    10 minutes old. Several such claims arriving in one friend's book print one line:
    "N of <Poster>'s bounties were claimed."
  - The switch **Black Book messages in chat** (on by default) silences the lines about
    what friends posted and claimed. Your own post, withdrawal, claim and automatic
    bounty always print.
- **Who sees what.** Only warlocks send and are listed. Your guild and group see a
  bounty, a new reason or a withdrawal the moment you make it; a claim goes out at once
  too. A friend who was offline catches up soon after you are both online: their copy
  notices it is behind and asks yours for the whole book once. The asking starts a few
  seconds after a guildmate logs in from more than about 6 minutes away, up to 5 minutes
  after a shorter absence, and about a minute for a friend who added you from outside
  your guild and group. A short book then arrives in a few seconds; a full one takes a
  minute or more. During a boss fight (chat locked) nothing is sent; your changes go out
  together when the fight ends. Open bounties of someone who is no longer on your
  Friends list are dropped within a minute; trophies stay.
- Friends on an older SoulDex see nothing of the Black Book and are not disturbed by it.
  A copy from before bounties were sent one change at a time no longer receives
  bounties from updated copies: what it shows stays as it last saw it until it updates.

## Points

| Soul | First claim | Claiming it again |
|------|-------------|-------------------|
| Normal mob | 1 | mastery stars |
| Elite | 5 | mastery stars (x5 points) |
| Rare, rare elite | 10 | +10 on a new day; mastery stars (x5 points) |
| Dungeon boss | 15 | +10 on a new day; mastery stars (x5 points) |
| Boss (world boss, or raid boss in the data) | 25 | 25 every claim (lockouts limit it); mastery stars (x5 points) |
| Player | 10 | +3 on a new day, per player; mastery stars (x5 points) |

- Raid trash scores by its classification. A boss claimed in a TBD raid scores by its
  classification until the raid is listed.
- **Mastery:** claims of the same soul (a mob's zones together) earn stars at 5, 10,
  25, 50, 100, 150 and 200 claims, then one every 100 with no end. The first seven pay
  2, 3, 8, 12, 25, 25 and 25 points; each later star 50. Every soul earns stars. A
  normal mob's pay as listed; elites, rares, dungeon bosses, raid and world bosses and
  players earn five times as much (their first star pays 10). A boss's stars come on
  top of its 25 a claim. A player's stars count every claim, whatever the day. A
  star-earning claim shows the popup ("MASTERY: N STARS") and prints "Mastery: <name>
  reached N stars (+N pts)."
- **Dungeon boss:** a soul is a dungeon boss when its name is exactly a boss of the
  dungeon its claims are saved under (case and spacing do not matter). The same name
  claimed in the open world is an ordinary soul. Its first claim pays 15 and shows
  "DUNGEON BOSS SOUL CLAIMED"; a repeat claim stays silent unless it earns a star. A
  dungeon boss never scores less than 15, even if it was first claimed with no
  classification. The boss list covers the 19 vanilla dungeons: every creature of a
  multi-creature fight (The Seven, the Ring of Law, Sergeant Bly's crew) and bosses
  summoned inside the dungeon (Tier 0.5 summons, Lord Hel'nurath) count; rare spawns,
  friendly NPCs and holiday bosses do not. Names match in English only. A listed boss
  the game marks as a world boss (a skull, such as General Drakkisath in Upper
  Blackrock Spire) still scores as a dungeon boss, so a dungeon that can be reset
  can't pay 25 on every kill.
- When rules overlap, the higher worth wins; a soul's worth never goes down. The one
  exception is a listed dungeon boss with a skull: it scores 15 and +10 on a new day,
  even if it was claimed for 25 a time before.
- "A day" is a UTC calendar day compared with the soul's previous claim; a second claim
  the same day (or with a clock that went backwards) pays nothing. Rares and dungeon
  bosses pay +10 on a new day, players +3.
- Stars and boss repeats are worked out from saved claim counts, so old claims count.
- A friend's dex is scored at face value as they sent it.
- **Rescore line:** the first login after the scoring changed, if the dex holds claims,
  prints once "Points reworked: raid bosses, world bosses and players now earn mastery
  stars. Your hunt is now worth N pts (<rank>)." A new, empty dex does not see it. The greeting
  setting does not hide it.

## Ranks

The score earns one of eight ranks (names and thresholds in
[look-and-feel.md](look-and-feel.md)). Nothing is saved: the rank comes from the score.
Shown on the title bar, the Me crest, a friend's Friends pane and the login line. A claim
that crosses a threshold prints "Rank up: you are now <rank> (rank N of 8).", shows the
rank-up popup, and from Reaper (rank 5, 2,500 points) on is announced to the guild.

## Popups and sounds

- A **first** claim (mob, player or raid entry) shows the new-soul popup: the claim
  title, the name, "<zone> · Soul #N" (how many different souls the dex holds after
  this claim; left out when a new raid slot adds no new name), and the points. A short
  sound plays. A dungeon boss's first claim is titled "DUNGEON BOSS SOUL CLAIMED". The
  legendary sound plays for a new soul worth 25 or more (a raid or world boss); a star
  uses the usual sound however much it pays. A repeat claim, in a new place too, is
  silent unless it earns a star; it can still pay +10 on a new day.
- A mastery star shows "MASTERY: N STARS" instead, for every kind of soul, a boss and a
  player included. The trophy
  card's star row holds twelve stars; more show as "+N".
- A soul named after a delay gets its popup when the name arrives.
- A rank-up shows a second popup under the first. It appears at once, whatever the
  first popup is doing.
- The popup and the sound each have a switch; the first claim of a session never
  hitches.
- **A claimed bounty** (see "Black Book") has a popup of its own, in blood red in every
  theme, in the new-soul popup's place on screen:
  - **You took the soul:** "BOUNTY CLAIMED", the player's name in their class colour,
    and "Posted by <name>" ("Your own bounty" for a bounty you posted yourself, "N
    bounties" when the one soul settled several). It always arrives with the bounty
    arrival: lights fly into your rank emblem, a thorned seal is stamped over it, two
    rings burst from it and the bar washes red as it unrolls, and embers fall through
    the bar while it holds. The arrival is the same at every rank and plays whatever
    Arrival is set to, Plain included. It holds 5.5 seconds instead of 4. A horn plays.
  - **In place of the new-soul popup.** When the claiming shard is also a first claim or
    earns a mastery star, the bounty popup is the only popup for that claim: it shows
    the claim's points on the right and adds " · Soul #N" or " · N stars" to its line.
    The mastery chat line still prints. A claim that earns no points (a repeat) shows no
    points. A rank-up still shows its own popup under it, with its fanfare as well as
    the horn.
  - **Your bounty, someone else's shard:** "YOUR BOUNTY CLAIMED", the player's name (in
    class colour when it is known) and "Claimed by <name>", with a lighter arrival (a
    few lights, the seal, one ring, a short wash) and the game's quest-complete sound.
    It holds 4 seconds. It comes when you hear of the claim, which is at your next login
    if you were offline.
  - **Most Wanted, someone else's shard:** "MOST WANTED CLAIMED", the player's name
    (in class colour when it is known) and "Claimed by <name>", with the same arrival as
    the claimer's, the poster's quest-complete sound and no points. It comes once per
    player, however many warlocks had listed them, and not at all for a warlock who
    already got a bounty popup for that soul in the last 10 seconds, nor for a claim
    more than 10 minutes old (heard at login, say). If a Most Wanted
    popup was just shown and your own bounty on that player is then reported claimed,
    "YOUR BOUNTY CLAIMED" still shows, without a second sound.
  - **Any other bounty, someone else's shard:** no popup and no sound; the chat line
    says it.
  - A soul named after a delay gets its bounty popup when the name arrives, like its
    new-soul popup.
  - A bounty popup is never cut short by a new-soul popup: a soul claimed while one is up
    waits and shows when the bounty popup has gone (of several, the last). A second
    bounty popup, or a sample, replaces it at once.
  - They follow the **New-soul popup** and **New-soul sound** switches; the **Black Book
    messages in chat** switch does not silence it. Drifting motes show on it when
    switched on. If the game client cannot draw the arrival, the popup is plain, still
    red and with the same words.
- A character that saved Plain before Capture became the default is moved once to
  Capture with Drifting motes on, in silence; any other saved arrival and its motes
  choice stay. After that, choosing Plain or turning motes off stays chosen.
- **Arrival** (options, Look tab) is how the new-soul popup comes on screen. It has six
  choices, and each ends with the popup as a plain one looks:
  - **Plain** slides in.
  - **Capture**, the default: the soul's lights fly into the rank emblem, the emblem
    flares, and the bar unrolls from it.
  - **Cast and reel**: the emblem's square tile fades in and the bar unrolls from it
    behind a bright edge that sheds embers. At the far end the edge sparks, and the soul
    is pulled back across the open bar into the emblem, which flares.
  - **Trace and pull**: the tile fades in, two lights run along the bar's top and bottom
    borders, and the bar fills in behind them. Where they meet there is a spark, and the
    soul formed there is pulled back into the emblem, which flares.
  - **Vortex**: the emblem appears with a ring of arcs turning around it, lights curve
    in and hook into the emblem, the emblem flares (from rank 4) and the bar unrolls from
    behind it. The ring keeps turning around the emblem until the popup fades.
  - **Circle and dive**: the emblem appears, skull-headed souls fly in from the right
    and circle it in a ring (three at the low ranks, six at the top rank), the ring
    tightens and spins faster, the souls dive into the emblem together, the emblem
    flares and the bar unrolls from behind it.
- The 4-second hold starts once the bar is fully open (Capture, Vortex and Circle and dive) or once the
  soul has landed in the emblem (Cast and reel and Trace and pull), so the name is
  readable for as long as on a plain popup. A top-rank arrival keeps the popup up longer
  in total, by about 1.2 seconds for Capture and about 2 seconds for Circle and dive,
  the longest of them.
- **Drifting motes** (options, Look tab, on by default) are small lights that rise
  slowly under the text while the popup is up, with any arrival, Plain included.
- Every arrival and the motes grow with the player's rank after the claim: barely there
  at Initiate (rank 1), full strength at Lord of Souls (rank 8). Effects are drawn in the soul's own colour
  (the theme's title colour for an ordinary mob, the accent for a mastery star), with
  white cores; Circle and dive's skulls are white, with their glow and trail in the
  soul's colour. From rank 5 Cast and reel, Trace and pull and Circle and dive add a
  ring that expands from the emblem as the soul lands; from rank 7 Cast and reel washes
  the bar briefly in the soul's colour and Trace and pull and Circle and dive glow the
  bar's inside edge once.
- An arrival plays only when no popup is on screen. A soul claimed while one is up
  replaces it at once, with no arrival, and its hold starts again. The sample popup (the
  Look tab's controls, Test popup and `/souldex test`) always plays the chosen arrival,
  even over a popup already on screen. If the game client cannot draw an arrival, the
  popup is plain; a client that cannot rotate textures shows Vortex and Circle and dive plain and
  plays the other arrivals. Sounds are the same for every arrival.
- Arrival and Drifting motes apply to the new-soul popup only, mastery stars included;
  they can be changed while the New-soul popup switch is off and take effect when it is
  on.

## Tooltips

- **Shard:** a named shard's title reads "Soul of <name>" in its rarity or class colour,
  with "<zone> · <date>" added at the bottom. An Unknown soul's reads a grey "Unknown
  soul"; one waiting for its name, "Unknown soul" with "<zone> · name pending". Shards
  from before SoulDex keep the plain tooltip. The name follows the shard through bags,
  the bank and relogs. A shard seen in the bank keeps its name for as long as it stays
  there; of the other shards out of the bags (used, mailed, traded), only the 400 most
  recently seen keep it, for 30 days.
  No switch.
- **Unit:** hovering a player with an open bounty adds "Black Book: bounty posted by
  <name>" in orange ("by you" for your own; "+N" when N more warlocks want the same
  soul), or "Black Book: Most Wanted" for a Most Wanted player, under the same switch as
  the line below.
- **Unit:** hovering a creature or player you have claimed adds "Soul collected" (or
  "Soul collected ×N") at the bottom, in lavender. A creature counts its own kind only
  (an elite Defias Pillager is not collected by a normal one), unless its kind can't be
  read, then every kind of the name. One never claimed adds nothing. Inside
  a dungeon or raid the game hides which creature a tooltip is for, so creatures there
  get no line; players and pets still do. Only your own dex counts. Switch: "Soul collected" on tooltips (on by default).

## Guild announcements

On by default, only in a guild, for: unique-mob and mastery milestones from 100,
unique-player milestones from 25, Dungeon Master, raids completed, Raid Reaper, and ranks
from Reaper up. Each is one line: the tag, the milestone's name, what was done, then a
short line in the warlock's voice about that kind of news.

| News | Line |
|------|------|
| Unique mobs | "[SoulDex] A Hundred Voices: 100 different souls claimed. <tail>" |
| Unique players | "[SoulDex] Menace: 25 player souls claimed. <tail>" |
| Mastery | "[SoulDex] Constellation: 100 mastery stars earned. <tail>" |
| Dungeon Master | "[SoulDex] Dungeon Master: every boss in every dungeon claimed. <tail>" |
| A raid | "[SoulDex] Molten Core Drained: every soul inside claimed. <tail>" |
| Raid Reaper | "[SoulDex] Raid Reaper: every raid drained. <tail>" |
| Rank | "[SoulDex] Rank 5 of 8: Reaper. <tail>" |

During a boss
encounter or chat lockdown they wait and go out once it ends (for up to an hour, at most
10 held, kept over a reload). New raid bosses and small milestones are never announced.

## Diagnostic log

An optional record of what SoulDex saw and decided, for working out an Unknown or wrong
soul, or a guild member who never shows on Friends. Off in betas and releases, on in
alpha and test builds; the player's choice overrides. It shows nothing in chat and is
saved with the character (`SoulDexLog`). Commands below; details in
[technical.md](technical.md).

## Settings and commands

| Command | Does |
|---------|------|
| `/souldex`, `/dex` | Open or close the window (`/dex` works for every command below) |
| `/souldex options` | The options panel (also the gear in the window) |
| `/souldex find <text>` | Up to 8 matching souls in chat: "Hogger ×12 · Elwynn Forest" (a player's class, a raid creature's raid), then "...and N more." |
| `/souldex add <name>`, `remove <name>` | Manage the Friends list |
| `/souldex bounty <name>` | Post a bounty on that player in the Black Book |
| `/souldex bounty` | Open the window on the Black Book |
| `/souldex scale <60-160>` | Window size in percent (to any 5%) |
| `/souldex reset` | Window back to the middle at 100%, column split restored |
| `/souldex test` | A sample popup ("ELITE SOUL CLAIMED", Hogger), with the sound when on; nothing recorded |
| `/souldex test <1-8>` | The sample as a warlock of that rank would see it (that rank's emblem, arrival and motes), with the sound when on; nothing recorded. A number outside 1 to 8 prints the command list |
| `/souldex test bounty` | A sample bounty popup as the claimer sees it ("BOUNTY CLAIMED", Stabby, "Posted by Morwen · Soul #N", "+10"), with the horn when the sound is on; nothing recorded or sent |
| `/souldex version` | The running version |
| `/souldex log [on, off, clear, mark <note>]` | The diagnostic log: status, switch, empty, add a note |
| `/souldex help` (or anything else) | The command list |

- A **key binding** "Open or close SoulDex" (Keybindings > AddOns > SoulDex), unbound by
  default.
- The **addon list by the minimap** has a SoulDex entry; the **minimap button** (drag it
  round the edge, saved) does the same: click to open or close, right-click for options,
  a tooltip with the version, rank and score. Broker bars and minimap-button bags pick it
  up.
- After each login or `/reload`: "SoulDex v<version> loaded. <Rank>, <score> pts. Type
  /souldex or /dex to open." (switch below).
- When a guild member, group member or added friend runs a newer version, one line per
  session: "A newer SoulDex is out: v1.5.0. You have v1.4.0." Release players aren't told
  about betas; an unbuilt "dev" copy neither tells nor is told.

The options are a small panel with two tabs, Game and Look, and also a page of the
game's Settings (Options > AddOns > SoulDex). Both show the same controls and follow each
other. The panel opens on Game, stays 200 px wide and does not change size between tabs.
The Settings page has no tabs: it shows one column under two headings, GAME and LOOK.

- **Game** tab, top to bottom: the switches New-soul popup, New-soul sound, Guild
  announcements, Login message in chat, "Soul collected" on tooltips (it also covers
  the tooltip's Black Book line), Black Book messages in chat, Add players who kill me
  to the Black Book, Black Book alert when a listed player is near, Minimap button,
  "I don't use mouseover macros" (off by default; its (i) explains it and warns, in
  orange, to leave it off with mouseover or focus macros) and Diagnostic log, then
  **Reset window**.
- **Look** tab, top to bottom:
  - **Theme** `<  Soul Shard  >`: Soul Shard, Fel, Shadow, Ember, Neon Mall, applied at once with a
    silent sample popup.
  - **POPUP**: **Arrival** `<  Capture  >`, with arrows like Theme's that step Plain,
    Capture, Cast and reel, Trace and pull, Vortex, Circle and dive and round again (each step plays a
    silent sample popup), and the **Drifting motes** switch (a click plays a silent
    sample). While the character is rank 1, a muted line under them reads
    "Grows with your rank."; its (i) says "/souldex test 8 shows the top rank."
  - **SIZE**: Window and Popup, each `-  100%  +` in 10% steps from 60% to 160%, applied
    at once (a Popup step shows a silent sample). "Reset" appears while either isn't
    100%.
  - **Test popup** and **Test bounty**, side by side: a sample new-soul popup at the
    character's own rank, and a sample bounty popup, each with its sound when on.

All settings are saved per character.

## Known limitations

- A boss that dies during its encounter is named only if you keep it targeted until the
  fight ends; otherwise it is an Unknown soul.
- Casts through other macro targets (`@targettarget`, `@party1target`, unit-frame
  click-casting) on a hidden name can be misnamed (accepted by the user).
- A whisper reply that arrives as a secret value, or a chat addon that reads whispers
  itself (WIM, Prat, ElvUI), may show an `SDX1:` line in chat.
- Hidden names are asked for at most twice in any 10 seconds. A third hidden-name mob
  drained inside that time is named only if it is still your target when the 10
  seconds are up; otherwise it is an Unknown soul.
- Changing target between pressing Drain Soul or Shadowburn and the cast landing, on a
  hidden name, makes the soul Unknown.
- A Shadowburn and a Drain Soul on two different mobs within the Shadowburn's 8 s, or a
  new Drain Soul within 3 s of one ending on another target, can leave the next shard
  unnamed.
- A shard refunded by a demon despawning during a Drain Soul (or 3 s after) would take
  the drain target's name, and the real shard then stays unnamed.
- Shards gained with the bank, mailbox, trade or vendor open, an item on the cursor, or
  an unreadable bag slot are never named.
- A whisper-named player whose player flag was unreadable is filed as a mob; a player
  claimed once with and once without a readable realm is two entries. Neither has been
  seen.
- Creature type and family are missing for souls only ever claimed in instances.
- A raid creature the list lacks, or any raid creature on a non-English client, named
  in an instance, goes under Mobs > Raids (Forever's TBD raids excepted: they are known by
  instance ID and keep every soul by name).
- A saved friend's dex counts as up to date while their score numbers are unchanged;
  a repeat claim between star steps, or a known mob in a new zone, doesn't change them,
  so the copy can be slightly behind until their score moves.
- Added friends who are offline are asked every 60 s with no back-off (the game's "not
  playing" lines are hidden). Newcomer replies can be sent needlessly near the 6-minute
  mark.
- A non-warlock on an old SoulDex, added by name but outside your guild and group, can't
  be told apart and stays listed until removed. Clean up trusts the cached guild roster.
- Anyone can whisper a request for your dex and get it, including the players you have
  claimed (one at a time, 10 s apart; no chat line on your side).
- Hiding the UI (Alt-Z) resets browsing to your own dex.
- Black Book: a claim is announced by the claimer's own copy of SoulDex and passed on by
  friends, so it is trusted as sent; of two claims on one bounty the earlier time wins.
  Names carry no realm, so a bounty on "Stabby" is claimed by a soul of any Stabby. A
  warlock whose clock is minutes ahead posts bounties that can't be claimed until
  everyone else's clock passes the posting time (the game's server time is used where
  the client gives it). A bounty withdrawn while a friend was offline stays on their
  board until they next hear the poster's book. Trophies are not removed when the
  poster or the claimer leaves your Friends list.
- Fights count only enemies you target; a win means they died during the fight, not that
  you landed the killing blow (Killing blows counts those). Two players with the same
  name on different realms share honor-kill credit.
- A killer is named only when the game's own death recap names a player, and only one
  SoulDex has read this session or reads within ten minutes: a rogue who kills you from
  stealth and is never seen is not counted. Deaths to damage over time, falls and
  creatures name nobody. Feigned deaths are not deaths.
- In dungeons, raids and battlegrounds the game hides identity: a player's rank, title,
  guild rank, sex and faction are not read, no killing blow is counted and no killer is
  named there.
- Killing blows and deaths count only players read since the last login or `/reload`.
- Whether the game shows another player's honour rank to addons at all has not been
  seen in game; until it does, the Rank line comes only from honorable-kill lines.
- Suggestions from Spy, Naughty or Nice and Kill on Sight depend on how those addons
  save their lists today; if one changes its saved data, its names simply stop
  appearing. A list changed during play shows up within 30 seconds.
- Shadowburn claims have not been seen in game.
- WoW: Forever beta bug: saved variables can fail to load after a reload; relog before
  reporting an empty dex.
