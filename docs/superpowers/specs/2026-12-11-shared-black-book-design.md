# The shared Black Book: design

## Intent

The Black Book today is a board each warlock fills in by hand, and friends see only a
name, a reason and dates. Two things came out of the first test with a guildmate and a
second guildmate's feedback:

- A friend sees no class colour and almost nothing about the target, and a posted
  reason cannot be changed.
- The warlocks want one shared kill-on-sight list that fills itself: everyone who kills
  one of them in the open world goes on it, everyone is warned when a listed player is
  near, and everyone hears when one falls.

The Black Book becomes that shared list. It stays an open-world feature.

## Goals

1. A bounty carries what its poster knows about the target (class, level, race, guild,
   how often they killed the poster), so every friend sees class colours and details.
2. The poster can change the reason of their own open bounty.
3. An open-world death that SoulDex pins on an enemy player adds that player to the
   poster's book by itself.
4. The list shows each target once, however many warlocks listed them, and marks a
   player who killed two or more warlocks as **Most Wanted**.
5. A listed player seen nearby gives a chat line and a sound.
6. A claim of a Most Wanted player gives every warlock the bounty popup.

## Non-goals

- No change to what claims a bounty: only a Soul Shard claim of that player, as now.
- Nothing from battlegrounds, arenas, dungeons or raids is ever added automatically.
- No support for copies older than this change. They may lose the Black Book until they
  update (the user's decision). Their leaderboard and dex browsing must keep working.
- No removal by age. An automatic entry leaves only by a claim, a withdrawal, or to make
  room when the list is full.
- The nearby alert does not use the combat log (blocked on this client) and does not
  try to work inside instances.

## Anti-goals

- A wrong name on the list. Every automatic entry comes from the existing "Who killed
  you" decision, which already names nobody when in doubt.
- Chat spam: one alert per player per 5 minutes, and nothing in instances.
- Constant guild-channel traffic. A long list must not be re-sent on a timer.

## Constraints

- The combat log is blocked. A nearby player is known only through
  `FightWatch.see` (`PLAYER_TARGET_CHANGED`, `UPDATE_MOUSEOVER_UNIT`,
  `NAME_PLATE_UNIT_ADDED`), so the alert works at nameplate range with enemy nameplates
  shown, or on target or hover.
- Every wire number is a whole number from 0 to 999,999,999. Times are seconds since
  `Comm.EPOCH`.
- Sends go through `Net`'s `send`: warlocks only, chat lock checked first, refused and
  held sends are owed.
- Pure modules (`BlackBook`, `BookView`, `Comm`, `Foes`) call no WoW API. No comments in
  Lua. Docs (`product.md`, `look-and-feel.md`, `technical.md`, `in-game-checks.md`) and
  `CHANGELOG.md` change in the same work, and this file is folded into them and deleted
  when the work is built.
- Player-facing text says what players get, never how.

## Approaches

**A. Keep sending the whole book on a timer, with more fields and a bigger cap.**
Smallest change. With 215 rows per warlock, a book is about 15 KB, sent to the guild
every 15 minutes and at logins by every warlock. Too much traffic; rejected.

**B. Send changes as they happen, and a small fingerprint to find who is behind
(picked).** A new or changed bounty goes out once as one small message. Each warlock
also sends a tiny fingerprint of their own open bounties with their usual heartbeat. A
copy whose stored rows for that warlock give a different fingerprint asks them by
whisper and gets the whole book once. Traffic stays small however long the list is, and
"behind" is detected exactly instead of guessed by a timer.

**C. Numbered revisions with catch-up of only the missing changes.** Least data on a
catch-up, but each copy must keep a change history and a reinstall resets the counter.
More to go wrong for little gain, since a full catch-up is rare; rejected.

The user handed over the how; B is my pick.

## Design

### The bounty row

A row gains these optional fields. All but `auto` describe the target as the poster
knows it.

| Field | Meaning |
|-------|---------|
| `class` | class token, as today, but now sent |
| `level`, `race`, `guild` | from the target when posted from a target, else from the poster's dex entry |
| `kills` | how many times this target killed the poster (0 or absent: never) |
| `last` | when they last killed the poster |
| `auto` | true for a row added by a death, absent for a hand-posted one |

- `cleanRow` validates each (level 1 to 255; race as the dex stores it, letters and
  spaces, so "Night Elf" passes; guild cleaned like a reason and cut at 48 bytes;
  `kills` and `last` whole positive numbers). A bad optional field is dropped, not the
  row.
- `mergeBook` and `applyClaim` clear `class` on a received row today, and `normalise`
  keeps only the fields in `FIELDS`; both change so the new fields survive.
- A hand-posted row starts with `kills` and `last` from what the poster's copy already
  holds for that player (recap-pinned deaths: `deaths` on the dex entry, `count` in
  `db.killers`), so it counts towards Most Wanted.
- The poster stays the authority on their own row: a received row replaces the stored
  one's details and reason.
- While a poster's own open row lacks class, level, race or guild, and `FightWatch.see`
  or `Capture.readUnit` reads that player, the row is filled in and sent as a change
  (at most one such send per row per 5 minutes).

### Automatic entries

- When "Who killed you" names a killer (`Foes.died`, including a late name) and the
  player was not in an instance of any kind when they died, the poster's book is
  updated. Where the death happened is stored with a held GUID, so a battleground death
  named after leaving adds nobody:
  - an open row of theirs for that target (hand-posted or automatic): `kills + 1`,
    `last = now`;
  - otherwise a new row with `auto = true`, `kills = 1`, and what is known about the
    target.
- Hand-posted rows keep their limit of 15. Automatic rows have their own limit,
  `BlackBook.MAX_AUTO = 200`. (My call. The builder confirms a 215-row book whispers in
  under about 30 s; if not, lower the constant.)
- When the automatic list is full, the row dropped is the unprotected one with the
  fewest `kills`, the oldest `last` among ties. Protected rows are those whose target is
  Most Wanted. If every row is protected the new killer is not added and stays a
  suggestion.
- A switch **Add players who kill me to the Black Book** (on by default). Off: deaths
  only make suggestions, as today.
- At the first load after the update, players already remembered as having killed the
  poster (recap-pinned deaths: `deaths` on dex entries and `db.killers`) are added once
  as automatic rows, most kills first, up to the limit. (My call: the list should start
  with the history SoulDex already holds. Fight losses alone are not added.) The same
  pass sets `kills` and `last` on hand-posted rows already open. It sends no `U` per
  row: it ends with one whole-book broadcast (see Sending).
- An automatic row has no stored reason; the view writes "killed you ×N" or "killed
  <poster> ×N". The poster may give it a reason like any other.
- The poster can withdraw an automatic row. It is added again if that player kills them
  again.
- No chat line for an automatic entry on the poster's side beyond one: "Black Book:
  <name> killed you. Added." Friends get no chat line for automatic rows (only for
  hand-posted ones, as today).

