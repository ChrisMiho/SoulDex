# Popup arrivals and the Look tab: design

Status: approved. Round one (Capture, drifting motes, the Game and Look tabs,
`/souldex test <1-8>`) is built; Cast and reel, Trace and pull and Vortex are round two.

## Intent

Today the new-soul popup looks the same at every rank except for its emblem. Players who
climb the ranks should be able to opt in to a popup that grows with them: a more
flavourful way for the popup to arrive, and a little life while it is on screen. The
strongest version belongs to a Lord of Souls; an Initiate sees today's popup.

The options panel also stops growing downward: it splits into two tabs, one for what
SoulDex does and one for how it looks.

## Goals

- Today's popup stays the default and is unchanged for anyone who touches nothing.
- Four opt-in arrivals, each telling the story of a soul being captured by the shard.
- An opt-in ambient effect, drifting motes, after the popup has landed.
- Everything scales with the player's rank, from barely there at Acolyte (rank 2) to
  full strength at Lord of Souls (rank 8). Initiate (rank 1) is always plain.
- A two-tab options panel: **Game** and **Look**.

## Non-goals

- No new sounds and no change to which sound plays.
- No change to the popup's text, size, layout, position, hold time or fade.
- The rank-up popup (the second bar under the first) is not animated. It stays as it is.
- No per-theme art for the effects.

## Anti-goals

- An effect that makes the name or points harder to read while the popup is held.
- An effect colour that fights the soul's colour (the first mockups mixed gold and fel
  green; that was rejected).
- A square emblem tile hanging on screen alone before the bar exists, for Capture or
  Vortex (rejected in mockups as awkward).
- A popup that breaks, shows nothing, or throws an error on a client that lacks a drawing
  call. Any failure falls back to the plain popup.

## Decided with the user

### Colour

Every effect is drawn in one colour: **the soul's own colour**, the same one the popup's
border and title already use (`Toast.accent`). An ordinary mob's effects use the theme's
`TITLE` colour. A mastery-star popup uses the accent, as its border does today. Bright
cores (the head of a light, the centre of a flare) are white.

### The four arrivals

All four end with the popup exactly as it looks today. Times are seconds from the moment
the popup is shown; `r` is the rank index (2 to 8). The numbers are the mockups' values
and are a starting point to tune in the game.

**Capture.** The bare emblem appears where it will sit in the bar, with no box and no
glow (0 to 0.3). Lights fly in from the right through the space the bar will occupy and
into the emblem: `4r` of them, launched from 0.25 over a spread of `0.05r`, each taking
0.3 to 0.5. A round glow behind the emblem starts when the first light arrives, swells
as the rest arrive, and peaks at `0.7 + 0.05r`, reaching `58 + 6r` px across (the bar is
54 px tall, so the glow passes the bar's space; this is the one allowed exception to
"inside the bar", and only before the bar exists). The emblem flares, the glow collapses,
and the bar unrolls left to right from behind the emblem starting at `0.8 + 0.05r` and
taking `0.5 - 0.02r`, behind a bright vertical edge (`1 + 0.35r` px wide) that sheds `3r`
embers. From rank 7 the open bar's inside edge glows once.

**Cast and reel.** The emblem's square tile pops in (0 to 0.2). The bar unrolls from it
from 0.2 over `0.5 - 0.015r` behind the bright edge, shedding `2r` embers. When the edge
reaches the far end it sparks and becomes the soul: one bright light with a tail that is
dragged back through the bar into the emblem over 0.45, with `2(r - 2)` thinner lights
following. The emblem flares; from rank 5 a ring expands from it; from rank 7 the bar
washes briefly in the soul's colour.

**Trace and pull.** The tile pops in (0 to 0.2). Two lights run the border from the
tile, one along the top and one along the bottom, and the bar fills in behind them, from
0.2 over `0.62 - 0.02r`; each light's length is `8% + 3%r` of its path. They meet at the
middle of the right edge with a spark, and the soul formed there is pulled back into the
emblem as in Cast and reel, with the same flare, ring (rank 5) and inside-edge glow
(rank 7).

