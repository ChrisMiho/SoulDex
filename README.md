<p align="center">
  <img src="docs/curseforge/images/banner-1200x400.png" alt="SoulDex: their souls, your collection" width="100%">
</p>

<p align="center">
  <a href="https://github.com/ChrisMiho/SoulDex/releases/latest"><img src="https://img.shields.io/github/v/release/ChrisMiho/SoulDex?label=release&color=8a5cd0" alt="Latest release"></a>
  <a href="https://github.com/ChrisMiho/SoulDex/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/ChrisMiho/SoulDex/ci.yml?branch=main&label=CI" alt="CI"></a>
  <img src="https://img.shields.io/badge/WoW-Forever-9482c9" alt="WoW: Forever">
  <a href="LICENSE"><img src="https://img.shields.io/badge/licence-GPL--3.0-c9a8ff" alt="GPL-3.0"></a>
</p>

# SoulDex

**Their souls. Your collection.** A World of Warcraft: Forever addon for warlocks that turns
Soul Shard farming into a hunt: every shard that lands in your bags claims the mob
or player it came from for your dex. Score points, climb the warlock ranks from
Initiate to Lord of Souls, and outrank the other warlocks in your guild.

Type `/souldex` or `/dex` in game to open it.

## Features

### ◆ The hunt: every kill a trophy

Every creature you've drained, filed by zone and dungeon, in its rarity colour, and
every player you've sharded, by class or by guild. Click any soul for its trophy card:
level and type, a one-line epitaph, its mastery stars, how many times you claimed it,
and when and where you took it first. Dungeon and raid souls get their true names too,
even a boss drained mid-fight if you keep it targeted until the fight ends.

Every creature in every vanilla raid is listed, from Zul'Gurub to Naxxramas: unclaimed
souls stay `? ? ?`, and every raid shows how far along you are. WoW: Forever's own
raids, The Barrow Deeps and Hyjal Summit, are listed too; every soul you claim inside
is kept and fills its slot when their rosters ship.

A popup and a sound mark every new soul, coloured by what you claimed, with the points
it earned. Hover a Soul Shard in your bags and its tooltip names the soul inside, with
where and when you took it. The name follows its shard through bags, the bank and
relogs.

![The Mobs tab, a boss popup and a named Soul Shard](docs/curseforge/images/feature-1-hunt.png)

### ◆ The score: bigger prey, bigger points

Every trophy is a potential point. First claims score most (1 normal, 5 elite, 10 rare or player, 15 dungeon boss, 25 raid
boss). Every soul you claim again earns **mastery stars**: seven by 200 claims, then one
every 100 (five times over for anything but a normal mob). Raid and world bosses also
score on every claim; rares and dungeon bosses pay 10 again on a new day, players 3.

![How points are scored](docs/curseforge/images/feature-2-points.png)

### ◆ The rivals: outrank your friends

Your points feed a shared leaderboard of guildies, friends, and the warlocks you party
with along the way: SoulDex users in your party, raid and guild join **Friends** on
their own, plus anyone you add by name. Browse their dex read-only; what you lack is
highlighted.

![Friends tab](docs/curseforge/images/feature-3-friends.png)

### ◆ The deeds: milestones worth chasing

48 named milestones for the completionist in you: unique mobs and players up to 1,000, mastery
stars, every boss of each dungeon, every raid drained, and one each for all the dungeons
and all the raids. Guild announcements are
optional and for big moments only.

![Milestones tab](docs/curseforge/images/feature-4-milestones.png)

### ◆ The climb: rise through the ranks

Your score earns one of 8 warlock ranks, each with its own emblem. The **Me** tab shows
your rank crest, your progress to the next rank and your records (most-claimed mob,
nemesis, rarest trophy, best day and more).

![The eight ranks and the Me tab](docs/curseforge/images/feature-5-me-ranks.png)

### ◆ The grimoire: bend it to your will

Their souls. Your colours. Turn the popup, the sound and guild announcements on or off, pick one of five colour
themes (Soul Shard, Fel, Shadow, Ember, Neon Mall), and scale the window and the popups (60% to
160%). The settings are also a page under the game's Settings >
AddOns, and SoulDex has a key binding, a minimap button and an entry in the addon list
by the minimap. Search, sort and filter every list, and browse a friend's dex to see
what you're missing and what only you have.

![Colour themes](docs/curseforge/images/feature-6-themes.png)

### ◆ The Black Book: hunt your killers

A bounty board you share with your fellow warlocks, on the **Friends** tab. Post an
enemy player by name or from your target; players who kill you in the open world are
added by themselves. Whoever takes that soul with a Soul Shard claims the bounty, with a
blood-red popup, and everyone sees who took it. A player who has killed two or more of
you is marked **Most Wanted**, and a chat line and a sound tell you when a listed player
is near.

![The Black Book and a bounty popup](docs/curseforge/images/feature-7-black-book.png)

<sub>The images are illustrations of the in-game window.</sub>

## Usage

`/dex` is short for `/souldex`: every command works with either one.

