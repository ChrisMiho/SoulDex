# SoulDex: how it is built

The internals behind [product.md](product.md): the module map, the data, how a shard is
tied to a soul, the Friends protocol, and the client's quirks the code works around.
SoulDex's code has no comments by rule (`spec/Source_spec.lua` checks): the "why" for
the code lives here. Read the section for the module before changing it, and update
this page in the same change when the "why" changes.

## Platform

- WoW: Forever, `## Interface: 16001`, Lua 5.1. Retail and other Classic clients are out
  of scope.
- One addon folder, `SoulDex`. Saved variables per character: `SoulDexDB` (the dex and
  settings) and `SoulDexLog` (the diagnostic log).
- Libraries come only through `.pkgmeta` externals, each pinned to a tag, and load from
  `embeds.xml`: LibStub, CallbackHandler-1.0 and AceComm-3.0 (Ace3 `Release-r1403`),
  LibDataBroker-1.1 (git) and LibDBIcon-1.0 (CurseForge Subversion, so a build needs
  `svn`). `Libs/` is never committed. Without AceComm (a checkout without `Libs/`)
  Friends switches itself off with one chat line; without LibDBIcon there is no minimap
  button.

## Modules

`SoulDex.toc` is the load order; every file starts with `local addonName, ns = ...` (or
`local _, ns = ...`) and shares code through `ns`, never through globals.

**Pure modules** call no WoW API and are tested with busted through `LoadAddonFile`
(`spec/helper.lua`), which runs a file the way the game does:

| Module | Holds |
|--------|-------|
| `Themes` | The five palettes, under shared slot names; theme ids, stepping, emblem folders |
| `Settings` | `db.settings` defaults and normalising, scale and column-split limits, the minimap table, slash-command parsing |
| `Version` | Parsing and comparing `v1.4.0` / `1.4.0-beta.1`; who is told about a newer version |
| `Log` | The diagnostic log's text: value formatting (secrets as `<secret>`), the line cap, on/off defaults, `/souldex log` parsing, throttling |
| `RaidData` | Generated raid rosters (never hand-edit; see Raid data) |
| `ForeverData` | Hand-kept WoW: Forever raids |
| `Raids` | Raid lookups: by instance, by NPC ID, by name, TBD raids learning their instance ID |
| `DungeonData` | Generated dungeon boss lists (never hand-edit; see Dungeon data) |
| `Dungeons` | Dungeon boss lookups: is this name a boss of the dungeon whose zone it was claimed in |
| `NamedData` | Generated list of uniquely named creatures (never hand-edit; see Named data) |
| `Named` | Is this name on the named list (the Named filter) |
| `Points` | First-claim values, repeat rules, mastery stars, day numbers, an entry's worth |
| `Rarity` | Rarity colours and labels, class colours as hex |
| `Ranks` | The eight ranks, a score's rank, rank-ups, emblem paths |
| `Flavour` | Mob flavour lines and guild-announcement tails |
| `Foes` | What SoulDex knows about enemy players beyond the claim: the players read this session by GUID, PvP-title and rank-title helpers, the death-recap decision, the remembered-killers store |
| `Dex` | The dex model on `SoulDexDB`: recording, counting, worth, mastery, repairs of damaged data, totals kept between claims |
| `Milestones` | Milestone definitions, progress, earning |
| `View` | Turning a dex into rows for each tab, the Me card, search (`View.find`) |
| `Browse` | Sorting, filtering, grouping and comparing rows |
| `Comm` | The Friends wire format: encode and decode |
| `Friends` | The friends store, name normalising, the leaderboard |
| `BlackBook` | The Black Book model on `db.blackBook`: posting, withdrawing, claiming, merging a poster's book, trophies, automatic entries and their backfill, Most Wanted, suggestions and their sources |
| `Catch` | The capture window (which kill a new shard belongs to) |
| `Whisper` | The soul-name whisper: tokens, reply parsing, ask decisions, the pending queue, marker repair |
| `Shards` | The item-GUID → soul map and its clean-up |
| `Fights` | PvP fights with claimed players: live fights, results, killing blows, the pending cache and its expiry, honor-kill parsing (name and rank) |
| `UIFormat` | Line descriptors, cards, colours (`COLORS`), text helpers for the window |
| `BookView` | The Black Book's rows, player and story lines, chat lines and tooltip line |
| `ToastFx` | The popup's arrival and mote rules by rank, and where every effect is at a given moment (see Popup effects) |

**Game-facing modules** hold frames, events, timers, chat and every WoW call:

| Module | Holds |
|--------|-------|
| `DebugLog` | The `SoulDexLog` table, `ns.log`, `/souldex log`, log-only events |
| `ToastDraw` | The popup's effect textures: builds them once, places them where `ToastFx` says, hides them |
| `Toast` | The new-soul and rank-up popups (its text builders are pure and tested) |
| `Capture` | Secret-value guards, spell events, bag scans, recording, popups and sounds after a claim, guild announcements, the soul-name whisper wiring |
| `FightWatch` | Fight detection: combat, target and death events feeding `Fights`; `PARTY_KILL` killing blows; reading the death recap and its retries; noting players seen; hands pending fights and remembered deaths to a claimed player (an `onCatch` hook); runs `ns.onKilled` for a death pinned on a player and `ns.onSeen` for each player read |
| `Tooltip` | Shard tooltips and the unit tooltip line |
| `UIList` | The pooled scrolling list and the painting helpers (theme-aware) |
| `UI` | The window: title bar, toolbar, tabs, lists, Me tab, browsing |
| `UIBook` | The Black Book tab: lists, boxes, buttons |
| `UIDetail` | The trophy card |
| `Options` | The options panel and the game Settings page |
| `Net` | Friends: AceComm, summaries, dex transfer, the Friends tab |
| `BookNet` | The Black Book's game side: sending and receiving rows, withdrawals, fingerprints, books and claims through `Net`, the claim hook, automatic entries from `ns.onKilled` and the first-load backfill, chat lines, posting the target |
| `EnemyLists` | Black Book suggestion sources read from other addons' saved tables (Spy, Naughty or Nice, Kill on Sight); its table walkers are pure and tested |
| `MinimapButton` | The LibDBIcon button |
| `Init` | `ns.Print`, the version, the slash command, key binding and addon-list globals, start-up order |

Several game files also expose pure helpers for tests (e.g. `Capture.npcID`,
`Net.accepts`); keep new logic of that kind in a pure module where it fits.

### Hooks between modules

- `ns.onLoaded`: functions called with `(db)` at the end of `ns.OnLoaded`.
- `ns.onCatch`: functions called with `(result, entry)` after every recorded claim, where
  `result` is the `Dex.record*` result (`{ isNew, points, total, kind, gained, ... }`)
  and `entry` is `{ info, ctx, kind, color }` (`color` nil for an Unknown soul). Each
  hook runs protected, so one failing hook can't stop the others.
