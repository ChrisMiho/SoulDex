# Submitting SoulDex to CurseForge

Everything for the CurseForge project page is in this folder. `docs/` is already in the
`.pkgmeta` ignore list, so none of it ends up in the addon zip.

| File | Use it for |
|------|-----------|
| `images/logo-400.png` | Project **avatar / logo** (square). `logo-800.png` if a bigger one is asked for |
| `images/icon-256.png`, `icon-64.png` | Same mark without the word, for places where text would be too small |
| `images/banner-1200x400.png` | Header image at the top of the description |
| `images/feature-1-hunt.png` … `feature-7-black-book.png` | **Images** tab (gallery), 1280×720 |
| `description.md` | Project **description** |
| `source/` | HTML the images are made from. Edit, then run `docs/curseforge/source/render.sh` (Git Bash on Windows) |

## 1. Before you start

- [ ] Sign in at <https://www.curseforge.com> and open the author console
  (<https://authors.curseforge.com>). Accept the author terms if it is your first project.
- [ ] Get the zip you will upload: every release saves the GitHub release zip to
  `releases/SoulDex-v<version>-forever.zip` (git-ignored). For an older release, run
  `gh release download v<version> -p '*.zip' -D releases`.

## 2. Create the project

Author console → **Create Project** → game **World of Warcraft** → class **Addons**.

| Field | Fill in |
|-------|---------|
| Project name | `SoulDex` |
| Summary | `Their souls. Your collection. Every Soul Shard becomes a trophy: claim mobs, players and raid bosses, and earn ranks.` (117 characters) |
| Short alternative | `Their souls. Your collection. Turns every Soul Shard into a trophy.` |
| Main category | **Class** (subcategory **Warlock** if offered) |
| Extra categories | **Achievements** (collection/points), **Minigames** |
| Logo / avatar | `images/logo-400.png` |
| Licence | **GNU General Public License version 3 (GPLv3)** |
| Description | paste `description.md` (Markdown editor), see step 3 |
| Source / Issues links | `https://github.com/ChrisMiho/SoulDex` and `https://github.com/ChrisMiho/SoulDex/issues` |
| Allow comments | on |

CurseForge reviews every new project by hand; that can take a few days.

## 3. Description

The images in `description.md` are links to this repo's `images/` folder on GitHub
(`https://raw.githubusercontent.com/ChrisMiho/SoulDex/main/docs/curseforge/images/…`),
so nothing is uploaded for the description: the page shows whatever is on `main`.

1. Push the images to `main` first; a link to an image that isn't there yet shows as
   broken.
2. Paste the whole file into the description, with the editor set to **Markdown**. If the
   project only offers the WYSIWYG editor, paste it into a Markdown previewer first
   (e.g. VS Code preview) and copy the rendered text across.
3. Check every image shows in the preview before saving.

A changed image with the same file name reaches the page by itself a few minutes after
it is pushed. Renaming or moving a file in `images/` breaks the page until the
description is pasted again.

## 4. Images tab

Upload the seven `feature-*.png` files, in order, with these titles:

1. **The hunt** — Every kill a trophy
2. **The score** — Bigger prey. Bigger points.
3. **The rivals** — Outrank your friends
4. **The deeds** — Milestones worth chasing
5. **The climb** — Rise through the ranks
6. **The grimoire** — Pick your poison
7. **The Black Book** — Hunt your killers

These are drawn illustrations of the window, built from the addon's own colours and
labels (each one says "Illustration" in the corner). **Add real in-game screenshots as
soon as you can**; players trust them more. Good ones to take:

- [ ] The window on the Mobs tab with a detail pane open (an elite or rare).
- [ ] The Raids tab with a partly claimed raid, showing `? ? ?` and boss skulls.
- [ ] The SOUL CLAIMED popup right after a claim (an elite or a boss shows its colour).
- [ ] A named Soul Shard's tooltip in your bags (title "Soul of …").
- [ ] The Friends tab with at least one guildie listed.
- [ ] The Me tab, showing your rank and its progress bar.
- [ ] The Friends tab on the Black Book, with a wanted player selected.

Hide other UI clutter (Alt+Z hides the whole UI, so open the window first and crop).

## 5. Upload the first file

Files tab → **Upload File**:

| Field | Fill in |
|-------|---------|
| File | the `SoulDex-v<version>-forever.zip` zip |
| Display name | `SoulDex-v<version>-forever.zip` (same as the file) |
| Release type | **Release** |
| Game version | **Forever** (1.60.1 / interface 16001; tick every Forever version listed) |
| Changelog | that version's lines from `CHANGELOG.md` (Markdown) |
| Related projects | **Ace3**: *Embedded library* (LibStub, CallbackHandler and AceComm are bundled) |

The zip must contain one top-level `SoulDex/` folder; the packager already does this.

## Updating the page

The gallery is seven images, one per section of `description.md`:

1. Description: push the changed images to `main`, then paste `description.md` again if
   its text or any file name changed (step 3 above).
2. Images tab: upload the new or changed `feature-*.png` files, delete the ones they
   replace, and set their titles (step 4 above). The gallery is the only place images
   are uploaded by hand.

## Brand

- **Voice:** a soul hunter's. Souls are *claimed*, a claim is a *trophy*, the player
  *hunts*, *drains* and *outranks*. Dry and confident, never sentimental.
- **Lines:** "Their souls. Your collection." (the user picked it) and "Hunt. Drain. Claim."
- **Colours:** near-black `#030205`, shadow purple `#8a5cd0`, black iron `#2b2437` and fel
  green `#8dff3a`. No gold: the user asked for it darker and more demonic.
- **Type:** Cinzel capitals for headlines (`source/fonts/`, SIL Open Font License); the
  wordmark is cold iron-violet, accents burn fel green.
- **Emblem:** a soul shard crackling with fel-green energy (jagged bolts and sparks), held in a
  spiked ring of black iron (`source/shard.svg`). No horns and no fire. The
  summoning circle behind the artwork is `source/sigil.svg`.

## Licence

SoulDex is GPLv3, in the repo (`LICENSE`) and on CurseForge. It has to be: the zip ships
`src/RaidData.lua` and `src/DungeonData.lua`, which are derived from Questie (GPL-3).

## Trademarks

The page, the README and the `.toc` `## Notes` call SoulDex a collection dex and never
use Pokémon names or art. Keep it that way: CurseForge moderators may reject a project
that uses another company's trademarks or art.

## 6. Automatic uploads

The project is approved (Project ID 1806215), and the release workflow uploads to
CurseForge by itself: on each `v*` tag the BigWigs packager builds the zip, attaches it
to the GitHub release and sends the same zip to CurseForge. A tag with "alpha" or "beta"
in its name (such as `v1.3.0-beta.1`) goes up as an alpha or beta file.

It needs two things:

- `## X-Curse-Project-ID: 1806215` in `SoulDex.toc` (already there; the ID is public).
- The repo secret `CF_API_KEY`: an API token made at
  <https://authors.curseforge.com/account/api-tokens>, stored under Settings → Secrets
  and variables → Actions on GitHub. The token lives only there: never in a file in the
  repo, git-ignored or not. Without it the CurseForge upload is skipped and the GitHub
  release is still made.

After the first automatic upload, check it on the Files tab. If it isn't tagged with the
Forever game version, set it by hand and give the packager the version in
`.github/workflows/release.yml` with `with: { args: -g <game version> }`, using the
version CurseForge shows for Forever.

The page text and images are not uploaded automatically: update them by hand from
`description.md` and `images/`.