**Vortex.** The bare emblem and a ring of arcs around it appear together with no box (0
to 0.45). The ring has 2 arcs (3 from rank 5, 4 from rank 7), turns once every
`3.1 - 0.3r` seconds and is `0.3 + 0.085r` opaque. `3r` lights curve in from the right
from 0.25 and hook into the emblem. The emblem flares and the bar unrolls from behind it
from `0.8 + 0.03r` over `0.5 - 0.015r`. The ring keeps turning behind the emblem until
the popup fades.

Cast and reel and Trace and pull keep the square tile; the user objected to it only on
Capture and Vortex.

### After landing

**Drifting motes**, a separate switch that works with any arrival, Plain included. Small
motes in the soul's colour rise slowly through the bar (4 to 7 s each) and fade. Count by
rank, 1 to 8: 0, 2, 3, 5, 7, 9, 12, 16. At ranks 2 and 3 they rise only over the left
third of the bar. Motes are drawn under the text.

The "soul current" (lights flowing into the emblem for the whole hold) was liked on its
own but rejected as an after-landing effect, because the arrivals already play it once.
It is not built as a standing effect.

### Options panel

Two tabs under the title, drawn like the main window's tabs (the chosen one has the
accent underline):

- **Game:** New-soul popup, New-soul sound, Guild announcements, Login message in chat,
  "Soul collected" on tooltips, Minimap button, "I don't use mouseover macros", Diagnostic
  log, then the Reset window button.
- **Look:** Theme `<  Soul Shard  >`; a POPUP group with **Arrival** `<  Capture  >` and
  the **Drifting motes** switch; the SIZE group (Window, Popup, Reset) as today; then
  the Test popup button.

Arrival is an arrow picker that works like Theme: the arrows step through Plain, Capture,
Cast and reel, Trace and pull, Vortex, and wrap. Each step, and each click of Drifting
motes, plays a silent sample popup. The panel keeps its 200 px width.

### Previewing another rank

`/souldex test <1-8>` plays the sample popup as a warlock of that rank would see it: that
rank's emblem and that rank's strength of the chosen arrival and motes. It is for every
player, listed in the help and in `product.md`. `/souldex test` alone and the Test popup
button keep using the player's own rank. Nothing is recorded. A number outside 1 to 8
shows the help, as other bad commands do.

## Approaches

1. **Staged (chosen).** One design, built in two rounds. Round one: the two-tab panel,
   the shared effect groundwork, Capture and the motes. The user plays it. Round two:
   Cast and reel, Trace and pull and Vortex, tuned with what round one taught. A surprise
   in how the game draws glows or the unroll then costs one arrival, not four.
2. **All at once.** One round of in-game checks, but all four arrivals rest on untested
   drawing and would need rework together.
3. **Throwaway in-game trial first.** Cheapest way to learn the client's limits, but adds
   a discarded step before real work.

The user was offered all three and did not pick; staged is the author's call. Round one
is releasable on its own: the Arrival picker lists only what is built.

## The author's calls (not yet confirmed by the user)

- **Rank used:** the player's rank after the claim, the same rank whose emblem the popup
  shows.
- **Initiate hint:** at rank 1 every arrival is plain, so a player who picks one sees no
  change. While the player is rank 1, the Look tab shows one muted line under the POPUP
  group: "Grows with your rank. Initiate is plain." The line's (i) tip says
  `/souldex test 8` shows the top rank.
- **Reading time:** the 4 s hold starts when the arrival has finished and the bar is
  fully open, so the name is readable for as long as today. A top-rank Capture therefore
  keeps the popup up about 1.2 s longer in total (the bar is open at 1.54 s, against 0.3 s for the plain
  slide).
