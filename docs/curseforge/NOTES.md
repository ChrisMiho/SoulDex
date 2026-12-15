# CurseForge page images

Which images are drawn, how they were checked, and the in-game screenshots that could
replace them. Upload steps are in `SUBMISSION.md`.

## The seven images

One image per section of `description.md`, in the same order:

1. **The hunt** (`feature-1-hunt.png`): the Mobs tab with an elite's trophy card open, a
   boss popup above the window and a named Soul Shard's tooltip over its corner. Its
   bullets name the four kinds of trophy: mobs, dungeon bosses, raids and players.
2. **The score** (`feature-2-points.png`): what each kind of soul pays on its first
   claim and again, and the mastery-star ladder every soul climbs (`src/Points.lua`).
   Brand art, not the UI, so no "Illustration" note.
3. **The rivals** (`feature-3-friends.png`): the Friends leaderboard with one friend
   selected. Browsing a friend's dex is a bullet, not a picture.
4. **The deeds** (`feature-4-milestones.png`): the Milestones tab with all five groups.
   It shows one unearned row a group so that every group fits; the game lists them all
   and scrolls.
5. **The climb** (`feature-5-me-ranks.png`): the eight rank emblems with their names
   and the score each starts at (`src/Ranks.lua`), over the Me tab.
6. **The grimoire** (`feature-6-themes.png`): the Me tab in all four themes, each with
   its own emblem.
7. **The Black Book** (`feature-7-black-book.png`): the Friends tab's Black Book on
   Wanted with a Most Wanted player selected, and a "BOUNTY CLAIMED" popup above the
   window. My claims, the suggestions and the nearby alert are bullets, not pictures.

The Raids and Players tabs, the mastery and rank-up popups and a claimed mob's own
tooltip have no image: the text of `description.md` covers them.

`source/shared.css` holds the window's colours as the theme slots of `src/Themes.lua`
(`.th-fel`, `.th-shadow`, `.th-ember` switch them). In `description.md` every image link
points at `images/` on this repo's `main` branch on GitHub, so the page follows the repo.

## Checked against the game

The window mockups were compared with in-game screenshots (Fel theme, window at 130%)
and corrected to match:

- The title is one run of text in one size and colour ("SoulDex · Mobs"). Browsing a
  friend it reads "<first name> · saved <date>" after "« Friends", with no emblem.
- The options cog is the addon's own flat cog in the theme's header colour.
- List headers (zone groups, RECORDS, milestone groups) are row-sized; a milestone
  group's count reads "4 of 6".
- The Me crest's score reads "1,264 pts" in one size.
- Star marks are the game's four-point mark. Every star count shown is one the ladder
  gives for that claim count (12 claims: 2 stars; 31: 3; 100: the 5th star, +25).
- Friends: the add box reads "Add...", and the detail has a "Dex saved" row.

- The trophy card's name is not bold. Its portrait is the rank emblem only when the
  soul's creature type is unknown; a known type shows the game's own icon for it, which
  the mockup cannot draw, so image 1's Hogger has no type on its second line.

Not yet compared with a screenshot: the Soul Shard tooltip (image 1) and the Black
Book and bounty popup (image 7). The new-soul
popup matches.

## Real or mockup

No image is an in-game screenshot. Feature images 1 and 3–7 are **mockups**, drawn in
HTML from the layout and colours in `src/UI*.lua`, `src/Toast.lua`, `src/Options.lua`
and `src/Init.lua`, and each says "Illustration" in its corner. The banner, logo, icons
and `rank-emblems.png` are brand art, not the UI, and so is `feature-2-points.png`.

Places where a mockup is only an approximation:

- Fonts: the game's own font is drawn as a serif (window) or Arial (chat).
- How the game cuts off a long name ("Temple of Ahn'…") is a guess.
- Window heights in images 3 and 6 are cropped to fit the slide;
  the real window is always 300 high (332 while browsing).
- Mob names, counts, dates and players are made up.

## Screenshots to take

Alt+Z hides the rest of the UI; open SoulDex first, then crop. Use a character with a
fair dex (Shardbinder or higher) so the numbers look lived-in.

| Replaces | Window, tab and state | You should see |
|---|---|---|
| `feature-1-hunt.png` | SoulDex, **Mobs** tab, a zone selected, an **elite** clicked open | Trophy card in yellow: rank emblem, name, "Elite · Lv … ", epitaph, stars and bar, Claimed / First / Where / Last |
| `feature-1-hunt.png` | The popup right after draining an **elite, rare or boss** (or `/dex test` for a sample Hogger) | Popup coloured by rarity with your rank emblem, "ELITE SOUL CLAIMED", "+5 PTS" |
| `feature-1-hunt.png` | Hover a named **Soul Shard** in your bags | Tooltip title "Soul of <name>", zone and date below |
| `feature-3-friends.png` | **Friends** tab with a guildie selected | The leaderboard; the friend's rank, score and "Browse dex" |
| `feature-4-milestones.png` | **Milestones** tab, scrolled to show as many groups as fit | Group headers with "N of M", progress bars, "N earned" rows |
| `feature-5-me-ranks.png` | **Me** tab, All view | Rank emblem crest, score bar, six tiles, records |
| `feature-6-themes.png` | The **Me** tab in each theme (gear > Theme `<  >`) | Four looks, each with its own emblem |
| `feature-7-black-book.png` | **Friends** tab, **Black Book**, **Wanted**, a Most Wanted player selected | "Most Wanted" top right, the name in class colour, WANTED BY with each warlock's line, Edit reason and Withdraw |
| `feature-7-black-book.png` | `/dex test bounty` | The blood-red "BOUNTY CLAIMED" popup with "+10 PTS" |
| (optional) | Esc > Options > AddOns > SoulDex | The same switches on the game's own Settings page |

Once you have the screenshots, either upload them to the gallery in place of the
mockups, or drop them into the HTML pages in `source/` and re-render, so the page keeps
its frame and captions. Remove the "Illustration" note from any image that becomes a
real screenshot.
