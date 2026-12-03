# SoulDex — design

Date: 2026-11-10
Status: approved and built. Deliberate differences from the first draft are marked "(changed during build: ...)".

## 1. What it is and why

SoulDex is a World of Warcraft: Forever addon for warlocks. It turns
collecting Soul Shards into a collection minigame, like a Pokédex: every time
a shard lands in your bags, the mob or player it came from is "caught" and
recorded in the dex.

Warlocks collect shards all the time anyway. SoulDex gives that chore a
collector's goal, a record of where your souls came from, and something to
compare with other warlocks.

(changed after 1.2.4: rebrand.) The user found the first branding "too
heartfelt about the journey of a soul" and asked for a game: "cool, polished,
WoW, warlock, premium". **[user]** The voice is now a soul hunter's: souls are
**claimed** (not "caught"), every claim is a trophy, the score earns a warlock
**rank** (6.6), milestones have names, and lists show progress bars. The
tagline is "Their souls. Your collection." **[user, from a list]** The code still says
"catch" in its own names; only what players read changed.

The user chose these things (marked **[user]**). Calls made while writing
this document are marked **[call]**, and the user should check them.

## 2. Goals, non-goals, anti-goals

### Goals

- Every shard you collect records its source: a mob or a player. **[user]**
- Three collections, each with its own tab: **Mobs** (open world and
  dungeons, grouped by place), **Players** (grouped by class), and **Raids**
  (a fixed, completable list of every raid mob). **[user]**
- Only the Raids collection is completable. The Mobs and Players collections
  are open-ended: they only show what you've caught, never `???` blanks. **[user]**
  The user decided this because a complete list of every open-world mob is
  impossible to finish and the display gets swamped with blanks.
- The shard in your bag says whose soul it is in its tooltip. **[user]**
- (changed after 1.4.0.) A creature or player whose soul you have shows it on
  their own tooltip (6.3a). **[user]**
- A minigame layer: a popup and sound for new catches, points, milestones,
  and guild announcements of big moments. **[user]**
- Social: see other SoulDex users in your party, raid or guild, plus anyone
  you add by name. View their score and browse their dex. **[user]**

### Non-goals

- No master list of open-world mobs, and no "X / Y" for zones. **[user]**
- No 3D model portraits. **[user]** (left out when choosing what an entry shows)
- No change to the shard item, its icon, or how bags look. Tooltip text only. **[user]**
- No content past vanilla for now. Raid data starts from classic vanilla
  (MC, Onyxia, BWL, ZG, AQ20, AQ40, Naxxramas). WoW: Forever plans new content;
  the raid list must be easy to extend later. **[user]**
  (changed after 1.2.4: Forever raids.) Beta testers asked for Forever's own
  instances. Its two new raids, The Barrow Deeps and Hyjal Summit, are now
  listed with their contents TBD (5.4). **[user: "raids now, dungeons later"]**
  The nine new 5-player dungeons are still out and get their own plan; their
  catches stay under Mobs > Dungeons.