- `ns.onBounty`: functions called with `(bounty, role, wanted)` when a bounty is
  claimed, each protected like `onCatch`. `bounty` is the saved row (`{ id, target,
  poster, posted, reason, claimedBy, claimedAt }`); `role` is `"claimer"` (your own shard
  claimed it, fired once for every bounty that soul claimed, your own bounties included),
  `"poster"` (someone else claimed a bounty you posted) or `"witness"` (someone else
  claimed someone else's). It fires once per bounty per client, at the moment the claim is
  made or first heard, and only for a claim that is news: one you knew as open, or one
  claimed within 10 minutes of now. The "Black Book messages in chat" switch does not
  silence it. `Capture.onBounty` listens (added when `Capture.lua` loads) and shows the
  bounty popup: see "The bounty popup" under Popup effects. `wanted` is `true` when the
  target (keyed by `BlackBook.cleanName`) was Most Wanted (`BlackBook.isWanted`) before
  the claim was applied, and stays true for 10 s for the other rows of the same soul
  (`state.wantedAt`, set only when a claim is applied as news, pruned on the tick);
  `BookNet` reads it before `applyClaim`, before `mergeBook` and before `B.claim`. For
  `"witness"` it is passed as `true` only when the claim is fresh as well
  (`claimedAt` within `BlackBook.FRESH`, 10 minutes, of now), so a returning player who
  learns of an old claim on a bounty they knew as open gets the chat line and no popup.
- `ns.onKilled`: functions called with `(killer, at, openWorld)` each time "Who killed
  you" records a death at a player's hands (`Foes.died` kept it), protected like
  `onCatch`. `killer` is `{ key, name, class }`, `at` the death's `time()`, `openWorld`
  whether `Capture.openWorld()` was true when `PLAYER_DEAD` was handled (for a killer
  named later, the value saved with the held GUID, never the value at naming time).
  `BookNet` listens: see "Automatic entries" under Black Book.
- `ns.onSeen`: functions called with `(row, unit)` by `FightWatch.see` after it has noted
  a player it read from `target`, `mouseover` or a nameplate, protected
  with `Capture.runHooks` (a failure is logged as `pvp error` with `event=onSeen`).
  `row` is the `Foes.seen` row; its `name` is the full name the addon read, so a
  listener cleans it with `BlackBook.cleanName`. `BookNet` listens: see "Nearby alert"
  under Black Book.
- `Net.hooks` (`announce(why)`, `unlocked()`, `tick()`, `answered(name, target)`) and
  `Net.handle(kind, fn)` let another game file ride on Friends' sending rules without
  editing `Net`, and `Net.expect(name, seconds)` lets it take a whispered `B` from someone
  it asked: `BookNet` is the only user. Each hook runs under `pcall`.
- `BlackBook.addSource(fn)`: adds a suggestion source. `fn(ctx)` (`ctx.db` is
  `SoulDexDB`) returns rows `{ name, class?, reason, when?, source, weight? }`;
  `BlackBook.merge(rows, book, me)` cleans the names, drops yourself and names with an
  open bounty, keeps one row per name (the highest `weight`, then the newest; a class
  known to any row is kept), sorts by weight, then newest, then name, and keeps the
  first 50 (`MAX_SUGGESTIONS`). A source that fails or returns junk is skipped. The
  built-in source is `BlackBook.beaten` (weight 3, `BlackBook.OWN`); `EnemyLists` adds
  three more (see Enemy lists).
- `ns.log(cat, msg, fields)`: the diagnostic log. Callers go through a guard, so without
  `DebugLog` (the tests) nothing changes.

### Start-up order (`Init.lua`)

`ADDON_LOADED` → the diagnostic log loads first (so it sees the dex load) → `SoulDexDB`
is normalised and `Dex.new` drops damaged rows → the saved theme is applied before any
frame is drawn → shards still held from the last session become Unknown souls (before
`Capture.start`, so no whisper of this session can be confused with them) → names saved
with raid markers are repaired → `ns.onLoaded` hooks → event wiring. One second after
`PLAYER_ENTERING_WORLD` the login bag scan records every shard in the bags as soulless.
At `PLAYER_LOGIN` the one-time rescore line prints if `takeRescoreNotice` says the saved
`scoring` is older than `Points.SCORING` and the dex holds claims.

## Saved data (`SoulDexDB`)

| Key | Shape |
|-----|-------|
| `mobs[key]` | `{ name, level/levels, classification, creatureType, family, points, bonus, places = { [zone] = { count, first, last, myLevel, x, y } } }`; key: see Mob keys below |
| `places[zone]` | `{ group }`: "Eastern Kingdoms", "Kalimdor", "Other", "Raids" or "Dungeons", set by the zone's first claim and never changed. A zone's first claim can be in the open world under a dungeon's name (Maraudon's outer caves give `GetRealZoneText()` "Maraudon" with instance type "none"), so `View.places` files any zone `Dungeons.isZone` knows (a `DungeonData` zone or one in `ForeverDungeonZones`) under Dungeons whatever was saved; old and friends' dexes need no repair |
| `players["Name-Realm"]` | `{ name, class, race, guild, count, first, last, firstLevel, lastLevel, points, bonus, places = { ... }, fights, wins, losses, fought }` (the last four only once fought), and, each only once known: `sex` (2 male, 3 female), `raceToken` (the English race token), `faction` ("Alliance" / "Horde"), `guildRank`, `honorLevel`, `honorTitle`, `title` (the PvP title), `killRank` (the rank title an honorable-kill line gave), `blows` (your killing blows), `deaths` and `died` (deaths the recap pinned on them, and the last one's time) |
| `pendingFights["Name-Realm"]` | `{ name, first, last, fights, wins, losses, blows }`: fights with, and killing blows on, players not yet claimed, kept 24 h after `last`; a row made by a killing blow alone has `fights = 0` |
| `killers["Name-Realm"]` | `{ name, class?, count, last }`: players the death recap named who have no soul in the dex; the 50 newest, 30 days after `last`. Used for Black Book suggestions, kill counts and the first-load backfill |
| `raids[npcID]` | `{ instanceID, name, count, first, last, myLevel, points, known, classification, ... }`; in a TBD raid the key can be `"<raidKey>:<name>"` (see Raid data) |
| `unknown[zone]` | `{ count, first, last }` |
| `milestones[id]` | the time it was earned |
| `milestoneSet` | the `Milestones.SET` this dex was last checked against (see Milestones added later) |
| `instances[raidKey]` | an instance ID learned in game for a TBD raid |
| `today`, `best` | `{ day, count, time }` for the Me tab's Best day; `day` is the local calendar day as the number YYYYDDD (`date("%Y%j")`), taken once in `Capture.buildContext` as `ctx.day` because `Dex` is pure. An older save's `day` may be a UTC day number (about 20,000), which is always lower, so the next claim starts a fresh day and the old best stays. A claim whose ctx has no readable day counts towards no day |
| `shardSouls[itemGUID]` | `{ soul = <soul table> or false, seen, pending = { token, ctx }? }` |
| `announceQueue` | guild messages held during a chat lockdown |
| `friends[key]` | `{ summary, seen, added, version, dex, dexAt, dexSummary }` |
| `blackBook` | `{ list = { ["<poster>:<id>"] = { id, target, poster, posted, reason?, class?, level?, race?, guild?, kills?, last?, auto?, claimedBy?, claimedAt?, told? } }, backfilled? }`: `backfilled` is true once the first-load backfill of kill counts on your open rows has started (see Automatic entries); `list` holds every bounty this client knows, open and claimed. Names are `Friends.normalise`d; times are Unix seconds; the detail fields (`class`, `level` 1..255, `race` 32 bytes, `guild` 48 bytes, `kills` >= 1, `last` time, `auto` true) are cleaned by `BlackBook.cleanDetails`, set when posting, and replaced with the poster's row when their later book arrives (`mergeBook` counts them as `updated`, logged in the `merge` line); a claim learned from someone else keeps none; `told` marks a claim already announced here |
| `settings` | `Settings.DEFAULTS`: `popup`, `sound`, `announce`, `greeting`, `unitTooltip`, `bookChat`, `bookAuto`, `bookNear`, `popupScale`, `theme`, `noCastMacros`, `arrival` (default `capture`), `motes` (default on), plus `lookMoved`: set once by `Settings.movePlain` at load, before `normalise`, which moves a saved `arrival` of `plain` to `capture` with `motes` on; saved settings cannot tell a chosen Plain from an unchanged one, so every saved Plain moves once; a character with no saved settings gets the defaults with `lookMoved` already set; `normalise` keeps `lookMoved` and no option shows it |
| `window` | position, `scale`, last tab, `split`, sort choices, `meView`, `friendsView` (the Friends leaderboard's view: `all`, `mobs`, `pvp` or `bounties`; anything else reads as `all`; `meView` never holds `bounties`), `folds` (`{ [continent] = true }` for folded Mobs headers) |
| `scoring` | the scoring version the dex was last scored under (`Points.SCORING`), written by `takeRescoreNotice` |
| `minimap` | LibDBIcon's own table: `hide`, `minimapPos` |

Every load normalises what it reads: damaged entries are dropped or reset, unknown
setting values fall back to the default, and old keys (`shardSlots`, removed settings)
are deleted. Nothing in the dex is ever corrected downwards: points only go up. A
player entry's optional fields need no migration: `Dex.new` sets each to nil unless it
has the right type (plain text of at most 48 bytes with no `|` or control bytes, a whole
number from 1, a positive time), and a save without them simply has none.

## Scoring

- "Dungeon boss" is worked out whenever scores are summed (`Points.base`, `rule` and
  `starWeight` ask `Dungeons.isBoss`), never saved. Old claims are rescored with no
  migration and no new saved data. `mobWorth` and `again` ask once per call and pass the
  answer on, and `Dungeons` caches each normalised zone and name string, because summing
  thousands of entries otherwise rebuilt strings for every check. `Dungeons.reset()`
  clears the caches.
- The rescore can't fire a rank-up popup or a guild announcement: `rankGained` works from
  one entry's gain from one claim, and the rescore is no claim.
- The boss sound needs `isNew`: a ×5 star pays up to 250, so the points alone would
  play it for a star.
- Raising `Points.SCORING` shows the rescore line again on every dex that holds claims;
  its wording ("raid bosses, world bosses and players now earn mastery stars") is tied
  to this rework and has to change with the number.
- Every soul earns stars from its saved claim count, so `Dex:stars` never returns nil
  and a friend's entries (`flat`) show stars worked out here from the counts they sent,
  whatever their own version paid for them. A player's stars count every claim, not
  one a day: the user chose that knowing two players can trade kills for stars, while
  the +3 stays once a day.
- A listed dungeon boss scores as a dungeon boss whatever the game classifies it as,
  `worldboss` included: Upper Blackrock Spire's skull bosses would otherwise pay 25 on
  every kill of a dungeon that resets at will. `Points.base` and `Points.rule` check
  the list before the saved points or the classification, so one saved at 25 before
  this rule scores 15 now. A friend's dex (`flat`) is still face value.

### Totals kept between claims

One claim used to sum the whole dex five or more times (the claim's `total`, every
milestone, the rank check, the popup, the Friends summary): about 15 ms and 300 KB of
garbage on an 8,000-entry dex, a hitch on every shard. Now a dex keeps its totals
(`score`, `uniqueMobs`, `uniquePlayers`, `masteryStars`, `raidProgress`,
`raidsCompleted`, `dungeonProgress`) in `dex.cache`, which is never saved.

- `recordMob` and `recordPlayer` change one entry, so they move `score` and the stars by
  that entry's worth and stars before and after, and drop only what the claim can
  change: the unique count when the soul is new, dungeon progress when the soul is new,
  in a new zone or a dungeon boss. A claim costs about 1.4 ms and 20 KB on that dex.
- `recordRaid`, `raidSlot` moving a sealed soul and `unseal` drop the whole cache.
- What lives outside the dex has a revision instead: `Raids.rev` goes up when a TBD raid
  learns its instance ID and `Dungeons.rev` on `Dungeons.reset()`. A cache made under an
  older revision is thrown away, so raid and dungeon progress follow data any dex
  learned.
- Anything that writes `db.mobs`, `db.raids` or `db.players` other than these methods
  must call `dex:changed()`. Nothing else does in game (Whisper's name repair runs before
  `Dex.new`); specs that write saved data by hand call it.
- `dex:dungeonProgress()` returns the cached rows: read them, never change them.
- `spec/Dex_spec.lua` compares every total with a fresh `Dex.new` recount after each
  kind of claim, so a change path that forgets to drop the cache fails there.

### Milestones added later

`Milestones.check` runs after every claim and announces whatever is newly reached. A
version that adds milestones would therefore print and announce, on the next claim,
every new one an old dex already satisfies (a dozen guild lines for one wolf). So
`Milestones.backfill` runs at login: when the saved `milestoneSet` differs from
`Milestones.SET` it marks every reached, unearned milestone as earned now, silently, and
Init prints one line with the count. Raise `Milestones.SET` whenever milestones are
added. Dungeon progress (`Dungeons.progress`) is one pass over the mobs and their
places for all dungeons, because it runs on every claim.

## Client restrictions

WoW: Forever restricts addons in ways most addon code does not expect. These are the
rules every game-facing change must respect:

- **No combat log.** `CombatLogGetCurrentEventInfo` is missing and registering
  `COMBAT_LOG_EVENT_UNFILTERED` is refused. Deaths are never observed; the capture
  window (below) stands in for them.
- **Secret values.** API calls may return values an addon can hold but not compare,
  index, concatenate or save. Every value from the game goes through
  `Capture.readable` / `plainString` / `plainNumber` (built on `issecretvalue`; a client
  without it has no secrets) before it is used. An unreadable answer always takes the
  safe side: no name, window still open, chat locked, not a warlock's enemy, and so on.
- **Instances hide identity.** Inside dungeons and raids `UnitName`, `UnitGUID`,
  `UnitCreatureID`, `UnitCreatureType` / `Family` are secret for every unit, in and out
  of combat (`SecretWhenUnitIdentityRestricted` in the client's API docs).
  `UnitLevel`, `UnitClassification`, `UnitIsUnit`, `UnitExists`, `UnitIsAFK` / `DND`,
  `InChatMessagingLockdown`, `IsEncounterInProgress` and `GetInstanceInfo` stay
  readable (AFK and DND go secret during an encounter).
  `C_Secrets.ShouldUnitIdentityBeSecret` answers readably.
- **Chat lockdown.** During a boss encounter (and Mythic+) chat is locked. Sending a
  whisper then raises `ADDON_ACTION_BLOCKED` and shows the red "Interface action failed"
  error, so SoulDex checks `C_ChatInfo.InChatMessagingLockdown` before every whisper.
  Addon messages to the guild are **dropped silently** during a lockdown (`pcall` still
  succeeds), so guild announcements are queued, and AceComm sends report the game's
  refusal (see Friends).
- **Names in two parts.** `UnitName` returns `"Forgot", "Shards"` for "Forgot Shards":
  the second value is the rest of the name, not a realm. The parts are joined and the
  realm comes from `GetRealmName`. `GetUnitName("player", true)` gives the full name
  used as the whisper recipient. In the guild roster only the first value is a name;
  the next is the guild rank.
- **Missing close events.** `MAIL_CLOSED` never comes. Interaction windows are also
  closed by `PLAYER_INTERACTION_MANAGER_FRAME_HIDE` (by interaction type) and by asking
  `C_PlayerInteractionManager.IsInteractingWithNpcOfType`. The bank is
  `CharacterBanker` (67) on Forever, not `Banker` (8).
- **Events may be refused.** Each event is registered on its own, protected, so one the
  client refuses can't stop the rest; refusals are reported once in chat.
- **Taint.** Every write from addon code into the chat box's state risks tainting it:
  the last-tell target (`/r`) is written back only when a SoulDex whisper moved it.
- Probe results behind these rules (City of Dalaran and Scarlet Monastery, build 1.60.1
  (70938)) are kept in [backlog.md](backlog.md). `scripts/probe/SoulDexProbe` is the
  throwaway probe addon used to learn them (`/sdprobe`); it is never shipped.

## Claiming a soul

### Reading the target

At `UNIT_SPELLCAST_SENT` for Drain Soul (1120) or Shadowburn (17877) the target is read
while it is alive: name, level, classification, creature type and family, and for
players realm, race, class and guild. The reading is used at the channel start
(`UNIT_SPELLCAST_CHANNEL_START`) or the Shadowburn success when the cast IDs match. When
they don't (another, nil or secret cast ID), the target is read again then and
cross-checked against a SENT of the same spell from under 1 s before. A SENT whose
target name differs from the target's (a mouseover macro), or is secret, makes the name
untrusted: Unknown soul. A SENT that named a readable unit while the target's name is
hidden means the spell went elsewhere (a click-cast on a unit frame): no whisper.

### The capture window (`Catch`)

- A Drain Soul channel start opens a capture for its target. A **new shard** that
  appears while the channel runs, or within 3 s after it stops, belongs to it. A capture
  lives at most 20 s. A successful Shadowburn opens one for 5 s + 3 s.
- A new Drain Soul ends an older Drain Soul capture 3 s later (one channel at a time);
  it never shortens a Shadowburn capture. An unreadable channel start clears every
  capture (it may be a new channel on an unknown target); any other unreadable spell
  event ends them 3 s later.
- **One capture, one claim.** `Catch.take` hands a capture out once; its first shard
  records the claim and sets `claim`. Forever's Drain Soul can drop a shard on a damage
  tick as well as at the kill, so further shards of a claimed capture get the same soul
  and record nothing (`Catch.owner`), but only while it is the one live capture.
- **Ambiguity names nothing.** Two live unused captures on different targets name no
  shard. Exceptions: a recast with no `PLAYER_TARGET_CHANGED` since the last capture is
  the same target (`info.epoch`, used where the GUID is hidden), so it replaces the older
  capture; and captures that can only ever become an Unknown soul give the same result
  whichever is picked, so the newest is used and all are spent.
- **Chain-casting.** A mob dies and the next Drain Soul starts at once, so its shard
  lands 0.2–0.6 s after the new channel began. When exactly two unused captures are
  live, the older a stopped Drain Soul and the newer a running one at most 1.5 s old
  (`Catch.NEW_CHANNEL`), the shard is saved soulless and settled 2.5 s later
  (`Catch.SETTLE`): if the new channel still runs, its target was alive and the channel
  too young for a tick shard (the first comes about 3 s in), so the shard is the earlier
  kill's. Otherwise it stays soulless. Numbers from the diagnostic log (Zul'Farrak).
- **Paired shards.** Two mobs can die so fast that both shards land in one bag scan
  after both channels stopped. When a scan finds two or more new shards, exactly as many
  captures are live, none of them used, and every one is a stopped Drain Soul whose
  channel ran under 2.5 s (`Catch.ONE_SHARD`: too short for a tick shard, so one shard
  each at most), each capture owns one shard (`Catch.pair`). An interrupted cast leaves
  a capture with no shard, so the counts differ and nothing is named. A used capture
  still live blocks the rule: its late second shard beside an interrupted cast would
  make the counts match by accident. They are handed out oldest capture
  first in scan order; nothing says which item came from which kill, so the two shards'
  names may be swapped while the dex is right. A capture's first stop time is kept
  (`stoppedAt`); later stops don't move it. Seen in Sunken Temple: channels of 1.8 s and
  0.6 s, both shards in one scan 0.3 s after the second stop.

### The shard map (`Shards`, `Capture` bag scans)

- Shards are tracked by **item GUID**, so moves, sorting, the bank and relogs can't
  confuse them. Bags 0 to the last equipped bag are scanned on `BAG_UPDATE_DELAYED`,
  `PLAYER_REGEN_ENABLED` and after each of the player's spell events.
- A **quiet scan** stores new GUIDs as soulless instead of naming them: the login
  baseline, something on the cursor, the bank / mailbox / trade / vendor open, or any
  shard slot unreadable in this scan or the previous one (an old shard turning readable
  must never look new). A new shard stored soulless by a quiet scan still spends the
  capture, so a later shard from a trade or mail can't take its name.
- The map is changed in place (it holds every shard seen; a scan must not copy it) and
  saved after each shard, so an error recording one claim loses nothing else.
- The login scan forgets shards not seen for 30 days, soulless shards out of the bags
  for a day, and all but the 400 most recently seen shards out of the bags. A shard
  still waiting for its name is never forgotten.
- **The bank.** While the bank is open, every scan (one is queued when any shard-source
  window opens, and on `PLAYERBANKSLOTS_CHANGED`) also reads the bank's containers
  (`Capture.bankBags`: every `Enum.BagIndex` key containing "bank" but not "account",
  outside the equipped bags; without the Enum, container -1 and the seven after the last
  bag). `Shards.bank` marks each known shard found there `banked` and seen now; it never
  adds a GUID, so a bank scan can name nothing. A banked shard is exempt from all three
  forgetting rules: without the mark, a shard left in the bank for 30 days, or behind 400
  used shards, lost its name. The mark is cleared when the shard is seen in the bags, or
  when a whole bank read (bank open, at least one slot, none unreadable) does not find it;
  an empty or partly unreadable read clears nothing, since the bank's contents can arrive
  after `BANKFRAME_OPENED`.

### The soul-name whisper (`Whisper`, `Capture`)

Where the target's name is hidden, the game still expands `%t` in chat. SoulDex
whispers the player `SDX1:<token>:%t` and reads the name from the whisper that comes
back. (Another addon, Shard Source, does the same on this client; SoulDex's version is
its own.)

- **Token:** lowercase hex of the send time (`GetTime()` in ms, low 20 bits, fixed
  width) then a per-session counter, so a reply to a whisper sent before a `/reload`
  can't match. Never contains `:`.
- **Ask only when all hold** (`Whisper.shouldAsk`; any unreadable input means no): the
  chat filter is installed; the name is secret (not a mismatch); a target exists and
  neither `mouseover` nor `focus` is a different unit, skipped when the player ticked "I
  don't use mouseover macros" (`noCastMacros`); the SENT named no readable unit; no
  target change between SENT and the send (`%t` names the target *now*); chat is not
  locked; the player is not AFK or DND (their auto-reply would show). The send happens
  in the same handler as the check, so `%t` and the checked target are one moment.
- **Held asks** (`Whisper.shouldDefer`, `lateStep`): when everything is right except a
  chat lock (a boss encounter), the ask waits and is sent the moment the lock lifts,
  checked every second and on `ENCOUNTER_END` / `ADDON_RESTRICTION_STATE_CHANGED`. Any
  target change or no target fails it. A recast on the same target replaces it, so a
  long fight ends in one whisper. The City of Dalaran probe showed `%t` still names a
  dead target right at `ENCOUNTER_END`, but not 1 s later.
- **Pacing** (`Whisper.sendWait`, `BURST` 2, `WINDOW` 10 s): the game flags
  ("censors") self-whispers sent in a burst. On build 71346 three sent within 3.3 s had
  the third flagged, while pairs 1.3 s apart went through; the real threshold is
  unknown, so the numbers are a guess with margin. An ask that would be the third
  inside 10 s is held like a chat-locked one and sent when the window has passed, if
  the target is still the same; a target change fails it (Unknown soul).
- **Reply:** counts only if its token is pending, the sender GUID is the player's own
  and the name is plain (no `|`, `:`, braces, newline, `%t`, not empty or overlong).
  Raid markers come back as text (`{rt8}Mana Phantom`, or `{skull}`): every `{...}` and
  the spaces round the name are removed. A reply that arrives secret (combat) keeps its
  line ID (arg 11) and is re-read from chat history (`C_ChatInfo.GetChatLineText` /
  `GetChatLineSenderGUID`) when restrictions lift; 32 line IDs at most.
- **Holding the shard:** a shard whose capture is waiting is saved as
  `{ soul = false, pending = { token, ctx } }`. When the name comes it is recorded like
  an open-world claim from the saved `ctx` (popup, points); further shards held with it
  take the same soul. No reply: Unknown soul after 60 s of unrestricted time (out of
  combat, chat unlocked), at most 600 s after sending. Tokens live in memory only, so a
  shard still held at login becomes one Unknown soul.
- **Hiding:** chat filters (`ChatFrameUtil.AddMessageEventFilter`, else
  `ChatFrame_AddMessageEventFilter`) hide `SDX1:` lines to and from the player for the
  session. No filter API, no whisper. A line whose text is secret can't be checked and
  may show; chat addons that read whispers themselves may show them too.
- **Flagged whispers:** a whisper the game flagged (`C_ChatInfo.IsChatLineCensored`
  on the line ID, arg 11) reaches `CHAT_MSG_WHISPER` without the marker text, and the
  chat frame shows "message hidden, Show Message"; revealed, it is redrawn from chat
  history with a `[Report]` link, past every filter. So a flagged line from the player
  (own GUID or own name) is hidden while an ask is waiting, or once the handler has
  marked its line ID (the handler may finish the ask before a chat frame's filter
  runs). Its text is read from chat history (`GetChatLineText`); if that holds nothing
  yet, SoulDex calls `C_ChatInfo.UncensorChatLine` on its own line and reads again,
  then keeps the line ID for the usual re-read. History text that is plain and not a
  marker means the line was the player's own note to self: it is shown. A flagged
  line from anyone else is never touched. What the flagged event really carries is
  inferred from one log and from how WIM handles such lines; the `flagged whisper:`
  log lines record it.
- **Safety net:** `ADDON_ACTION_BLOCKED` / `ADDON_ACTION_FORBIDDEN` with arg 1 =
  `SoulDex` (arg 2 can read `UNKNOWN()`, so it isn't checked) stops whispers for the
  session, fails every waiting one, and prints one line.
- **Raids by name:** with no GUID there is no NPC ID, so `Raids.idByName` finds the slot
  by exact name in the current raid's list (never a name listed twice). The ctx saved
  with a held shard carries the instance type and ID for this. A TBD raid has no list,
  so its souls are kept by name instead (see Raid data).
- **Filling gaps:** creature type and family are secret in instances, so a whispered soul
  is saved without them; a later claim fills missing fields and tops up points, never
  lowering a soul's worth (`Dex` record paths).

### After a claim

The popup and sound come one frame after the bag scan that recorded the claim, so
neither lands on that frame. The popup frames are built when the world first loads (and
when the popup is switched on), and the claim sound is played and stopped at once then,
behind the loading screen, because the game reads a sound file from disk on first play
and stalls that frame. Skipped when the sound is off or `StopSound` is missing (it would
be heard). Only the usual chime is preloaded: the two bounty sounds are rare, and a
preload that the game failed to stop would sound a horn at every login.

**Guild announcements** wait in `db.announceQueue` while chat is locked
(`InChatMessagingLockdown`, `IsEncounterInProgress`, or a secret answer from either) or
the player isn't (yet) in a guild, survive a reload, expire after an hour, are capped at
10, and are dropped when announcements are switched off. They go out on
`ADDON_RESTRICTION_STATE_CHANGED`, `ENCOUNTER_END`, leaving combat or the next login.
`Flavour.announce(kind, title, news)` builds the line; `kind` is the milestone's group
(or `"Rank"`) and picks the pool of tails, and `news` is the milestone's `news`, a
sentence written for guild chat next to the shorter `text` the list shows. The tail is
left off when the kind has no pool or the whole would pass 255 bytes.

## PvP fights (`Fights`, `FightWatch`)

Fights are kept only for players with a soul in the dex; SoulDex is not a PvP tracker.
With no combat log, a fight is pieced together from what stays readable in the open
world:

- **Start:** in combat (`UnitAffectingCombat("player")` or `InCombatLockdown`), the
  target is a player, `UnitCanAttack` is true, not of your own faction (a same-faction
  duel), and in combat itself or targeting you (`targettarget`). Checked at
  `PLAYER_REGEN_DISABLED`, `PLAYER_TARGET_CHANGED` and the player's
  `UNIT_SPELLCAST_SUCCEEDED`. The name comes from `Capture.readUnit`, so the key is the
  dex's `Name-Realm`. Anyone you never target is never fought; a hidden name (instances,
  battlegrounds) starts nothing.
- **Win:** the fought target reads `UnitIsDeadOrGhost` (on `UNIT_HEALTH` / `UNIT_FLAGS`
  for `target`, and at combat end), or `CHAT_MSG_COMBAT_HONOR_GAIN` names them
  (`Fights.honorName` against `COMBATLOG_HONORGAIN`; the honor line has no realm, so
  your own realm is used). A death up to `Fights.LINGER` (10 s) after the fight closed
  still counts. It means "died while you fought", not your killing blow.
- **Loss:** `PLAYER_DEAD` with exactly one live fight. Two or more names nobody.
- **End:** `PLAYER_REGEN_ENABLED` closes every live fight; `PLAYER_LOGOUT` (also fired by
  `/reload`) saves open ones, since saved variables are written only then. A crash loses
  the session's fights, as it loses everything else since the last save.
- **Where it goes:** a closed fight with a claimed player adds to `fights`, `wins`,
  `losses` and `fought` on the dex entry. Otherwise it goes to `pendingFights`, which
  survives reloads and relogs. When that player's soul is claimed, the `onCatch` hook
  moves the pending counts onto the new entry (the claiming fight itself closes after
  the claim and lands on the entry directly). Pending rows expire 24 h after their last
  fight (`Fights.TTL`), at most 100 are kept (oldest dropped, `Fights.CAP`), and a row
  whose player is already in the dex is merged at the next purge. Purges run at load and
  after each closed fight.
- Fights earn no points and are not sent to Friends.
- Log category `pvp`: fight starts and ends (with where it was kept), skips and why,
  deaths, honor kills, merges and purges, and everything in the next three sections.

## The richer player record (`Capture.readFoe`, `Foes`, `Dex`)

`Capture.readUnit` reads a player's extra fields in the same call that reads the name,
so they are from the same moment as the soul: `UnitSex` (only 2 or 3 is kept; 1 means
unknown), the second value of `UnitRace` (the English token), `UnitFactionGroup`, the
second value of `GetGuildInfo` (kept only with a readable guild name), `UnitHonorLevel`
and `UnitPVPName`.

- Each call goes through `Capture.call`, which returns nothing for a function the client
  lacks, and each value through `str` / `num` (the secret guards) and then a `Foes`
  type check, so a secret, missing or odd value is simply not in `info`.
- **Rank title:** `Foes.rankKeys(level, faction, sex)` gives the global string name
  Blizzard's own inspect frame uses, `PVP_RANK_<4 + level>_<1 Alliance | 0 Horde>`
  (`_FEMALE` added for sex 3, falling back to the plain one), for levels 1 to 14 only
  and only with a readable faction. No key, no title; the level is still kept.
- **PvP title:** `Foes.title` returns what `UnitPVPName` adds to the name. The name
  (the full name, or failing that the first part) must be a whole word at the end of
  the PvP name, or failing that at its start, with a space or comma beside it; the rest
  is trimmed. A PvP name equal to the name, or one that holds the name anywhere else,
  gives nothing: cutting the first match out of "Sergeant Ser" for a player named Ser
  would save the title "geant Ser".
- **Saving** (`Dex:recordPlayer`): a field is written only when `info` has it, so an
  unreadable read never erases a known value. Two exceptions keep pairs honest: a
  different readable guild clears `guildRank` unless the new rank was read too, and a
  different readable `honorLevel` clears `honorTitle` unless the new title was found.
- **The honorable-kill line:** `Fights.honorKill` tries `COMBATLOG_HONORGAIN` and then
  `COMBATLOG_HONORGAIN_NO_RANK` (Forever's read "%s dies (Honorable Kill: %s). You gain
  %d Honor." and the same without the rank), never an English pattern. `honorRank` takes
  the text between the literal pieces around the second `%s`; a rank is saved as
  `killRank` only on an entry already in the dex. It is kept apart from `honorTitle`
  because it is not known that both come from the same rank system; the card shows
  `honorTitle` with its level, else `killRank` alone. The line has no realm and may
  write a two-part name with a dash, so when "First-Last" matches no fight or entry and
  "First Last" does, the second is used. A line that matches neither format is logged
  as `honor kill unread` with its text (cut at 200 characters) and the formats tried.
- None of these fields is in the `D` wire format; `Comm` is unchanged.

## Killing blows (`PARTY_KILL`)

`PARTY_KILL(attackerGUID, targetGUID)` is a standalone event on this client (there is no
combat log). `FightWatch.partyKill` counts one killing blow only when all hold:

- both GUIDs are plain strings (the event is secret where identity is restricted);
- the attacker is `UnitGUID("player")`, itself readable (so a pet's or a party member's
  kill counts nothing);
- the target's GUID starts `Player-` and is in `Foes.seen`.

`Foes.seen` is the list of players SoulDex has read itself, by GUID: filled by
`Capture.readUnit` (casts, fights, posting the target) and by `FightWatch.see` on
`PLAYER_TARGET_CHANGED`, `UPDATE_MOUSEOVER_UNIT` and `NAME_PLATE_UNIT_ADDED`. It holds
the full two-part name, realm and class, at most 500 players (the one read longest ago
goes first), in memory only. A name never comes from the event or from a GUID lookup, so
a GUID SoulDex cannot tie to a name it read counts nothing. `Fights:blow` adds to
`blows` on the dex entry, or on the `pendingFights` row (made with `fights = 0` if
there is none), which follows the existing 24 h route onto a claimed soul.

## Who killed you (the death recap)

With no combat log, the only record of a death is the game's own recap:
`C_DeathRecap.GetRecapEvents()` returns rows newest first, the killing blow first, each
with `timestamp`, `sourceGUID`, `sourceName`, `sourceFlags`, `overkill`, `hideCaster` and
more. `FightWatch.readRecap` copies up to five rows into plain tables: a field is copied
only if it is readable and a string, number or boolean; a secret field is listed in
`row.secret`; a row or table that cannot be read is marked. `Foes.decide(recap, seen,
prev, died, me)` (pure) then names a killer or gives a reason. Every rule errs towards
naming nobody:

- **No recap** (no API, no rows): nobody, try again.
- **Which row** (`Foes.killingRow`, the one pick used by the decision and by the
  baseline): the first row whose `overkill` is above 0, as Blizzard's own recap window
  tests it, else row 1. An `overkill` of 0 is an ordinary hit and never the killing
  blow. A row that is hidden, or whose `overkill` is secret, before the pick is made
  means the killing blow cannot be told from the others: nobody, try again.
- **Stale:** the recap's id (the number in `GetRecapLink`'s `death:<id>`) or the row's
  `timestamp` equals the last one seen (`prev`): it is an earlier death's recap, which
  the game keeps showing until the new one arrives. Try again.
- **Dated:** when `timestamp` is clock time (above 1,000,000,000), it must be within
  30 s of the moment `PLAYER_DEAD` fired by either clock (`died` holds both
  `GetServerTime`, when readable, and `time`: the recap may be stamped by the PC's
  clock, and a PC more than 30 s off the server would otherwise never name anyone),
  or it is old. When it is not clock time, the recap must differ from a known `prev` by
  id or timestamp; with nothing to tell it apart ("cannot date the recap"), nobody.
- **The source:** `hideCaster` true or secret: nobody. `sourceGUID` must be a plain
  string starting `Player-`, not your own GUID (which must itself be readable), and
  `sourceFlags` must be a readable number with the player bit (0x400) and the hostile
  bit (0x40). A fall or drowning has no source; a creature is not a player.
- **The name** comes only from `Foes.seen` by GUID. `sourceName` is never used: on this
  client it may be the first part of a two-part name. A GUID SoulDex never read gives
  "killer never read".

**Timing.** `PLAYER_DEAD` (only when `UnitIsDeadOrGhost("player")` reads true, so a
feigned death is skipped) starts tries at 0.3, 1, 2 and 4 s, because the recap can lag
behind the death. A reason that may yet change (no recap, stale, old, unreadable) tries
again; a final reason, a name, or the fourth try ends it. A client without `C_Timer`
gets one try at once. The recap consulted then becomes `prev`.

**The baseline.** `prev` is also read at start-up and whenever the player is alive again
(`PLAYER_ALIVE`, `PLAYER_UNGHOST`, not dead, no tries running), from the same row
`Foes.killingRow` picks for the decision, so the two timestamps compared are always the
killing blow's. So a recap that was
already there after a `/reload`, or one that arrived after SoulDex gave up, is known as
old before the next death and can never be blamed on it. If that read is unreadable,
`prev` is marked unknown and only a clock-time row can name anyone.

**Late names.** After "killer never read" the GUID is held (up to five, ten minutes).
When `FightWatch.see` later reads that GUID (the player rezzes and sees or targets the
killer), the death is counted then, with the time of the death. Each held GUID also
keeps whether the death was in the open world (`Capture.openWorld()` read when
`PLAYER_DEAD` was handled), so a battleground death named after leaving is still known
as an instance death.

**Open world.** `Capture.openWorld()` is true only when `IsInInstance()` reads plainly:
the first value readable and not true, the second a plain `"none"`. A secret, an error,
a missing API or any instance type is not open world, so a doubtful death adds nobody to
the Black Book.

**Where a death goes** (`Foes.died`): `deaths` + 1 and `died` on the dex entry; with no
entry, a row in `db.killers`, which is trimmed to the 50 newest and to 30 days. The
`onCatch` hook (`Foes.claimed`) and every load move a row onto its dex entry once that
exists. Nobody enters the dex from a death. When `Foes.died` keeps a death, `FightWatch`
runs `ns.onKilled` with the killer, the death's time and the open-world flag; `BookNet`
turns it into an automatic Black Book entry (see Black Book).

**`deaths` and `losses`** are separate on purpose. `losses` is a fight
result ("you died while fighting only them", decided at `PLAYER_DEAD` without the
recap), and is what the Fights line shows as "lost". `deaths` counts only what the
recap pinned on a player. The same death can raise both, and they can disagree (you
fought A, B landed the blow), so they are never summed: `BlackBook.beaten` takes, per
`Name-Realm` key, the larger of `deaths` and `losses` on the dex entry, `losses` on the
pending row and `count` on the killers row, so one death is never counted twice. It can
undercount a mix of the two; that is the safe side.

**Log.** Every read writes `pvp recap read` with the try, whether the API and table were
readable, the recap id, row count, the row picked, its timestamp and the death's by both
clocks (`died`, `diedLocal`), the names of that row's secret fields, the short source
GUID, flags and overkill, the decision (a `Name-Realm` or `nobody`), `why`, and whether
it will try again. Also `recap baseline`, `killed by` (with `how=recap` or `read later`,
and `openWorld`), `error` (an `onKilled` or `onSeen` hook failed, with `event` and
`err`), `death skipped: not dead`, `killing blow`, `killing blow unread`, `killing blow:
player never read`, and `remembered deaths kept with the soul`.

**Probe.** `scripts/probe/SoulDexProbe` logs the recap at `PLAYER_DEAD` and at each
retry delay, `PARTY_KILL` with `GetPlayerInfoByGUID` of the victim, the honor line with
the client's format strings, and on `/sdprobe pvp` every unit read above for target,
mouseover and player (`/sdprobe recap` reads the recap alone).

## Friends (`Net`, `Comm`, `Friends`)

### Wire format

AceComm-3.0 messages under the prefix `SoulDex`; fields tab-separated, records
newline-separated, the second field `Comm.VERSION` (1). A `W` may announce at most
2,000,000 bytes. Every number is a whole number from 0 to 999,999,999; anything
else makes the message unreadable. Messages are checked against the format and version
before anything acts on them.

| Kind | Payload | Channel |
|------|---------|---------|
| `S` | summary: score, unique mobs, players, raids completed | guild and group |
| `V` | the sender's SoulDex version (never sent by an unbuilt `dev` copy) | guild and group after every `S`; whispered once to anyone who sends `Q` |
| `Q` | ask for a summary | whisper |
| `R` | ask for the dex | whisper |
| `W` | the dex is coming, with its size in bytes | whisper |
| `D` | the dex: `M` mob, `P` player, `X` raid lines; each soul's full worth as points, no dates, coordinates or guilds | whisper |
| `B` | one poster's whole Black Book (see Black Book) | whispered to a warlock who sent `A`; guild and group only when the book is dirty |
| `U` | one open bounty of the sender's own book | guild and group, at once on a post or reason change |
| `X` | the id of one withdrawn bounty of the sender's own book | guild and group, at once |
| `H` | the fingerprint of the sender's open bounties: count and checksum | guild and group after every `S`; whispered with every `Q` answer |
| `A` | "send me your book" | whisper |
| `C` | one claimed bounty (see Black Book) | guild and group, and whispered to added friends who are online |

`V` is never inside `S`: older copies read a summary only in its exact format and would
drop it. An entry that can't be encoded (no name, a negative number) is left out of a
`D` so one damaged row never makes the whole dex unreadable.

The leaderboard's views rank on what `S` already carries (`Friends.leaderboard`'s view
argument: `all` score, `mobs` unique mobs, `pvp` players), so every version that sends a
summary is ranked in all three. Each row's `ranked` is the number its view sorts by. The
toolbar's view buttons (`View.FRIENDS_VIEWS`) serve both Me and Friends; a click saves
`meView` (through `View.meView`) or `friendsView` (through `View.friendsView`) by the tab
showing. The fourth, **Bounties**, shows on Friends only.

The Bounties view sends and reads nothing: `Net`'s Friends tab draws
`BookView.hunters(db.blackBook)` (the trophies this copy holds) with `Net.bountyRows`
(the BOUNTY HUNTERS header counts `#BlackBook.claimed`), the selected warlock with
`BookView.hunterLines` and a selected soul with `BookView.storyLines(..., true)`. With a
warlock selected the draw builds the dex name map (`BlackBook.dexEntries`) once and the
claims (`BookView.claims(book, dex)`) once, and passes them to `claim`, `hunterLines` and
the story. It
keeps its own selection (`state.hunter`, and `state.soul`, a claim key that must belong
to that hunter) so the leaderboard's selected person and their Browse dex status are
untouched; nothing is selected until a click. The info list's rows carry claim keys as
values, so a click on a soul selects it. Over a soul's story a fixed top row
(`tab.top`, `BookView.TOP_H` high, outside the scrolling list) holds the **« <warlock>**
button (`tab.back`, sized to its label; it clears `state.soul`) and the status from
`BookView.status`; the info list starts under it. Browse dex, the hover remove ×, the add
box and **Clean up** are off there, as a hunter need not be a listed friend, and the
list takes the add box's 20 px; the other views give it back.

### Timing

| What | Value |
|------|-------|
| Gap between summary broadcasts | 30 s (a throttled one waits, never dropped or doubled) |
| Heartbeat while quiet | 300 s; offline after 600 s unheard |
| First announce after login | 5 s |
| Answer a newcomer's summary with ours | when unheard for longer than the heartbeat plus one poll |
| Poll added friends (`Q`) | every 60 s |
| Reply limits | one `Q` answer per sender per 10 s; one dex at a time, 10 s between people, 30 s to the same one |
| Browse wait | 60 s then ask again, 90 s then give up; after a `W`, size ÷ 200 B/s + 30 s, at most 600 s |
| Hide "No player named …" | 5 s after each whisper piece SoulDex sent that name |

### Long messages

A message over 255 bytes is cut by `Comm.pieces`, not by AceComm, and sent piece by
piece through `ChatThrottleLib:SendAddonMessage` with AceComm's own markers (`\001`
first, `\002` next, `\003` last, at most 254 bytes after the marker), so every copy's
AceComm, older ones included, puts it back together. Two reasons:

