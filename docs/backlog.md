# SoulDex: open problems and ideas

Nothing here is built. Each item says what it would solve and what must be true first.
When one is picked up, design it (a spec under `docs/superpowers/specs/` is fine while it
is in progress), build it, describe the result in [product.md](product.md) and
[technical.md](technical.md), and remove it from here.

## Fill in Forever's raids

The Barrow Deeps and Hyjal Summit open on 2026-12-09 with no published rosters. Their
instance IDs and boss counts are in (see technical.md, Raid data). Still needed: each
creature's name and NPC ID, which the client's tables don't hold (checks in
[in-game-checks.md](in-game-checks.md#raid-data); Questie once it covers these raids).
Then give the entries in `src/ForeverData.lua` their `mobs` and drop `tbd`; souls already kept by name move to their slots
on the next login. Forever's 5-player dungeons could get a
Dungeons list the same way.

## Raids by size, and headers that collapse

The Raids tab lists every raid in one run, and the list grows as Forever adds raids.
The Mobs tab's zone list is already long enough to scroll.

- Raids tab: group raids under 10-player, 20-player and 40-player headers, styled like
  the Mobs tab's continent headers. Upper Blackrock Spire joins as a 10-player raid,
  with its own progress bar and "Drained" milestone. Its bosses, skulls included, keep
  scoring as dungeon bosses (15, then +10 on a new day). First
  check whether Forever gives it a lockout. LBRS and UBRS share instance 229, so Upper
  Spire creatures have to be told apart by name.
- Mobs and Raids tabs: a click on a header opens or closes its group, like the Milestones
  tab's "N earned" row.
- "Upper Blackrock Spire" doesn't fit the list's width; it needs a shorter label.

## Naming souls in instances

What the game hides and why is in [technical.md](technical.md#client-restrictions).
What still fails:

1. A boss you stopped targeting before its encounter ended (chat is locked during the
   fight, and `%t` names whatever is targeted when the lock lifts).
2. A raid creature the list doesn't have, or any raid creature on a non-English client
   (the lists are English): filed under Mobs > Raids.
3. Creature type and family for souls only ever claimed in instances.
4. Mouseover, focus and click-cast casts on a hidden name.

The rule stands for every lead: two clues that disagree, or one clue that could mean two
creatures, give an Unknown soul.

| # | Lead | Would solve | What must be true |
|---|------|-------------|-------------------|
| B | `BOSS_KILL` / `ENCOUNTER_END` carry `encounterID` and `encounterName`, readable in instances (probed). A shard from a capture on a boss-classified target during that encounter takes the name the boss table (I) gives it. | 1 | Only encounters with exactly one boss; needs table I. |
| C | `CHAT_MSG_COMBAT_XP_GAIN` ("<name> dies, you gain N experience") names what died, readable in instances and encounters (probed). | 1, 4 (levelling only) | No use at level cap; two kills in one moment can't be told apart. |
| D | `C_Secrets.ShouldUnitIdentityBeSecret(unit)` answers readably (probed). | A cleaner guard, nothing new named | Would replace reading the name to find out. |
| E | The target's tooltip or nameplate text. | 1, 3 | Closed: secret in instances (probed in Maraudon, below). |
| F | Boss yells and emotes carry the speaker's name. | 1, weakly | Says who spoke, not who died; could only confirm B. |
| G | Localised raid lists (Questie ships localised names). | 2 | A data job, no probe. |
| H | `UnitIsUnit("target", "boss1")` says the target is the encounter's boss without a name; with B and one boss unit present, that names it without keeping it targeted. | 1 | Boss units exist in this client's instances and the comparison is readable mid-encounter. |
| I | A small boss table: per instance, each encounter's ID and name, the boss it stands for, and its subzone. Encounters such as "The Four Horsemen" are marked "no single boss", never named. | 1, and a Dungeons list | Filled from logged encounters, never from memory: a wrong row is a wrong name. |
| J | The game's own damage meter (`C_DamageMeter`, what Details reads on this client). Its "enemy damage taken" view lists each enemy of a fight (name, creature ID) and who hit it with which spell; the player's "damage done" view lists each spell and whom it hit. Secret during combat, read after it. | 1, 3, 4 | Unprobed: the enemy's name or creature ID must be readable after combat inside an instance. Names a fight's drained creatures, not the shard's: two different creatures drained in one fight name nothing. The claim would be named late, when combat ends. |

**Probing J.** `/sdprobe meter` reads both views now; the probe also reads them when
combat ends and 1, 3 and 6 s later (`meter(regen+N)` lines). Drain one creature to death
in the open world, then trash and a boss in a dungeon, `/reload`, and read the log. A
`SOULSPELL` line is Drain Soul or Shadowburn. What decides J: on the `enemyTaken source`
lines, are `name` and `sourceCreatureID` readable in the instance, at which delay, and
does a `SOULSPELL` line under that enemy name the player? On the `myDamage` lines, does
the `SOULSPELL` line carry the enemy's name?

Order: probe a dungeon boss (decides B, C, H together), build table I from what the log
records, then B and H.

**Probe results, build 1.60.1 (70938)**

- Scarlet Monastery, 2026-11-15: `UnitName` / `UnitGUID` secret in the instance;
  `UnitLevel`, `UnitIsPlayer`, `UnitClassification`, `UnitIsUnit`, `UnitExists`,
  `UnitIsAFK` / `DND`, `InChatMessagingLockdown`, `InCombatLockdown`,
  `IsEncounterInProgress`, `GetInstanceInfo` readable in and out of combat;
  `UnitCreatureType` / `Family` secret. `GetUnitName("player", true)` gives "Forgot
  Shards". A `%t` self-whisper was sent and came back readable (text, line ID, sender
  GUID). During Arcanist Doan's encounter chat was locked, AFK and DND went secret, and
  a send raised `ADDON_ACTION_BLOCKED` with the red error (`pcall` did not fail).
- City of Dalaran, 2026-11-17: a `%t` whisper sent at `ENCOUNTER_END` came back with the
  dead boss's name (at +1 s and +3 s the target was gone); encounter names readable;
  `CHAT_MSG_COMBAT_XP_GAIN` readable mid-encounter; `C_Secrets.ShouldUnitIdentityBeSecret`
  readable (`true` on instance mobs); `UnitCreatureID` raises "RequiresUnitIdentityAccess";
  `%t` puts the raid marker in front of a marked target's name.
- Maraudon, 2026-12-07 (hover probe, 79 creature tooltips in and out of combat): the
  tooltip's data GUID, every line's text, `GameTooltip:GetUnit()`, the first line as
  shown, the nameplate's name text, and `UnitName` / `UnitGUID` / `UnitCreatureType` of
  `mouseover` were secret every time. Readable: `UnitLevel`, `UnitClassification`,
  `UnitIsDead`, `UnitIsPlayer`, `UnitIsUnit("mouseover", "target")`. Players' and pets'
  tooltips were fully readable there. So "Soul collected" cannot be shown on a creature
  inside an instance.

The probe addon is `scripts/probe/SoulDexProbe` (install by hand into AddOns, `/sdprobe`,
log in `SoulDexProbeLog`). Never shipped.

## Developer tools

- **Probe install script:** copy `scripts/probe/SoulDexProbe` into AddOns the way
  `scripts/build.sh` finds the folder, with `--remove`.
- **Probe log reader:** a `luajit` script that loads the probe's saved variables in a
  sandbox and prints sessions readably, or a readable/secret matrix per situation.
- **Secrecy fixtures:** the probe records which reads are secret per situation (open
  world, dungeon, pull, encounter); a generator writes `spec/fixtures/secrecy.lua`; a
  spec helper builds the `issecretvalue` stubs from it, so tests can't drift from the
  real client. Today each spec writes its own stubs.

## Performance

A review on 2026-12-22 measured the claim path (now fixed: technical.md, Totals kept
between claims) and found these, biggest first. Measure with `/souldex log perf` and the
diagnostic log before and after.

- **Friend polling:** `Net.dueQueries` asks every added friend every 60 s, offline ones
  included, because `seen` only moves on a summary. Each answer sends a summary and a
  Black Book hash, and each hash makes the receiver sort and hash the whole book. Skip
  friends heard on the guild channel or in the group, back off friends who don't
  answer, and cache our own summary and hash until they change. The wire stays the same.
- **Roster events:** every `GUILD_ROSTER_UPDATE` and `GROUP_ROSTER_UPDATE` walks the
  whole guild in `rosterClasses`, a table and a `normalise` per member. Rebuild once a
  second or two after the last event; read the class with `select`; a group change
  rescans the group only. A message that arrives in that gap must wait for the class,
  not be dropped.
- **Group announces:** a group change while grouped announces to the whole guild (30 s
  gap), and a newcomer makes every warlock announce to the guild. Send group announces
  to the group only, when its members changed.
- **Every player seen:** `BookNet.near` cleans the name and scans the whole book on each
  nameplate and mouseover; `Foes.seen` scans its 500 rows to drop the oldest. An
  open-bounty set by target and a two-generation seen list make both one lookup. First
  check what reads `Foes.seen` before skipping friendly players.
- **Unit tooltips:** the log key and fields are built before the log is checked;
  `mobCaught` walks every raid soul for a mob not caught (and every mob when the kind
  is unreadable); the bounty line scans the book.
- **Search box:** each keystroke redraws the window, and the result sort makes two new
  strings per comparison. Lower the names once before sorting; redraw after a short
  pause.
- **List rows:** one frame per item, so "All zones" builds every mob's row. Virtual
  rows (a fixed pool, rebound on scroll) for the two main lists; only for big dexes.
- **Smaller:** a closure per event in `FightWatch` and `Capture`'s event frames
  (`UNIT_HEALTH` too, which could be registered only during a fight); the 15,000-line
  log (several MB of saved variables in alpha builds); map coordinates saved at full
  precision; the split handle resizing every row per frame; the popup re-hiding
  finished textures every frame; friends' saved dexes never capped; the named list held
  twice.
- **Bag scan after every spell:** `Capture` scans the bags after each of the player's
  spell events, about once per global cooldown in combat. It could scan only for Drain
  Soul, Shadowburn or a live capture, if `BAG_UPDATE_DELAYED` always covers the rest;
  find out with a log session first.
- **Other classes:** Capture, FightWatch and the tooltip hooks run on every class. What
  SoulDex should do for a non-warlock is a product question (product.md says nothing
  but Friends' "Warlocks only").

## Smaller follow-ups

- **Dex fingerprint:** a message saying which dex version a friend has, so a saved copy
  can tell it is behind even when their score didn't move. Older versions would ignore
  it.
- **Net structure:** about 300 lines of `Net.lua` are pure (channels, accepts, transfer
  maths, leaderboard rows); they could move into `Comm`, `Friends` and `UIFormat`. `Net`
  and `Capture` share one lock check but each listen for the unlock events themselves;
  one "unlocked" hook could serve both. The roster walks in
  `rosterClasses` and `presentNames` could be one.
- **Test-only window API:** `UI.isBrowsing`, `UI.search`, `UI.meView` and
  `UI.openDetail` are called only by `spec/UI_spec.lua`.

## Popup arrivals: tidy-ups

Small items from reviews. None affects the default popup.

- **Toast clock after a drawing error:** when an arrival fails part-way, the effects stop
  and the bar opens, but the clock is not reset, so the band of light can show part-way
  or the popup can fade early. Error path only.
- **Ghost emblem texture:** `Toast.launch` sets the ghost emblem's texture; it belongs in
  `ToastDraw.start`.
- **Layer order:** embers and motes sit on texture sublevels above the emblem icon;
  settle after an in-game check.
- **Rank parsing:** `ToastFx.rank` accepts hex and exponent text.
- **Light pattern:** `drawTracers` repeats the light-and-head pattern of `drawLights`;
  one helper could serve both.
- **Art test:** it does not assert that the ring is closed or the arc symmetric.
- **Tracer path:** Trace and pull's tracers do not draw the short vertical run to the
  meeting point; the spark stands for it.
- **Options:** the `track` / `untracked` per-control show and hide exists only because
  the test stub does not hide a hidden frame's children. Make the stub do that and remove
  the mechanism. `fillLook` is long, and the Theme rule is drawn inline.
- **Options layout:** the hint row keeps its 26 px above rank 1, leaving a gap over SIZE;
  the tab strip ends where the first row starts; the game Settings page is about 518 px
  tall with no scroll frame.
- **Tests:** no assertion on light, edge or mote anchor coordinates; none for `sync()`
  updating the Arrival name, the Settings page headings, or the popup switch being off.
- **`ToastFx` small things:** `alphaAt` is not clamped for a negative `t` (never passed);
  a plan's `done` is set in two places (the shared builder and the soul arrivals'); the
  bend of a Vortex light depends on the order two `random()` calls are evaluated in.
- **Docs precision:** `look-and-feel.md` names the returning soul as kept inside the bar
  but not its followers; `technical.md`'s front-frame note names Capture's lights flying
  in from beyond the bar but not Vortex's; one paragraph there runs past the wrap width.
- **Ideas not built:** moving the claim sound to the emblem's flare; letting the rank-up
  popup wait for a long arrival; a rotated light for the tracers' last run.

## Player cards and killers: what is unverified

Built from this client's API lists and Blizzard's interface code, with tests, but never
run in the game. The probe (`/sdprobe pvp`, `/sdprobe recap`, and its `PLAYER_DEAD`,
`PARTY_KILL` and `CHAT_MSG_COMBAT_HONOR_GAIN` lines) answers each of these; the checks
are in [in-game-checks.md](in-game-checks.md#pvp-fights).

- `UnitHonorLevel` on an enemy player: does it answer at all, is the number 1 to 14,
  and does `PVP_RANK_<4 + level>_<0 Horde | 1 Alliance>` give the title the player
  really carries? If it answers 0 for everyone but yourself, the Rank line will only
  ever come from honorable-kill lines.
- `UnitPVPName`: does it contain the full two-part name, or the first part only? (Both
  are handled; anything else gives no title.)
- `UnitSex`, the second value of `UnitRace` and of `GetGuildInfo` on enemy players in
  the open world.
- `PARTY_KILL`: does it fire for your own killing blows on players, with readable
  GUIDs, in the open world? Does a pet's kill carry the pet's GUID (not counted)?
- `C_DeathRecap.GetRecapLink` is called with no argument. If this client wants a recap
  id passed in, the link is never read, the recap has no id, and "stale" rests on the
  killing blow's `timestamp` alone. The probe's recap line shows whether an id comes
  back.
- `C_DeathRecap`: is the link id readable, how late do the rows arrive after
  `PLAYER_DEAD`, is `timestamp` clock time (seconds since 1970) or something else, what
  does `overkill` read on the killing row and on the others, and is `sourceFlags`
  readable? SoulDex names nobody if any of these is not as expected.
- The honorable-kill line: is a two-part name written "First Last" or "First-Last"?
  `Fights.honorName` refuses a name with a space, so with "First Last" no honor kill is
  read at all (a wrong name is impossible, a win and a rank are missed). Every honor
  line in one evening of open-world kills was logged `honor kill unread`, and no win was
  recorded. The unread log line and the probe line both show the text; widen `honorName`
  only after seeing it.
- `GetPlayerInfoByGUID` could name a killer SoulDex never read. It is logged by the
  probe only; if it answers with the full name in the open world, use it in
  `FightWatch` where `Foes.seen` has no row.
- Long names in the Black Book's suggestion list: a 48-byte two-part name beside a
  22-character reason has not been seen in the 366 px window. If the name is cut, cut
  the reason shorter.
- A Me-tab record for killing blows ("Most killing blows") was left out: the PvP view
  already has ten records and the tab must not scroll. Measure in game first.
- The remembered-players list (`Foes.seen`) lives in memory only. Saving GUIDs with
  player entries would let killing blows and killers be counted across a `/reload`.

## Black Book: what is still open

The Black Book is built and has run in the game between two characters: posting and
syncing work. What only the game can settle is still open; each item has its check in
[in-game-checks.md](in-game-checks.md#black-book).

- The shared parts have not run in a full guild: the 200-row limit for automatic
  bounties (`BlackBook.MAX_AUTO`), the time a full list takes to reach someone catching
  up, and the traffic with many warlocks online are unproven.
- Not yet seen in the game: automatic entries from open-world deaths, a battleground
  death adding nobody, the first-load backfill (counts only, nobody added), Most Wanted
  with two real posters, the nearby alert on target, mouse-over and nameplate (and its
  silence in an instance and for your own faction), the Most Wanted popup for a
  bystander, a full book catching up, and whether the long option labels fit their
  places. The Black Book's layout has not been seen either: the Wanted and My claims
  buttons, the ADD A BOUNTY panel (its name box hint and the "Leaderboard › Bounties"
  line at the bottom), the player panel with its fixed **« Back** row, **Edit reason** and
  its box with **Save**, the My claims lists and the story of a claim, the limit lines,
  and the Bounties leaderboard's warlock and soul views with the **« <warlock>** button.
- The new-soul popup default (Capture with drifting motes) and the one-time move of a
  character that saved Plain have not been seen on a real saved character.
- A change held by the chat lock or refused by the game is remembered in memory only
  (`state.dirty`). After a `/reload` or logout before it went out, the next login's
  fingerprint makes every listener whisper for the book. Saving the flag in
  `db.blackBook` would send the book first instead.
- A whole book broadcast while a whispered answer to an ask is still arriving clears the
  ask (`state.askedFor`), so the late whispered book settles on the newest fingerprint
  heard and can leave that copy one change behind until the poster's next change.
  Clearing the ask only for a whispered book fixes it.
- A book answer whose send runs past its ceiling (`Net.sendCeiling`) and is asked for
  again opens no claim window when it finally lands, so an offline poster's claim can be
  refused then. Many friends asking one poster at once is what would stretch a send that
  far.
- Players remembered as killers from before this version are suggestions only, because
  their deaths carry no place. If deaths are ever saved with a place, they could be
  listed.
- The bounty popup has never been seen in the game: its look, its timing and both of
  its sounds are unverified (see the bounty checks under
  [Popups](in-game-checks.md#popups)). The sound kits (8459, the battleground-queue
  horn; 878, quest complete) are chosen from memory of the game's sound list; if either
  is silent or wrong on this client, pick another in `Capture.bountySound`.
- The bounty sounds are not preloaded, so the first one of a session may stall a frame.
  Preload them at login (as the claim chime is) once `StopSound` is known to silence a
  preload reliably.
- Several of your bounties claimed at once (catching up at login) show one poster popup
  each, at once, so only the last is seen; the chat lines cover the rest. They could be
  shown in turn, or as one popup ("N of your bounties claimed").
- A witness gets a popup only for a Most Wanted claim. A switch for it, if players ask.
- On a client that cannot draw the arrival the plain bounty popup holds 4 s, not 5.5.
- A soul popup that waited behind a bounty popup shows up to 7 s after its claim and its
  sound; if that reads as late, drop it instead or move the sound.
- Spy's account-wide list (`SpyDB.kosData[realm][faction][character][name]`) is not
  read: only the per-character `SpyPerCharDB`. Add it if a player keeps one list for
  several characters.
- The enemy-list table shapes (Spy, Naughty or Nice, Kill on Sight) come from reading
  those addons' code, not from a saved-variables file of a real install. Check one of
  each in game (see [in-game-checks.md](in-game-checks.md#black-book)).
- Claims pass between friends unsigned. If that is ever abused, take a claim only from
  the claimer or the poster.
- The README and the CurseForge page do not mention the Black Book yet, nor that it is
  shared and fills itself.
