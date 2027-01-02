# Changelog

All notable changes to this addon are listed here.
Versions follow [Semantic Versioning](https://semver.org/).

## [Unreleased]

## [1.16.0] - 2027-01-02

- New popup arrival: **Circle and dive**. Skull-headed souls fly in, circle your rank emblem in a ring, then dive into it before the bar unrolls. Pick it under Options > Look > Arrival.
- The chosen All / Mobs / PvP / Bounties button (and Wanted / My claims on the Black Book) now matches the chosen tab at the bottom in every theme; in Neon Mall it was a different colour.

## [1.15.0] - 2026-12-31

- New colour theme: **Neon Mall**, hot pink and cyan on midnight violet, with pink tabs and its own pink-and-cyan rank emblems.

## [1.14.0] - 2026-12-22

- Claiming a soul no longer stutters with a big dex.
- Raids: The Barrow Deeps and Hyjal Summit are recognised on any client language and show a count with a progress bar: their 9 and 12 bosses plus every other soul you find inside.
- `/souldex log perf` shows how long a claim's totals take and how much memory SoulDex uses.

## [1.13.0] - 2026-12-18

- The Black Book is now its own tab, next to Friends. The Friends tab keeps the leaderboard, Bounties view included.

## [1.12.2] - 2026-12-18

- Mobs: dungeons, Forever's own included, always appear under Dungeons; Maraudon could end up under Kalimdor.

## [1.12.1] - 2026-12-15

- Friends: a friend's dex with accented names should now arrive whole instead of "Couldn't read".
- Sending a large dex no longer holds up your other Friends messages.
- The diagnostic log records more about each dex transfer, to track down any that still fail.

## [1.12.0] - 2026-12-12

- The Black Book is now shared: every warlock on your Friends list sees the same wanted list, with each player's class colour, level, race and guild. New bounties, changed reasons and withdrawals reach your guild and group at once.
- It fills itself: players who kill you in the open world are added automatically, never from battlegrounds. The switch "Add players who kill me to the Black Book" in Options turns it off.
- Most Wanted: a player who has killed two or more of you is marked and kept at the top, and every warlock gets a "MOST WANTED CLAIMED" popup when they are claimed.
- A chat line and a short sound tell you when a listed player is near. The switch "Black Book alert when a listed player is near" in Options turns it off.
- The Black Book is easier to read: two views, Wanted and My claims. Select a player to see who wants them and why; Edit reason changes your own bounty's reason.
- Friends tab: a new Bounties button ranks who has claimed the most bounties, down to each soul's story.
- The new-soul popup now arrives with Capture and drifting motes unless you chose another arrival; the Look tab in Options changes it.

## [1.11.1] - 2026-12-11

- Guild announcements read better: the milestone's name, what you did, and a closing line that fits the news instead of a generic one.

## [1.11.0] - 2026-12-09

- The Black Book: a bounty board you share with the warlocks on your Friends list. Post an enemy player by name or from your target; whoever claims that soul with a Soul Shard claims the bounty, and everyone sees who took it. It is on the Friends tab and under `/souldex bounty`.
- Claiming a bounty has its own blood-red "BOUNTY CLAIMED" popup and horn. `/souldex test bounty` shows a sample.
- The Black Book suggests the players who killed you and your enemy lists in Spy, Naughty or Nice and Kill on Sight. Nothing is posted without your click.
- It also ranks who has claimed the most bounties (BOUNTY HUNTERS).
- A player's trophy card shows more when the game lets SoulDex see it: honour rank, title, guild rank, killing blows and "Killed you".
- Friends tab: All, Mobs and PvP buttons rank the leaderboard by score, unique mobs or players claimed.
- Soul Shards kept in the bank keep their names for as long as they stay there. Open the bank once after updating.
- Fixed: in dungeons and raids, draining several mobs within a few seconds could put a stray line in your chat and leave a shard unnamed. A third mob drained within 10 seconds is named only if you keep it targeted; otherwise it is an Unknown soul.
- Fixed: two quick kills in a row no longer leave both shards unnamed.

## [1.10.1] - 2026-12-07

- Popup arrivals and drifting motes now play at Initiate too, in their quietest form. Before, a rank-1 warlock saw the plain popup whatever they picked.

## [1.10.0] - 2026-12-07

- A new look for the new-soul popup, if you want it: pick an arrival (Capture, Cast and reel, Trace and pull or Vortex) and drifting motes on the options' new Look tab. They grow with your rank; Initiate stays plain. `/souldex test <1-8>` shows the sample as any rank would see it.
- The options are split into Game and Look tabs.
- 29 new milestones, 48 in all, with new Mastery and Dungeon milestones. Ones you had already reached are marked earned on your first login.
- Every soul now earns mastery stars: raid bosses, world bosses and players too. Your past claims count straight away.
- PvP fights: your fights, wins and losses against players whose soul you have claimed, on their card and in the Me tab's PvP view.
- Mobs tab: fold continents, a Show menu with counts, and a new Named filter for rares, bosses and about 2,800 creatures with names of their own.
- A name claimed as another kind (an elite in a dungeon, a normal one outside) is now its own soul. Souls you already have stay as they are.
- Me tab: Best day now counts by your own calendar day.

## [1.9.0] - 2026-12-06

- Points reworked. Mastery stars come sooner (the first at 5 claims), keep coming every 100 claims after 200, and pay far more. Elites, rares and dungeon bosses earn five times as much. Your past claims count straight away, and one chat line tells you your new score and rank the first time you log in.
- Dungeon bosses are their own tier: 15 for the first claim, then +10 when you claim them again on a new day. Every boss of the 19 Classic dungeons counts, including each of The Seven, the Ring of Law fighters and bosses summoned inside the dungeon (English game client). Skull bosses in dungeons, such as General Drakkisath, score as dungeon bosses too.
- A dungeon boss's first claim pops up as "DUNGEON BOSS SOUL CLAIMED". A big star payout no longer plays the boss sound.
- Rares pay +10 when claimed again on a new day (was +2), and now earn stars.
- The Barrow Deeps and Hyjal Summit: souls claimed inside are filed under their raid on the Raids tab, not under Mobs, even before the raids' creature lists are known. They move into their proper places once the lists arrive.
- Friends: during a boss fight or Mythic+ (when the game locks chat), SoulDex no longer sends into the lock. Your score update, and any answer a friend asked for, wait and go out as soon as the fight ends.
- The trophy card shows up to 12 stars, with its "to next star" text under the progress bar.
- The options cog in the window's title bar is a clean cog in the theme's colour, and a row in the window no longer goes blank while the pointer is over it.

## [1.8.2] - 2026-12-02

- Friends tab: if a friend's dex stops arriving part-way (they pulled a boss, for one), pressing Browse dex again once it should have arrived asks for it again, and the sender is free to send it again straight away.
- Guild announcements the game refuses are kept and sent at the next chance, instead of being lost.
- `/souldex scale 10%` now reads as 10% (the smallest size), not 160%.

## [1.8.1] - 2026-12-02

- Friends tab: if the game blocks addon messages for a while (a boss fight, for one), your score is sent to your guild and group as soon as it can be, instead of up to five minutes later. Guild members should see each other more reliably.

## [1.8.0] - 2026-12-02

- Fewer Unknown souls. A new option, "I don't use mouseover macros": tick it if you never cast Drain Soul or Shadowburn through a mouseover or focus macro, and far fewer dungeon and raid souls come out Unknown. Chain-casting Drain Soul through a pack no longer loses souls either.
- Search, Sort and Show on the Mobs, Players and Raids tabs: find any soul by part of its name, order the lists by name, most claimed, newest or rarest, and show only rares and elites or only mastered souls. "All zones" and "All classes" rows list a whole collection at once. Your sort is remembered.
- The Me tab has three views: All, Mobs and PvP. PvP shows your most and least claimed class, most claimed race and guild, and where you take the most player souls.
- Players tab: a Group button switches the list between classes and guilds, to see which guilds you've been claiming souls from.
- Browsing a friend's dex compares both ways: their souls, the ones you're missing, the ones only you have and the ones you share, each with its count. The window turns blue and names whose dex it is, so it is easy to tell from your own.
- A SoulDex button on the minimap: click to open the window, right-click for options, drag it round the edge. Untick "Minimap button" in the options to hide it.
- Drag the line between the two lists to give zone names more room.
- A diagnostic log to help track down Unknown or wrong souls and guild members who don't show up on the Friends tab. It is off unless you turn it on (`/souldex log on`, or in the options), shows nothing in chat, and is saved with your character.

## [1.7.0] - 2026-11-18

- Colour themes: pick Soul Shard, Fel, Shadow or Ember in the options to change the window's look, popups and rank emblems included. The change shows at once and is saved per character.
- Bosses drained mid-fight now get their real name once the fight ends, if you keep them targeted, for everyone: the "Boss names after the fight (test)" option is gone.
- Guild announcements for milestones and rank-ups end with a short line in the warlock's voice.
- Removed the "Claim chatter in chat" option.
- The Friends tab lists warlocks only. Other classes running SoulDex no longer show up, and ones already listed are removed.
- `/souldex find` ignores capitals for accented letters too: "æthel" finds "Æthelwulf".

## [1.6.0] - 2026-11-18

- SoulDex keeps the last dex each friend sent you, so Browse dex opens it at once, even while they're offline. It's only fetched again once they've caught something new; until then the Friends tab says "up to date".
- While browsing a friend's dex, the back button is now "« Friends" and takes you back to the Friends list. The title shows their name in full instead of cutting it off.
- Friends list: names have more room, so two-part names fit, and hovering someone shows their full name.
- Drag the window's bottom-right corner to make it bigger or smaller.
- Souls of mobs with a raid marker (skull, star and so on) are saved under their plain name. Ones already saved with the marker in front, like "{rt7}Saturated Remnant", are fixed when you log in.

## [1.5.1] - 2026-11-17

- New switch in the options: "Soul collected" on tooltips, on by default. Untick it to keep mob and player tooltips as they were.

## [1.5.0] - 2026-11-17

- When one Drain Soul gives more than one Soul Shard, every shard now carries the soul's name (it still counts as one catch). Before, the extra shards were left unnamed.
- Mobs and players whose soul you have say "Soul collected" at the bottom of their tooltip; ones you haven't caught show nothing extra.

## [1.4.0] - 2026-11-16

- SoulDex is in the game's addon list by the minimap (click to open, right-click for options), has a key binding (Options > Keybindings > AddOns), and its settings are also a page of the game's own Settings window.
- New commands: `/souldex find <text>`, `/souldex scale <60-160>`, `/souldex reset`, `/souldex test` and `/souldex version` (`/dex` works for every one).
- New in the options: SIZE (the window and the popups, 60% to 160%), "Test popup", "Reset window" and a switch for the login message.
- One chat line when someone in your guild or group runs a newer SoulDex.
- Fewer unnamed or wrongly named shards: after a mailbox visit, after a Shadowburn and a Drain Soul on different mobs, after a target change mid-cast in a dungeon, and when recasting Drain Soul on the same mob.
- Raid souls named after the kill now fill their slot in the raid's list.
- Friends: browsing a large dex no longer times out, "Clean up" no longer removes guild members, and adding and removing people works as it should.
- Lighter on memory and saved data; "today" and "yesterday" on the Me tab go by your clock.
- Experimental, off by default: "Boss names after the fight (test)" in the options.

## [1.3.0] - 2026-11-15

- Warlock ranks, from Initiate to Lord of Souls, each with its own emblem; ranking up gets its own popup, and from Reaper on your guild hears about it.
- Mastery stars and repeat claims: claiming the same mob again can earn stars and points, and bosses, rares and players score again too. Your existing dex counts.
- A new window: a rebuilt Me tab with records, trophy-card soul details, grouped milestones with progress bars, and a livelier popup.
- Souls drained in dungeons now get their real names; bosses killed mid-fight still show as Unknown.
- WoW: Forever's own raids, The Barrow Deeps and Hyjal Summit, are listed with their rosters to come.
- New option, off by default: claim chatter in chat. Souls are now "claimed" rather than "caught".

## [1.2.4] - 2026-11-14

- The addon is now called SoulDex everywhere: the window, options, chat lines, guild announcements and the addon list.

## [1.2.3] - 2026-11-14

- SoulDex is now licensed under the GNU GPL v3 (it was MIT), matching the Questie raid data it ships.
- The in-game addon list now describes SoulDex as "A collection dex for your Soul Shards".

## [1.2.2] - 2026-11-14

- The first new soul of a session no longer lags: the popup and sound are loaded at login, or when you switch them on.

## [1.2.1] - 2026-11-14

- Guild announcements earned during a boss fight are no longer lost: they wait and go out when the fight ends.

## [1.2.0] - 2026-11-14

- The new-catch popup shows your soul count: "Soul #42".
- `/dex` works as a shortcut for `/souldex`.
- A chat line after login shows SoulDex is loaded, with its version.
- Fixed: a brief lag on the first popup, popup colours that didn't match the window, and a few smaller issues.

## [1.1.0] - 2026-11-11

- Friends: hover any row for a × that removes that person, including guild and group members you never added; a new "Clean up" button (with a confirmation) removes everyone you didn't add who isn't in your guild or group.
- Friends: browsing someone who doesn't answer asks again after 60 s and gives up after 90 s, with a chat line each time.
- Beasts of the common families (wolves, spiders, boars, cats and more) get their own flavour lines.
- Fixed: `/souldex add`, `/souldex remove` and the × didn't work with WoW: Forever's two-part names.
- Fixed: a shard from the mailbox, a trade or a vendor, or one arriving alongside another new shard, could be named after the mob you were draining. Such shards now stay unnamed.
- Fixed: a hidden target name reported by the cast no longer lets the current target's name through (it is an Unknown soul).
- Fixed: the popup always said "#1 here"; it now shows how many different mobs you have in that zone.
- Fixed: raid creature detail panes showed no rarity, level or type.
- Fixed: the player detail pane spelled the class in English on other-language clients.
- Fixed: a late dex from someone you browsed earlier no longer opens over the person you're browsing now.
- Fixed: incoming friend messages are fully checked (version, shape, no negative or huge scores) before anything is done with them.
- Fixed: damaged saved data no longer breaks the window, and an error while recording one catch can't lose the others' shard souls.
- Fixed: a one-word player named like the first half of your name was ignored as if they were you.

## [1.0.0] - 2026-11-11

- Me tab: your score, unique mobs, players, raids, souls taken, zones, most-caught mob, top zone and your rank among friends; the Friends tab keeps your row only as a ranked marker, hidden until someone else is listed.
- Catch the soul behind every Soul Shard: Drain Soul and Shadowburn kills are recorded as mobs, players or raid creatures in your dex.
- Mobs, Players, Raids and Milestones tabs in a small purple window (`/souldex`), with detail panes, flavour text and a remembered position and tab.
- Raids tab with a fixed list of every vanilla raid creature (Zul'Gurub, Molten Core, Onyxia, Blackwing Lair, AQ20, AQ40, Naxxramas).
- New-catch popup and sound, points for first catches, and milestones with optional guild announcements.
- Soul Shard tooltips show whose soul it is and where it was taken, following the shard between bag slots.
- Friends tab: a leaderboard of SoulDex users in your party, raid and guild plus people added with `/souldex add <name>`; browse a friend's dex read-only.
- `/souldex options` (or the gear) toggles the popup, the sound and guild announcements.
- Fixed: nothing was recorded on WoW: Forever (the combat log is blocked for addons). Catches now come from your Drain Soul / Shadowburn casts and shards are tracked by item, so a soul follows its shard anywhere. A target whose name the game hides is counted as an "Unknown soul" in that zone.
- Fixed: the new-catch popup errored on WoW: Forever (`GetItemIcon` no longer exists).
- Fixed: two-part character names (WoW: Forever's "Forgot Shards") — you no longer show up as your own friend, and player catches keep the full name.