- **No letter cut in half.** AceComm cuts every 254 bytes, so a two-byte letter
  (accented names, the `×` in "killed you ×2") can be split across two pieces. A friend's
  multi-piece `D` and `B` then arrived short and unreadable (4,555, 4,108 and 2,584
  bytes of one dex, while one-piece messages from the same sender were fine), which
  points at the game dropping or changing a piece that isn't whole text. `Comm.pieces`
  moves each cut back to the start of a letter (a run with no letter start is cut
  anyway).
- **Short messages aren't stuck behind a long one.** The game lets an addon prefix send
  only about one message a second once its burst is spent (a 42,725-byte dex was still
  going out after 110 s, where ChatThrottleLib's own 800 B/s would take about 60 s), and
  ChatThrottleLib retries throttled pipes in a fixed order, so a dex at `BULK` held back
  every `NORMAL` summary, request and heartbeat until it ended. Long messages wait in
  `state.long`, first come first served, with at most one piece handed to
  ChatThrottleLib at a time; the next piece waits until every short message already
  given to AceComm (`state.short`) has reported back. One long message ends before the
  next starts, so a receiver never has two in its spool at once.

Before each piece the lock is checked; a long message meeting a lockdown is dropped
with the rest unsent (`send cut` in the log) and reported as refused, like a refused
piece, which also stops it. A piece ChatThrottleLib throws on counts as refused, so the
queue never sticks. Each piece's result reaches the caller as AceComm's would:
bytes sent so far, the whole size, and whether the game took it.

**Monitoring a transfer.** The log shows where a dex went wrong without the payload:

- `send` carries `pieces`; `sent` carries `sent` (bytes out when it ended) and `bytes`.
- While a dex is asked for, `CHAT_MSG_ADDON` whispers from the asked person under the
  prefix are tallied by marker (`Net.tallyPiece`: first, next, last, single, and the bytes
  after the markers), before AceComm joins them.
- `recv` of a `D` carries `announced` (the `W` size) beside `bytes` (what arrived),
  `pieces` (raw pieces counted), `restarts` (extra first pieces, i.e. a second transfer
  began before the first ended) and `seconds` since the `W`.
- An unreadable `D` or `B` carries `Comm.whyUnreadable`: the first `line` that fails out
  of `lines`, its `record` letter and `fields`, and `broken`, the letters on that line
  that aren't whole UTF-8 (`Comm.brokenLetters`). Pieces missing shows as `bytes` below
  `announced` with fewer `pieces` than `announced` ÷ 254; a letter mangled in transit
  shows as `broken` above 0.
- A dex that never arrives logs `dex late` with what was counted of it.

### Sends that fail

AceComm's progress callback passes on the game's answer for each piece: `false` or a
result code other than 0 means refused. The callback can fire inside
`SendCommMessage`, so state is set before sending.

The lock is checked before sending, with the same test as guild announcements
(`Capture.chatLocked`: `InChatMessagingLockdown` or `IsEncounterInProgress`, a secret
answer counting as locked), because the game may drop a message during a lockdown
without reporting it. Ordinary combat outside an encounter or Mythic+ doesn't lock chat.
While locked:

- A broadcast (summary and version) is **owed** without being sent. A broadcast the game
  refused (either message) is owed too. It goes out on `ADDON_RESTRICTION_STATE_CHANGED`,
  `ENCOUNTER_END`, leaving combat, or the next one-minute tick, still respecting the
  30 s gap.
- Added friends aren't polled (`Q`).
- A `Q` answer is owed to its asker, as is one the game refused; owed answers go out on
  the same events and tick, and are dropped after 300 s. The version whisper that
  follows a first answer waits for the asker's next `Q`.
- A dex request (`R`) is ignored and not counted against the reply limits; the asker's
  own retry covers it. A dex transfer cut off part-way isn't resumed either.

Every `send` and `sent` log line carries `locked`; a held broadcast logs
`announce held`, an owed answer `answer owed`, an ignored request `dex held`.

### Store and rules

- Names are stored by one spelling (`Friends.normalise`): realm dropped, each word
  capitalised. Lua 5.1's `lower` / `upper` handle ASCII only, so Latin-1 letters
  (UTF-8 `\195` + `\128`–`\190`, skipping × and ÷) are mapped by hand; search uses the
  same folding.
- **Warlocks only.** A non-warlock sends nothing. A receiver ignores, and removes, anyone
  the guild roster (`GetGuildRosterInfo`'s 11th value) or group says is another class;
  an unreadable class is kept.
- Accepted: guild and group channels, and whispers from added friends or from someone
  whose dex was asked for. `B`, `C`, `U`, `X` and `H` follow the rule for `S`. Two windows
  widen it, each for one kind only: for 600 s a whispered `B` is also taken from anyone
  this copy whispered an `A` to (`Net.expect(name, seconds)`, `Net.accepts`' fifth
  argument `asked`), and for 120 s from the last piece of the answer a whispered `C`
  from anyone whose `A` this copy answered, if that sender is in `db.friends` when the
  `C` arrives (`Net.expectClaim(name, seconds)`, the sixth argument `answered`). See Trust. A `D` is accepted only from the
  person currently asked. Anyone may whisper `R` and get a dex (accepted by the user), and
  `Q` and `A` like `R`.
- Saved copies: every dex received is kept with the time it arrived and the sender's
  summary then; it is "up to date" while their latest summary has the same numbers.
- People never added and unheard for 30 days are dropped at login. Clean up removes
  nobody when the guild roster isn't loaded or any name is unreadable.

## Black Book (`BlackBook`, `BookNet`, `BookView`, `UIBook`)

### Model

- Posting fills the detail fields: `BookNet.details(target, info)` takes class, level,
  race and guild from the unit read (`Capture.readUnit`, when posting a target) or else
  from the poster's dex entry for the name, and `kills` and `last` from
  `BlackBook.killsOn`, which sums the dex's `deaths` (time `died`) and the `killers`
  `count` (time `last`) for that name; only deaths the recap named count, not `losses`
  from fights. `BookNet.post`'s third argument (a suggestion's class) fills only what
  `details` found nothing for. The "Level …" line of `BookView.playerLines` and
  `storyLines` reads the bounties' fields first (the newest row that has each) and the
  viewer's dex entry second.
- A bounty's identity is its poster and `id`. The id is the posting time in seconds
  since `BlackBook.EPOCH`, raised above the poster's highest known id, so two posts in
  one second differ and a reinstalled poster (whose counter would restart) can't reuse
  the id of an old trophy still held by friends.
- `BlackBook.post` refuses a bad name, yourself, a second open bounty of yours on the
  name (hand-posted or automatic) and a 16th hand-posted open bounty; a hand-posted row
  never carries `auto`. `openCount(book, poster)` counts hand-posted open rows only and
  `autoCount(book, poster)` the automatic ones, so the two limits are separate: `MAX_OPEN`
  (15) and `MAX_AUTO` (200). `withdraw` removes your own open bounty. `setReason(book, me,
  key, reason)` replaces (or, when blank, removes) the reason of your own open bounty and
  returns nil when nothing changed; `BookNet.setReason` prints the line and sends the row
  as a `U`, so receivers' `mergeRow` takes the new reason. `claim(book, name, claimer,
  now)` marks every open bounty on that name whose `posted` is earlier than `now`.
- `mergeBook(book, poster, rows, now)` applies a poster's whole book: an open bounty of
  theirs that the book no longer lists is removed (withdrawn); only the 15 oldest
  hand-posted open rows, the `MAX_AUTO` oldest automatic open rows and the 100 most
  recently claimed rows are taken (the limits are enforced on both
  ends, so one book can never push more than a full trophy list); a claim in the book is
  applied; a bounty known here as claimed stays claimed whatever the book says (reported
  as `stale`, which starts gossip); their trophies the book no longer lists stay.
- `mergeRow(book, poster, row, now)` applies one `U`: `"added"` (new here, or replacing
  a row that disagrees on `target` or `posted`), `"updated"` (reason or details changed),
  `"same"`, `"stale"` (held here as claimed; it stays claimed and starts gossip) or nil (a
  damaged row, a claimed row, one ahead of the clock, or an open row past that poster's
  limit for its kind: 15 hand-posted, `MAX_AUTO` automatic). `removeRow(book, poster, id)`
  applies one `X` to an open row only. `openRows(book, poster)` lists a poster's open
  rows, for the fingerprint.
- The poster is the authority on their own bounty: when a row of their book disagrees
  with the row held here on `target` or `posted` (a row first learned from someone
  else's `C`), the book's row replaces it, claimed or open. Otherwise such a row would
  be answered with gossip at every book, for ever.
- `BlackBook.ahead(row, now)`: a `posted` or `claimedAt` more than 10 minutes
  (`BlackBook.AHEAD`) after the receiver's `now` is refused, in a book row and in a
  `C`. `retain` keeps the newest trophies, so a row dated in the future would otherwise
  push real ones out and count as fresh news.
- Two claims on one bounty: the earlier `claimedAt` wins, ties go to the claimer whose
  name sorts first, so every client settles on the same one whatever order they arrive.
- `retain` keeps 100 trophies, dropping the oldest of other people's claims before any
  of your own. `dropStrangers` removes open bounties whose poster is not in
  `db.friends` (at load and on the one-minute tick); a book from that poster brings
  them back if they are listed again.
- `cleanName` cuts the realm (everything from the first dash) before it trims, so
  "Name -Realm" is "Name" and never a name with a trailing space.
- Every row read from saved data or the wire goes through one check (`cleanRow`): a
  whole id from 1 to 999,999,999, plain names (letters and at most one space, 48 bytes),
  a positive `posted`, a claim only as claimer plus a time later than `posted`, and a
  reason with tabs and newlines turned into spaces, control bytes, `|`, `{` and `}`
  removed, trimmed, cut to 40 bytes on a letter boundary. A row that fails is dropped.

### Automatic entries and Most Wanted

- `BlackBook.wanted(book)` gives `{ [target] = { posters, kills } }` over open rows with
  `kills` of 1 or more; a poster counts once per target (their largest `kills` when they
  hold two rows on it, which only an old merged book can give). The rule itself is one
  function, `isMostWanted(posters)` (`posters >= 2`), used by `isWanted`, the drop choice
  in `killed` and `BookView.targets`. `isWanted(book, target)` asks about one target in a
  single loop over the rows that builds no table. The unit tooltip returns at once when
  `hasOpen` finds no open row for the name, and only then calls `openFor` and
  `isWanted`. Every copy works it out from the rows it holds.
- `BlackBook.killed(book, me, target, now, details) -> bounty, how, dropped`: your own open
  row on the target (hand-posted or automatic; a hand-posted one stays hand-posted and
  keeps its reason) gets `kills + 1` and `last = now` (`"bumped"`); otherwise a new row
  with `auto = true`, `kills` the larger of 1 and `details.kills`, `last = now` and the
  cleaned `details` (`"added"`). `BookNet.details` fills `details.kills` from `killsOn`,
  which already counts this death (`Foes.died` runs before `ns.onKilled`), so a player
  added again after a withdrawal keeps the count your copy holds.
  When `autoCount` is at `MAX_AUTO`, the row dropped is your automatic open row whose
  target is not Most Wanted, with the fewest `kills`, then the oldest `last` (or
  `posted`), then the lowest id; with none to drop nothing changes (`"full"`). A bad
  name or yourself is `"name"`.
- `BlackBook.backfill(book, me, db, now) -> updated`: on your open rows that have deaths
  at that player's hands, `kills` becomes the larger of the row's and the dex's count and
  `last` the later of the two (it never lowers a count). It adds no rows: past deaths
  were saved without where they happened, so the backfill cannot tell an open-world
  killer from a battleground or instance one, and nothing from those is ever added by
  itself. Remembered killers stay suggestions. Fight `losses` count for nothing.
  The counts come from `BlackBook.tally(db)`: one pass over `db.players` (`deaths`, time
  `died`) and `db.killers` (`count`, time `last`) that cleans each name once and gives
  `{ [name] = { n, last } }`; `killsOn(db, target)` reads the same table. A dex of 3,000
  players is one pass, not one pass per name.
- **`BookNet` on `ns.onKilled`.** With `openWorld` true and `settings.bookAuto` not
  false it calls `killed` with `BookNet.details` for the name (the killer's class fills a
  missing one), at the server time of the death (`now()` less the seconds since `at`).
  With the switch off `killed` is not called at all: no row, no bump; the death still
  feeds suggestions through `db.killers` and `deaths`. A dropped row goes out as an `X`
  first, then the added or bumped row as a `U`, both on the same path as a post, so a
  receiver at its automatic limit has room for the new row. `"added"` prints
  "Black Book: <name> killed you. Added." whatever "Black Book messages in chat" says,
  like your own post; a bump prints nothing; `"full"` sends nothing.
- **Nearby alert.** `BookNet.onSeen` listens on `ns.onSeen` and passes the row's name to
  `BookNet.near(name, unit)`, the one path for both parts below. Both parts need
  `UnitCanAttack("player", unit)` to read true (through `Capture.call` and
  `Capture.readable`) and the unit's faction to read plainly and differ from yours
  (`Capture.otherFaction`: a duel partner can be attacked but shares your faction); a
  hidden, false or unreadable answer takes the safe side and does nothing. The hook is a
  hot path: the name is cleaned once, `BlackBook.hasOpen` (one loop, no allocation)
  returns at once for a name with no open row, and only then are the unit's API values
  read. First, when your own open row for the name lacks `class`, `level`, `race` or
  `guild` and the row has not been tried in 300 s (memory only, per row),
  `Capture.readUnit(unit)` is read, the name must match the row's, `BlackBook.fill` sets
  only the missing fields and, if it changed any, the row goes out as a `U` through
  `changedRow`. This runs with `bookNear` off. Then it alerts when
  the name has an open row, `settings.bookNear` is not false, `Capture.openWorld()` is
  true, the unit is an enemy (can be attacked, other faction) and 300 s have passed since
  the last alert for that name (memory only, per name; the gap starts only when an alert
  is shown, not when one is held back). The alert prints `BookView.nearLine` of the name's
  `BookView.targets` group (not through "Black Book messages in chat", which it ignores)
  and, with `settings.sound` on, plays `SOUNDKIT.RAID_WARNING` (fallback id 8959) with
  `pcall(PlaySound, ...)`, the way the bounty horn is played. `BookNet`'s tick forgets
  both gap tables after 300 s. Log: `book` `near` with `name`, `unit` and `result=alert`,
  only when an alert is shown (held-back sightings are not logged); `filled` with the
  target and row id.
- **Backfill at load.** When `db.blackBook.backfilled` is not true and the player's name
  is readable, `BookNet`'s start sets the flag and then runs `backfill` once (the flag
  first, so a run the client cut off is never repeated at every login), and marks the
  book dirty when a count changed, so it goes out once as a whole `B` (no `U` per row, no
  chat line). It does not read `settings.bookAuto`: it adds nobody. With no readable
  name the flag stays unset and the next load tries again.
- `onBook` and `onRow` never print "wants the soul" for an automatic row.
- A poster's line shows the kill count on the right ("killed you ×N" on your own,
  "killed ×N" on another's) and the reason under it through `BookView.shownReason`, which
  drops a leading "killed you ×<digits>" (then spaces and one of `-`, `–`, `:`, `,`):
  older bounties posted from a suggestion stored the count as their reason. Display
  only; the saved row keeps it. `BookView.suggestionReason(row, typed)` is the typed
  reason, else nothing for a `source == "fights"` suggestion (its count already travels
  in `kills`), else the suggestion's own reason.
- **Size.** A full book of 15 hand-posted rows (40-byte reasons) and 200 automatic rows
  encodes to about 21,000 bytes with likely values (12-letter names, 24-letter guilds,
  8-digit ids and times, two-digit kills): about 105 s at `Net.transferTime`'s rate,
  longer when several people are answered at once. With the largest value in every field
  (9-digit ids, times and kills, level 255, 48-byte names and guilds) it is 37,153 bytes;
  a test holds that worst case under 37,500. The window for a whispered `B` after an `A`
  is 600 s, not 120 s, because such a book shares the send throttle and can take longer
  than two minutes to arrive.

### Wire

`B` is a header line `B<tab>1` and one line per bounty, the sender being the poster:

`<id> <tab> <target> <tab> <posted> <tab> <reason or empty> <tab> <claimer or empty> <tab> <claimed time or 0> <tab> <class or empty> <tab> <level or 0> <tab> <race or empty> <tab> <guild or empty> <tab> <auto 1 or 0> <tab> <kills or 0> <tab> <last time or 0>`

A line has 13 fields. Absent text is empty and an absent number is `0`; a level, kills
or last time that is not a whole number is sent as `0`, and kills above 999,999,999 are
sent as 999,999,999. `Comm.bookLine(row)` builds one line, or nil when the row can't be
encoded. The decoder reads 6 or 13 fields and reads any other count, a non-number in a
number field, or an auto flag other than `0` or `1` as an unreadable book; empty text
and `0` become absent fields. The details are checked again by `BlackBook` when a book
is merged.

It lists the poster's open bounties and their bounties claimed in the last 14 days. An
empty book is the header alone, and means "I have none".

`U` is `U<tab>1<tab>` and one book line (13 fields, all of them) on the same line:
one open bounty of the sender's own. `X` is `X<tab>1<tab><id>`: the sender withdrew that
bounty. `A` is `A<tab>1`. `H` is `H<tab>1<tab><count><tab><sum>`.

**The fingerprint** (`Comm.bookHash(rows) -> count, sum`) is computed the same way by the
poster over their own open rows and by a receiver over the poster's open rows it holds
(`BlackBook.openRows`): every row with no `claimedBy` whose `Comm.bookLine` is not nil
counts; for each such line `s` is the sum over its bytes of `byte(i) * ((i % 251) + 1)`
mod 999,999,937, and `sum` is the total of those mod 999,999,937, so row order does not
matter. Because it hashes the wire line, it covers exactly what travels (id, target,
posted, reason, details, `auto`, `kills`, `last`) and a value the wire caps (kills) or
drops (a fractional time) gives the same line on both ends. Claimed rows are left out:
claims travel by `C` and gossip. A count of 0 is sent too: that is how the withdrawal of a
last bounty reaches someone who was offline.

`C` is one line:

`C <tab> 1 <tab> <id> <tab> <poster> <tab> <target> <tab> <posted> <tab> <claimer> <tab> <claimed time>`

- **Times** are whole seconds since `Comm.EPOCH` (1 January 2026 00:00 UTC, the same
  number as `BlackBook.EPOCH`; a test holds them equal). Unix time is about 1.8 billion
  and breaks the 999,999,999 number rule; the offset fits until 2057. A time of 0 or
  less is unreadable.
- A row or claim that can't be encoded (no name, an id or time out of range, half a
  claim) is left out, never sent damaged. A message with any malformed line is
  unreadable as a whole.
- `Comm.VERSION` stays 1. A copy without these kinds drops them in
  `Net.OnCommReceived` at `not handlers[kind]`: it writes a `not accepted` log line (if
  its log is on) and returns before decoding, so nothing errors and nothing reaches
  chat. That path is the same in `v1.10.1`.
- Clients use `GetServerTime()` for posting and claim times when it gives a readable
  number, otherwise `time()`, so two clients' clocks don't decide whether a claim came
  after its bounty. A soul named late is claimed at the time of the kill (`ctx.time`).

### Sending

Three ways to keep friends' books current were weighed:

- **Send the whole book on a timer.** Simple, but a full book is about 21,000 bytes, and every
  warlock would send it to the guild every 15 minutes and at each login. The traffic
  grows with the list, so it is not used.
- **Send each change as it happens, plus a small fingerprint of the sender's open rows
  to find who is behind.** A new or changed bounty goes out once as one small message.
  The fingerprint rides with the usual heartbeat, so traffic stays small however long
  the list is, and a copy is "behind" exactly when its rows for that poster give a
  different fingerprint, not when a timer guesses so. This is what is built.
- **Numbered revisions, catching up with only the missing changes.** It sends the least
  on a catch-up, but every copy would have to keep a change history, and a reinstall
  resets the counter. A full catch-up is rare, so the extra state is not worth it.

Everything goes through `Net`'s `send`, so the Friends rules hold unchanged: warlocks
only, the accept rules, the per-piece result check, the hidden "No player named" line
for whispers.

| What | When |
|------|------|
| `U` to guild and group | at once on a post, a reason change, an automatic entry or a kill counted on an open row |
| `X` to guild and group | at once on a withdrawal, or an automatic row dropped for room |
| `H` to guild and group | after every summary broadcast (`Net.hooks.announce`, whatever its reason: login, newcomer, heartbeat, group, claim, retry); a dirty book goes out first, and while a dirty book may not go out yet (its 300 s gap, or refused) that announce sends no `H` |
| `H` by whisper | with every `Q` answer (`Net.hooks.answered`) |
| `A` by whisper | to a poster whose `H` differs from the rows held here, unless that `H` is settled (below); at most once per poster per 60 s, not during a chat lock |
| Book by whisper | to a warlock who sent `A`, not during a chat lock (the asker asks again at the next `H`): one answer in flight per asker, then 30 s before that asker is answered again; to people not in `db.friends`, one answer in flight at a time and 10 s between answers to different people. Friends are not held back by each other or by a stranger |
| Book to guild and group | only when the book is dirty: on the unlock events and the one-minute tick, at most once per 300 s |
| Claim | at once to guild and group, and by whisper to each added friend heard in the last 10 minutes |
| Gossip | a `C` on the channel a stale book or `U` came in on, 1 to 5 s later (by the sender's name, so answers spread out), at most once per bounty per 300 s counted from this client's own gossip, and not within 6 s of a `C` for that bounty sent or heard here |

- `Capture.chatLocked` is checked before every send. A `U` or `X` held by the lock or
  refused by the game marks the book **dirty**; a dirty book goes out once as a whole `B`
  when sending is possible, which stops every guildmate asking by whisper at once. The
  announce hook sends the dirty book before the `H`, and sends no `H` while the book is
  still dirty: an `H` that describes rows listeners were never sent would make every one
  of them whisper `A` at once, and the poster whisper that many whole books.
- **An answer in flight.** A whole book can take over a minute to send, and the asker asks
  again at every `H` it still disagrees with. `onAsk` keeps the answer in
  `state.answering[name]` (`{ started, ceiling }`, the ceiling `Net.sendCeiling` of the
  message, like a dex transfer) until the send callback reports the last piece through
  `Net.sendOutcome`; the tick never forgets it. While it is in flight a further `A` from
  that asker is refused; after `"ok"` the 30 s gap (`state.answered`) starts. After
  `"failed"` nothing is remembered, so the next `A` is answered. Askers not in
  `db.friends` share one more limit, the way `Net.maySendDex` limits dex transfers: one
  answer in flight (`state.strangerFlight`) and 10 s between the starts of answers to
  different people (`state.lastStranger`). A refused `A` logs `ask heard` with `result`
  `in flight`, `answered lately` or `busy`.
- A claim held or refused is kept (up to 50) and sent on the unlock events and the tick,
  as a dirty book is. Owed claims live in memory:
  after a reload a claim of someone else's bounty reaches the poster through gossip
  instead.
- A claim never re-sends the book, whether you claimed your own bounty or heard a friend
  claim it: the `C` carries it, and both ends leave claimed rows out of the fingerprint.
- **Catching up.** A friend who was offline, or missed a `U` or `X`, hears the poster's
  next `H`, finds a different fingerprint, whispers `A` and is answered with the whole
  book, which `mergeBook` applies as before (withdrawals included). A fresh `U` prints the
  "wants the soul" line only when it is new here, not `auto`, and posted in the last 10
  minutes.
- **No endless asking.** The two ends can hold different rows for good (a row the
  receiver refuses as ahead of its clock or over the limit; a claim the poster refuses).
  After a whispered `B` that answers its `A`, the receiver remembers the `H` value that
  made it ask (`state.askedFor[name]`, kept up to 600 s) as `state.settled[name]`; after
  any other `B` it remembers the last `H` heard from that poster (nothing when no `H` was
  heard yet). While that poster keeps sending the settled `H` it does not ask again,
  whatever its own rows give. A new `H` value asks again, also one heard while the answer
  was still arriving: that answer describes the older value.
- **Gossip** is how an offline poster learns of a claim: their next book or `U` lists the
  bounty as open, and everyone who knows better answers with the claim. Only gossip
  this client sent itself starts the 300 s wait. A claim it sent or merely heard holds
  gossip back for 6 s (just over the 5 s spread, enough to let one answer stand for
  all): a poster who logs in a minute after the claim still gets an answer.

### Trust

These are friends, so the rule is simple. A `B`, `U`, `X` or `H` is about the sender's own
book: the poster is the sender, never a field, so nobody can add, change or withdraw
another poster's bounty.

Any warlock may whisper `A` and gets your whole book; that opens nothing for a `B` from
them. Once the answer's last piece is reported sent (`"ok"`), a 120 s window opens in
which a whispered `C` from that asker is accepted (it opens there, not when the `A` is
answered, because the asker can only send its `C` after the whole book has arrived), but only when the asker is in `db.friends` (a guild or group warlock heard
before, or an added friend) at the moment the `C` arrives: that is the gossip of a
guildmate who saw your book list a bounty they know was claimed while you were offline.
A stranger who asked is refused, so an `A` can't be used to put a claimer on your
bounty. Asking (`A` sent) opens a separate 600 s window for a whispered `B` from that
poster only; it never admits a `C`. A `C` is taken from any accepted sender, whether they name
themselves as the claimer (a claim) or someone else (gossip), when the bounty is known
here, or its poster is the sender or someone in `db.friends`. A claim on a bounty of
your own that you don't hold (withdrawn, or lost with the saved data) is ignored. So is
a `C` that names you as the claimer: you know your own claims, and nobody else can make
a trophy yours (one that repeats a claim you hold only holds gossip back). The
claimed time must be later than the posting time, and neither time more than 10 minutes
ahead of this client's clock. A false claim can therefore only come
from a friend, and the earliest-claim rule keeps every client on the same answer.

### After a claim

`BookNet`'s `onCatch` hook runs for a recorded player claim: it folds the dex name with
`Friends.normalise`, claims the matching open bounties, prints one line, sends a `C` for
each, and runs `ns.onBounty` as `"claimer"`. A claim heard from someone else prints one
line and runs the hook as `"poster"` or `"witness"`, once (`told`), and only when it is
news (see Hooks). Several claims that are news in one book print one line together
(`BookView.friendsClaimed`), as several fresh posts do; the hook still runs for each (a
book comes only from its poster and your own messages are dropped, so these are always
`"witness"`). `Capture` turns the hook into the bounty popup and its sound (see "The
bounty popup" under Popup effects). Log category `book`: `start`, `post`, `post target`,
`withdraw`, `reason`, `row sent` / `row held` / `row refused` (with `what` post, reason
or withdraw), `book sent` (a dirty book), `book refused`, `hash sent`, `hash whispered`,
`hash held` (an announce whose dirty book could not go out), `hash heard` (with a
`result`: same, settled, asked lately, locked or ask), `ask heard` (a refused `A`),
`book whispered`, `row heard`, `gone heard`, `merge` (with what changed), `claim`,
`claim sent`, `claim owed`, `claim not sent`, `claim heard` (with `via` claim or gossip
and a `result`), `gossip`, `killed` (an automatic entry: `result` added, bumped or full,
and the `dropped` target), `near` (an alert shown), `filled` (details added to your
row), `backfill`, `bounty hook`, `hook failed`, `tidy`. `Net` logs the `send`, `sent`
and `recv` lines for `B`, `C`, `U`, `X`, `H` and `A` like every other kind.

### Enemy lists (`EnemyLists`)

Three more suggestion sources read other addons' saved tables. They are **read only**:
nothing is ever written into another addon's table, and nothing read is stored in
`SoulDexDB` (a posted bounty keeps the name and reason like any other).

- The tables are looked up when suggestions are built, never at file load: the other
  addon may load after SoulDex. A global that is missing or not a table gives no rows.
- Every level is type-checked and each addon's whole walk runs under `pcall`, so another
  addon's change of format, or a table that errors when read, gives no rows and no
  error. `BlackBook.suggestions` calls each source under `pcall` as well.
- Each addon's rows are capped at 200 (strongest and newest first) and cached for 30 s
  (`EnemyLists.rows`), because the Black Book redraws often and Spy's table can hold
  thousands of players. Log `book enemy list read` when an addon's row count changes.
- Every name goes through `BlackBook.cleanName` (letters, at most one space, 48 bytes);
  a name that fails is skipped.
- `cleanName` drops everything from the first dash as a realm. In Naughty or Nice and
  Kill on Sight a name with a dash is therefore taken only when the part after the dash
  is your own realm (`EnemyLists.listName`, compared without spaces and dashes;
  `GetRealmName` unreadable: skipped). Anything else is skipped: it could be a two-part
  name written with a dash, and its first part alone is a different player.

| Addon | Global | Shape read | Rows |
|-------|--------|------------|------|
| Spy | `SpyPerCharDB` | `KOSData[name] = timeAdded`; `PlayerData[name] = { class, loses, time, isEnemy, reason = { [reasonText] = true or text or { text = ... } } }` | Each `KOSData` name: "Spy: Kill on Sight", or "Spy KoS: <text>" (a typed text before a reason's own name), weight 1, `when` the time added. Each player with `loses` of 1 or more: "Spy: killed you ×N", weight 2, `when` its `time`. A player marked `isEnemy = false` is skipped |
| Naughty or Nice | `NaughtyOrNiceDB` | `lists.naughty[key] = { name, classFile, isEnemy, note, added }` | Entries with `isEnemy == true`, by `entry.name`: "Naughty or Nice list", or "Naughty: <note>", weight 1 |
| Kill on Sight | `KillOnSightDB` | `scopes[scope].entries[guid] = { name, class, reason, at }` | Every scope's entries, by `entry.name`: "Kill on Sight list", or "KoS: <reason>", weight 1 |

Spy's keys on this client are "First-Last" (a dash between the two name parts, no
realm), so the first dash becomes a space before the name is cleaned. Spy's account-wide
`SpyDB` is not read. Weights put SoulDex's own "killed you" (3) before Spy's (2) before
any list (1) when one name comes from several sources.

### Window

The Black Book is the seventh tab, `"Black Book"` in `UI.TABS` and in `db.window.tab`.
Seven tabs only just fit: the row has 349 px (`TAB_ROOM`, the window less its left
padding and the 24 px kept clear of the resize grip), and the Me tab grows with a
browsed friend's name. `UIFormat.tabWidths(labelWidths, room, gap)` gives each tab its
label plus 14 px (at least 34) and, while the row is too wide, takes a pixel of padding
from every tab at once, down to 6 px; `UI` re-measures the labels on every draw. The load
hook reads a saved Friends tab with `db.window.friendsMode = "book"` as the Black Book
tab and drops `friendsMode`, so a window saved with the Black Book showing on Friends
reopens on it. `BookNet` redraws the window when a book changes while Friends
(its Bounties view) or the Black Book is showing. `UI` draws the **Wanted** / **My
claims** buttons where the view buttons sit
(`db.window.bookView`: `"mine"` or nil, read through `BookView.view`; `UI.setBookView`
saves it, `UI.showBook` clears it). The My claims label is
`BookView.claimsLabel(UIBook.claimCount())`. `UI` hands the body to `UIBook.draw`;
`BookView` builds every row. A suggestion is posted on the second click on the same row
(`armed`), cleared by any other click, a tab change or the window closing. A row's left
text is anchored to its right text, so a long right text would leave the name no room:
`BookView.cut` shortens a right text that holds a name to 12 characters
(`NAME_SHOWN`) and `shortReason` a suggestion's reason to 22, both ending in "…"; the
bounty is posted with the whole reason. The board is always your own, also while
browsing a friend's dex.

`UI.showBook` (`/souldex bounty`) can be called from any state of the window, so it
clears what `UI.selectTab` and the "« Friends" button clear: the search (a search
result's card is otherwise kept while its search lasts, and would sit over the book),
the open card, the armed suggestion, the Show and Group choices and the browse state
(`state.dex`, `owner`, `compare`, `savedAt`). It also opens the Wanted view.

**Layout.** `UIBook` builds once: on the left the list and, under it, the limits list
(`BookView.limitRows`, 37 px); on the right the info list (player and story lines), the
add panel (`parts.add`: the "ADD A BOUNTY" header list, the name box with **Post**, the
reason box, the suggestions list), the footer list (`BookView.footer`, as tall as its
wrapped line, at most 40 px), the top row (`parts.top`: **« Back** and the status text
from `BookView.status`, a fixed frame outside the scrolling list, so it never scrolls
away from its button; the info list starts `BookView.TOP_H` below it in the player
panel), **Edit reason**, **Withdraw**, the edit box and **Save**. Each draw shows the parts one panel needs and sets the info and suggestion
lists' heights (`UIList`'s `setHeight`) so they stop above the footer or the buttons.
One `UIList` row field serves it: `height` (a row taller or shorter than the list's
row height: the 6 px gap in My claims).

**One row per target.** `BookView.targets(book, me, db)` groups the open rows by
target: `rows` newest first, `mine` (your own open row, the lowest id if there were
ever two), `posters` (distinct posters), `wanted`, `killers` and `kills` from
`BlackBook.wanted`, `class` from the first row that has one, else your dex, and
`newest`. The dex classes come from one map of the dex (`BlackBook.dexEntries`), built
only when a group has no class and only once per call. `UIBook.draw` calls `targets` once
and passes the list to `pick` and `wantedRows` (their last argument; each builds it
itself when called without). Most Wanted groups sort first by `killers`, then `kills`;
the rest by `newest`, then name. In the Wanted view `UIBook`'s `state.selected` is a
target name, and `BookView.pick` returns its group; each draw re-picks, so a name whose
rows are all claimed or withdrawn stops being selected. `state.mine` is the key of the
group's `mine`: **Edit reason** and **Withdraw** act on it and are hidden without it.

**One claim per soul.** `BookView.claims(book, db)` groups the trophies by target,
claimer and claim time (the claim key `target/claimer/claimedAt`; names hold no "/"),
newest claim first, each with its trophies (`rows`, newest posted first) and a class
from a trophy or the dex name map passed in. The My claims draw builds that map once and
the claims once, and passes them to `claim`, `mineRows` (each row takes its claim's
class, so a row and its story agree) and the story's dex entry. In My claims `state.selected` is a trophy key
(`BlackBook.key(poster, id)`, so each row marks only itself) and `BookView.claim(book, key, claims)` maps a
trophy key or a claim key to its claim. `BookView.mine(book, me)` splits the trophies
into those you posted and those you claimed for someone else; `mineCount` is their sum.
A change of view clears the selection.

**Editing a reason.** **Edit reason** sets `state.editing` to `state.mine`, puts the
reason as shown (`BookView.shownReason`, so a hidden "killed you ×N" start never
appears and a bounty showing no reason opens an empty box) in the edit box, redraws so
the box is shown, and only then focuses it (a hidden box would not keep the focus).
Saving stores what the box holds. Enter or **Save** calls
`BookNet.setReason`; Escape, **« Back**, a list row, **Withdraw**, a suggestion, a view
or tab change (`UIBook.reset`) and closing the window end the edit without saving.
`draw` ends it when `state.mine` is no longer the key being edited. The posting boxes
are never involved.

The boxes never take focus by themselves, and a click on a row, **« Back**,
**Withdraw** or a suggestion clears it from all three: a list row is not an edit box,
so the game would otherwise leave the keyboard in the box and the next key press would
type there instead of reaching the game.

## Diagnostic log

`Log` (pure) formats and caps; `DebugLog` (game) keeps `SoulDexLog = { enabled, lines }`.
At most 15,000 lines; past that the oldest 1,000 go at once. Default on in alpha, `dev`
and untagged test builds (`v1.7.0-21-g8f60850`), off in betas and releases; the
player's choice overrides. Off, nothing is written and the log-only events are ignored.
A line is `<clock> <uptime.ms> <cat> <msg> key=value ...`. Secret values are written
`<secret>`, never turned into text; another player's whisper text is never kept; GUIDs
are cut to their last two parts; message contents are reduced to kind and size.
Categories include `sess`, `cast`, `ask`, `bag`, `shard`, `rec`, `pop`, `tip`, `pvp`, `book`, `net`
(`start`, `announce`, `send`, `sent`, `recv` with a `result`), `ui` (`fold`, `all zones
step`, `show` with every Show choice's count). `rec` "known name, new kind" marks a claim
that started a second soul for a name. Tooltip lines are
throttled to one per shard or unit every 5 s. The log is the main tool for working out
in-game problems: after the player reloads, read `SoulDex.lua` in the character's
`WTF/.../SavedVariables` folder.

`/souldex log perf` works with the log on or off. It times what a claim costs in
totals (`dex:changed()`, then the unique count, score, milestone list and Friends
summary, five times over with `debugprofilestop`), the garbage that leaves
(`collectgarbage("count")`, so other addons' garbage in the same moments counts too),
and SoulDex's memory (`UpdateAddOnMemoryUsage`, then `GetAddOnMemoryUsage`). It is a
worst case: a real claim recounts less (see Totals kept between claims).

## Themes

`Themes` holds the palettes. `UIFormat.COLORS` is the one colour table every file reads;
`UIFormat.applyTheme(id)` refills it in place and rebuilds the accent-tinted star. The
painting helpers in `UIList` (`textColor`, `fill`, `tint`, `gradient`, `backdrop`) take a slot
name or a hex colour: a slot is remembered (weak-keyed) and `UIList.repaint()` paints it
again; a hex paint forgets it. So a control painted by slot name follows theme changes
by itself; one painted with a literal hex does not. `UI.setTheme(id)` saves, refills,
repaints and redraws. Rarity, class, browse-blue and amber are hex on purpose.

## Window internals

- A row's hover fill sits on the `HIGHLIGHT` layer, which the game draws above the row's
  text, so it is blended with `ADD`: an opaque fill there blanks the hovered row.
- Point offsets are in the window's own scaled units; resizing converts them so the
  dragged corner stays put on screen.
- The game font lacks ★ ☠ ✓, so markers are textures (`UIFormat.MARKS`). A typed `|`
  starts an escape code, so search text doubles it before display.
- A texture can't be 0 px wide: an empty progress bar draws nothing.
- Gradient calls differ by client; where neither works the texture is filled flat.
- The "No guild" row's value contains `~`, which a guild name can't.
- The options' Settings page uses the game's global `Settings` table; SoulDex's own
  module is `ns.Settings`.

## Popup effects

The new-soul popup can play an arrival (`db.settings.arrival`: **Capture**, **Cast and
reel**, **Trace and pull**, **Vortex** or **Circle and dive**, saved as `circle`) and carry **drifting motes**
(`db.settings.motes`). `ToastFx` decides everything about them (which rank gets what,
every timing, and at time `t` where each part is, how large and how bright) in bar
space: 330 × 54, origin top-left, y downward, the emblem's centre at (31, 27).
`ToastDraw` only asks `ToastFx` and places textures; `Toast` runs the clock.

**Plans are data.** `ToastFx.plan(arrival, rank, showing)` returns a table describing one
arrival at one rank: the common fields (`kind`, `rank`, `emblemIn`, `open`, `openTime`,
`done`) and only the parts that arrival has (`tile`, `linear`, `edge`, `embers`,
`innerGlow`, `glowSize`, `sparks`, `ring`, `wash`, `tracer`, `arcs` with `turn` and
`arcAlpha`, Circle and dive's `souls` with `launch`, `spread`, `join`, `orbit`, `spin`,
`dive`, `diveTime`, `diveSpin` and `glowFrom`, and the bounty plan's `seal`, `echo`, `rain` and `hold`). Each `ToastFx.…At` function answers nil for a plan without its part, so
`ToastDraw.update` draws every part for every plan and hides a part on nil; neither
`ToastDraw` nor `Toast` looks at `plan.kind`. `Toast.state().arrival` reports it.

**Frame structure of the new-soul popup:**

- `holder`: a plain frame at the popup's position. It carries the scale (so every effect
  scales with the popup size), the alpha, the `OnUpdate` clock and the slide. It is not
  clipped, so lights can fly in from beyond the bar's right end.
- `holder.glow`: a child frame set one level below `holder`, holding Capture's round
  glow. The glow is wider than the bar is tall and passes into the rank-up bar's space,
  so it sits on its own low level; the rank-up frame is set one level above `holder`,
  which keeps the glow beneath it.
- `holder.reveal`: clips its children. Its width is `ToastFx.revealAt(plan, t)`, so the
  bar unrolls left to right. A frame or texture can't be 0 px wide, so it is hidden
  while `revealAt` is nil (the bar closed). For a plan with a `tile` (Cast and reel,
  Trace and pull) it is 54 px wide from `t = 0`, so the emblem's square tile shows first
  and the bar unrolls from its right side.
- `holder.body`: the backdrop frame with the popup's textures and text, 330 × 54,
  anchored to `holder` (not to `reveal`), so it stays put while `reveal` uncovers it.
  `holder.icon`, `.title`, `.name` and the rest point at `body`'s parts.
- `holder.ghost`: the bare emblem at the emblem's place on `holder`, scaled in as
  `ToastFx.ghostAt` says, shown until the bar is fully open (then `body`'s own emblem is
  in the same place).
- The glow's white core (the flare) and the ghost are textures on `holder`.
- `front`: a child frame one level above `body`, not clipped. It holds the bright
  unrolling edge and its core, so both sides of the edge glow over the bar instead of
  half of it being covered, and the lights, so Capture's lights can fly in from beyond
  the bar's right end and the soul that Cast and reel and Trace and pull pull back
  crosses the open bar over it rather than under its opaque backdrop.
- `holder.clip`: a child frame at the same level as `front` that clips its children to
  the bar's 330 × 54. It holds the parts that must stay inside the bar: the ring (which
  grows to about 260 px across around the emblem), the two sparks (one sits at the bar's
  right end), the two tracers, the arcs and the second ring (`echo`).
- The seal is a texture on `front`, above the lights, so it is not clipped while it
  drops onto the emblem from three times its size.
- Embers, motes, the rank 7+ inside-edge glow and the wash are on `body` below its text,
  so they are clipped with it.

**Parts of the newer arrivals**, each drawn from its `ToastFx` answer:

- Sparks (`sparkAt(plan, 1 | 2, t)`): two untinted `glow.tga` textures on `holder.clip`,
  centred at the given point and size.
- Ring (`ringAt`): one tinted `ring.tga` on `holder.clip`, centred on the emblem. The
  file's circle has radius 28 of 64, so the texture is drawn `size × 64 / 56` px across
  and the visible circle is the `size` `ToastFx` gives.
- Wash (`washAt`): one flat white colour texture (`SetColorTexture(1, 1, 1)`, set once
  when it is made) on `body` (layer `BORDER`, under the emblem and the text) inside the
  1 px border, `ADD`-blended once at creation. Each start tints it with `SetVertexColor`
  like every other tinted effect, so its colour never touches the blend mode.
- Tracers (`tracerAt`): two tinted `light.tga` streaks plus two untinted heads a quarter
  of the visible length, on `holder.clip`, 2 px tall, centred on the top border
  (y = 0.5) and the bottom border (y = 53.5). They use the lights' row crop mirrored left
  to right (`SetTexCoord(1, 0, …)`), so the bright end leads to the right. The tracer
  runs over the bar's opening time (`tracer.time = openTime`). With `p` the share of that
  time gone and `L` the tracer's length, `u = (276 + L) × p`; the head (right end) is at
  `54 + min(276, u)` and the tail at `54 + max(0, u - L)`. `tracerAt` returns the head's
  x, the visible length (head minus tail) and alpha 1, or nil outside the opening or
  while the visible length is under 1 px. So the line grows out of the tile, its head
  runs ahead of the fill's edge (which is at `54 + 276p`), and it shrinks into the
  meeting point as the fill completes.
- Arcs (`arcsAt`): four tinted `arc.tga` textures on `holder.clip`, each 50 × 50 centred
  on the emblem (the visible circle about 44 px across, just outside the 38 px emblem).
  Arcs 1 to `count` are shown, arc `i` turned with `SetRotation(angle + (i - 1) × 2π /
  count)`; the rest are hidden. They keep turning through the hold and fade with the
  popup's alpha, and are hidden when the popup hides.

- Souls (`souls`, `soulAt`, `heading`): Circle and dive's skulls, on `front` so they can
  fly in from beyond the bar's right end: six untinted `skull.tga` textures, six tinted
  `glow.tga` behind them and 48 tinted `glow.tga` trail dots (eight a soul), the most
  any rank needs. `ToastFx.souls(plan, random)` makes one record a soul (`index`,
  `start`, `x0` 348 to 372, `y0` 4 to 50, `bend` 8 to 16 px either way), with
  `start = launch + (index - 1) / souls × spread`. `ToastFx.soulAt(plan, soul, t)`
  returns x, y, depth and alpha, or nil before the soul's start and after the landing
  (`dive + diveTime`). The soul's place on the ring is the emblem's centre plus
  `radius × (cos a, sin a)` with `a = -(spin × t + diveSpin × u²) + (index - 1) × 2π /
  souls`, `u` the share of the dive gone and `radius = orbit × (1 - u)²`; y grows
  downward, so a falling angle turns anticlockwise on screen. With `q` the share of
  `join` gone since the start and `e = q²(3 - 2q)`, the soul is `e` of the way from its
  launch point to its moving place, plus `bend × sin(πq) × (1 - e)` on y, so it meets
  the ring already moving with it. Depth is `sin a × e`: 1 under the emblem, -1 over
  it. Alpha rises over 0.06 s and falls over the last 0.05 s. `ToastDraw` draws the
  skull `12 × (0.8 + 0.25 × depth)` px across at `alpha × (0.72 + 0.28 × depth)`, the
  glow 20 px on the same scale at 0.55 of that, and asks `soulAt` again for the eight
  moments 0.02 s apart before `t` to place the trail dots, each fainter than the last.
  A dot is at least 1.6 times as wide as the gap to the one before it (at most 26 px),
  so the trail stays one line while the soul flies in fast. `skull.tga` faces right;
  `ToastFx.heading(x0, y0, x1, y1)` gives the `SetRotation` angle for flying from the
  first point to the second (`atan2(y0 - y1, x1 - x0)`, the y flipped because the game
  turns anticlockwise with y upward), taken from the newest trail point to the skull.
  A plan with `glowFrom` starts its round glow at that time instead of at the first
  light's landing, and `flareAt` answers nil for it: the landing spark is its flare, so
  the emblem stays visible inside the ring. `ToastFx.lights` answers an empty list for
  it.
- Second ring (`ringAt(plan, t, 2)`): one more tinted `ring.tga` on `holder.clip`, drawn
  like the first from the plan's `echo` (`{ at, time }`). `ringAt(plan, t)` and
  `ringAt(plan, t, 1)` read `plan.ring`; a ring's own `time` replaces the usual 0.7 s.
- Seal (`sealAt`): one tinted `seal.tga` on `front`, centred on the emblem, drawn
  `size × 64 / 56` px across like the ring (the file's outer circle has the ring's
  radius). `plan.seal` is `{ at, drop, from, size, rest, pulse }`. From `at - drop` to
  `at` it shrinks from `from × size` to `size` (as the square of the share of the drop
  gone) while its alpha rises from 0 to 1. After `at` the size stays and the alpha
  settles from 1 to `rest` over 0.6 s, with `pulse × sin(2π × since / 1.6)` added
  (scaled in over the same 0.6 s). It is shown until the popup hides.
- A wash's own `time` replaces the usual 0.6 s (`plan.wash.time`).
- Falling embers (`plan.rain = { count, from, over }`): `ToastFx.embers` adds `count`
  embers after the edge's, each born at a random moment in `from` to `from + over`, at
  y = -4 and a random x from 8 to 322, falling 40 to 64 px and drifting up to 6 px
  either way over 0.9 to 1.5 s. They use the ember textures, on `body`, so the bar clips
  them.
- `ToastFx.holdTime(plan)` is the hold: the plan's `hold`, or 4 s.

**Textures** are made once per popup (32 lights with 32 heads, 40 embers and 16 motes,
the most any plan needs, plus the sparks, two rings, seal, wash, tracers, arcs and the
souls' skulls, glows and trail dots) and reused; each
start hides them all first, and the per-frame drawing creates no tables. They are white
files in `art/fx/` drawn with `ADD` blending and tinted with `SetVertexColor` in the
popup's title colour (`Toast.accent`'s second value: the soul's colour, the theme's
`TITLE` for an ordinary mob, the accent for a mastery star). Bright cores stay white: the
flare, each light's and tracer's head, the sparks and the edge's core. `light.tga` holds
the streak in rows 29 to 34 with the bright head at the left, so it is cropped to those
rows and travels left head first without rotating, the soul pulled back by Cast and reel
and Trace and pull included; each light is the tinted streak plus an untinted copy a
quarter of its length at the same leading end. `ToastFx.lightAt(light, t)` returns
x, y, alpha and the length to draw, and `ToastDraw` sizes each light and its head from
that length every frame. An ordinary light is drawn at its full `length`. A light marked
`inside` (the soul Cast and reel and Trace and pull pull back, starting at x = 324, and
its followers, starting at x = 330) flies over the open bar on the unclipped `front`
frame, so its drawn length is `min(length, 330 - x)` and it answers nil while that is
under 1 px: the tail never reaches past the bar's right end, and the light grows to full
length as it leaves it. Capture's and Vortex's lights keep their full length and start
beyond the bar's right end, before the bar has unrolled. A Vortex light takes 0.35 to
0.5 s and starts between 0.25 and `open - 0.1 - time`, so every one has landed by
`open - 0.1`, when the rank 4+ flare starts. `ring.tga` is a thin circle and `arc.tga`
one arc of the same circle, about 100 degrees, centred on the top, so rotating it about
its centre sweeps the arc round the circle. `seal.tga` is the same circle with a second
one inside it (radius 92 of 256), eight studs between the two, and eight thorns pointing
in from the inner circle; nothing is drawn inside radius 60, so the emblem shows through.
`edge.tga` is cropped to columns 19 to 45, a core about 5 columns wide, so the tinted bar
is drawn 26/5 times the plan's edge width; an untinted crop of columns 30 to 38 (8/5
times the width) lies on it as the white core. The inside-edge glow uses the same file
on four sides, mirrored and turned with `SetTexCoord` so the bright core lies on the
border. Motes are drawn twice their size across, because the soft disc's visible core is
about half the texture.

**Timeline.** Without an arrival the popup runs as it always has: 0.3 s slide and fade-in,
the band of light, 4 s hold, 0.5 s fade. With one there is no slide and no band of
light; until the hold starts the popup's alpha is `ToastFx.alphaAt(plan, t)` (1 from the
start for Capture, Vortex and Circle and dive, rising over `emblemIn` as the tile pops in for Cast and
reel and Trace and pull), and the 4 s hold starts at `ToastFx.holdStart` (the plan's
`done`: the bar fully open, or the pulled-back soul landing in the emblem), followed by
the same fade. Motes run from the moment the
popup is shown, under either timeline.

**A second popup while one is on screen** (arriving, holding or fading) replaces the text,
restarts the clock and runs the plain timeline with the bar open: replaying an arrival
would hide a bar the player is reading. Effects from the earlier arrival are stopped;
motes restart if switched on. `Toast.show`'s seventh argument, `fresh`, treats the popup
as not showing: the earlier effects are stopped and the chosen arrival starts from
`t = 0`. `Options.testPopup` passes it, so every sample (the Arrival arrows, the Drifting
motes switch, Test popup, the SIZE row, `/souldex test`) previews the arrival even when
it comes seconds after another; a sample has no name to read. `Capture` does not pass
it, so real claims keep the rule above.

**Edge glow and embers.** The bar opens on an ease-out, `open = 1 - (1 - f)²` with `f`
the share of `openTime` gone (a plan marked `linear`, Trace and pull, opens at an even
pace so the tracers stay just ahead of its fill). An ember at `x` is born when the edge
reaches it: `ToastFx` inverts the same ease (`f = 1 - √(1 - x / 330)`, measured from the
tile's right side for a plan with a `tile`), so embers leave the edge rather than trail
it. The rank 7+ inside-edge glow starts at `ToastFx.holdStart`, rises to full in 0.1 s
and fades out over 0.3 s; while the bar is still unrolling most of the inside edge is
clipped, so a glow then would not be seen.

**Fallback.** `ToastDraw.supported` returns false and a fixed reason when the frame has
no `SetClipsChildren` ("no clipping"), a texture has no `SetBlendMode` ("no blending"),
the effect textures were never made ("not attached"), or the plan has `arcs` (Vortex) or `souls` (Circle and dive)
and a texture has no `SetRotation` ("no rotation"); when an arrival or motes were asked
for, the popup is then plain with no effects. `Toast` passes the plan to
`ToastDraw.supported`, so only an arrival with arcs or souls needs rotation: Capture, Cast and
reel, Trace and pull and motes alone still play on a client that cannot rotate. Every `ToastDraw` call runs under
`pcall` from `Toast`; a failure stops the effects and leaves the bar open on the plain
timeline, so no error escapes `Toast.show` or `OnUpdate`. The rank-up popup has no
effects and keeps the plain timeline.

A client can reject a call the test stubs accept, and the owner would only see a plain
popup, so `Toast` keeps the first reason on the popup's run state: the refusal, or the
error text of the failed `attach`, `start`, `update` or `stop`. `Toast.state().failed`
returns it (nil when nothing failed). Each `Toast.show` clears it before trying again,
so a later clean start leaves it nil; an `attach` error stays, as the effects can then
never run. When the diagnostic log is on, the reason is written once as
`pop popup effects fell back` with `err=`, through `ns.log`, the logger `Capture` uses;
`Capture`'s `pop popup shown` line includes `Toast.state()` and so `failed` as well.
Nothing goes to chat.

### The bounty popup

`ToastFx.bounty(role)` builds the bounty plan (`kind = "bounty"`): the claimer's for any
role but `"poster"`, a lighter one for `"poster"`. It takes no rank and no setting, so it
is the same for every player; `plan.rank` is fixed at 8 only because the lights' sizes
are computed from it. It is not in `ToastFx.ARRIVALS`, so it can't be chosen or saved as
an Arrival and `ToastFx.plan` never returns it. It is made of Capture's parts (lights
from beyond the bar's right end, the glow and flare behind the bare emblem, the bar
unrolling behind an edge that sheds embers, the inside-edge glow for the claimer) plus a
spark and a ring at the stamp, the long wash, and the three parts only it has: the seal,
the second ring and the falling embers. Times, sizes and counts are in
[look-and-feel.md](look-and-feel.md#the-popups); in the plan the stamp is `seal.at`
(0.9 claimer, 0.7 poster), `open = stamp + 0.05`, `openTime = 0.4`, `done = stamp +
0.45`, and every light has landed by the stamp. `hold` is 5.5 (claimer) or 4.

`Toast.showBounty(card, emblem, rank)` shows it on the new-soul popup's frame (`card` is
`{ role, bounties, me, result, color }`; `rank` only sets how many motes drift). It
fills the texts from `Toast.bountyTitle`, `Toast.bountySub` and `Toast.bountyPoints`,
colours the bar with `Toast.BOUNTY` (`ff2d46`), hides the "PTS" label when the claim
earned nothing (`Toast.show` shows it again), ends the name at the body's right inset
instead of at the points text when there are no points (an empty points text has no
width to anchor to; both `Toast.show` and a bounty with points put the anchor back), and always starts the bounty plan from
`t = 0`, whatever `db.settings.arrival` is and whatever is on screen. The fallback is
the one above: a refusal or an error leaves a plain popup with the bounty's words and
colour on the plain timeline (4 s hold) and the reason in `Toast.state().failed`.
`Toast.state()` also reports `bounty` and `waiting`.

**Who gets it** (`Capture.onBounty`, on `ns.onBounty`):

- `"claimer"` during a recorded claim. `afterCatch` sets a `claim` table while it runs
  the `onCatch` hooks; `BookNet`'s hook claims the bounties and fires `onBounty` for
  each inside that call, and `Capture.onBounty` collects them in `claim.bounties`. The
  popup closure that runs one frame later (the one a first claim or a star already had;
  a repeat claim gets one when bounties were collected) then calls the bounty popup
  **instead of** `Toast.show`, passing the claim's `result` so the points and the
  " · Soul #N" or " · N stars" tail ride on it. One soul's bounties make one popup. All
  three callers of `afterCatch` go through this, so a held soul named late gets its
  bounty popup when the name arrives.
- `"claimer"` outside a recorded claim (nothing does this today) is collected for one
  frame and shown as one popup with no points.
- `"poster"` shows at once: it comes from a Friends message, not from a bag scan.
- `"witness"` with `wanted` shows at once, titled "MOST WANTED CLAIMED" with the sub
  line "Claimed by <name>" and the poster's sound, and is skipped when
  any bounty popup (poster or witness) for that target was shown in the last 10 s.
  `Capture` keeps that per-target record in memory (`shownFor`); a `"poster"` popup
  marks it too, and one that follows another popup for the same target in the 10 s
  still shows but plays no sound, so one soul gives one popup and one sound per player.
  A `"witness"` without `wanted` does nothing.

**With the other popups.** The rank-up popup is a separate frame and is shown beside the
bounty popup exactly as beside a new-soul popup. While a bounty popup is on screen
(`run.bounty`), `Toast.show` without `fresh` does not replace it: it stores its
arguments in `run.waiting` (only the last call's) and returns; when the bounty popup
hides, `Toast` shows the waiting soul, with the player's arrival since nothing is on
screen then. Its sound has already played at the claim. Another `Toast.showBounty`, or a
sample (`fresh`), replaces a bounty popup at once and restarts from `t = 0`; a waiting
soul keeps waiting through a second bounty popup and is dropped by a sample.

**Switches and sounds.** The popup follows `db.settings.popup` and the sound
`db.settings.sound`, like the new-soul popup; `bookChat` only governs chat lines. A
separate switch was not added: the options panel is full and a player who wants no
popups wants none. `Capture.bountySound(role)` is `SOUNDKIT.PVP_THROUGH_QUEUE` (kit 8459
when the table lacks it) for the claimer and `SOUNDKIT.IG_QUEST_LIST_COMPLETE` (kit 878)
for the poster and a witness, played with `PlaySound` under `pcall`. For the claimer it replaces the
claim's own chime; a rank-up's fanfare is played as well. The popup and the sound are
protected separately, so a popup error still leaves the sound.

`Options.testBounty(quiet)` (the Look tab's **Test bounty** and `/souldex test bounty`)
calls `Toast.showBounty` with a sample card and plays the claimer's sound; it touches
neither the dex nor the Black Book.

## Raid data

- `src/RaidData.lua` is generated from Questie v11.38.0 `Database/Classic/classicNpcDB.lua`
  (GPL-3; only NPC IDs, names, raid membership and the boss flag are taken, credited in
  the file header and README): `luajit scripts/gen_raids.lua <path to classicNpcDB.lua>`.
  Never hand-edit it. Summoned bosses without spawn data come from a hand-kept list in
  the generator; the boss flag is also set by creature rank.
- `src/ForeverData.lua` is hand-kept: The Barrow Deeps (10 players, instance 3052, 9
  bosses) and Hyjal Summit (20, instance 2981, 12), marked `tbd` with no roster. The
  instance IDs and boss counts come from the client's own tables for the Forever build
  (product `wowf` 1.60.1.71542 on wago.tools): `Map` for the IDs, `DungeonEncounter`
  rows by `MapID` for the counts (Blizzard's earlier "Raid Overview", news 24303009, said
  8 and 13). 3052 matches the ID learned in game. Those tables hold encounters, not
  creatures: this client's `Creature` table has no raid NPCs, so NPC IDs and trash still
  need another source. With an `instanceID` the raid is found by ID and nothing is
  learned; `Raids.learn` stays for a TBD raid without one, and a saved learned ID equal
  to the listed one is accepted. When the roster is known an entry gets `mobs` and loses
  `tbd`. `ForeverDungeonZones` holds the zone texts of
  Forever's own dungeons as `GetRealZoneText()` gives them inside (Alcaz Prison, City of
  Dalaran, Krol'dok Stronghold, from saved claims). They only place those zones under
  Dungeons in the Mobs list: no boss list, no dungeon-boss score, no progress row. A new
  Forever dungeon goes here too.
- **Souls kept by name.** Instances hide the GUID, so a TBD raid's souls have no NPC ID.
  `Dex:raidSlot` keys them `raids["<raidKey>:<name>"]` (`known = false`); if the same
  name is already saved under a number in that raid (a readable GUID), that slot is
  used, and a claim with an NPC ID absorbs the name-keyed entry. `Dex:unseal` runs in
  `Dex.new`: for each string key whose raid is no longer `tbd`, `Raids.idByName` picks
  the slot (exact name, never one listed twice), points are topped up for a boss, and
  the entry moves there or is merged in (counts summed, earliest first, latest last,
  widest levels, highest points). Comm's `X` lines carry numeric IDs only, so friends
  don't see name-kept souls until they move.
- NPC ID is field 6 of `Creature-0-serverID-instanceID-zoneUID-npcID-spawnUID`.

## Mob keys

A mob soul is a name and a kind (`classification`). `Dex.mobKey(mobs, name, kind)` picks
the key: the bare name for the name's first soul, for a claim whose kind is unreadable,
and for a first soul whose kind was never read (the claim fills it in, as before);
otherwise `"<name>#<kind>"` (`Dex.KIND`). So data saved before the split needs no
migration: each old entry is the bare-name soul, under the kind seen first, and keeps
all its old claims, which can't be told apart. Everything that shows a soul uses
`entry.name`, never the key (`Dex.mobName`). `uniqueMobs` counts keys, still folding in
a raid creature by name. Compare (`Browse.soulIndex`) matches mobs by name and kind, not
key, because two dexes can meet a name's kinds in a different order. The Friends `M`
line already carries name and classification, so the wire format is unchanged: a new
decoder rebuilds the keys with `mobKey`; an old one merges the kinds of a name into one
entry. The unit tooltip passes `UnitClassification` (when readable) to `mobCaught`, which
then counts that kind only.

## Named data

- `src/NamedData.lua` is generated: `luajit scripts/gen_named.lua <classicNpcDB.lua>
  <classicQuestDB.lua> <classicItemDB.lua>` (Questie v11.38.0, `Database/Classic/`,
  GPL-3). Never hand-edit it. Only names are kept, about 2,800, sorted, around 53 KB.
- A candidate has a spawn, a level, a name no other NPC in the database has, at most 6
  spawn points, is not friendly to both factions (so the other faction's named NPCs
  count, since a warlock can drain them) and is rank 0 or 1. Rares and bosses are left
  off: their classification already makes them Named. A candidate is named if it has a
  subtitle, " the " or quotes in its name, a title as its first word (Lord, Foreman,
  ...), a last word that ends at most two NPC names (with, for a name of several words, a
  first word that starts at most two), or a quest asks for its death or for an item only
  it (or it and one other) drops, with the same first-word rule. The first-word rule keeps
  "Defias Convict" or "Anvilrage Officer" out. `EXCLUDED` holds generic hits by name,
  each with a reason, and the generator fails on an entry that no longer matches.
- `Browse.named` is true for a listed name, a rare, a rare elite, a world boss or a
  listed dungeon boss. English names only: on another client only rares and bosses are
  Named.

## Dungeon data

- `src/DungeonData.lua` is generated from the same Questie file:
  `luajit scripts/gen_dungeons.lua <path to classicNpcDB.lua>`. Never hand-edit it. Both
  generators load Questie through `scripts/npcdb.lua`, which reads the file as text and
  never runs it. Only NPC IDs and names are taken. Each of the 19 vanilla dungeons has a
  key, a name, its zone text, its instance ID and its bosses (ID and name, sorted by ID).
  Lower and Upper Blackrock Spire are one entry, as are the four Scarlet Monastery wings
  and the three Dire Maul wings.
- Which creatures are bosses was checked against two boss sources:
  AtlasLootClassic (`AtlasLootClassic_DungeonsAndRaids/data.lua`, commit 8e99341, GPL-2)
  and Atlas Classic WoW v1.55.00 (its Era and Forever map keys, GPL-2 or later). They were used only to decide
  which creatures count; names and IDs come from Questie. Both are credited in the generator, the file header and the
  README.
- The generator's `BOSSES` list is hand-kept, and its `atlasloot` / `atlas` flags record
  which source lists each creature. A creature both sources list is a boss. An entry
  needs a one-line `reason` when only one source lists it (journal bosses only Atlas
  maps, The Seven, Bly's crew, the balcony trolls), or when Questie has no spawn for it
  in the dungeon's area (summoned and scripted bosses, Tier 0.5 summons, Lord Hel'nurath).
  Without a reason, the generator fails when an entry has one source or no spawn. Every
  creature a source lists that is left off is in `EXCLUDED`, also with a reason:
  friendly NPCs, rare spawns, trash, event bosses, creatures outside the instance. The
  generator prints the hand-kept and excluded entries on every run. Each creature of a
  multi-creature encounter (The Seven, the Ring of Law) is its own entry. Rare spawns
  stay off: their classification already scores them.
- Matching (`Dungeons.bossIn`) goes by the zone a soul's claims are saved under, which is
  `GetRealZoneText()` inside the instance. So each `zone` must be that exact text: "The
  Deadmines", "The Stockade" and "The Temple of Atal'Hakkar" are Questie's area names and
  wait on the in-game check. The name matches case and spaces aside, and only if it
  appears once in that dungeon's list. Questie files Blackrock Depths spawns under area
  1585, not 1584.
- Names are English only: on a client in another language, no dungeon boss matches, so
  those souls score by their classification.

## Art

`art/rank<N>.tga` and `art/<theme>/rank<N>.tga` are rendered from
`scripts/art/emblem.html` (`?theme=<id>` recolours it) by `scripts/art/render.sh`
(Chrome and Python 3 with Pillow). `spec/Art_spec.lua` checks every rank has a 64 × 64
32-bit TGA in every theme. A new rank needs its emblems.

`art/fx/*.tga` (glow, light, edge, ring, arc, seal, skull) are the popup's effect textures,
rendered by the same script from `scripts/art/fx.html` (`?fx=<name>`): white with only
the alpha varying, 64 × 64, so the game tints and adds them. `spec/Art_spec.lua` checks
each one, that the ring, the arc and the seal leave the centre empty, and that the skull
faces right with its eye holes and nose notch open. `skull.tga` is a round head (radius
20 of 64) with a jaw block reaching toward the right edge, two eye holes either side of
the middle row and a nose notch at the front; its drawing is centred in the square so it
turns about its middle.

`art/gear.tga`, the options cog in the title bar, is rendered by the same script from
`scripts/art/gear.html`: white on transparent, so `UIList.tint` colours it with the
theme (`HEADER`, `WHITE` under the pointer). The game font has no cog glyph and the
game's own gear item icon blurs into a grey blob at 12 px.

## Build and release

- `scripts/build.sh` runs the BigWigs packager into `.release/`, zips, and installs into
  the game's AddOns folder (or `WOW_ADDONS_DIR`). It works only in a normal checkout,
  not a git worktree.
- The packager replaces `@project-version@` in **every** file, Lua included. Never write
  that token anywhere in `src/`: `Init.lua` detects an unbuilt checkout without it, and
  an earlier version that spelled it out matched the real version after packaging and
  printed "dev".
- Only `git add`ed files are packaged. `.pkgmeta` `ignore` keeps `spec/`, `scripts/`,
  `docs/` and `CLAUDE.md` out of the zip; dotfiles are left out by the packager.
- CI (`.github/workflows/ci.yml`) runs luacheck and busted on every push. Pushing a `v*`
  tag runs `release.yml`: `-alpha.N` goes to GitHub only, `-beta.N` also to CurseForge
  beta, a plain version to everyone. Moving a tag re-runs the release and duplicates the
  CurseForge file. Steps are in the `/release` skill.
