# CurseForge page refresh for 1.8.2

What changed on the page, which images are drawn, and the in-game screenshots that
could replace them. Upload steps are in `SUBMISSION.md`.

## What changed

- Every window image shows the window as 1.8.2 draws it: the toolbar strip under the
  title (search box, Sort, Show or Group; on Me the All / Mobs / PvP views), "All zones"
  and "All classes" rows, the size grip, flat theme-coloured rows and tabs.
- Image 3: the second tooltip is a claimed mob's own tooltip ("Soul collected ×214"),
  and its bullet says so.
- Image 4: the Friends leaderboard (add box and Clean up), then a friend's dex being
  browsed in blue on their Players tab with the **Missing** chip picked.
- New image 5, **The score**: what each kind of soul pays on its first claim and again,
  and the mastery-star ladder (`src/Points.lua`). Brand art, not the UI, so no
  "Illustration" note.
- Image 6 (was 5), **The climb**: the Me tab's view buttons; earned rows carry the tick;
  the bosses bullet moved to image 5, so it names the guild's big moments instead.
- New image 7, **The grimoire**: the Me tab in all four themes, each with its own emblem.
- `source/shared.css`: the window's colours are the theme slots of `src/Themes.lua`
  (`.th-fel`, `.th-shadow`, `.th-ember` switch them); `.w.browse` is the blue browsing look.
- `description.md`: the grimoire section names the themes and the minimap button and
  links image 7 (`THEMES_IMAGE_URL` until it is uploaded); the "line in chat" switch,
  which no longer exists, is gone. The points rules have their own section, **The
  score**, linking image 5 (`SCORE_IMAGE_URL`). `README.md` matches. The links to
  images 1 to 4 and 6 still point at the old uploads: replace each once the new
  images are uploaded.
- `source/render.sh` renders images 5 and 7 and waits for the emblem frames to load.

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

Not yet compared with a screenshot: claimed raid rows (image 2, raids open on
9 Dec 2026), the mastery and rank-up popups and both tooltips (image 3). The new-soul
popup matches.

## Real or mockup

No image is an in-game screenshot. Feature images 1–4, 6 and 7 are **mockups**, drawn in
HTML from the layout and colours in `src/UI*.lua`, `src/Toast.lua`, `src/Options.lua`
and `src/Init.lua`, and each says "Illustration" in its corner. The banner, logo, icons
and `rank-emblems.png` are brand art, not the UI, and so is `feature-5-points.png`.

Places where a mockup is only an approximation:

- Fonts: the game's own font is drawn as a serif (window) or Arial (chat).
- How the game cuts off a long name ("Temple of Ahn'…") is a guess.
- Window heights in images 4, 6 and 7 are cropped to fit two windows on top of each other;
  the real window is always 300 high (332 while browsing).
- Mob names, counts, dates and players are made up.

## Screenshots to take

Alt+Z hides the rest of the UI; open SoulDex first, then crop. Use a character with a
fair dex (Shardbinder or higher) so the numbers look lived-in.

| Replaces | Window, tab and state | You should see |
|---|---|---|
| `feature-1-mobs.png` | SoulDex, **Mobs** tab, a zone selected, an **elite** clicked open | Trophy card in yellow: rank emblem, name, "Elite · Lv … ", epitaph, stars and bar, Claimed / First / Where / Last |
| `feature-2-raids.png` | **Raids** tab, a partly claimed raid selected (Molten Core is ideal) | The Barrow Deeps and Hyjal Summit at the top ("TBD" or "N / ?"), `? ? ?` rows, boss skulls, progress bars under each raid |
| `feature-2-raids.png` (extra) | Raids tab with **The Barrow Deeps** selected | "Roster still sealed: 8 bosses wait inside…" note |
| `feature-3-catch.png` | The popup right after draining an **elite, rare or boss** (or `/dex test` for a sample Hogger) | Popup coloured by rarity with your rank emblem, "ELITE SOUL CLAIMED", "+5 PTS" |
| `feature-3-catch.png` | The **RANK UP** popup, if you cross a rank while shooting | Fel-green popup under the soul's: "Rank N of 8 · next: …" |
| `feature-3-catch.png` | Hover a named **Soul Shard** in your bags | Tooltip title "Soul of <name>", zone and date below |
| `feature-3-catch.png` | Hover a mob you have claimed | "Soul collected ×N" on its tooltip |
| `feature-4-players-friends.png` | **Players** tab with a class selected; then **Friends** with a guildie selected | Class-coloured list; the friend's rank, score and "Browse dex" |
| `feature-6-me-milestones.png` | **Me** tab; then **Milestones** with one group's earned rows folded | Rank emblem crest, score bar, six tiles, records; milestone progress bars |
| `feature-4-players-friends.png` (browse) | Friends, **Browse dex** on a friend, their **Players** tab, **Missing** chip | Blue edge and banner "Browsing <name>'s dex · pick a tab", green names |
| `feature-7-themes.png` | The **Me** tab in each theme (gear > Theme `<  >`) | Four looks, each with its own emblem |
| (optional) | Esc > Options > AddOns > SoulDex | The same switches on the game's own Settings page |

Once you have the screenshots, either upload them to the gallery in place of the
mockups, or drop them into the HTML pages in `source/` and re-render, so the page keeps
its frame and captions. Remove the "Illustration" note from any image that becomes a
real screenshot.