- **Which popups:** the new-soul popup, including the mastery-star and sample popups.
  The rank-up popup still appears at once, in its usual place, even while the first
  bar's arrival is playing.
- **Popups in quick succession:** an arrival plays only when no popup is on screen. If
  one is already showing or still arriving, the new soul replaces its content at once
  with the bar fully open and today's band of light, and the hold starts again. A name
  is never hidden behind a replayed arrival.
- **Sample popups replay:** a sample popup (the Look tab's controls, Test popup,
  `/souldex test`) always plays the chosen arrival, even over a popup already on screen;
  only real claims skip it.
- **Sound timing:** unchanged. The claim sound still plays at the moment of the claim,
  even though an arrival shows the name up to about 1.5 s later. To be judged in the
  game in round one; moving it to the flare would be a follow-up.
- **Rank-up popup and Capture's glow:** the rank-up bar does not wait. Capture's glow can
  reach about 26 px below the bar's space, so the glow's frame is drawn beneath the
  rank-up bar.
- **Saved settings:** `arrival` (`"plain"` by default; `"capture"`, `"reel"`, `"trace"`,
  `"vortex"`) and `motes` (off by default), per character like the rest. An unknown
  value falls back to `"plain"`.
- **New-soul popup off:** Arrival and Drifting motes stay clickable; they simply have no
  effect until the popup is switched on.
- **Game Settings page:** the game's own Settings page has no tabs. It shows the same
  controls in one column under two headings, GAME and LOOK.
- **Panel height:** fixed at the taller tab's height, so switching tabs does not move the
  panel's edges.
- **Fallback:** if the client lacks a call an arrival needs (clipping, rotation, additive
  blending), that popup is shown plain, without an error.

## Constraints

- `Toast.lua` builds one frame per popup and drives it from `OnUpdate`; the frame clips
  its children where the client allows. Effects outside the bar (Capture's glow) need a
  sibling frame that is not clipped.
- The game has no blur, no clip path and no curved motion. Glows are soft white textures
  tinted with the soul's colour and blended additively; the unroll is a clipping frame
  whose width grows; curved lights are moved along a curve computed each frame.
- New textures are white on transparent, tinted in game, so one set serves every theme
  and every soul colour. They are generated by `scripts/art/render.sh` like the emblems
  and the options cog, and are never hand-edited.
- `Settings.normalise` treats every string setting as a theme id today; `arrival` needs
  its own handling.
- `Toast.show` receives the emblem path, not the rank; the effects need the rank index.
- A second popup can arrive while one is playing: showing restarts the frame, and every
  effect must restart cleanly with it.
- Pure logic (which effect at which rank, counts, timelines, the saved-setting rules)
  goes in a pure module with busted tests; drawing stays in game-facing files. No
  comments in Lua; the reasons go in `docs/technical.md`.
- Player-facing words avoid trademarked names; public copy says what players get, not
  how it is drawn.
- Lint and tests must pass. The effects themselves can only be judged in the game, so
  each round ends with checks added to `docs/in-game-checks.md` for the user to run.
  Nothing is tagged or pushed unless the user asks.

## Left to the builder

- How effect textures are pooled and reused, and the cap on how many exist.
- The exact textures to render and their sizes.
- The easing curves and small timing adjustments needed to make the game match the
  mockups' feel.
- Module and file names, and how the tab strip is shared with or copied from the main
  window's.
- The wording of the `CHANGELOG.md` line and the doc updates in `product.md`,
  `look-and-feel.md`, `technical.md` and `in-game-checks.md`.

## Reference

The animated mockups from the design session are local files under
`.superpowers/brainstorm/` (git-ignored), newest last: `all-options-v2.html` (Plain,
Capture, Cast and reel, Trace and pull side by side), `vortex-starts.html` (row B is the
chosen Vortex) and `settings-panel.html` (panel A is the chosen layout). The numbers in
this document were read from them.