- No points for repeat catches. **[user]**
- ~~No minimap button of its own.~~ (changed after 1.8.0-beta.1: guild
  members asked for one. **[user: "theyre asking for the map icon ... add that
  ornament to the map like other popular addons"]**) SoulDex has a minimap
  button (LibDBIcon), which can be switched off (7). It is also listed in the
  game's own addon list by the minimap (the addon compartment) and has a key
  binding (7).
- No other WoW clients (Retail, other Classic versions). **[call]**

### Anti-goals (would be a failure even if it works)

- **A busy UI.** The user turned down three layouts for being "over
  complicated", "dead space" and "too much". The window must be small and dense.
  Progress bars were tried twice and dropped.
- **Lists you can never finish** outside raids.
- **Noise you can't turn off.** Popup, sound and guild announcements each have
  their own off switch. **[user]**
- **Chat spam.** Guild announcements are for big moments only, never every catch.

## 3. Platform and constraints

- WoW: Forever, `## Interface: 16001`, Lua 5.1. **[user]**
- Same project setup as the user's other addons: `src/` modules sharing code through `ns`,
  pure logic kept apart from WoW glue and tested with busted via
  `LoadAddonFile`, `luacheck` with every WoW API declared, `scripts/build.sh`,
  `.pkgmeta`, a `CHANGELOG.md`, and a `CLAUDE.md` like theirs. **[call]**
- Libraries: AceComm-3.0 (and its dependencies) via `.pkgmeta` externals pinned
  to an Ace3 tag, for chunked addon messages. Nothing
  else. **[call]**
- Name in game: **SoulDex**. Slash command: **`/souldex`**, with **`/dex`**
  as a short form that works for every subcommand (`/sd` is left alone: too
  likely to clash with another addon). **[user]**
  The folder, `.toc` and code name can stay `SoulShardPokeDox` or become
  `SoulDex`; that's the builder's choice. (Built as `SoulDex`: `SoulDex.toc`,
  `package-as: SoulDex`, `SoulDexDB`.)
- Chat output: personal messages go to the player's own chat frame only. The
  two exceptions are guild announcements and the hidden `SDX1:` whispers
  SoulDex sends to the player themself to read a hidden target name (4.2).
  Those lines are hidden by a chat filter and never reach anyone else. **[user]**
  (changed after 1.2.4: soul names through a self-whisper; full reasoning in
  `docs/superpowers/specs/2026-11-15-soul-name-whisper-design.md`.)

## 4. Catching

### 4.1 What counts as a catch

A catch happens when a Soul Shard (item 6265) **appears in your bags**, and
the addon can tell which recent death it came from. No shard, no catch: if
your bags are full and the shard is lost, nothing is recorded. **[call]**
"The shard is the catch" was the user's starting idea.

Shards come from Drain Soul (the target dies while you're channelling it)
and, in vanilla, from Shadowburn (the target dies within 5 s). Both count. **[call]**
(changed during build: WoW: Forever blocks the combat log for addons, so a
Shadowburn catch is a shard that appears within 5 s + 3 s of a successful
Shadowburn cast, named after the target it was cast at; untested in game.)
Mobs only give shards if they give XP or honour, so the game already filters
out grey mobs.
(changed after 1.4.0: WoW: Forever.) Forever's Drain Soul can also drop a shard
on a damage tick, on top of the one at the kill, so one channel can give two
or more shards (see "One capture" in 4.2).

### 4.2 Linking a shard to its source

The builder decides how to do this. The design needs:

(changed during build: WoW: Forever blocks the combat log for addons -
`CombatLogGetCurrentEventInfo` is missing and registering
`COMBAT_LOG_EVENT_UNFILTERED` is refused - and may return "secret" values. No
death detection is used; the capture window below replaces the death queue.)

- The source's details are read from your **target** when you cast:
  at `UNIT_SPELLCAST_SENT` for Drain Soul or Shadowburn (it is alive then),
  or at `UNIT_SPELLCAST_CHANNEL_START` if no matching SENT was seen. Needed:
  name, level, classification (normal/elite/rare/rare elite/world boss),
  creature type and family. For players: name, realm, level, race, class,
  guild. Every value is checked with `issecretvalue` first; a secret field is
  simply left out. If SENT reports a target name that differs from your
  target's name (a mouseover macro), the name is not trusted (Unknown soul).
  A secret SENT target name can't be compared, so it is not trusted either
  (Unknown soul). When the channel's cast id doesn't match the SENT's (other,
  nil or secret), the target is read at channel start and still cross-checked
  against a SENT of the same spell from under 1 s before; with no such SENT
  the target is trusted (a channel starts on your target by default).
- **Capture window.** A Drain Soul channel start opens a capture for that
  target. A **new shard** that appears while the channel runs, or within 3 s
  after it stops, belongs to that target. A capture lives at most 20 s. A
  successful Shadowburn opens a capture for 5 s + 3 s. An unreadable channel
  start clears the capture (it may be a new channel on an unknown target);
  any other unreadable spell event ends it 3 s later. A new Drain Soul ends an
  older Drain Soul capture 3 s later (only one channel runs at a time); it
  never shortens a Shadowburn capture, whose target keeps its 5 s to die.
  (changed after 1.3.0: a Drain Soul started on another mob used to cut the
  Shadowburn capture short, so a Shadowburned mob dying late in its 5 s gave
  its shard the drained mob's name.)
- One capture records **one** catch, from its first shard. (changed after
  1.4.0: the user found two unnamed shards from one Forever Drain Soul.) Every
  further shard of the same capture gets the same soul ("Soul of <name>", like
  a single shard) and records nothing more: shards that land in the same bag
  scan, and shards that come later while the capture is live, as long as no
  other target's capture is live then (`Catch:owner`). Beside another target's
  live capture a further shard stays soulless. A capture spent by a quiet scan
  (below) names no further shard. A held capture (whisper out, below) holds its
  further shards too; the reply names them all, and a shard that comes after
  the reply takes the soul at once. If two unused captures on different
  targets are live at once (a new Drain Soul within 3 s of the last one
  ending), neither names a shard. (changed after 1.3.0.) Two exceptions, both
  for hidden names, where the GUID can't tell targets apart: a capture taken
  with no target change since the previous one (`PLAYER_TARGET_CHANGED` is
  counted) is the same target, so a recast on the same mob replaces the older
  capture instead of making both ambiguous; and captures that can all only
  become an Unknown soul (hidden name, no whisper out) give the same result
  whichever is picked, so the newest is used and all are spent.
  **Chain-casting [call]** (changed after 1.8.0-alpha.2, from the diagnostic
  log: in Zul'Farrak 4 of 20 shards were lost this way). A mob dies and the
  next Drain Soul starts at once, so the dead mob's shard lands 0.2-0.6 s after
  the new channel began, beside both captures. When exactly two unused
  captures are live, the older a Drain Soul whose channel has stopped and the
  newer a Drain Soul still channelling and at most 1.5 s old
  (`Catch.NEW_CHANNEL`), the shard is saved soulless and settled 2.5 s later
  (`Catch.SETTLE`): if the new channel is still running then, its target was
  alive when the shard came (a dying target's channel stops within 1.5 s, by
  the log) and the channel was too young for a damage-tick shard (the first
  comes about 3 s in), so the shard is the earlier kill's and records it as
  usual (named, held for its whisper, or Unknown). If the new channel stopped
  meanwhile, the shard stays soulless. (changed after 1.4.0:
  two new shards in the same bag scan used to be left soulless; now both take
  the one live capture's soul, as above.) A new shard stored
  as soulless by a quiet scan (below) also spends the capture, so it can't
  name a later shard from a trade or the mailbox instead.
- **Unknown soul [user].** When the target's name is hidden (secret, empty,
  or "Unknown"), or there is no target name at all (a focus or mouseover
  macro), the catch is recorded as an Unknown soul in that zone (see 4.4).
  Players whose name is hidden go there too. A hidden name is first asked for
  by the soul-name whisper (next bullet); Unknown is the fallback when it
  can't be asked for or no name comes back.
- **Soul-name whisper [user].** (changed after 1.2.4: in dungeons the target's
  name and GUID are secret, which made every dungeon catch an Unknown soul.)
  The game still expands `%t` to the target's name when you send chat, so at
  Drain Soul channel start or Shadowburn success SoulDex sends
  `SDX1:<token>:%t` as a whisper to `GetUnitName("player", true)`, and reads
  the name from the reply. The token is short hex built from the send time
  and a counter, so a reply to a whisper sent before a `/reload` can't match
  a new one. It sends only when all of these hold:
  - the chat filter that hides `SDX1:` lines was installed (no filter API, no
    whisper);
  - the target's name is secret (not a name mismatch);
  - a target exists, and `mouseover` and `focus` are not a different unit
    (`UnitIsUnit`; anything unreadable means no). **[user]** (changed after
    1.8.0-alpha.2: the Zul'Farrak log had all 5 Unknown souls refused here,
    the mouse resting on another mob in the pack.) With the option "I don't use
    mouseover macros" ticked (`settings.noCastMacros`, off by default, 7) the
    mouseover and focus part is skipped: the player says the spell always goes
    to the target. The other conditions stay;
  - the cast's SENT event did not name a readable unit;
  - the target did not change between the cast's SENT event and the send
    (changed after 1.3.0: the spell's target is fixed at SENT but `%t` names
    the target at the send, so a Tab during the latency named the wrong soul;
    a target change before SENT, as a targeting macro makes, is fine);
  - chat is not locked down (`InChatMessagingLockdown`; unreadable counts as
    locked), because sending then shows a red "Interface action failed" error;
  - the player is not AFK or DND (their auto-reply would show a line).
  One whisper per capture. A reply counts only if its token is pending, its
  sender GUID is the player's own, and its name is plain (no `|`, `:`,
  braces, newline, `%t`, empty or overlong). A marked target's name comes back
  with its raid marker as text (`{rt8}Mana Phantom`; some clients spell it as a
  word, `{skull}`): every `{...}` and the spaces around the name are removed
  first (added after 1.5.1), and names saved with a marker by earlier versions
  are repaired at load (`Whisper.repairNames`: mobs, raid entries, shard souls;
  a marked mob also saved under its clean name is merged into it). A reply that arrives secret (combat) is
  re-read from chat history when restrictions lift. `SDX1:` whispers to and
  from the player are hidden by a chat filter (a reply whose text arrives
  secret can't be checked, so it may show), and `/r` is put back after
  sending if the send moved it (it is not written otherwise: every write into
  the chat box's state from addon code is a chance to taint it), and again
  when the reply arrives or the wait ends if it then points at the player. A shard whose name is pending is held: its tooltip
  shows the grey
  "Unknown soul" with "<zone> · name pending", and nothing is recorded. When
  the name arrives it is recorded like an open-world catch (popup, sound,
  points). With no reply it becomes an Unknown soul after 60 s of unrestricted
  time (out of combat, chat unlocked), at most 600 s after sending. A held
  shard still pending at login becomes one Unknown soul. If the game blocks a
  SoulDex action (`ADDON_ACTION_BLOCKED` or `ADDON_ACTION_FORBIDDEN` naming
  SoulDex in arg 1), SoulDex sends no more whispers that session, every
  waiting whisper fails at once (a held shard becomes one Unknown soul), and
  one line in your chat says so. In a dungeon the
  creature type and family are secret, so a soul named this way is recorded
  without them; a later catch of the same creature fills them in and tops up
  its points (a top-up counts toward a rank-up). (changed after 1.4.0-beta.1.)
  In a raid SoulDex lists, the name alone finds the creature's slot in that
  raid's list, so a raid soul named by whisper is recorded in its raid (a boss
  with its boss points), whether the name came before or after the shard; the
  catch context saved with a held shard carries the instance type and id for
  this. Full reasoning and probe results: `docs/superpowers/specs/2026-11-15-soul-name-whisper-design.md`.
- Recorded with the catch: date and time, your level, the zone (and subzone
  if known), and **your** map coordinates at that moment (the source's own
  position isn't available). **[call]**
- If no match is found, the shard gets no name and no catch is recorded.
  This must never produce a wrong name.
- A "new shard" is a Soul Shard whose **item GUID** has never been seen.
  (changed during build: shards are tracked by item GUID, not bag slot, so
  moves, bag sorting and banking can't confuse them; the earlier slot map
  `shardSlots` is discarded.) Bags 0 to the last equipped bag are scanned on
  `BAG_UPDATE_DELAYED`, `PLAYER_REGEN_ENABLED` and after each of your spell
  events. While something is on the cursor or the bank, mailbox, trade or
  vendor window is open, new GUIDs are stored as soulless, never named. A
  window counts as open from its open event until its close event, the
  `PLAYER_INTERACTION_MANAGER_FRAME_HIDE` for one of its interaction types, or a
  scan where `C_PlayerInteractionManager.IsInteractingWithNpcOfType` readably
  says none of its types is open (an unreadable answer keeps it open). The bank
  counts as every banker type: on WoW: Forever it is `CharacterBanker` (67), not
  `Banker` (8). (changed after 1.4.0-beta.2: WoW: Forever never sends
  `MAIL_CLOSED`, seen in game: only the hide event, type 17; the mailbox stayed
  "open" until a reload, so every later shard went soulless. `BANKFRAME_CLOSED`
  does come.) The
  shard map is saved after each shard, and an error while recording one catch
  leaves its shard soulless without losing the others. The same applies while any bag slot
  can't be read (secret item ID, or a shard with a secret or missing GUID),
  in this scan or the one before: an old shard turning readable must never
  look new. Only the login scan forgets long-unseen shards. (changed after
  1.3.0.) The shard map is changed in place: a scan touches only the shards in
  the bags and never copies the map, which holds every shard seen and used to
  be rebuilt after every spell cast.
- Shards that were already in the bags when the addon started, or that can't
  be matched, are remembered as "seen, no soul" (soulless), so they never get
  a name later. Shards that leave the bags are kept (bank, mailbox); a login
  baseline forgets shards not seen for 30 days. (changed after 1.3.0: a spent
  shard never comes back, and the saved map grew by every shard farmed in a
  month.) The login baseline also forgets soulless shards that have been out
  of the bags for a day, and keeps at most the 400 most recently seen shards
  that are out of the bags; a banked shard beyond that loses its tooltip name
  (the dex entry is untouched). A shard still waiting for its name is never
  forgotten.
- Login baseline: the first bag scan runs about 1 s after login and records
  every shard then in the bags as soulless. A shard obtained in that first
  second is part of the baseline, not a catch. (changed during build: avoids
  naming old shards on login.)

### 4.3 Identity

- **Mobs:** one entry per mob **name** **[user: "each unique mob"]**, filed
  under each place you've caught it. The same name caught in two zones shows
  in both zones' lists, but counts once toward the "unique mobs" total. **[call]**
- **Players:** one entry per player (name-realm). **[user]** (changed during build: WoW: Forever
  splits character names in two — `UnitName` returns "Forgot", "Shards" for "Forgot Shards" — so
  the two parts are joined as the player's name and the realm comes from `GetRealmName`. Friend
  names are compared the same way, each word capitalised.)
- **Raid mobs:** matched by NPC ID (taken from the GUID) against the raid data
  list, so same-named mobs in different raids stay apart. **[call]**
  Raid mobs are recorded **only** in the Raids collection, not under Mobs. **[call]**
  Exception: a raid creature named by the soul-name whisper (4.2) has no GUID,
  so no NPC ID: it is recorded as a mob under Mobs > Raids, like a raid
  SoulDex doesn't list, and doesn't count toward its raid's list or Raid
  Reaper. **[accepted, whisper design record 5.4]**
  (changed after 1.2.4: Forever raids.) A raid the data lists without an
  instance ID (a TBD raid, 5.4) is matched by its instance name the first time
  a soul is claimed inside a raid-type instance: the name `GetInstanceInfo`
  gives, compared without case or a leading "The". The ID is then saved per
  character in `SoulDexDB.instances` (raid key to instance ID) and applied on
  every load. A saved ID that is damaged, names an unknown raid, or belongs to
  another raid is ignored. **[call]**

### 4.4 What is recorded

Mob entry: name, level (or level range seen), classification, type, family;
for each place: times caught, first and last date, your level and coordinates
at the first catch. **[user]**

Player entry: name, class, race, guild, level at first and last catch, times
sharded, first and last date, and a list of places (zone and coordinates)
with a count for each. **[user]**

Unknown soul (changed during build: WoW: Forever can hide names) **[user]**:
per zone, a count with first and last date (`SoulDexDB.unknown[zone]`). It
gives no points, no popup and no milestone progress, is not a unique mob,
and is not sent to friends. A hidden name is no longer always Unknown: see
the soul-name whisper in 4.2. Bosses killed during their encounter, and
casts the whisper guard refuses, still end here.

Data is saved **per character** (`SavedVariablesPerCharacter`): each warlock
has its own dex, score and milestones, and Friends shows character names. **[user]**

### 4.5 Counting

- The **unique mobs** total counts every unique mob name across the Mobs
  collection **and** every caught raid mob. Raid catches count toward that
  total, the unique-mob milestones, and the Friends summary, but are only
  *listed* in the Raids tab. **[user]** A raid mob whose name also appears in
  the open world counts once. **[call]**

## 5. The window

The look was settled through mockups; the final versions are in
`.superpowers/brainstorm/*/content/details-v3.html` and
`raids-shard-popup.html`.

### 5.1 Overall

- Small, dense window (around 340 px wide in the mockups), dark purple
  warlock palette, movable, position saved, closes with Escape.
- (changed after 1.6.0: colour themes.) The purple, the fel green and every
  other window colour named in this spec are the **Soul Shard** theme's, the
  default. The options (7) offer three more, each a whole look of its own
  (chrome, text tones, accent and rank emblems): **Fel**, **Shadow** and
  **Ember**. Where this spec says "fel green" for a highlight (the rank chip,
  mastery stars, progress lines, the selected-row marker, the tab underline),
  read "the theme's accent". Rarity and class colours are the same in every
  theme. The palettes and the design: `docs/superpowers/specs/2026-11-18-themes-design.md`.
  **[user]**
- Title bar: "SoulDex · <tab>", plus the total for that tab and the score.
- Tabs along the bottom: **Me · Mobs · Players · Raids · Milestones · Friends**.
  (changed during build: user asked for their own stats on a Me tab instead of a row in Friends) Mobs stays the default tab for a fresh character.
- Each collection tab has the same two columns: a **compact list on the left**
  and a **list of names on the right**, each name with `×count`.
- (changed after 1.2.4: rebrand.) A row can carry a **progress bar**: a 2 px
  fel-green line along its bottom over a dark track. Used for an unfinished
  raid in the Raids list, an unearned milestone, and the way to the next rank
  on the Me tab. **[call]**
- An empty Mobs tab reads "No souls claimed yet. Go drain something."
- (changed after 1.2.4: UI rework.) The user approved a sheet of 18 numbered
  changes ("I wanna do them all"). **[user]** For the whole window:
  - It is **380 × 300** (see 5.9) (was 360 × 232), shaded lighter purple at the top to
    near-black at the bottom (flat fill on clients without texture gradients).
  - The title bar starts with the **rank emblem** of the dex on screen (a
    friend's while browsing; changed after 1.2.4: rank emblems.) **[user]**
    Right of the title: the **rank chip** (the rank's name in fel green in a small dark
    box), then the tab's total and the score.
  - Under the title, in place of the rule, a 2 px **rank progress line**: a
    dark track filled in fel green as far as the way to the next rank. The
    chip and line follow the dex on screen (a friend's while browsing).
  - The selected row on the left has a 2 px fel-green marker on its left
    edge; the active tab has a fel-green underline.
  - Rows of souls have a 2 px stripe on their left edge in the soul's rarity
    colour (dull purple for ordinary mobs).
  - (changed after 1.3.0.) The window's size can be set from 60% to 160%:
    the options' SIZE section (7) in steps of 10%, or `/souldex scale
    <percent>` to any 5%; the scale is saved with the position, and a resize
    keeps the window where it stands. `/souldex reset` and the options'
    "Reset window" put it back in the middle of the screen at 100% (and
    restore the column split, 5.9). The gear
    has a tooltip ("Options"). **[call]** (changed after 1.5.2-beta.1, user's
    call: a resize grip.) The bottom-right corner has the game's usual size
    grip ("Drag to resize" on hover). Dragging it zooms the whole window, text
    included, the same setting as SIZE's Window row (60% to 160%, 5% steps):
    the window grows by the share the corner moved, right and down averaged,
    while its top-left corner stays put. The size and position are saved when
    the mouse is let go. It is a zoom, not more room: the layout is unchanged.
  - (changed after 1.2.4: rank emblems.) The emblems ship in `art/` as
    64 × 64, 32-bit, uncompressed TGA: original art, one per rank (6.6); no
    game art stands in for them. **[user]**

### 5.2 Mobs tab

- Left: places where you've caught something, under small headers:
  **Eastern Kingdoms**, **Kalimdor**, **Dungeons**. Each place shows its
  count of unique mobs on the right. Places with nothing aren't shown.
- Right: the mobs caught in the selected place. Elites, rares and bosses get
  their usual colours and markers.
- Unknown souls caught in the place show as one muted "Unknown soul ×N" row
  at the end of its list; it does nothing on click. A place with only Unknown
  souls is still listed, with a count of 0 unique mobs. (changed during build:
  hidden names on WoW: Forever.)
- See 5.9 for the All row, sorting and filtering.

### 5.3 Players tab

- Left: the classes, in class colours, each with a count of unique players.
- Right: the players of that class you've sharded, with `×count`.
- See 5.9 for the All row, sorting and filtering. The left list can be grouped
  by guild instead of class (the Group button, 5.9).

### 5.4 Raids tab

- Left: every raid, always listed, with `caught / total`, or a ✓ when finished
  (drawn as a built-in tick icon; see 5.5).
- Right: **every** mob in the raid. Uncaught ones show as `? ? ?`. Bosses are
  marked ☠ (a skull icon) even before they're caught, so you know what's left.
- Raid data is a generated Lua data file built from a public vanilla
  database: NPC ID, name, raid, and whether it's a boss. It should cover every
  mob that can give a shard (gives XP or honour), so 100% is actually
  reachable. Which mobs to leave out (non-killable, scripted or summoned adds)
  is the builder's call, written down in the data script.
- Baseline: **Classic Era (1.15) data**. **[user: "start with classic data
  for now"; call on 1.15 over 1.12]** WoW: Forever may differ or add content
  later, so: the data file is the only place raid contents live; it's easy to
  regenerate or hand-edit; and the in-game checks (section 9) include
  confirming that NPC IDs in at least one raid match the real client. If a
  caught raid mob's NPC ID isn't in the data, it is still recorded (under
  its raid) so nothing is lost when the data gets fixed. **[call]**
- Data source (changed during build: the draft left the source to the
  builder): Questie v11.38.0, `Database/Classic/classicNpcDB.lua`, the last
  tag that ships the data file. Questie is GPL-3; only NPC IDs, names, raid
  membership and the boss flag are taken, and the source is named in the
  header of `src/RaidData.lua` and in the README. The generator is
  `scripts/gen_raids.lua`. Summoned bosses (e.g. Ragnaros) have no spawn data,
  so a hand-kept boss list in the generator adds them to their raid. Built
  counts (mobs / bosses): Zul'Gurub 51/13, Molten Core 27/10, Onyxia 2/1,
  Blackwing Lair 26/8, AQ20 30/6, AQ40 34/14, Naxxramas 73/20. The boss flag
  is also set by creature rank, so Eye of C'Thun and The Master's Eye count
  as bosses.
- (changed after 1.2.4: Forever raids.) **TBD raids.** WoW: Forever's own
  raids are hand-kept in `src/ForeverData.lua`, beside the generated file
  (which stays Questie-only), and are listed first, above the vanilla raids:
  they are the ones in the game today. **[call]** What is known comes from
  Blizzard's "World of Warcraft: Forever Raid Overview" (news 24303009, read
  2026-11-15); boss names, creature lists and instance IDs are not published,
  and both raids open on 2026-12-09:

  | Raid | Players | Bosses |
  |------|---------|--------|
  | The Barrow Deeps | 10 | 8 |
  | Hyjal Summit | 20 | 13 |

  Such a raid is marked `tbd` in the data, with no creature list and no
  instance ID (learned in game, 4.3). In the Raids list its row reads `TBD`,
  or `N / ?` once N different souls were claimed there, with no progress bar
  and no tick. **[call]** Its right pane starts with the note "Roster still
  sealed: 8 bosses wait inside. Every soul you claim here is kept." (the
  raid's boss count), followed by the souls claimed there. Those are kept as
  unlisted entries under the raid, by NPC ID, and fill their slots when the
  real list ships. A TBD raid is **listed, not counted**: it is left out of
  the Raids header total, the Me tile's "N / M", its own "<Raid> Drained"
  milestone and Raid Reaper until its data ships. **[user]** When the data is
  known, the entry gets its `instanceID` and `mobs` and loses `tbd`. Forever
  dungeons, when planned, go in the same file.

### 5.5 Detail pane

- Clicking a name **slides a pane in from the right** (0.2 s), covering the names
  list; the left list stays visible. **[user]**
- Closed with a small **`« Back`** button in the tab style (dark purple,
  light purple text, brighter on hover) at the top left, or a `×` at the top
  right. (changed during build: WoW's default fonts lack ◀, ✕, ★, ☠ and ✓, so
  Back and close use plain "«" and "×", and the star (elite), skull (boss) and
  tick (raid done) markers are built-in texture icons. Intent kept: the
  markers are visible.) It must be easy to find without standing out. **[user]**
- Mob pane: name, rarity, "Lv 11 Humanoid · Gnoll", the flavour line, then
  Claimed ×N, first (date and your level), where (coordinates), last, and points.
  Raid creatures show the same rarity, level and type (older saved entries
  fill these in on their next catch); "where" is the raid's name.
- Player pane: class-coloured name, "Lv 38 Orc Rogue" (the class in the
  client's language), `<Guild>`, sharded ×N,
  first and last (date and their level), then each place with coordinates
  and a count.

(changed after 1.2.4: UI rework.) The pane is drawn as a **trophy card**
(`UIFormat.mobCard` / `playerCard`, `UIDetail.lua`), top to bottom:

- A header band tinted in the soul's colour (rarity or class), fading down.
  In it: an icon with a border in that colour (one of the game's icons for
  the creature type, by its English name; for other languages and unknown
  types the rank emblem of the dex on screen, uncropped, on a dark backing
  (changed after 1.2.4: rank emblems.) **[user]**; a crossed-swords icon for
  players), the name in that
  colour, a line "Elite · Lv 11 Humanoid · Gnoll" (players: "Lv 38 Orc
  Rogue"), and the points as a badge at the top right.
- The flavour line, set off by a bar on its left, without quote marks.
- Mastery (6.1), for souls that earn stars: a row of eight stars, lit ones
  fel green and the rest dark, "+N" after it past eight; "12 / 25 to next
  star" on the right; a 3 px bar under it.
- Four cells in a 2 × 2 grid, each a small caps label over its value.
  Mobs: Claimed, First, Where, Last. Players: Sharded, Guild, First, Last.
  A missing value is a dash.
- Players: their places listed below the cells (scrolls).
- "« Back" at the bottom right closes it; the "×" is gone (the badge sits
  there). **[call]**

### 5.6 Milestones tab

Not mocked up. Same style: a compact list of milestones. Each has a **name**
and a plain goal beside it ("A Hundred Voices · 100 unique mobs"). Earned
ones show the name in fel green and their date; the rest are dimmed with how far
along you are and a progress bar. (changed after 1.2.4: rebrand; names are
the builder's call.) Milestones:

- Unique mobs: 10 First Harvest, 50 Soul Collector, 100 A Hundred Voices,
  250 Shard Hoarder, 500 Soul Baron, 1000 A Thousand Souls; goal "N unique
  mobs" (they count mobs only; the popup's "Soul #N" also counts players).
  **[user: "counts"]**
- Unique players: 1 First Blood, 10 Headhunter, 25 Menace, 50 Dreaded,
  100 Nemesis; goal "First player soul" / "N player souls". **[call]**
- Each raid completed: "<Raid> Drained", goal "every soul". All raids
  completed: "Raid Reaper", goal "every raid drained". **[call, follows the
  raid dex]** (changed after 1.2.4: Forever raids.) TBD raids (5.4) have no
  "Drained" milestone and are not part of Raid Reaper's goal. **[user]**

In chat and guild messages a milestone reads "<name> (<goal>)".

(changed after 1.2.4: UI rework.) The list is **grouped** under MOBS, PLAYERS
and RAIDS, each header with "N of M" earned on the right
(`UIFormat.milestoneGroups`). Under a header come the milestones still to
earn, so the next goals are on top; then one fel-green row with a tick,
"N earned", which opens and closes that group's earned milestones (newest
first) when clicked. Groups start closed each session. **[user for grouping,
the mark and collapsing; call on click-to-open]** The mockup's round
medallion is the tick icon on the "N earned" row: the game has no ready-made
lit/unlit medallion. **[call]**

### 5.7 Friends tab

Not mocked up. Same two columns. **[user for what; call for layout]**
(changed after 1.5.2-beta.1, user's call: two-part names were cut off.) The
left column is wider here than on the other tabs (164 instead of 124), and
hovering a person shows their full name in a tooltip.

- Left: SoulDex users found in your **party, raid and guild**, plus anyone
  **added by name** (saved list, with an add box and a remove option). **[user]**
  Names may have two words (WoW: Forever's "Forgot Shards"). Hovering any row
  shows a × that removes that person: someone never added comes back if they
  send their score again; an added friend who is online is only un-added.
  (changed after 1.0.0: the user asked to be able to remove people found in the
  guild or group.) A **Clean up** button next to the add box asks first, then
  removes everyone not added who isn't in your guild or group right now.
  (changed after 1.3.0.) When it can't tell who is there (in a guild whose
  roster hasn't loaded, or a name that can't be read) it removes nobody and
  says "Can't read your guild and group right now, so nobody was removed. Try
  Clean up again in a moment." It used to take a member's guild rank for part
  of their name, and an unloaded roster for an empty guild. People never added
  and not heard from for 30 days are also dropped at login, so the list and
  "Among friends" don't fill with everyone you once grouped with.
- Each shows score, unique mobs, unique players, and raids completed. Sorted
  by score, as a leaderboard. You appear in your ranked place (highlighted,
  "(you)", not selectable) once at least one friend with a summary is listed; your numbers are on
  the Me tab (5.8). (changed during build: user asked for their own stats on a Me tab instead of a row in Friends) With nobody else
  yet your row is hidden: the left side shows the help text ("Guild and group members with SoulDex appear here." and "/souldex add <name>") and the right side is empty.
  (changed after 1.3.0.) Only your own row is hidden then: a friend you added
  who hasn't answered yet stays listed, so they can be selected and removed;
  the help text shows only when nobody is listed.
- Clicking someone shows their summary; a **Browse dex** button opens
  **their dex** read-only in the same window, with their name as the title
  and a "« Friends" button back to the Friends list on your own dex. (changed
  after 1.5.2-beta.1, user's call: the button was "« My dex" and left you on
  your own dex's current tab, a strange place to land; the title was
  "SoulDex · Viewing <name>", which cut off long two-part names.) Entries they have and you
  don't are highlighted green (see 5.9 for the full compare view). **[user]** (changed during build: the build
  plan put a summary and a Browse dex button first, so scores can be compared
  without fetching a whole dex over the network; the user's intent, a
  read-only view, a "Viewing" marker, a way back and highlighting, is kept.)
- People added by name are contacted directly when they're online. Offline
  people show their last known summary.
- Warlocks only. **[user]** (changed after 1.6.0, user's call: it was "anyone
  running the addon shows up", and non-warlocks with SoulDex filled the list.)
  A non-warlock running SoulDex sends nothing: no summary, version, or answer
  to a summary or dex request. They can still see warlocks on their own
  Friends tab. Everyone else drops anyone the guild roster or the group says
  isn't a warlock: their messages are ignored, and anyone already saved, added
  or not, is removed when the roster or group updates or when they next send.
  Adding a name the roster or group knows as another class says "<name> isn't
  a warlock." and adds nobody. Someone whose class can't be read (outside
  your guild and group, or a hidden value) is kept.
- **Browsing is marked** (changed after 1.8.0-alpha.1, user's call: it was
  not obvious that the tabs then browse the friend's dex). **[user]** While a
  friend's dex is on screen the window's edge, the tabs' edges and the chosen
  tab's underline are blue (`5fb4ff`, tabs not chosen `2f5a80`; the same in
  every theme: green is Missing and amber is Only mine), and a blue banner
  over the tabs reads "Browsing <name>'s dex · pick a tab". The Me tab is
  labelled with the friend's first name instead of "Me" (changed after
  1.8.0-alpha.2, user's call): the part of the name before a space or a
  realm's dash, and a first name longer than 10 characters is cut to nine and
  "…" (**[call]** so all six tabs still fit in the 380 px window); it reads
  "Me" again on your own dex. The window is
  14 px taller for the banner (**[call]** so the lists lose no height; with
  the compare chips' row of 5.9 it is 332) and returns to 300 on your own dex. Browse dex clicked on the Friends tab opens
  on their **Me** tab, the overview of that warlock (it was Mobs).
- Closing the window while browsing a friend returns you to your own dex the
  next time it opens. (changed during build: so `/souldex` never opens on
  someone else's data by surprise.)
- Network behaviour as built (changed during build: the draft left the
  protocol to the builder):
  - Everyone re-broadcasts their summary every 300 s while quiet (heartbeat);
    someone not heard from for 10 minutes shows as offline.
  - When a group or guild member we haven't heard from recently announces
    themselves, we reply with our own summary so they see us at once.
  - Added friends are whispered; SoulDex hides the "No player named ... is
    currently playing." line for names it whispered itself in the last 5 s,
    so offline friends cause no chat spam.
  - Browse dex whispers a request. With no dex after 60 s, a chat line says
    "No answer from X yet, asking again..." and the request is sent once more;
    with none after 90 s, "No answer from X." in chat and on the tab, and a dex
    arriving later is ignored. (changed after 1.0.0, user's call: was a silent
    5-minute wait.) A friend's dex is accepted only while we are asking that
    person; browsing someone else drops the earlier request.
  - (changed after 1.3.0: a dex goes out at a few hundred bytes a second, so
    a large one could never arrive within 90 s, and the second ask made the
    sender send it twice.) Before the dex the sender whispers its size ("W").
    From then on the asker waits as long as that size needs (300 bytes a
    second assumed, plus 30 s, at most 10 minutes), does not ask again, and
    the tab reads "Receiving X's dex... ~N min". If it still doesn't come:
    "X's dex didn't arrive in time." An older SoulDex on the other side sends
    no size, and the 60 s / 90 s rule above applies unchanged.
  - The sender sends one dex at a time: while one is going out, further
    requests from anyone are ignored (they time out on the asker's side), and
    10 s must pass between dexes to different people (30 s to the same one).
    Anyone who whispers a request still gets the dex; that is not limited to
    friends. **[call; see Known limitations]**
  - A dex that arrives after the window was closed doesn't reopen it: one
    chat line says it arrived, is saved, and to press Browse dex to see it.
  - (changed after 1.5.2-beta.1, user's call: so a rival's dex can be looked
    at while they're offline.) Every dex SoulDex asked for and received is
    saved with that person, in the form it came over the wire, with the time
    it arrived, and with their summary numbers at that moment. The copy is
    **up to date** while their latest summary still has those numbers
    (score, unique mobs, players, raids). Most catches change one of them,
    but not all (see Known limitations). Their summary pane shows
    "Dex saved" with "up to date" or the date it arrived. Browse dex on
    someone with a saved copy opens the copy at once. An up-to-date copy is
    titled with their name only and nothing is sent, online or not. An older
    one is titled with their first name and when it's from ("Psepsis · saved
    today", short so the date isn't cut off). If they are offline (not heard
    from in 10 minutes) nothing is sent. If they are online and the copy is
    older, a fresh dex is asked for quietly: no chat lines for the second ask or for
    no answer (the tab then says "No answer from X. Showing the copy saved
    <date>."). The fresh dex replaces the view only while that person's copy
    is still on screen; otherwise, or with the window closed, it is just
    saved, with nothing printed. The copy goes when the person is removed (the
    ×, Clean up, or the 30-day rule for people never added). A copy that can't
    be read (from an older wire format) is dropped and Browse dex asks as it
    did before.
  - An entry that can't be put on the wire (no name, a negative number) is
    left out of the dex sent, so one damaged entry no longer makes the whole
    dex unreadable for every friend.
  - The version is sent ("V") to the guild and group right after every
    summary broadcast (login, heartbeat, a claim, someone new heard), as a
    message of its own, and once by whisper to each person who asks for a
    summary; see 7 for the notice. (changed after 1.8.0-beta.1, user's call:
    it went with the login and newcomer broadcasts only; with every one, the
    diagnostic log (6.7) shows each guild member's version within 5 minutes.
    It is never put inside the summary: older copies read a summary only in
    its exact format and would drop it.) The receiver keeps each person's
    last version for the session and on their saved entry (`version`).
  - A summary broadcast the game refuses (it drops addon messages during a
    chat lockdown, 6.4) is still owed: it is sent again when the lockdown may
    be over (`ADDON_RESTRICTION_STATE_CHANGED`, `ENCOUNTER_END`, leaving
    combat) and otherwise at the next one-minute tick, until one goes out;
    the 30 s gap between broadcasts still holds. (added after 1.8.0: a test
    with `/console addonChatRestrictionsForced 1` showed the login broadcast
    refused and nothing sent until the heartbeat five minutes later, so a
    warlock could be missing from other people's Friends tab, or shown
    offline, for that long. Whispered answers and dex transfers are not
    retried.) The log (6.7) gives such a broadcast's reason as `retry`.
  - Every incoming message is checked against the wire format and version
    before it is acted on; summary numbers must be whole, non-negative and at
    most 9 digits.
  - A browsed friend's dex carries no dates or coordinates, so its detail
    panes omit them and its Milestones show nothing earned.
  - Without AceComm (a dev checkout without `Libs/`) Friends is disabled with
    one chat line and the tab shows only the help text.

### 5.8 Me tab

(changed during build: user asked for their own stats on a Me tab instead of a row in Friends)

(changed after 1.2.4: UI rework; it replaced a plain list of key/value lines.)
Three parts (`View.meCard`, numbers from `View.me`):

- **Rank crest**, the left column: the rank's emblem (changed after 1.2.4: rank
  emblems.) **[user]**, the rank's name in fel
  green, "RANK N OF 8", the score, a 4 px bar to the next rank and
  "<points> pts to <rank>" ("The highest rank" at the top).
- **Six tiles**, two rows of three: Unique mobs, Players, Raids ("1 / 7"
  completed; TBD raids, 5.4, are not in the 7), Mastery (stars, fel green, with a star), Souls taken (every
  catch: mobs, players, raids and unknown souls), Among friends (`#R of N`
  among you and the friends we hold a summary for; a dash when alone). While
  browsing a friend the last tile is Zones instead.
- **Records**, a list under the tiles: Most claimed (open-world and dungeon
  mobs; name and `×count`, ties alphabetical), Nemesis (the player sharded
  most, in class colour), Hunting ground (the zone with most catches),
  Rarest trophy (a boss before a rare before an elite; the earliest of
  equals), Latest (the last soul claimed, with "today", "yesterday" or the
  date, by your local calendar days; changed after 1.3.0: they went by UTC
  days, so an afternoon claim read "yesterday" by evening in the Americas), Best day ("41 souls · 9 Nov 26"), Zones hunted (not while browsing)
  and Unknown souls (only above 0). A record with nothing to show is a dash.
  **[user: highlight the fun data; call on which records]**
- Best day needs data the dex never kept: from this version every catch is
  counted into `db.today` and the highest day kept in `db.best` (UTC days, as
  in 6.1), so it starts from the update. **[call]**

Redraws on a catch like the other tabs.

**Views** (changed after 1.7.0, user's call: stats for mobs and for PvP
apart, with fun records such as the most and least claimed class.) **[user]**
On Me the toolbar strip (5.9) holds three buttons, **All**, **Mobs** and
**PvP**, the chosen one lit like the chosen tab. The crest stays; the tiles and
records change (`View.meCard`'s `view`). The choice is saved per character
(`db.window.meView`); anything unknown is All. The views work while browsing a
friend.

- **All:** the tiles and records above.
- **Mobs** (open-world and dungeon mobs, raid creatures with them; never
  players or unknown souls). Tiles: Unique mobs, Mastery, Raids, Mob souls,
  Zones (zones with a mob catch), Rare & elite (souls that are a boss, rare
  or elite). Records: Most claimed, Top creature type ("Beast ×212", by
  catches), Rarest creature type (the type with fewest catches; a dash with
  fewer than two types), Hunting ground (by mob catches), Rarest trophy,
  Latest mob.
- **PvP** (players only). Tiles: Players, Player souls, Classes (classes
  claimed at least once; **[call]** no "/ 9", the pure code doesn't know how
  many classes the game has), Races, Guilds, PvP zones. Records: Nemesis,
  Most claimed class and Least claimed class (by catches, the game's class
  name in class colour; Least counts only classes claimed at least once and
  is a dash with fewer than two), Most claimed race, Most claimed guild, PvP
  ground (the zone with most player catches), Latest player.
- Ties go to the alphabetically first name. **[call]** There is no "least
  claimed" mob: dozens tie at ×1.
- A friend's dex carries no dates, guilds or player zones: Latest mob, Latest
  player, Most claimed guild and PvP ground are a dash, and so are the Guilds
  and PvP zones tiles.

### 5.9 Toolbar, search, sort, filter and compare

(changed after 1.7.0, user's call.) **[user]**

- **Size.** The window is 380 × 300. A 20 px **toolbar strip** sits between
  the rank progress line and the lists; tabs stay along the bottom; the lists
  keep their height.
- **Search.** The strip starts with a search box whose empty text reads
  "Search all souls". It is on Mobs, Players and Raids only (changed during
  build, user's call: it felt wrong on Me; Milestones and Friends have
  nothing to search either). **[user]** With 2 or more letters typed, the
  right list shows every mob, player and raid creature of the dex on screen
  whose name contains the text (it matches the same way as `/souldex find`:
  any case, accented letters included, plain text), names that start with
  it first; each row shows the name, and on the right where it was claimed and
  `×count`. Clicking a result opens its detail card over the results. Escape, clearing the box,
  picking a tab or clicking a left-list row ends the search. Nothing found:
  "No soul matching "<text>"." Results are not compare-coloured and the compare
  chips are hidden while browsing. A mob's card opened from a search result is
  the one the All row opens (below).
- **Sort.** A "Sort: <choice>" button on Mobs and Players; a click steps
  forward, a right-click back. Mobs: A–Z (default), Most claimed, Newest,
  Rarest. Players: Most claimed (default), A–Z, Newest. Newest is left out
  while browsing a friend (their dex has no dates). Rarest orders world
  bosses, then rares, then elites, then the rest. Ties go by name. The choice
  is saved per character and per tab. Raids keep their roster order and have
  no Sort button. A saved Newest falls back to the tab's default choice while
  browsing a friend. Stepping Sort while browsing saves that choice for your
  own dex too: there is one choice per tab.
- **Show.** A "Show: <choice>" button. On your own Mobs tab: All, Rare and
  elite, Mastered (1 star or more), Not mastered. Your own Players and Raids
  tabs have none, and there is no Show button while browsing a friend (the
  compare filter below takes its place). It is not saved: it returns to the
  first choice when the window closes or another dex is shown. Stepping
  Show closes an open card. Sort and Show are hidden during a search.
- **Group.** (changed after 1.8.0-beta.1, user's call: a way to see which
  guilds you keep meeting.) **[user]** A "Group: <choice>" button on your own
  Players tab, in the slot Show leaves free; a click steps forward, a
  right-click back. Class (default) lists classes as before; Guild makes the
  left list "All guilds" (the total of players), then each guild with its
  count of unique players, most first and ties A–Z, and "No guild" last
  (players with no readable guild). Guilds are matched by name alone.
  Picking a guild lists its players on the right, names in class colours, in
  the Players sort. The guild chosen is remembered apart from the class, so
  switching back returns to the class you had. Not saved: it returns to Class
  when the window closes or another dex is shown. Hidden during a search and
  while browsing a friend (their dex has no guilds); stepping it closes an
  open card.
- **All row.** The Mobs left list starts with "All zones" and the Players
  left list with "All classes", each with the total of the rows it lists
  (raid souls are not in the Mobs number). It is the selection the first
  time the window is opened; after that the selection is remembered as on
  the other tabs. Selected, the right list holds every soul of that tab once
  (a mob's count is its total over all zones). A mob's card opened from it
  shows the soul's total, first and last claim over every zone (First with
  the level at that earliest claim), and Where names its most-claimed zone
  ("Zone +N" when it has N more) instead of coordinates. The "Unknown soul"
  row appears only for a single zone under the first Show choice.
- **Compare (browsing a friend).** (changed after 1.8.0-alpha.1, user's call
  after playing it: a "Show:" button stepping through Their dex,
  Differences, Missing, Only mine and Shared hid its choices, two pairs of
  them looked alike, and the left list ignored the choice.) **[user]**
  - A soul they have and you don't is **Missing**, drawn green. A soul you
    have and they don't is **Only mine**, drawn amber (`ffb84d`, the same in
    every theme) and not clickable. Both having it is **Shared**. A mob counts
    by name over the whole dex, a player by key, a raid creature by NPC ID,
    whatever the zone.
  - **The filter is a row of four chips** over the lists on Mobs, Players and
    Raids, each with this tab's count: "Theirs N" (Missing and Shared
    together), "Missing N" (green), "Only mine N" (amber), "Shared N". The
    chosen one is lit; Theirs is the first choice. A click picks one and
    closes an open card. It is not saved: it returns to Theirs when the window
    closes or another dex is shown; a newer copy of the same friend's dex
    arriving while it is on screen keeps the search, the chosen chip and a
    card that is still in it. The chips are hidden during a search and until
    there is a dex to compare with. The window is 18 px taller while browsing
    for this row (with the banner of 5.7: 332), on every tab so it doesn't
    jump; **[call]** the row is empty on Me, Milestones and Friends.
  - **The lists follow the chip.** On Mobs and Players the left list shows
    the zones or classes of that side's souls, each with the number of them
    there, and "All zones" / "All classes" with their total: under Only mine
    these are your own zones and classes. The right list holds that side's
    souls. There is no "+N" beside a zone any more: the count already belongs
    to the chosen chip. Theirs lists their souls alone (a friend with 2 souls
    against your 120 read as the friend's dex otherwise).
  - An empty list says why: "Nothing claimed here yet." (Theirs), "Nothing
    here that you're missing.", "Nothing here that only you have.", "You
    share no souls here yet." An empty friend's dex still shows the chips, so
    Only mine can be listed against it.
  - **Raids** keep their left list. Under Theirs a raid's roster is shown
    whole, a creature only you have with its roster name in amber instead of
    "? ? ?"; the other chips keep the roster rows of that side. A soul only
    you have that is not on the roster (every soul of a raid whose roster is
    still sealed) is listed in amber at the end, with the name from your own
    dex, under Only mine alone. In the Raids counts, a soul of yours without a
    readable name is counted but not listed.
- **Column split.** On Mobs, Players and Raids the line between the lists can
  be dragged to widen the left list from 124 px (default) up to 200 px; the
  tooltip is "Drag to resize columns". Saved per character; `/souldex reset`
  and "Reset window" restore 124. The detail card keeps its place and may
  cover the widened part of the left list while open. Me and Friends keep
  their own widths.
- A filter that leaves nothing, or a zone list with no named soul under All
  (a dex of only unknown souls): "Nothing here matches."

## 6. Game layer

### 6.1 Points

A **first** claim scores the most; uniqueness stays the core. **[user]**

| Soul | First claim |
|------|-------------|
| Normal mob | 1 |
| Elite | 5 |
| Rare / rare elite | 10 |
| Boss (world boss classification, or raid boss in the data) | 25 |
| Player | 10 |

Raid trash uses the same table by its classification. **[call on values;
the user agreed to this table as an example]**

(changed after 1.2.4: until then repeats were counted and never scored.) The
user wanted a way to keep earning points for warlocks who install late or
farm one spot, "without the ability to it to be abused". **[user]** Claiming a
soul **again** now scores by what it is:

| Soul | Claiming it again |
|------|-------------------|
| Raid boss, world boss | The same 25 points, every claim: "a kill is a kill" and lockouts limit it. The user kept this after seeing it outpace PvP long term: you aren't always raiding with the same group. **[user]** |
| Player | 3 points, at most once a day for each player. **[user: "a few points", so a PvP-only warlock keeps pace with a raider; 3 and "per player" are the builder's reading]** |
| Rare / rare elite | 2 points, at most once a day for each rare. **[call]** |
| Everything else (normal, elite, raid trash) | Mastery stars, below. **[user]** |

**Mastery.** Claims of the same mob (all zones together) earn it stars at 10,
25, 50, 100, 250, 500, 750 and 1,000 claims, then one more star every 500 claims,
with no end. **[user: runway to 1,000, several milestones, one of them at
750, a star every 500 after]** Each star pays points once: 1, 1, 2, 3, 5, 8, 8
and 10 for the first eight (38 in all), then 5 for each later star; an elite
earns double.
**[call on thresholds below 1,000 and on values]**

- "A day" is a UTC calendar day (`floor(time / 86400)`), compared with the
  soul's previous claim: a second claim on the same day, or with a clock that
  went backwards, pays nothing. **[call]**
- Past claims are credited. Stars and boss repeats are worked out from the
  saved claim counts (`Points.mobWorth`), so an existing dex gains them on
  update with no migration. Daily points for players and rares are kept in
  the entry's `bonus` and start from the update. **[call]**
- Which rule applies: classification `worldboss` or 25 first-claim points is a
  boss; `rare` / `rareelite` is daily; anything else is mastery (`Points.rule`).
- A friend's dex arrives with each soul's full worth in its points (the wire
  format is unchanged) and is scored at face value (`db.flat`). Their mobs
  still show stars from their counts; their raid creatures show none.
- Shown: rows put the stars before the count ("3★ ×212", a fel-green star so
  it isn't read as the elite's yellow star); the detail pane has a "Mastery"
  line, "3★ · 212/250" with a progress bar to the next star; the points line
  is everything that soul has scored; the Me tab has "Mastery stars".
- A claim that earns a star shows the popup even though the soul isn't new:
  title "MASTERY: N STARS" in fel green, then "<zone> · ×N claimed" and the points,
  with the sound, and a chat line "Mastery: <name> reached N stars (+N pts)."

### 6.2 New-soul popup and sound

- Catching a mob you already have, in a new place, adds it to that place's
  list quietly: no popup, no points. **[call]** "Soul #N" in the toast is
  how many different souls the dex holds after this catch: unique mobs (raid
  creatures included) plus unique players, across all zones (a 42nd different
  soul reads "Soul #42"). **[user]** A new raid slot whose name the dex
  already has adds no soul, so its toast leaves the number out rather than
  repeat it. **[call]**
- On a **first** catch only (mob, player or raid entry), a small purple toast
  slides in near the top of the screen (0.3 s slide, 4 s hold, 0.5 s fade): a title,
  the name, place, "Soul #N", and "+N pts". A short sound plays. **[user]**
- (changed after 1.2.4: rebrand.) The title names what was claimed: "SOUL
  CLAIMED", "ELITE SOUL CLAIMED", "RARE SOUL CLAIMED", "RARE ELITE SOUL
  CLAIMED", "BOSS SOUL CLAIMED" or "PLAYER SOUL CLAIMED"; the rarity is no
  longer repeated after the name. The popup's border and title take the soul's
  colour (rarity or class colour; purple for an ordinary mob). **[call]**
- (changed after 1.2.4: the user found the first rebrand had "too much gold" and wanted it
  "darker and demonesque".) Ranks, milestone names and rank-ups use fel green
  (`9dff3a`), not gold; the flavour line in the detail pane is a soft violet
  (`b9a6d9`), not yellow. Gold is left to elites, where the game itself uses it. **[user]**
- A soul named by whisper (4.2) gets its popup and sound when the name
  arrives, possibly a few seconds after the shard, or after combat. **[user]**
- The popup and the sound each have their own on/off setting. **[user]**
- (changed during build: a hitch on the first popup.) The popup frame is built
  when the world first loads (only if the popup is on), not on the first catch,
  and the popup and sound come one frame
  after the bag scan that records the catch, so neither lands on that frame.
- (changed during build: the first catch still lagged; testing with the sound
  off showed it was the game reading the sound file on first play.) When the
  world first loads, behind the loading screen, the catch sound is started and
  stopped at once so it is already loaded. Only when the sound setting is on
  and the client has `StopSound` (otherwise it would be heard).
- Ticking the popup or sound box in the options builds the popup / loads the
  sound right then, so the first catch after switching one on doesn't lag either.

- (changed after 1.2.4: UI rework.) The popup is 330 px wide with a 3 px bar
  on its left edge and a fade of the same colour behind the icon (the soul's
  colour; fel green for a mastery star). The points are no longer in the
  second line: they stand large on the right ("+25" over "PTS"). As it lands
  a band of light crosses it once (0.45 s). **[user]**
- (changed after 1.2.4: rank emblems.) The popup's icon is your rank emblem
  after the claim (so the claim that ranks you up shows the new one); the
  rank-up popup's is the new rank's. **[user]**
- A rank-up no longer borrows the soul's popup. A second popup appears under
  it: "RANK UP", the rank in fel green, "Rank 4 of 8 · next: Reaper at 2,500"
  ("the highest rank" at the top), and the score on the right. **[user]**
- Sounds: the level-up fanfare for a rank-up, a heavier loot chime for a boss
  (any creature claim worth 25 or more), the usual chime otherwise
  (`Capture.soundFor`). Only the usual chime is loaded ahead at login, so the
  other two may hitch the first time they play. **[user for different
  sounds; call on which]**

### 6.3 Shard tooltip

- Hovering a Soul Shard in your bags changes its tooltip: the item name line
  ("Soul Shard") becomes "Soul of <name>" (in rarity or class colour), and a
  "<zone> · <date>" line is added at the bottom. Nothing else changes. **[user]**
  (changed after 1.2.4: the user wanted the name in the title, not repeated
  under "Soul Shard".) If the name line can't be found, "Soul of <name>" is
  added as a line instead.
- (changed during build: one palette.) The tooltip, the popup and the window
  use the same rarity colours (`Rarity.lua`: elite gold, rare silver, boss
  orange, as in the mockups). The colour is saved with each shard, so shards
  named before this keep their old shade.
- (changed during build: WoW: Forever.) The addon keeps an item GUID → soul
  map (`SoulDexDB.shardSouls`), so the soul follows the shard exactly through
  moves, sorting, the bank and relogs. The tooltip lines are added through
  `TooltipDataProcessor` (item tooltips); the shard is found by the tooltip
  data's GUID, or by the bag slot the tooltip was set from. Forbidden or
  protected tooltips are left alone. Without `TooltipDataProcessor` the old
  `GameTooltip:SetBagItem` hook is used.
- An Unknown soul shard shows a grey "Unknown soul" as its name instead of
  "Soul of <name>", then "<zone> · <date>".
- A shard held while its name is pending (4.2) shows the same grey "Unknown
  soul" with "<zone> · name pending", and becomes "Soul of <name>" when the
  name arrives.
- Shards from before the addon was installed keep the plain "Soul Shard" tooltip.

### 6.3a Unit tooltip

(changed after 1.4.0: the user asked for it.)

- Hovering a creature or player whose soul is in your dex adds one line at the
  bottom of their tooltip: "Soul collected", or "Soul collected ×N" once caught
  more than once. **[user]**
- A soul never caught adds nothing, to keep tooltips uncluttered. **[user]**
- Matched as the dex is keyed (4.3): a player by their joined name and your
  realm; a creature first by the NPC ID in its GUID against the Raids
  collection, then by name across Mobs and Raids (a raid creature's name counts
  as one soul, 4.5). **[call]**
- Only your own dex, never a friend's you are browsing. **[call]** The line is
  in the soul palette's lavender. **[call]**
- (changed after 1.5.0: the user asked for it.) In the options,
  the "Soul collected" on tooltips switch, **on** by default, `settings.unitTooltip`:
  off, unit tooltips are left as the game draws them. The shard tooltip (6.3)
  has no switch. **[user]**
- Added through `TooltipDataProcessor` (unit tooltips), else the
  `OnTooltipSetUnit` script. Forbidden or protected tooltips are left alone. A
  name, unit token or player flag that is secret or unknown adds nothing.
  **[call]**

### 6.4 Guild announcements

- **On by default** for big moments only: milestones and raid completions. **[user]**
  New raid bosses are not announced. **[call]** The small milestones (10 and
  50 mobs, 1 and 10 players) are not announced; announcing starts at 100
  unique mobs and 25 unique players. **[call]**
- One switch turns them off. Only sent when you're in a guild.
- The game silently drops addon guild messages during a boss encounter (and
  Mythic+), which is exactly when a raid completes. While chat is locked
  (`C_ChatInfo.InChatMessagingLockdown`, `IsEncounterInProgress`, or a
  secret answer from either) the message is held in `SoulDexDB.announceQueue`
  and sent when the lockdown ends (`ADDON_RESTRICTION_STATE_CHANGED`,
  `ENCOUNTER_END`, leaving combat, or the next login). Held messages survive
  a reload, wait while you're not in a guild (the roster may still be
  loading), expire after an hour, are capped at 10, and are dropped if
  announcements are turned off. **[call]**

- (changed after 1.2.4: rebrand.) Reaching the rank of Reaper or higher
  (rank 5 of 8, 2,500 points) is announced the same way: "SoulDex: reached the
  rank of <rank>!". Lower ranks are not. **[call]**

- (after 1.6.0) Every guild announcement, milestone or rank-up, ends with one
  short line in the warlock's voice after the news, e.g. "SoulDex: reached the
  rank of Reaper! They never learn." The line is picked by the message itself
  (`Flavour.announce`, eight lines in `Flavour.GUILD_TAILS`), so the same news
  always reads the same, and it is left off when the whole would pass guild
  chat's 255 bytes. **[user]**

### 6.5 Flavour text

Each mob gets one silly line built from templates using its type, family,
zone and name, e.g. "A Wolf of Elwynn. Bites first, howls later." **[user]**
The choice of line is fixed per mob (seeded from its name), so it never
changes. Templates cover every creature type, with family-specific lines
where they fit: the common beast families (Wolf, Spider, Boar, Cat, Bear,
Raptor, Crocolisk, Bat, Owl, Gorilla, Hyena, Scorpid, Turtle, Carrion Bird,
Tallstrider, Crab) have their own lines; other families, and clients in other
languages, use the Beast lines. Raid creatures get flavour lines too. The
wording is the builder's call. Players get no flavour
text. **[call]**

### 6.6 Ranks

(added after 1.2.4: rebrand.) The score earns a warlock rank. **[call on
names and thresholds]**

| Rank | Name | From (points) | Emblem |
|------|------|---------------|--------|
| 1 | Initiate | 0 | The shard only, at 60 % scale, its faces greyed, no glow: a dull grey sliver |
| 2 | Acolyte | 50 | Full-size violet shard on a soft violet glow |
| 3 | Soul Thief | 250 | + the dark disc and a thin plain iron band (no rivets) |
| 4 | Shardbinder | 1,000 | + the full band (keyline, bevel, lit and shadowed rims) with its eight rivets |
| 5 | Reaper | 2,500 | + three ring spikes: bottom and both sides |
| 6 | Soul Harvester | 5,000 | + five spikes, the fel-lit inner rim and fel light on the shard's lower edges |
| 7 | Soul Tyrant | 10,000 | + the fel bolts crackling off the shard; eight spikes, evenly round the ring |
| 8 | Lord of Souls | 25,000 | + the arcs across the shard's face, the outer fel aura, and the top three spikes drawn taller as a crown |

(Emblem column added after 1.2.4: rank emblems.) Each rank builds on
the one below it. **[user]** A new rank needs a new `art/rank<N>.tga`;
`spec/Art_spec.lua` enforces it. **[call]**

(changed after 1.6.0: colour themes.) Each colour theme has its own set,
drawn from the same art: the violet family takes the theme's main hue and
the fel-green family its accent (Fel: green shard, yellow-green bolts;
Shadow: indigo shard, violet lightning; Ember: blood-red shard, orange fire).
Soul Shard's set stays at `art/rank<N>.tga`; the others are
`art/<theme>/rank<N>.tga`, and a new rank needs one in every folder.
**[user]**

(Raised when repeat claims began to score, 6.1: a raider claiming every boss
each week can earn over 1,000 points a week. **[call]**)

- Nothing is saved: the rank is worked out from the score (`Ranks.lua`), so
  existing characters get theirs at once and a friend's rank comes from the
  score they already send.
- Shown on the Me tab (5.8), on a friend's lines in the Friends tab ("Rank"),
  and in the login line.
- A claim that crosses a threshold prints "Rank up: you are now <rank> (rank
  N of 8)." in your own chat, shows a second popup, "RANK UP" (6.2), and from Reaper on goes to guild chat (6.4).

### 6.7 Diagnostic log

(added after 1.8.0-alpha.2, user's call: Unknown souls and missing tooltip
counts in a dungeon, to be worked out from a log kept while playing.) A
second saved variable, `SoulDexLog` (per character, beside `SoulDexDB`), holds
lines of text, newest last, at most 15,000 (past that the oldest 1,000 go at
once). It is saved by the game at logout and `/reload`, like the dex.

- **On** by default in alpha, unbuilt (`dev`) and untagged test builds
  (`scripts/build.sh` between tags: `v1.7.0-21-g8f60850`), **off** in betas
  and releases; `/souldex log on|off` or the options switch "Diagnostic log"
  (7) overrides that, saved in `SoulDexLog.enabled`. Off, nothing is written
  and the frame events it logs are ignored. (added before 1.8.0-beta.1, user's
  call: off for players by default, a switch for those who want to help.)
- What is logged: the session start (addon and client version, character),
  the dex's shard and Unknown counts at load; zone and instance changes,
  encounter start, end and boss kill, combat start and end, XP gain lines,
  restriction-state changes; every target change (the raw reads that decide
  naming: name, GUID, player, level, classification, dead, hostile, and
  whether the identity is secret); each Drain Soul / Shadowburn cast event and
  which reading of the target was used (4.2); why a soul-name ask was or was
  not made, held, sent or failed, each reply and its settling (4.2); every bag
  scan that changed something (counts, why it was quiet, the capture window);
  each new shard and what it got; each recorded soul (named or Unknown, zone,
  points); bank, mail, trade and vendor windows; errors and blocked actions;
  and the shard and unit tooltip lookups, with why a unit got no
  "Soul collected" line (6.3a), at most once per shard or unit every 5 s. A
  shard tooltip line also says where the tooltip came from: the tooltip
  frame's name, its owner's name, the lookup that filled it (getter and
  arguments) and whether it was shown. A hidden one is another addon reading
  items. (added after the first logged session: 544 shard tooltips with no shard
  GUID, from an unknown source; they were Pawn's private scanning tooltip.) Each
  popup asked for, with whether it is switched on, and the popup's state just
  after it is shown and 1 s later (shown, visible, alpha, position, scale).
  (added after the Zul'Farrak log: new souls recorded, no popup seen, while
  `/souldex test` shows one.)
- Friends traffic, under `net` (added after 1.8.0-beta.1, user's call: a
  guild member running SoulDex never showed up on the Friends tab by himself,
  only once added by name, though he saw the player): at start, whether
  AceComm is there and the game's raw guild answers (`IsInGuild`, the guild's
  name) and class; each announcement with what asked for it (login,
  heartbeat, newcomer, group, claim, retry), the raw `IsInGuild` / `IsInRaid` /
  `IsInGroup` answers and the channels chosen; each message sent (kind,
  channel, whisper target, size) or not sent because the player isn't a
  warlock, and how each send ended once the game answered (`sent`, with
  `ok` or `failed` and the game's raw answer; added after 1.8.0-beta.1: that
  guild member answered whispers, yet nothing of his was heard on the guild
  channel, and only this tells a message the game refused from one that
  went out and was lost); each message heard (kind, channel, sender, size) and what became
  of it: `ok`, `own` (the player's own guild or group message coming back),
  `bad sender`, `bad message` (no readable text or sender at all),
  `not warlock` (with the class), `not accepted` (with whether
  the sender is added and whether their dex was asked for) or `unreadable`;
  every `recv` line carries the sender's last known SoulDex version (5.7),
  and a version message's line its version;
  a person newly listed and the channel they came by; people dropped for
  their class; joining or leaving a guild; adding and removing by name. No
  message's content is kept, only its first letter (its kind) and size.
- **[call]** A secret value is never turned into text: `Log.value` writes
  `<secret>`. The text of another player's whisper is never kept (only
  SoulDex's own marker lines). Item and creature GUIDs are cut to their last
  two parts.
- `/souldex log` says whether it is on and how many lines it holds, and where
  the file is; `/souldex log mark <note>` adds a `MARK` line with the note and
  where the player is, for "that last soul was wrong"; `/souldex log clear`
  empties it.
- `Log.lua` (pure) turns values into text and keeps the cap; `DebugLog.lua`
  (game) holds the saved table, `ns.log(cat, msg, fields)` and the command.
  Modules call `ns.log` only through a guard, so without it (the tests)
  nothing changes.

## 7. Settings

`/souldex` opens the window. `/souldex options` (and a small gear in the
window) opens settings. `/souldex add <name>` and `/souldex remove <name>`
manage the Friends list by name; `/souldex log ...` is the diagnostic log
(6.7); any other word prints the command list.

(changed after 1.3.0: a review of the comforts players expect from an addon.
**[user: "QOL things that most modern and well developed addons have"]**; the
choice of which is the builder's. **[call]**)

- `/souldex find <text>` looks a soul up by name: every mob, player and raid
  creature in your dex whose name contains the text (any case, accented
  letters such as Æ/æ and Ë/ë included, changed after 1.6.0; at least 2
  letters), names starting with it first, up to 8 lines in your own chat:
  "Hogger ×12 · Elwynn Forest" (the zone it was claimed in most, "+N" for its
  other zones; a player's class; a raid creature's raid), then "...and N
  more."
- `/souldex scale <60-160>` sets the window's size in percent; `/souldex
  reset` puts the window back in the middle at 100% and restores the column
  split (5.1, 5.9).
- `/souldex test` (and "Test popup" in the options) shows a sample new-soul
  popup, with the sound when that is on. Nothing is recorded.
- `/souldex version` prints the running version.
- A **key binding**, "Open or close SoulDex", under Options > Keybindings >
  AddOns > SoulDex (`Bindings.xml`). Unbound by default.
- SoulDex is in the game's **addon list by the minimap** (the addon
  compartment, through `## AddonCompartmentFunc` in the `.toc`), with the top
  rank's emblem as its icon: a click opens or closes the window, a right-click
  the options. Its tooltip shows the version, your rank and score.
- A **minimap button** (added after 1.8.0-beta.1, **[user]**): the same
  emblem on the minimap's edge, drawn by LibDBIcon from a LibDataBroker
  launcher named "SoulDex", the way most addons draw theirs, so minimap-button
  bags and broker bars (Titan Panel and the like) pick it up too. **[call]**
  Click and right-click do what the addon-list entry does, and its tooltip is
  the same. Drag it round the edge; its place is saved per character in
  `db.minimap.minimapPos` (degrees). The "Minimap button" switch (below) hides
  it; `db.minimap.hide` is `true` while it is hidden. A damaged value is
  dropped at load (`Settings.minimap`). The libraries come through `.pkgmeta`
  like Ace3's: LibDataBroker-1.1 from git, LibDBIcon-1.0 from CurseForge's
  Subversion server, so a build needs `svn` installed.
- The settings are also a page of the game's own Settings window (Options >
  AddOns > SoulDex), with the same controls as the small panel; both stay in
  step. A client without that API keeps only the small panel.
- When another SoulDex user in your guild or group (or an added friend) runs
  a newer version, one chat line per session says so: "A newer SoulDex is
  out: v1.5.0. You have v1.4.0." A release player is never told about a beta;
  a beta player is told about newer betas and releases. An unbuilt copy
  ("dev") neither tells nor is told.

After each login or `/reload`, one chat line shows the addon is on:
"SoulDex v<version> loaded. <Rank>, <score> pts. Type /souldex or /dex to
open." **[user]** (the rank and score were added with the rebrand; they are
left out if the dex isn't loaded yet). The settings:

- New-soul popup on/off
- New-soul sound on/off
- Guild announcements on/off
- Login message in chat on/off, **on** by default (changed after 1.3.0): the
  "loaded" line above.
- (Removed after 1.6.0: "Claim chatter in chat", one chat line per claim, which
  went unused, and the "Boss names after the fight (test)" switch: that
  behaviour is now always on. A saved value for either is dropped at load.)
- "Soul collected" on tooltips on/off, **on** by default (added after 1.5.0):
  the unit tooltip line (6.3a).
- "Minimap button" on/off, **on** by default (added after 1.8.0-beta.1): shows
  or hides the minimap button at once. Not a `db.settings` key: LibDBIcon
  keeps its own table, `db.minimap`.
- "Diagnostic log", on or off as 6.7 says (off in betas and releases): the
  log's own switch, not a `db.settings` key, kept in step with
  `/souldex log on|off`. Its (i) tooltip: it helps track down a soul that came
  out Unknown or wrong; it keeps a record in the saved variables and shows
  nothing in chat; `/souldex log` says where the file is.
- "I don't use mouseover macros", **off** by default (added after
  1.8.0-alpha.2, user's call): ticked, a hidden name is asked for wherever the
  mouse and focus are (4.2). A small (i) help icon after its label (the game's
  `Interface\common\help-i`, a "?" if the client lacks it) shows a short
  tooltip on hover: fewer Unknown souls in dungeons and raids; tick it if you
  cast only at your target; in orange, leave it off with mouseover or focus
  macros, or a soul could get your target's name.

The same controls are drawn on both surfaces, the small panel and the game's
Settings page, and each follows a change made on the other. Top to bottom:
the switches, the Theme row, the SIZE section, then two buttons.

(added after 1.6.0: colour themes, **[user]**.) Under the switches, a rule
and a **Theme** row: the label, then `<  Soul Shard  >` with the small `<` and
`>` buttons. They step through Soul Shard, Fel, Shadow and Ember, wrapping
round. The theme applies at once, with no `/reload`: the window, its lists,
the trophy card, the Me and Friends tabs, the options panel and the rank
emblems repaint, and a silent sample popup shows the new look. Saved per
character as `db.settings.theme` (an id: `soulshard`, `fel`, `shadow`,
`ember`); an unknown or damaged value loads as Soul Shard. Chat lines and the
game's tooltip keep their colours in every theme. There is no slash command
for it. **[call]**

Under the Theme row, a **SIZE** section **[user]** with one row per thing that can
be made bigger or smaller, each a label, then `-  100%  +`:

- **Window**: the dex window, text and all. Saved as `db.window.scale`.
- **Popup**: the new-soul and rank-up popups. Saved as `db.settings.popupScale`.

Each click is one 10 % step, from 60 % to 160 % (`Settings.scale` rounds to 5 %
and keeps any saved value inside the limits; a damaged one falls back to 100 %).
The change is applied at once: the window resizes where it stands (a window
that was dragged keeps its anchored corner at the same place on screen, one
that never was stays centred), and a popup step shows a silent sample popup
("Hogger", recorded nowhere) at the new size, also while the popup switch is
off; it replaces a real popup that is on screen. The popups stay the same distance from the top of the screen at every
size (`Toast.offsets`). A `-` or `+` that can go no further is dimmed. A small
"Reset" on the SIZE line, shown only while a size is not 100 %, puts both back.
The options panel itself is never scaled, so its buttons stay under the cursor.
`/souldex scale <percent>` sets the same Window size (to any 5 %), and open
options show it at once.

Under SIZE, two buttons (added after 1.3.0, **[call]**):
- **Test popup** (also `/souldex test`): the same sample popup, with the
  claim sound when the sound switch is on. Only the SIZE row's own preview is
  silent.
- **Reset window** (also `/souldex reset`): the window back in the middle of
  the screen **and** at 100 %, and restores the column split (5.9). It
  differs from SIZE's "Reset", which leaves the window where it is and also
  resets the Popup size.

There is no separate text-size setting: the window is a fixed layout drawn
around the game's own fonts, so its text grows and shrinks with the Window
size rather than on its own.

All saved.

## 7a. Code layout

(changed during build: the module list is owned by `CLAUDE.md`, not this
spec.) Notably the UI is split across `UI.lua` (window, tabs, panes),
`UIList.lua` (pooled scrolling list and the shared small button),
`UIFormat.lua` (text and colour helpers; rarity colours come from `Rarity.lua`) and `UIDetail.lua` (detail pane content), and the Friends network
glue and tab live in `Net.lua`.

(changed after 1.2.4: rank emblems.) `art/` holds the emblem textures
(`rank1.tga` to `rank8.tga`; shipped, generated, never hand-edited);
`scripts/art/` holds their source (`emblem.html`) and build (`render.sh`),
which are not shipped. `Ranks.emblem(index)` gives a rank's texture path, and
`Ranks.of(score).emblem` the one for a score. **[call]**

(changed after 1.6.0: colour themes.) `Themes.lua` (pure) holds the four
palettes under shared slot names. `UIFormat.applyTheme(id)` refills
`UIFormat.COLORS` in place, so every file reading it follows. The painting
helpers in `UIList.lua` take a slot name or a hex colour; what was painted
by slot name is remembered and `UIList.repaint()` paints it again.
`UI.setTheme(id)` saves, refills, repaints and redraws. `Ranks.emblem(index,
theme)` takes the theme in use when none is given; `emblem.html?theme=<id>`
and `render.sh` draw every theme's set. **[call]**

## 8. Left to the builder

- How death, Drain Soul, Shadowburn and shard appearance are tracked and
  matched (4.2), within the rule "never a wrong name in the dex".
- The addon message protocol, throttling and data sizes for Friends.
- The raid data generation script and source.
- The exact template wording and layout details of Milestones and Friends,
  within the style of the mockups.
- Which zones count as "Dungeons" (instance type party) and how continents
  are found.

## 9. What only the user can check in game

One list, grouped by feature. Enable script errors first, then `/reload`.

**Startup**
- No Lua errors and no chat spam after `/reload`; in particular no "blocked
  from an action only available to the Blizzard UI" error. If a chat line
  "The game refused some events (...)" appears, report which events.
- After `/reload`, `/dump SoulDexDB.window` and `/dump SoulDexDB.friends` are
  tables (the on-load hooks ran), and `/dump SoulDexDB.shardSouls` lists the
  shards in your bags.
- After `/reload` with shards in bags, wait about 1 s: no popups, and existing
  named shards keep their tooltip lines (all bags). A shard obtained in the
  first second after login is not a catch (accepted).
- Beta-client bug (not ours): SavedVariables can fail to load after a
  reload; if the dex is suddenly empty, relog before reporting a bug.

**Catching**
- Put a raid marker on a mob in a dungeon and Drain Soul it: the dex and the
  shard's tooltip show its plain name, no `{rt8}` in front. A soul saved with
  one by 1.5.1 or earlier shows its plain name after the update.
- Drain Soul a mob to death and get a shard: the popup "SOUL CLAIMED"
  appears at top centre (name in rarity colour, zone, "Soul #N", "+N pts"),
  a sound plays, it holds 4 s, then fades (about 5 s in all); a second quick kill replaces it.
  The first catch after a `/reload` or a fresh login, with the sound on, shows
  it and plays the sound without a hitch, and no sound is heard at login.
  The same after logging in with the popup and sound off, then ticking both in
  `/souldex options`: no sound is heard on ticking, and the next catch has no hitch.
  The mob is listed under the right place.
- The same mob name again: no popup or sound. The same mob in another zone:
  listed there, no popup.
- Drain Soul mob A, interrupt it (move), then Drain Soul mob B to death more
  than 3 s later -> the dex records B only. Start Drain Soul on B within 3 s
  of breaking off A and kill B quickly -> the shard may stay unnamed (accepted;
  never A's name).
- Chain-cast in a dungeon pack: Drain Soul a mob to death and start Drain Soul
  on the next one the moment it dies, then let that one live a few more seconds.
  The first mob's shard reads "Soul of <name>" about 3 s after it lands (not
  "Soul Shard" for good), and the first mob is in the dex; the second mob's own
  shard is named after it once it dies.
- Kill a mob with Drain Soul cast through a mouseover macro while targeting a
  different mob -> recorded as Unknown soul, never the targeted mob's name.
- In a dungeon with "I don't use mouseover macros" off: Drain Soul your target
  to death with the mouse resting on another mob -> Unknown soul. Hover the (i)
  after the option: a short tooltip with an orange warning line. Tick the
  option and do the same -> the soul gets its
  name. The choice survives `/reload`.
- A Drain Soul kill that gives two shards (a damage-tick shard landing with the
  kill's, or a moment before it): both shards' tooltips read "Soul of <name>",
  the popup shows once, and the mob's count goes up by one.
- A Shadowburn kill that yields a shard counts (untested so far: please check).
  A kill whose shard came from elsewhere, or with no Drain Soul/Shadowburn:
  no catch, no name.
- If the game hides a target's name (it shows as secret/"Unknown"): the
  catch appears as a muted "Unknown soul ×N" row at the end of that zone's
  list; no popup, no sound, no points, the unique-mob count does not change.
- Dungeon (party) kills are grouped under "Dungeons". A raid kill fills its
  slot in the Raids tab and is not listed under Mobs. A PvP Drain Soul kill
  appears under the player's class with class, race and guild.
- `/dump SoulDexDB.shardSouls` after catches shows entries keyed by item GUID,
  each `{ soul = <table or false>, seen = <time> }`; `SoulDexDB.shardSlots`
  is gone.
- With the bank open, or an item on the cursor, take a shard from a Drain Soul
  kill: it stays unnamed (accepted). Then, within a few seconds, take a shard
  from the mailbox or a trade: that one stays unnamed too, never the mob's name.
- Drain Soul a mob to death with the mailbox, a trade or a vendor window open:
  the shard stays unnamed (accepted).
- Open the mailbox, close it (or walk away from it), then without a reload
  Drain Soul a mob to death: the shard takes the mob's name. Same after the
  bank and a vendor.
- With the bank open, take a shard out of it within a few seconds of a Drain
  Soul kill elsewhere in range: the bank shard stays unnamed.
- The popup's "Soul #N" counts every different soul in your dex (mobs, raid
  creatures and players, all zones): with 41 already, a new one reads
  "Soul #42". Players and raid creatures show it too.
- Drain Soul a raid creature: its detail pane (Raids tab) shows its rarity
  (Elite / Boss) and a "Lv 60 Humanoid" style line, if the game gave a level.

**Soul-name whisper** (in a dungeon; details in
`docs/superpowers/specs/2026-11-15-soul-name-whisper-design.md`)
- **Test this first:** Drain Soul a mob out of combat -> the popup shows its
  real name, with points, and no red "Interface action failed" error appears
  (the whisper is sent from a spell event, not a key press; this was never
  probed). No `SDX1:` line shows in chat in normal play (a reply that arrives
  as a secret value can't be filtered and may show; see Known limitations).
  If the send is blocked anyway, SoulDex prints "Soul names in dungeons are
  off for this session" once, the shard ends as an Unknown soul, and no more
  whispers go out until a `/reload`.
- Same mid-pull -> the popup comes within a few seconds (after combat at the
  latest).
- During a boss encounter -> the shard ends as an Unknown soul (chat is
  locked), and no "Interface action failed" error appears.
- Drain Soul with the mouse over a different mob -> Unknown soul, never the
  other mob's name.
- `/reload` within a few seconds of a drain -> that shard is an Unknown soul
  after the reload, counted once.
- After a drain in a dungeon, and again after its popup, `/r` still targets
  whoever last whispered you, not yourself.
- While a name is pending, hovering the shard shows the grey "Unknown soul"
  with "<zone> · name pending", then "Soul of <name>" once it arrives.

**Shard tooltip**
- Hover the new shard: the tooltip's top line reads "Soul of <name>" (name
  coloured) instead of "Soul Shard", the box is wide enough for it, and
  "<zone> · <date>" is the last line; an Unknown soul shard's top line is a grey
  "Unknown soul". Old or unmatched shards still say "Soul Shard" with no extra lines. Move the shard to another bag,
  sort the bags, put it in the bank and take it out, relog: the line stays on
  that exact shard.

**Unit tooltip**
- Hover a mob you have caught once: the last tooltip line is a lavender "Soul
  collected"; one caught three times says "Soul collected ×3". Hover a mob you
  have never caught: no extra line.
- Hover a player you have sharded: "Soul collected" at the bottom; one you
  haven't: nothing. A raid boss you have caught shows it too, in and out of the
  raid.
- In combat and in instances (where names may be hidden): no errors, no
  "Interface action failed", and at worst the line is missing.
- The line appears once, even while the tooltip refreshes on a moving mob.
- Untick the "Soul collected" on tooltips switch in the options: hovering a caught
  mob or player adds no line, and the shard tooltip still names its soul. Tick
  it again: the line is back on the next hover. The choice survives `/reload`.

**Window**
- Log in or `/reload`: one chat line "SoulDex v<version> loaded. <Rank>,
  <score> pts. Type /souldex or /dex to open.", the rank in fel green (with a version number such as "v1.1.0", not
  "dev", in a built copy; "dev" only in an unbuilt checkout).
- `/souldex` opens a small dark-purple window with the score at the top right,
  a gear and a ×, and tabs Me · Mobs · Players · Raids · Milestones · Friends.
  `/souldex`, Escape or × closes it.
- Drag the title bar; `/reload` and reopen: same position and same last tab.
- Mobs: group headers (Eastern Kingdoms / Kalimdor / Dungeons) with places and
  counts; elites gold with a star icon, rares silver, world bosses orange with
  a skull icon. With many rows the wheel scrolls; clicking a place near the
  bottom of a scrolled left list keeps its scroll, the right list starts at
  the top, and a new catch moves neither list.
- Click a mob: a darker pane slides in over the names (about 0.2 s) with name,
  "Lv 11 Humanoid · Gnoll", flavour line, Caught x N, First, Where, Last and
  green points. "« Back" (brightens on hover) and × close it; clicking a place
  or another tab closes it at once.
- Players: class-coloured groups; the player pane shows class, race, guild,
  first and last with level, places with coordinates, points.
- Raids: every raid with caught/total or a tick icon; uncaught mobs show as
  dim "? ? ?" (bosses with a dark skull) and do nothing on click.
- Milestones: each reads "<name> · <goal>"; earned ones have the name in fel green
  and a date, the rest are dimmed with progress and a thin green bar under
  the row. Crossing one prints "Milestone earned: <name> (<goal>)"; a guild message goes out only for the
  announce milestones (100 mobs, 25 players, raids), only in a guild with
  announcements on.
- (after 1.6.0) A guild milestone or rank-up message reads the news first, then
  one short warlock line ("... reached the rank of Reaper! They never learn.").
  The same milestone gives the same line every time.
- Friends during a lockdown (after 1.8.0): with the diagnostic log on,
  `/console addonChatRestrictionsForced 1`, `/reload`, wait 15 seconds,
  `/console addonChatRestrictionsForced 0`, wait a minute, `/reload`. The log
  shows the login `announce` with `sent ... result="failed"`, then an
  `announce why="retry"` with `result="ok"` within a minute of the
  restriction going off, and your own message heard back (`result="own"`).
- Announcement during a lockdown: `/console addonChatRestrictionsForced 1`,
  then earn an announce milestone (or a raid completion during a boss
  fight). Only the "Milestone earned" chat line appears, no guild message.
  `/console addonChatRestrictionsForced 0` (or kill the boss): the guild
  message appears once. With it held, `/reload` and turn the restriction
  off: it still goes out once.

**Settings and commands**
- `/souldex options` or the gear opens five checkboxes (popup, sound, guild
  announcements, login message, "Soul collected" on tooltips); clicking the label text toggles too. Untick each in turn,
  `/reload`: still unticked, and the matching behaviour stops.
- The panel, top to bottom: five switches, a rule, "SIZE" with its two rows,
  then "Test popup" and "Reset window" side by side. Nothing overlaps, nothing
  is cut off at the panel's bottom edge, and clicking a SIZE row or a button
  never ticks the last checkbox above it. (**Please check**: the panel grew
  and was laid out blind.)
- Options, SIZE: click `+` on Window twice with the dex open: the window and
  its text grow each time, it reads "120%", and the window does not jump
  (**please check** after dragging it to a screen corner first). Click `-` down
  to "60%": the `-` dims and further clicks do nothing; everything in the
  window is still readable and lined up at 60 % and at 160 %.
- Click `+` on Popup: a sample popup ("ELITE SOUL CLAIMED", Hogger) appears at
  the new size with no sound, the same distance from the top of the screen as
  before, and nothing new is in the dex. At 160 % the next real claim that also
  ranks you up shows the rank-up popup just under the soul's, not overlapping.
- "Reset" appears on the SIZE line once a size is not 100 %; click it: both
  read "100%", the window and popups are back to normal, and "Reset" is gone.
  Change both sizes, `/reload`: both are kept.
- `/souldex help` (or any unknown word) prints the commands.
- `/dex`, `/dex options`, `/dex add <name>` do the same as their `/souldex`
  forms.

**Colour themes (after 1.6.0)** Drawn blind: none of this has been seen in game.
- Quit the game fully and start it again first (new emblem files in
  `art/fel/`, `art/shadow/`, `art/ember/`).
- Open the options: under the switches, a rule and a "Theme" row reading
  `<  Soul Shard  >`, the `>` lined up with the SIZE `+` buttons below. Nothing
  overlaps, nothing is cut off at the panel's bottom, and the game's Settings
  page (Options > AddOns > SoulDex) has the same row.
- With the dex open on Mobs, click `>`: it reads "Fel", and at once the window
  border, its shading, the tabs, the title, the rank chip, the progress line,
  the list rows, the selected-row marker and the rank emblem in the title bar
  are all green; a silent sample popup appears in the green look. Nothing in
  the window is still purple (**please check** the scroll thumb, the
  hover colour of a row, the `x` and the gear's hover).
- Click `>` again for "Shadow" (indigo, violet accent) and again for "Ember"
  (charcoal and blood red, orange accent), then once more: back to "Soul
  Shard", looking exactly as before this change.
- In each theme, open a mob's trophy card, the Me tab, Milestones and the
  Friends tab: the card's cells, quote bar, mastery stars and progress bar,
  the Me tiles and crest, and the Friends panes follow the theme. Elite gold,
  rare silver, boss orange and class colours look the same in every theme.
- In Ember, a boss row's orange name is still told apart from the accent
  (the selected-row marker, the mastery stars).
- Change the theme on the game's Settings page while the small panel is open
  too (or the other way round): both show the new name.
- Pick Shadow, `/reload`: the window and the first real popup are in Shadow.
- Claim something and rank up in a non-default theme: both popups use its
  border, title and accent, and show that theme's emblem.
- Every theme's emblems are recognisable at 14 px in the title bar.

**Comforts and fixes (after 1.3.0)** None of this has been seen in game.
- Fully restart the game (new files). No Lua errors at login.
- The addon list by the minimap has a SoulDex entry with the purple-and-green
  emblem. Hover: version, rank and score. Click: the window opens and closes.
  Right-click: the options panel. If there is no entry, report it.
- Options > Keybindings > AddOns has "SoulDex" with "Open or close SoulDex".
  Bind a key: it opens and closes the window. If the header reads
  `BINDING_HEADER_SOULDEX` or the entry is missing, report it.
- The game's Settings window (Esc > Options > AddOns) has a SoulDex page with
  eight switches, the SIZE section and two buttons. Tick one there: the small
  panel (`/souldex options`) shows the same, and the other way round. Step a
  size there with the small panel open beside it: both show the new percent,
  and "Reset" appears on both. If the page is blank, misplaced or missing,
  report it (the small panel still works).
- `/souldex scale 130` sizes the window to 130% and the SIZE row reads "130%",
  also with the options already open; `/souldex scale huge` explains itself.
- Drag the window to a corner, then "Reset window" (or `/souldex reset`): it
  is back in the middle at 100%, and SIZE's Window row reads "100%".
- Hover the window's bottom-right corner: the size grip lights up and says
  "Drag to resize". Drag it down-right: the whole window grows in steps, its
  top-left corner staying where it is; up-left shrinks it, never below 60% or
  above 160%. Let go, `/reload` and open it: same size and place, and SIZE's
  Window row shows the new percentage. Dragging the title bar still moves it.
- "Test popup" and `/souldex test`: the popup shows "ELITE SOUL CLAIMED",
  Hogger, "+5", with the sound when the sound switch is on. Nothing is added
  to the dex.
- Untick "Login message in chat", `/reload`: no "loaded" line. Tick it again.
- `/souldex find <part of a name you have>`: a heading and one line per soul
  with its count and zone. `/souldex find zzzz`: "No soul matching". With a
  soul whose name starts with an accented capital (an "Æ" name), searching
  its lower-case start ("æ...") finds it too.
- `/souldex version` prints the version; hovering the gear shows "Options".
- Catching still works after the shard-map change: drain a mob, get the popup,
  the shard's tooltip names it; `/reload`, the tooltip still names it; move the
  shard to the bank and back, it still names it.
- In a dungeon: drain a mob, let the channel end, drain the **same** mob again
  and kill it. Its shard gets the name (before, it stayed unnamed).
- In a dungeon: press Drain Soul and Tab to another mob at once, before the
  channel bar appears. The soul should be an Unknown soul, never the second
  mob's name.
- Shadowburn one mob, start Drain Soul on another at once, let the first die:
  its shard is unnamed, not named after the second mob.
- With two characters on different versions in one guild or group: the older
  one prints "A newer SoulDex is out: ..." once, and not again that session.
- Friends, with a second player on this build: Browse dex on a large dex
  reads "Receiving X's dex... ~N min" with no "asking again" line, and opens
  when done. Close the window while it is on its way: it stays closed and one
  chat line says the dex arrived. With the other player on 1.3.0: browsing
  works as before, both ways.
- `/souldex add <a name that isn't online>`: the name appears in the left
  list at once ("Not heard from yet."), and its × removes it.
- Hover a Friends row so its × shows and wait a minute: the × stays.
- Clean up right after login in a guild: either it removes only people
  outside the guild and group, or it says nobody was removed; pressed again a
  moment later it works. No guild member disappears from the list.
- Me tab, "Latest": a soul claimed this afternoon still reads "today" in the
  evening.
- (after 1.4.0-beta.1) In a listed raid, drain a trash mob out of a boss
  fight: after the popup, the Raids tab shows it claimed in that raid's list,
  not under Mobs > Raids.
- (after 1.4.0-beta.1; always on since after 1.6.0) In a dungeon with a boss
  that starts an encounter (Arcanist Doan in the Scarlet Monastery Library
  did): drain the boss so it dies during your
  channel, and **keep it targeted** until a few seconds after it dies. Expected:
  no red "Interface action failed" error, the shard's tooltip reads "name
  pending" for a moment, then the popup names the boss. If instead the soul is
  Unknown, or the chat line "Soul names in dungeons are off for this session"
  appears, report which. Then once more, but press Tab right after the boss
  dies: the soul should be Unknown, never another mob's name.
- (after 1.4.0-beta.1) While a second player browses your dex, nothing shows
  in your chat; if they log off while it is still sending, still nothing (no
  "No player named ..." lines).

**Raid data**
- In a raid, `/dump UnitGUID("target")` on a mob: the sixth dash-separated
  field of the GUID is the NPC ID and must match that mob's id in
  `src/RaidData.lua`. Check at least one boss and one trash mob.

**Forever raids** (added after 1.2.4)
- Raids tab: The Barrow Deeps and Hyjal Summit are the top two rows, each
  reading `TBD`; clicking one shows "Roster still sealed: 8 bosses wait
  inside. Every soul you claim here is kept." (13 for Hyjal Summit). The Me
  tile still reads "N / 7" and Milestones has no "The Barrow Deeps Drained".
- From 2026-12-09, inside each raid: `/dump GetInstanceInfo()`. The first
  value must be the raid's name as listed, the second `"raid"`; write down
  the eighth (the instance ID).
- Claim a soul there: the popup shows, the soul is listed under that raid in
  the Raids tab (not under Mobs), and the row reads `1 / ?`. After `/reload`
  it is still there.
- For each boss and a few trash mobs, `/dump UnitGUID("target")`: write down
  the name and the sixth dash-separated field. Also write down the names of
  the raid's boss achievements. These fill `src/ForeverData.lua`.

**Me tab**
- Me is the left-most of six tabs and all fit in the window. On top is your
  rank in fel green with the score in white, then "Rank N · next: <rank>" with
  "<points> pts to go" and a thin green bar under it showing how far along you
  are. Below, without needing to scroll: Unique mobs, Players, Raids
  completed, Souls taken, Zones visited, Most claimed,
  Top zone, (Unknown souls only if you have any) and Friends rank ("#2 of 3", or
  a dash with no friends seen). A new catch updates it while open; browsing a
  friend shows their rank and numbers without a Friends rank.

**UI rework (after 1.2.4)** Everything here is drawn blind; report anything
that overlaps, is cut off, or shows as a solid green square (a missing icon).
- Window: larger than before, lighter purple at the top shading to near-black
  at the bottom (a flat colour is acceptable; say which you see). The rank
  emblem sits at the left of the title. Right of the title: your rank in
  green in a small box, then the total and score, the gear and ×. None of
  these overlap, including on the Milestones tab and while browsing a friend
  ("« Friends" button, the friend's name as the title).
- Under the title a thin line is green from the left as far as your progress
  to the next rank.
- The active tab has a green underline; the selected zone, class or raid has
  a green mark on its left edge; each soul's row has a thin stripe on its left
  (gold for elites, silver rares, orange bosses).
- Click a mob: the card slides in. Check the tinted header, the icon (right
  for a beast, humanoid, undead, demon, elemental; the rank emblem otherwise),
  name, the line under it, the points badge at the top right, the flavour
  line with a bar beside it, the row of eight stars with "N / M to next
  star" and a bar, the four boxes (Claimed, First, Where, Last) with their
  values readable, and "« Back" at the bottom right. A raid boss and a rare
  have no star row. A player shows crossed swords, Sharded / Guild / First /
  Last, and their places below.
- Me: rank emblem, rank, "RANK N OF 8", score, bar and "N pts to <rank>" on the
  left; six boxes with a number over a small label; under them RECORDS with
  Most claimed, Nemesis, Hunting ground, Rarest trophy, Latest ("today"),
  Best day (a dash until your first claim after updating) and Zones hunted.
- Milestones: MOBS / PLAYERS / RAIDS headers with "N of M"; unearned ones
  first with bars; clicking "N earned" shows and hides the earned ones.
- Popup: a coloured bar at its left edge, the points large on the right
  ("+5" over "PTS"), and a band of light that crosses once. Ranking up shows
  a second popup just under it with "RANK UP" and plays a different sound; a
  boss plays a different sound too. Neither popup overlaps the other.

**Rank emblems (after 1.2.4)**
- Quit the game fully and start it again before these checks: the client
  only picks up newly added addon files at a full restart, and `/reload` does
  not load new texture files.
- The title bar, the Me crest and both popups show the emblem: no green
  square, not upside down, not mirrored, no dark or coloured box round it.
- The card of a mob with no known type shows the emblem whole, not cropped,
  on a dark square with the soul-coloured border.
- `/souldex` on a low and a high character (or a friend's dex): the emblem
  differs by rank, and the title-bar one changes while browsing a friend.
- Ranking up: both popups show the new rank's emblem.
- The 14 px title-bar emblem is recognisable.
- If every emblem is still a green square after a full restart, the client
  does not read this TGA form: report it.

**Rebrand (after 1.2.4)**
- The popup's title and border follow the soul: purple "SOUL CLAIMED" for an
  ordinary mob, gold "ELITE SOUL CLAIMED" for an elite, silver for a rare,
  orange "BOSS SOUL CLAIMED" for a boss, the class colour and "PLAYER SOUL
  CLAIMED" for a player. The name line no longer ends in "(Elite)".
- Rank up: on a low character, claim souls until the score passes 50. That
  claim shows a second popup, "RANK UP" and "Acolyte" in fel green, and chat
  shows "Rank up: you are now Acolyte (rank 2 of 8)." No guild message below
  Reaper (2,500 points).
- Progress bars: an unfinished raid in the Raids list, each unearned
  milestone and the Me tab's second line have a 2 px green bar along the
  bottom of the row, as wide as the progress; no bar on a finished raid or an
  earned milestone, and no stray bars on other rows after switching tabs or
  scrolling. **Please check** the bars sit inside the row and don't overlap
  the text.
- Friends: clicking a person shows a fel-green "Rank" line above their score.
- Mastery: claim the same ordinary mob 10 times. The 10th claim shows the
  popup "MASTERY: 1 STAR" in fel green with "<zone> · ×10 claimed" and "+1"
  (+2 for an elite) and chat says "Mastery: <name> reached 1 star (+1 pts).".
  Its row then reads "1★ ×10" with a small **green** star (**please check**
  the star is green, not yellow, and sits on the text line), and its details
  have a "Mastery" line "1★ · 10/25" with a bar. The Me tab's "Mastery stars"
  goes up by one. A mob you had already claimed 10 or more times before
  updating shows its stars at once, and the score is higher than before.
- Raid boss: claim a boss you already have. The score rises by 25 again; no
  popup (it isn't new and bosses earn no stars).
- Player: claim a player you already have on a later day: +3 points, once.
  Claim them again the same day: nothing. A rare works the same with +2.
- Options: the first two boxes read "New-soul popup" and "New-soul sound".
- An empty Mobs tab reads "No souls claimed yet. Go drain something." on one
  or two lines, not cut off.

**Friends** (two players A and B on a packaged build, same realm)
- Same guild: within about 5 s of login the Friends tab on both lists both
  names by score, you in your ranked place marked "(you)". Alone, your row is
  hidden, the left side shows the help text ("Guild and group members with SoulDex appear here." and "/souldex add <name>") and the right side is empty.
- Click the other person: Rank, Score, Unique mobs, Players, Raids completed, online.
- A clicks Browse dex: "Asking B..." then B's dex fills every tab, the title
  reads B's name with a "« Friends" button, and entries B has and
  A lacks are green. A catch made while browsing does not change the view;
  "« Friends" returns to the Friends tab, on A's own dex including it, with B
  still selected. Close the window while
  browsing, then `/souldex`: it opens on A's own dex.
- Not in a guild: a party invite makes each appear within 30 s.
- Not grouped: typing B's name into "Add..." (Enter), or `/souldex add B`,
  shows B within about a minute; hovering the row shows a × that removes B
  (or `/souldex remove B`). Do this with B's full two-part name (for example
  `/souldex add Forgot Shards`): B is added, and B's score appears once B is
  online. **Please check** that whispers to a two-part name reach B (if not,
  B never appears; tell the builder).
- Hover a guild member you never added: a × shows and removes them; they come
  back on their next score update.
- Two-part names such as "2. Psepsis Doomchov" fit in the list beside the
  score; hovering any person shows a tooltip with their full name. The right
  side (their name and "online", Raids completed) still fits.
- Click "Clean up" beside the add box: a dialog asks first; "Remove" drops
  everyone you didn't add who isn't in your guild or group right now and
  prints how many; "Cancel" changes nothing.
- An offline or misspelt name causes no "No player named..." spam; the row
  stays dimmed ("Not heard from yet."). Browsing an offline person: after
  60 s a chat line "No answer from X yet, asking again...", after 90 s
  "No answer from X." in chat and on the tab.
- Browse A, then quickly browse B: only B's dex opens, even if A answers late.
- Saved copies: after A has browsed B once, B's pane shows "Dex saved: up to
  date". Browse dex again: B's dex opens at once, titled with B's full name,
  and the tab never shows "Asking B..." (nothing is sent). B catches
  something: within about 30 s B's pane shows today's date instead of "up to
  date"; Browse dex opens the copy at once titled "<B's first name> · saved
  today", and shortly after the fresh dex replaces it (the title goes back to
  B's full name, the pane back to "up to date"). Go back with "« Friends"
  before it arrives and it doesn't pull you back. B logs out: about 10 minutes
  later (B dimmed, "offline") Browse dex still opens the copy at once with no
  chat lines. `/reload`: still there. Remove B with the ×: the copy is gone
  (add B again and the pane has no "Dex saved").
- B logs out: about 10 minutes later B is dimmed, "offline" and "Last seen
  <date>". A catch on B updates B's score on A within about 30 s (guild/group)
  or 60 s (added friend only).
- Warlocks only: a non-warlock guild member running SoulDex (1.6.0 or older)
  who was on the Friends tab disappears from it within a few seconds of
  logging in, once the guild roster loads; one on the new version never
  appears on anyone's tab. In a group with a non-warlock running SoulDex,
  they don't appear either. Typing a guild mage's name into "Add..." prints
  "<name> isn't a warlock." Log in a non-warlock with SoulDex: no Lua errors,
  the Friends tab still lists warlocks, and warlocks don't see them.
- A dev checkout without `Libs/`: one chat line "Friends are offline:
  AceComm-3.0 is missing...", no Lua errors.

**Browsing is marked (5.7)** Not seen in game.
- Click Browse dex on a friend: the window opens on their Me tab, its edge and
  the tabs turn blue, it is a little taller, and a blue line over the tabs
  reads "Browsing <name>'s dex · pick a tab". The line does not overlap the
  lists, the tabs or the resize grip, and a long two-part name is not cut off.
- The Me tab reads the friend's first name ("Psepsis" for Psepsis Doomchov),
  and all six tabs still fit along the bottom without touching the resize
  grip. A friend with a first name over 10 letters shows nine and "…".
  "« Friends" puts it back to "Me".
- Click each tab: the blue stays, and the chosen tab's underline is blue.
- "« Friends": the window is back to its usual height and colours, with no
  banner. The same after closing the window while browsing and reopening it.
- Where the window grows (up or down) is acceptable wherever it was dragged,
  including near the bottom of the screen.
- All four themes: the blue reads well on each.

**Me tab views (5.8)** Not seen in game.
- On Me, the strip under the title holds "All", "Mobs" and "PvP" and no
  search box; the chosen one is lit. All shows the tab as it was.
- Mobs: tiles Unique mobs, Mastery, Raids, Mob souls, Zones, Rare & elite;
  records Most claimed, Top creature type, Rarest creature type, Hunting
  ground, Rarest trophy, Latest mob. The tile labels and the longest record
  ("Rarest creature type" with its value) fit without being cut off.
- PvP: tiles Players, Player souls, Classes, Races, Guilds, PvP zones; records
  Nemesis, Most claimed class, Least claimed class (class names in class
  colour), Most claimed race, Most claimed guild, PvP ground, Latest player.
  With one class claimed, Least claimed class is a dash.
- The view is still chosen after `/reload`. Browsing a friend: the three views
  work; on PvP, Guilds, PvP zones, Most claimed guild, PvP ground and Latest
  player are dashes.

**Dex toolbar: search, sort, show, compare, column split (5.9)** None of this
has been seen in game.
- `/souldex`: the window is a little taller; a strip under the title holds
  "Search all souls", "Sort: A–Z" and "Show: All"; tabs are still along the
  bottom; nothing overlaps the resize grip. The labels "Sort: Most claimed",
  "Show: Rare and elite" and "Show: Not mastered" fit their buttons.
- Mobs opens on "All zones" with every mob listed once; clicking a zone works
  as before.
- Type two letters: results from mobs, players and raids appear with where and
  count, and the hint "Search all souls" goes at the first letter. Click one:
  its card opens, for a mob, a player and a raid creature; changing the text
  closes it. Me, Milestones and Friends show no search box. Clicking a
  tab or a left-list row empties the box; closing and reopening the window
  starts with an empty box. Escape clears the box and does not close the
  window; a second Escape closes the window.
- Typing in the box does not trigger key bindings (no movement, no bars) and
  the box loses focus on Enter. Hiding the window while the box has focus
  releases the keyboard.
- On Mobs, click Sort through all four choices; right-click steps back.
  `/reload`: the choice is kept. Show is back on "All".
- Players: "All classes" first; Sort has three choices, no Show button. Raids:
  no Sort, no Show.
- Players, your own: a "Group: Class" button sits where Show would be. One
  click makes it "Group: Guild" and the left list holds "All guilds", your
  guilds with their counts (most first) and "No guild" last; a right-click
  steps back. Picking a guild lists its players, names in class colours.
  Closing and reopening the window brings back Class. The button is hidden
  during a search, on the other tabs and while browsing a friend.
- Browse a friend's dex, Mobs: there is no Show button; a row of four chips
  sits over the lists, "Theirs N", "Missing N" (green), "Only mine N" (amber)
  and "Shared N", with Theirs lit. The chips fit the row with three- and
  four-digit counts and don't overlap the toolbar or the lists.
- Click each chip: it lights up, and both lists change. Under Only mine the
  left list shows your own zones with your counts and "All zones" with the
  chip's number; picking one of your zones lists your amber souls there.
  Under Theirs, Missing and Shared it shows their zones. No zone shows a
  "+N". Amber rows do nothing on click; Sort has no "Newest".
- A chip with nothing to list says why ("You share no souls here yet." and
  the like) and the chips stay to pick another.
- The same on Players (classes on the left) and on Raids (the raid list stays;
  the roster narrows to the chip).
- Browse a friend whose dex is empty: the chips show, and Only mine lists your
  souls.
- While browsing, Me, Milestones and Friends show an empty row where the
  chips are; nothing is misplaced on them (the crest, tiles, lists and the
  Friends panes sit 18 px lower, above the banner).
- A card opened while browsing covers the right list only, not the chips.
- On a friend's raid, a creature only you have shows its name in amber.
- Drag the line between the lists right: its tooltip reads "Drag to resize
  columns", zone names get more room, up to a limit, and the line follows the
  cursor at window sizes other than 100 %; `/reload` keeps it; `/souldex
  reset` and "Reset window" restore it. Open a card with the left list
  widened: it covers part of the left list and closes normally. The line does
  not steal clicks from the list rows.
- All four colour themes: the toolbar follows the theme; amber stays amber.
- Window at 60% and 160% size: the toolbar scales with it and the search box
  is still usable.
- After typing a search, click a result, then press a movement key: the
  character moves and no letter goes into the box.
- With a search active and the box unfocused (after Enter), Escape closes
  the window.
- The search box widens at the second letter (Sort and Show hide) without
  disturbing typing.
- Type `|` and `%` in the box: no error, and the "No soul matching" line
  reads correctly.
- During a search while browsing, results are uncoloured and the chips are
  hidden.
- A mob claimed in two zones: its card from "All zones" and from a search
  result shows the same total as its row.
- Open a friend's saved dex and type a search or pick a chip before the
  fresh copy arrives: nothing is reset when it lands.
- On a friend's raid whose roster is sealed, under Only mine your own souls
  there are amber at the end of the list.
- Browse a friend with a small dex: under Theirs, Mobs and Players list only
  their souls (green or plain, none amber).
- On a large dex (500+ mobs) on "All zones", claim a soul with the window
  open and drag the column split: no hitch.
- While dragging the column line, wrapped notes re-wrap only
  when the mouse is let go.

**Diagnostic log (6.7)**
- In an alpha build, `/souldex log` says "on" and gives a line count; the
  count grows after a few casts and target changes. No Lua errors, and no lag
  while targeting, casting or hovering units and shards.
- `/souldex log mark test`, then `/reload`: `SoulDex.lua` in the character's
  `SavedVariables` folder holds `SoulDexLog` with a `MARK "test"` line and a
  `---- session start ----` line.
- In a dungeon, drain a mob: lines for the cast (`cast`), the ask (`ask`), the
  bag scan (`bag`), the shard (`shard`) and the soul (`rec`) appear in that
  order; a hidden name shows as `<secret>`, never as text.
- Catch a new soul with popups on, then `/reload`: the log has `pop popup asked
  for`, `pop popup shown` and `pop popup 1 s later` lines for it.
- `/souldex log off`: the line count stops growing; `/souldex log on` starts
  it again. `/souldex log clear` empties it.
- With the log on, `/reload` and wait a few seconds, then `/reload` again:
  the log has a `net start` line with `inGuild=true` (in a guild), a `net
  announce` line with `why="login"` and `channels={"GUILD"}`, a `net send`
  line for it, and a `net recv` line with `result="own"` for it coming back.
  Each announcement is a `send` of kind `S` then one of kind `V`. A
  guildmate's SoulDex shows as `net recv` lines from them with
  `result="ok"`; within 5 minutes one of kind `V` gives their version, and
  their later lines carry it. On a character whose guildmates never see them, the
  `announce` line's `inGuild` and `channels` say why.
- In a beta or release, the "Diagnostic log" switch in the options is off and
  `/souldex log` says "off". Tick it: `/souldex log` says "on", and it stays on
  after `/reload`. `/souldex log off` unticks the switch while the options are
  open. Its (i) shows the short tooltip.

**Minimap button (7)** Not seen in game. Build with `scripts/build.sh` (it needs
`svn`; the build log shows LibDataBroker-1.1 and LibDBIcon-1.0 being fetched).
- Fully restart the game (new files). No Lua errors at login. The purple-and-green
  emblem sits on the minimap's edge.
- Hover it: "SoulDex" with the version, your rank and score, and "Click to
  open. Right-click for options." Click: the window opens and closes.
  Right-click: the options panel.
- Drag it round the edge, then `/reload`: it comes back where you left it.
- Untick "Minimap button" in the options: it disappears at once and stays
  gone after `/reload`. Tick it: it is back in the same place. The game's
  Settings page and the small panel show the same tick.
- With a minimap-button bag or a broker bar addon installed (if anyone in the
  guild has one): SoulDex shows up in it like the other addons' buttons.

### Naming souls in dungeons and raids: where it stands and what to try next

**[user: "I want dungeons and raids to allow us to capture where the soul is
coming from ... note the limitations but keep thinking about how we can solve
and investigate"]** (added after 1.4.0-beta.1.)

What the game hides, and where. Inside instances the client applies a "Map"
addon restriction: `UnitName`, `UnitGUID`, `UnitCreatureID`,
`UnitCreatureType`/`Family` and the `UNIT_DIED` / `PARTY_KILL` event GUIDs are
secret for every unit, in and out of combat (the client's own API docs mark
them `SecretWhenUnitIdentityRestricted`; build 1.60.1 (70938), branch
`forever` of Gethe/wow-ui-source). During a boss encounter chat is locked as
well, which stops the self-whisper.

What works today:
- Dungeon and raid trash, and bosses drained **before or after** their
  encounter: named by the self-whisper (4.2).
- A raid soul named that way fills its raid slot by name (above).

What does not, yet:
1. **A boss that dies during its encounter** is an Unknown soul (chat locked,
   so no whisper).
2. **A creature a raid doesn't list, or any raid creature on a non-English
   client,** is filed as a plain mob under Mobs > Raids.
3. **Creature type and family** are missing for souls only ever claimed in
   instances.
4. The target must be the **target** at the cast: mouseover, focus and
   click-cast casts on a hidden name stay Unknown.

Leads, most promising first. None is built; each needs the probe
(`scripts/probe/SoulDexProbe`, `/sdprobe`) to say whether the client allows it.
The rule stands: a lead that could give a wrong name is not used.

| # | Lead | Would solve | What must be true (probe) |
|---|---|---|---|
| A | Ask late: keep the boss's shard held through the encounter and send the whisper when the chat lock lifts (`ENCOUNTER_END`, `ADDON_RESTRICTION_STATE_CHANGED`), if the target hasn't changed since the cast (the target-change count already exists). **Built; always on** ("Boss names after the fight", below). | 1 | `%t` still expands to a **dead** target's name, and the send is allowed right after the encounter ends. The probe sends `SDXP:ENCOUNTER_END+0/+1/+3:%t` and logs the replies. |
| B | `BOSS_KILL` / `ENCOUNTER_END` carry `encounterID` and `encounterName`, and the docs do not mark them secret. A shard gained from a capture on a boss-classified target while that encounter runs could take the name the raid lists for that encounter. | 1 | The payload is readable inside the instance. Needs a table from encounter name to boss (the encounter is "The Four Horsemen", the soul is one horseman), so only encounters whose name is a listed boss can be used; dungeons have no list yet. |
| C | `CHAT_MSG_COMBAT_XP_GAIN` ("<name> dies, you gain N experience") names what died at the moment of the kill. | 1, 4 (while levelling only) | The text is readable in an instance and during an encounter. No use at level cap, and with a group kill of two mobs in one moment the names can't be told apart. |
| D | `C_Secrets.ShouldUnitIdentityBeSecret(unit)` says beforehand whether a unit's identity is hidden. | Cleaner guard, nothing new named | It answers readably. Would replace reading the name to find out. |
| E | The target's tooltip (`C_TooltipInfo.GetUnit`, `GameTooltip` text) or nameplate text. | 1, 3 | Almost certainly secret too (text carries the same restriction); logged by `/sdprobe target` to be sure. |
| F | Boss yells and emotes (`CHAT_MSG_MONSTER_YELL`, `CHAT_MSG_RAID_BOSS_EMOTE`) carry the speaker's name. | 1, weakly | Readable during the encounter. Only tells who spoke, not who died: could only confirm a name from B. |
| G | Localised raid lists, or a list of names per NPC id per language. | 2 | No probe: a data job (Questie ships localised names). |
| H | **Context clues [user: "find context clues from what's around the player, maybe via scanning"].** Comparing units needs no names: `UnitIsUnit("target", "boss1")` may say "the target is this encounter's boss" where the name is hidden. With B's encounter name, and only one boss unit present, that names the boss without the whisper and without keeping it targeted. | 1 | The boss units (`boss1`..`boss5`) exist in this client's dungeons and raids, the comparison is readable during the encounter, and the encounter's name is the boss's (table I). The probe's `scene:` line logs all of it at `ENCOUNTER_START`, at the kill and when a shard arrives. |
| I | **A small boss table [user]**: per instance, each encounter's id and name, the boss (or bosses) it stands for, and where it is (subzone text). It turns B and H into names safely: an encounter is used only when the table says it has exactly one boss and gives that boss's name ("Ring of Law" and "The Four Horsemen" are in it as "no single boss": never named this way). The subzone is a second check, and a fallback clue where there are no encounter events. | 1, and dungeon bosses for a future Dungeons list | Filled from what the probe logs (encounter ids and names, subzones), not from memory: a wrong row would be a wrong name. For raids the boss names already ship in `RaidData`. |

**Probe results, City of Dalaran (normal dungeon), 2026-11-17.** Two
encounters (Mana Elemental, Unstable Sentinel), build 1.60.1 (70938):
- A works: the probe's `%t` whisper sent at `ENCOUNTER_END` came back with
  the target's name, and Unstable Sentinel, drained during its encounter, was
  named in the dex. At +1 s and +3 s the target was gone (`<no target>`): the
  late ask must go out at once, as it does.
- B: `ENCOUNTER_START` / `ENCOUNTER_END` give the encounter name readably
  ("Mana Elemental", "Unstable Sentinel").
- C: `CHAT_MSG_COMBAT_XP_GAIN` is readable in the instance and during an
  encounter ("Arcanic Enigma dies, you gain 109 experience").
- D: `C_Secrets.ShouldUnitIdentityBeSecret` answers readably (`true` on
  instance mobs); `UnitCreatureID` raises "RequiresUnitIdentityAccess".
- `%t` puts a raid marker in front of a marked target's name
  (`{rt8}Mana Phantom`); fixed (4.2).

Order of work: probe a dungeon boss first (it decides A, B, C, H at once);
A is already in the build to try; then the boss table (I) from the logged
encounters, which unlocks B and H. Whatever names a soul, the rule holds: two
clues that disagree, or one clue that could mean two creatures, give an
Unknown soul.

**Boss names after the fight (lead A).** Always on (an experimental switch,
`settings.lateAsk`, until after 1.6.0; made permanent after the City of Dalaran
probe run below showed a boss drained during its encounter named in the dex,
and the player had it on for a long time with no trouble). A Drain Soul or Shadowburn
on a hidden-name target while chat is locked (a boss encounter) no longer
gives up on the name: when everything else about the ask is right
(`Whisper.shouldDefer`), the ask is held, and its shard is held like any
whisper-named shard ("name pending"). Every second, and when the encounter or
a restriction ends, each held ask is looked at again (`Whisper.lateStep`): it
is sent the moment chat is unlocked and the player is not AFK or DND, if the
target has not changed since the cast; any target change, or no target,
fails it at once (an Unknown soul, as today). A recast on the same target
replaces the held ask, so a long fight ends in one whisper. A held ask never
sends into a chat lock. The usual limits apply (60 s of unrestricted time, at
most 600 s). If the client ever refuses the send, it shows a red error and
turns soul names off for the session (4.2), the same safety net as any other
soul-name whisper. What it cannot do: name a boss you stopped targeting before
the fight ended.

Probe run to do (adds to section 9): install `scripts/probe/SoulDexProbe` as its
own addon, then in a dungeon:
- target a mob and type `/sdprobe target` out of combat and mid-pull;
- kill a boss with it targeted and leave it targeted for 5 s after it dies;
- loot it; then `/reload` and send the `SoulDexProbeLog` from
  `WTF/Account/<account>/SavedVariables/SoulDexProbe.lua`.
The lines that decide the leads: `ENCOUNTER_START`, `BOSS_KILL`,
`ENCOUNTER_END` (are the names readable?), the three `ask(...)` lines and their
`reply:` lines (does a late ask name the dead boss?), `CHAT_MSG_COMBAT_XP_GAIN`
(is the text readable?), and `idSecret=` / `names(target)` on the target lines.

### Known limitations

- Newcomer replies can be sent needlessly near the 6-minute mark (the newcomer
  threshold is only one poll tick above the 300 s heartbeat).
- Added friends who are offline are asked every 60 s with no back-off (their
  "not playing" notices are hidden).
- Alt-Z (hiding the UI) resets browsing to your own dex.
- A non-warlock on an older SoulDex who is neither in your guild nor in your
  group, but on your list because you added them, can't be told apart (their
  class can't be read) and stays listed until you remove them.
- A saved friend's dex counts as up to date while their summary numbers are
  unchanged, and some catches don't change them: a repeat catch of a normal
  mob between star steps, or a known mob caught in a new zone. Their copy then
  shows slightly old catch counts and zones until their score next moves. A
  fix would add a dex fingerprint message, which older SoulDex versions ignore.
- A browsed friend's Milestones tab shows nothing earned (no dates are sent).
- Raid data is Classic Era and may need regenerating for WoW: Forever content.
- A TBD raid's instance ID is learned from its English name: on another
  client language those claims go under Mobs > Raids until the ID ships in
  the data.
- A boss claimed in a TBD raid scores by its classification, not the raid
  boss 25, until it is listed.
- A friend's souls from a TBD raid show only once your own client has learned
  that raid's instance ID.
- WoW: Forever can hide target names (secret values): SoulDex asks for them
  with a self-whisper; when it can't ask or no name comes back, the catch is
  counted as an "Unknown soul" per zone.
- A raid creature named by whisper has no NPC ID. (changed after
  1.4.0-beta.1.) Its name is looked up in that raid's list (`Raids.idByName`,
  exact name, never a name the raid lists twice), so it fills its slot and
  counts toward Raid Reaper. Still under Mobs > Raids: a creature the raid
  doesn't list, and every raid creature on a client in another language (the
  lists are English).
- A whisper reply that arrives as a secret value can't be checked by the chat
  filter and may show its `SDX1:` line in chat (not seen in testing).
- Bosses killed during their encounter stay Unknown souls: chat is locked
  then, and sending anyway shows a red "Interface action failed" error, so
  SoulDex never sends.
- Sending the whisper from a spell event (no key press) was never tested in
  game. If the game blocks it, soul names in dungeons stay off for the rest
  of that session (one chat line says so) and those souls are Unknown.
- Casts through other macro targets (`@targettarget`, `@party1target`,
  unit-frame click-casting) pass the whisper guard and can be misnamed.
  **[user accepted]**
- Chat addons that read whispers themselves (WIM, Prat, ElvUI) may show
  `SDX1:` lines.
- Creature type and family are missing for souls only ever caught in
  dungeons; an open-world catch of the same creature fills them in.
- Shadowburn catches are untested in game.
- WoW: Forever beta bug: SavedVariables can fail to load after a reload.
- A Shadowburn and a Drain Soul on two different mobs within the Shadowburn's
  8 s leave the next shard unnamed (both captures are live).
- Changing target between pressing Drain Soul or Shadowburn and the cast
  landing, on a mob whose name is hidden, makes that soul Unknown (the whisper
  is not sent).
- With more than 400 named shards out of the bags (banked or mailed), the
  ones seen longest ago lose their tooltip name at the next login.
- A whisper-named player whose `UnitIsPlayer` answer was unreadable is filed
  as a mob, and a player claimed once with and once without a readable realm
  is two entries. **[accepted for now: neither has been seen; a fix would turn
  every dungeon soul Unknown if the answer were unreadable there]**
- A shard refunded by a demon that despawns during a Drain Soul (or within
  3 s after it) would take the drain target's name, and the real shard from
  the kill then stays unnamed.
- A shard gained while the bank, mailbox, trade or vendor window is open or an
  item is on the cursor, or while any bag slot is unreadable (this scan or the
  previous one), is never named; nor is a kill shard that arrives in the same
  bag scan as another new shard.
- Anyone, not only friends or guild members, can whisper a request for your
  dex and get it (one at a time, 10 s apart), which includes the list of
  players you have sharded. Limiting it to people you know would stop someone
  who added you by name from browsing your dex unless you add them back.
  **[user: "I'm okay with people requesting for now ... so long as it doesn't
  create chatter clutter for the person receiving the messages"]** It makes no
  chat line on your side: the request and the dex are hidden addon messages,
  and the "No player named ..." lines the game prints when the asker logs off
  mid-transfer are hidden for as long as pieces are still going out (changed
  after 1.4.0-beta.1: they were hidden for the first 5 s only).
- Clean up uses the guild roster the game has cached; if it is stale, a guild
  member may be removed and comes back on their next score update.
- A Drain Soul started within 3 s after another one ended on a different
  target, with no shard from the first, leaves the next shard unnamed.
