# Players tab: group by guild

Short design for a small change. It becomes part of the owning spec
(`2026-11-10-souldex-design.md`, sections 5.3 and 5.9) when it is built.

## Why

The user wanted another fun way to look through PvP kills: seeing who belongs
to the same guild, such as a guild you keep running into. Class stays the
default way to group them.

## What exists

- Every player soul already has a `guild` field (`Dex.lua`): the guild that
  player was in when they were killed, updated on a later kill. It has been saved
  since the first dex model, so existing kills already have it. It is missing
  when the player had no guild or the game hid it.
- A friend's dex carries no guilds (`Comm` doesn't send them).
- On your own dex the Players tab has no Show button, so that toolbar slot is
  free.

## Approaches

1. **Switch the left list (chosen by the user).** A toggle makes the left
   list show guilds instead of classes, and picking a guild lists its members
   on the right. It works like the class list does now, and it is the easiest
   way to spot a whole guild.
2. **A guild dropdown in the toolbar.** You keep the class list and narrow it
   to one guild. Not chosen: a list of dozens of guilds is awkward in a WoW
   dropdown, and it is a filter rather than a way to see guilds side by side.

## Design

- **Group button.** On your own Players tab the free Show slot holds a
  "Group: Class" / "Group: Guild" button. A click steps forward and a
  right-click steps back, like Sort and Show. It is hidden during a search
  and while browsing a friend, whose dex has no guilds.
  *My call: putting it in the toolbar rather than above the left list, because
  the slot is empty and the left list has no header row to put it in.*
- **Default and memory.** It starts at Class. *My call: like Show, it is not
  saved, so it goes back to Class when the window closes or another dex is
  shown. That way the default stays Class.*
- **Left list under Guild.** "All guilds" comes first, with the total number of
  players. Then each guild with its count of unique players, most first and
  ties A–Z, and "No guild" last for players with no readable guild. Guild names
  are drawn in the plain list colour (a guild has no colour of its own).
  *My call: guilds are grouped by name alone. Two guilds with the same name on
  different realms count as one, which is rare enough not to matter.*
- **Right list.** The players of the chosen guild, with names in class colours
  and `×count`, ordered by the existing Players Sort (Most claimed, A–Z, Newest).
  "All guilds" lists every player, the same as "All classes".
- **Selection.** The chosen guild is remembered separately from the chosen
  class, so switching back to Class returns to the class you had.
- **Unchanged.** The detail card (it already names the guild), search, the
  Mobs and Raids tabs, and browsing a friend.

## Left to the builder

- The pure parts go in `View` (guild rows, players of a guild) and `Browse`
  (rows for one guild, the group choices), with busted tests. `UI`/`UIFormat`
  draw them.
- Update spec 5.3, 5.9 and section 9's in-game checks; add a CHANGELOG line.