| Command | What it does |
|---------|--------------|
| `/souldex` or `/dex` | Open or close the SoulDex window |
| `/souldex options` or `/dex options` | Open the settings: the switches, and the size of the window and popups (also the gear on the window) |
| `/souldex add <name>` or `/dex add <name>` | Add a friend by name |
| `/souldex remove <name>` or `/dex remove <name>` | Remove a friend |
| `/souldex bounty <name>` or `/dex bounty <name>` | Post a bounty on that player in the Black Book; without a name, open the Black Book |
| `/souldex find <text>` or `/dex find <text>` | Look a soul up by name |
| `/souldex scale <60-160>` or `/dex scale <60-160>` | Set the window's size in percent |
| `/souldex reset` or `/dex reset` | Put the window back in the middle at normal size |
| `/souldex test` or `/dex test` | Show a sample popup |
| `/souldex version` or `/dex version` | Print the version you are running |
| `/souldex log` or `/dex log` | The diagnostic log: `on`, `off`, `clear`, or `mark <note>` to flag a soul that came out wrong |

The new-soul popup, the sound, guild announcements, the login message, the
"Soul collected" tooltip line, the minimap button and the diagnostic log each have
their own on/off switch in the settings, with the colour theme and the size of the
window and of the popups under them. If you never cast Drain Soul or Shadowburn through
a mouseover or focus macro, tick "I don't use mouseover macros" for fewer Unknown souls
in dungeons and raids. The settings are also a page of the game's
own Settings window (Options > AddOns > SoulDex). `/dex help` lists the commands
in game.

A boss drained mid-fight gets its real name once the fight ends, if you keep it
targeted.

SoulDex has a minimap button and an entry in the game's addon list by the minimap
(click to open, right-click for the settings), and you can bind a key to it under
Options > Keybindings > AddOns.

## Install

Install from CurseForge with your addon manager, or download the latest zip from
the [GitHub releases](https://github.com/ChrisMiho/SoulDex/releases) and unzip
the `SoulDex` folder into `World of Warcraft\_forever_\Interface\AddOns`. Restart
the game the first time; after that, `/reload` picks up updates.

## How it works

WoW: Forever hides the combat log from addons, so SoulDex reads your target
when you start Drain Soul (or cast Shadowburn) and names the next new shard
after it. In the rare case it can't learn the name of a creature the game hides, the
soul is counted as an **Unknown soul** in that zone (no points, no popup). A shard SoulDex can't
match to a capture records nothing, so the dex never holds a wrong name.

Your dex is saved per character. Nothing leaves your game except guild
announcements (if you turn them on) and the small addon messages the Friends
tab exchanges with other SoulDex users.

## Bugs and ideas

Open an [issue on GitHub](https://github.com/ChrisMiho/SoulDex/issues). Say
what you did, what you expected and what happened instead, and include any Lua
error text.

## Development

You need Lua 5.1 tooling: `luarocks --lua-version 5.1 install luacheck` and
`luarocks --lua-version 5.1 install busted`. On Windows, run the `.sh` scripts
in Git Bash. On macOS, the build also needs `brew install bash`.

| Task | Command |
|------|---------|
| Lint | `luacheck .` |
| Unit tests | `busted` |
| Build, zip and install into the game | `scripts/build.sh` |
| Build and zip only | `scripts/build.sh --no-install` |

`scripts/build.sh` installs into the standard game folder on Windows or macOS;
set `WOW_ADDONS_DIR` to install somewhere else. When no game folder is found it
makes the zip and skips the install. The zip lands in `.release/`.

What SoulDex does is described in [docs/product.md](docs/product.md), its look and
voice in [docs/look-and-feel.md](docs/look-and-feel.md), and how it is built in
[docs/technical.md](docs/technical.md); code and docs change together. The commands and
code rules for contributors (people and coding agents) are in [`CLAUDE.md`](CLAUDE.md).
CI runs lint and tests on pushes to `main`, on pull requests and before every release. Builds are published from `v*` tags, and
the tag's name decides who gets them:

| Tag | Goes to |
|-----|---------|
| `v1.5.0-alpha.1` | A GitHub pre-release only: untested builds |
| `v1.5.0-beta.1` | GitHub and CurseForge's beta channel: played by the author, fixes only from here |
| `v1.5.0` | Everyone: a beta that survived real play |

## Data

The raid creature lists (NPC IDs, names, raid membership and boss flag) are
generated from [Questie](https://github.com/Questie/Questie) v11.38.0
(`Database/Classic/classicNpcDB.lua`), which is licensed under GPL-3. See
`scripts/gen_raids.lua` and the header of `src/RaidData.lua`. Data is based on
Classic Era and may differ from WoW: Forever.

The dungeon boss lists (NPC IDs and names) come from the same Questie file; see
`scripts/gen_dungeons.lua` and the header of `src/DungeonData.lua`. Which creatures
count as bosses was checked against
[AtlasLootClassic](https://github.com/Hoizame/AtlasLootClassic) (GPL-2) and
[Atlas Classic WoW](https://www.curseforge.com/wow/addons/atlas-classicwow) (Arith Hsu
and the Atlas Team, GPL-2 or later). They were used only to decide which creatures count; names and IDs
come from Questie.

The Named filter's list of uniquely named creatures (names only) is generated from
Questie's NPC, quest and item databases (`Database/Classic/`, same version, GPL-3); see
`scripts/gen_named.lua` and the header of `src/NamedData.lua`.

The names and boss counts of WoW: Forever's own raids come from Blizzard's
"World of Warcraft: Forever Raid Overview" and are hand-kept in
`src/ForeverData.lua`.

## Licence

Copyright (C) 2026 ChrisMiho. GNU General Public License v3.0; see `LICENSE`.
The raid and dungeon data in `src/RaidData.lua` and `src/DungeonData.lua` come from
Questie, also GPL-3; see Data above.