### Most Wanted

- A target is Most Wanted when open rows from two or more different posters have
  `kills` of 1 or more. Every copy works this out from the rows it holds (its own plus
  every warlock on its Friends list).
- Shown as a mark on the row and "killed 3 warlocks ×7" (posters, total kills).

### Editing a reason

- With one of your own open bounties selected, a **Reason** button sits beside
  **Withdraw**. It puts the current reason in the **Reason...** box and focuses it;
  Enter saves, Escape leaves it unchanged. An empty box removes the reason.
- The Reason... box already applies to a suggestion when typed before the two clicks;
  the box's hint changes to "Reason (optional)..." so that reads more plainly.

### The window

- Left list: one row per target. Order: Most Wanted first (more warlocks, then more
  total kills), then the rest newest first. Right text: "Most Wanted", else "yours",
  else the poster, else "N warlocks". Name in class colour from any row's `class`, else
  your own dex.
- OPEN header: "3 / 15" for hand-posted and the automatic count beside it
  ("41 / 200").
- Selecting a target shows: name and status; "Lv 38 Orc Rogue" and "<Guild>" from the
  newest row that has them, else your dex; one line per poster ("Forgot Shards · 11 Dec
  26", "killed ×2", and that poster's reason); "In your dex". **Withdraw** and
  **Reason** act on your own row for that target.
- Selection is by target name, no longer by one poster's row.
- **Close.** A selected bounty or trophy shows a small "×" at the top right of the
  detail side. It deselects, as a second click on the row still does. (Asked for by the
  user: nothing on screen said how to go back.)
- **Nothing selected.** The right side shows a summary in place of BOUNTY HUNTERS:
  "Open bounties" with the number of listed players, "Most Wanted" with its number,
  "Bounties claimed" with the number of trophies, then LATEST CLAIMS: the five newest
  trophies as the target with the claimer ("you" for yours) and date. With no trophies:
  the two lines BOUNTY HUNTERS shows today when empty.
- **Bounties on the leaderboard.** The Friends leaderboard gets a fourth view button,
  **Bounties**, beside All, Mobs and PvP (Friends tab only; the Me tab keeps three). It
  ranks every warlock who has claimed a bounty in your book, most bounties first (the
  latest claim first on a tie), as today's BOUNTY HUNTERS list does, your own row marked
  as on the other views. Selecting a warlock lists the souls they claimed, newest first,
  each with its date. Empty: "No bounty claimed yet. The first name crossed out could be
  yours." It counts the trophies this copy holds (the 100 newest), so it is a recent
  ranking and can differ slightly between two warlocks. (Asked for by the user: the
  claimed count had no obvious home.)
- CLAIMED and SUGGESTIONS are unchanged.

### Sending

| Kind | Payload | When |
|------|---------|------|
| `B` | the whole book; each line gains `class, level, race, guild, auto, kills, last` after the six fields of today | whispered to a warlock who asks (`A`); at most once per asker per 30 s |
| `U` | one row of the sender's own book, same fields as a `B` line | to guild and group at once on a post, an automatic entry, a changed count, reason or details |
| `X` | one id of the sender's own book: withdrawn or dropped for room | to guild and group at once |
| `H` | fingerprint of the sender's open rows: count and a checksum | to guild and group after every summary broadcast; whispered with every `Q` answer |
| `A` | "send me your book" | whispered to a poster whose `H` does not match the rows held, at most once per poster per 60 s |
| `C` | unchanged | unchanged |

- `Comm.decodeBook` reads lines of 6 fields (older copies) and 13 fields. `B` still
  carries the poster's rows claimed in the last 14 days.
- The fingerprint is computed the same way on both ends from the poster's open rows: the
  count, and a checksum below 999,999,937 over each row's id, target, posted, reason,
  details, `auto`, `kills` and `last`. It must not depend on row order. Claimed rows are
  left out; claims keep travelling by `C` and gossip. The sender counts only rows that
  can be encoded. `H` is sent with a count of 0 too: that is how the withdrawal of a
  last bounty reaches someone who was offline.
- The timed whole-book broadcast, the book at login and the answer to a newcomer's
  summary are removed. `H` replaces them.
- Accept rules (`Net.accepts`): `H`, `U` and `X` follow the rule for `S`. `A` follows
  the rule for `Q`: any warlock may ask and is answered, so someone who added you
  without being added back still gets your book. A whispered `B` is accepted from an
  added friend, as today, and from anyone this copy sent an `A` to in the last 120 s.
- **No endless asking.** The two ends can hold different rows for good (a row the
  receiver refuses as ahead of its clock or malformed; a claim the poster refuses). After a
  `B` answer, the receiver remembers the poster's `H` value; while that poster keeps
  sending the same `H`, it does not ask again, whatever its own rows give.
- **Many changes at once** (the first-load backfill, or a `U` or `X` held or refused
  under chat lock): the book is marked dirty and goes out once as a whole `B` to guild
  and group when sending is possible, at most once per 300 s. This is the only
  broadcast of a whole book; it stops every guildmate asking by whisper at the same
  moment.
- Gossip is unchanged in effect: a poster who was offline for a claim still lists the
  row as open, so friends' fingerprints differ, they ask, the book shows it open, and
  the existing stale-row gossip answers with the `C`.
- A receiver takes at most 15 hand-posted and `MAX_AUTO` automatic open rows per poster.

### Nearby alert

- When `FightWatch.see` reads an enemy player whose name has an open bounty, outside
  any instance: one chat line and one sound, at most once per name per 5 minutes.
- Chat line: "Black Book: <name> is near. <why>." where why is "Killed 3 warlocks ×7",
  "Killed you ×2", "Killed <poster> ×2", or "Wanted by <poster>".
- A switch **Black Book alert when a listed player is near** (on by default). The sound
  follows the existing sound channel choice. The builder picks a short stock sound kit
  distinct from the bounty horn.
- Log category `book`: `near` with the name, the source event and whether it was held
  back by the 5-minute gap.

### The claim popup for everyone

- A claim of a target that was Most Wanted gives every warlock who learns of it the
  bounty popup, once per target (today only the claimer and the posters get one). A
  claim of any other target stays as today: popup for claimer and poster, chat line for
  the rest. (My call: a popup for every claim would be noise once the list is long.)
- One soul claims every row on that name and sends one `C` per row, so "was Most
  Wanted" is judged before the first of those claims is applied, and the rows that
  follow for the same target within 10 s show no second popup.

## Order of work

Each step is usable on its own and ends with lint and tests green.

1. Row fields, wire lines, class colours and details for friends, reason editing.
2. `U`, `X`, `H`, `A` and the removal of the timed book.
3. Automatic entries, the two limits, the first-load backfill, the switch.
4. The merged list, Most Wanted, the per-poster detail lines.
5. Nearby alert.
6. Most Wanted claim popup.

## Left to the builder

- The checksum function, the exact widths and wording that fit the 366 px window, the
  alert's sound kit, and whether `H` rides in the same send as the version message.
- New entries in `docs/in-game-checks.md` for every step; two characters are needed for
  most of them.
