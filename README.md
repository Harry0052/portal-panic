# Portal Panic

**[Play it in your browser](https://harry0052.github.io/portal-panic/)**: on a computer it runs inside a phone frame (use the mouse as a finger); on a phone it opens full screen. No install, nothing to sign up for.


An original physics puzzle game for phones, built with **Godot 4.7** and
GDScript.

Each chamber is a neon lab with a ball launcher, a green goal and walls in
the way. The ball always launches the same way, so you change where it goes
with a pair of portals. Tap a glowing strip on a wall for the cyan portal and
another for the amber one, then press **LAUNCH**. Whatever goes into one
portal comes out of the other at the same speed, turned to face out of its
wall. When it misses, its path stays on the board as a faint trail, so you
can see what happened, move a portal and try again.

There are fifteen chambers in three sets (The Lab, The Tower, The Vault),
with pits in the floor and walls you can slide. Earn three stars per chamber:
solve it, solve it within two launches, and solve it with no more than one
bounce over par. Every solved flight is drawn in your notebook, and night and
greenhouse themes open as you go.

Portrait only, and fully offline. There are no accounts, ads, analytics,
purchases or links.

| Portal Panic | Place two portals | In one, out the other | See where it went | Three stars | Fifteen chambers | A notebook of flights | Slide walls and change themes |
|---|---|---|---|---|---|---|---|
| ![](store/screenshots/01_portal_panic.png) | ![](store/screenshots/02_place_two_portals.png) | ![](store/screenshots/03_in_one_out_the_other.png) | ![](store/screenshots/04_see_where_it_went.png) | ![](store/screenshots/05_three_stars.png) | ![](store/screenshots/06_fifteen_chambers.png) | ![](store/screenshots/07_a_notebook_of_flights.png) | ![](store/screenshots/08_slide_walls_and_change_themes.png) |

## Status

Release candidate for a first small launch. What that means precisely:

- **Verified here:**
  - Automated tests of the rules:
    - portals only go on the wall strips, and anything else is refused (T01);
    - going through a portal keeps the speed, between every pair of wall directions (T02);
    - a cooldown stops the ball from looping straight back in (T03);
    - the ball never sinks into a wall, even at very high speed (T04);
    - every launch, and every reset, starts from exactly the same place (T05);
    - every chamber's reference portals reach the goal at par, and no chamber can be done without portals (T06);
    - stars, unlocks, themes, save repair, random flights.
  - A content report that flies every portal pair in every chamber (768 flights). It counts the solutions and checks the ball stays out of walls and keeps its speed through portals.
  - An automated play-through with real taps, at four portrait screen sizes, with larger text and on a simulated notched phone. It covers:
    - the first chamber, with a refused tap, the portals and the goal;
    - a miss and its trail;
    - a reset mid-flight;
    - the app sent to the background, and pause;
    - the chambers, the notebook and the settings.

    On every screen it checks that no text is smaller than 16 px, that all text has enough contrast, that every button is at least 48 px, and that nothing leads outside the game.
  - A 20-minute random-input soak.
  - A debug Android build.

  Numbers and raw evidence are in [docs/TEST_REPORT.md](docs/TEST_REPORT.md).
- **Not verified here:**
  - Play by real people on a physical phone.
  - How the sound actually sounds.

  See [docs/MANUAL_TEST.md](docs/MANUAL_TEST.md).
- **Needs you:** developer accounts, signing keys, a final bundle identifier and the store submission itself. See [docs/EXPORT.md](docs/EXPORT.md).

Known issues are listed, with priorities, in [docs/BUGS.md](docs/BUGS.md).

## How to play

- **Portals.**
  - Tap a glowing strip on a wall to place the cyan portal (a ring), then another for the amber one (a diamond).
  - Tap a portal to pick it up; the bin picks up both.
- **Launch.**
  - LAUNCH fires the ball the way the launcher's arrow points.
  - Into one portal, out of the other: same speed, turned to face out of that wall.
  - While it flies, the button reads RESET, which stops it and puts everything back.
- **Misses.** Down a pit, out of time, or rolling to a stop. The faint trail shows the way it went.
- **Sliding walls.** In some chambers a striped wall can be tapped to slide it to its other place (dashed outline).
- **Stars:** one for solving, one for solving within two launches, one for no more than one bounce over par.
- **Progress.** Chambers open in order. The notebook draws every solved flight, and themes open at 5 and 10 chambers.
- **Settings:**
  - music and sound volumes;
  - vibration;
  - reduce motion;
  - larger text;
  - reset progress.

## Run it

1. Install [Godot 4.7.x](https://godotengine.org/download) (standard build).
2. Open `project.godot` in the editor and press Play, or from a terminal:

```bash
godot --path .
```

## Tests

```bash
godot --headless --path . --import
```

```bash
godot --headless --path . --script res://tests/run_tests.gd
```

The second command exits non-zero if any test fails. The automated
play-through needs a display (use `xvfb-run` on a headless box):

```bash
tools/run_bot.sh bot_smoke.gd /tmp/portal-shots 390x844
```

`tools/collect_evidence.sh` runs everything and refreshes `docs/evidence/`.
`tools/make_test_report.py` then rebuilds `docs/TEST_REPORT.md` from it.

## Project layout

```text
main.tscn               boot scene
scenes/                 home, the chambers map, a chamber, the notebook
scripts/core/           boot, palette, content loading, the save model
scripts/game/           the chamber (walls, slots, blockers), the ball solver (portals, cooldown, bounces), progress
scripts/ui/             screens and the lab drawings (walls, slots, portals, the goal, the ball and its trail)
kit/                    shared foundation: save file, audio, screen flow, clock, widgets, test tools
data/                   chambers.json (the fifteen chambers with reference solutions, themes, tuning)
assets/                 fonts (OFL), synthesised audio, icons
tests/                  headless tests and play-test bot scenarios
tools/                  content and asset tools (chamber report, a chamber generator, audio, icons, evidence, report)
docs/                   test report, device test plan, export steps, store listing, bugs
```

`scripts/game/` holds every rule with no nodes, run in fixed 1/120-second
steps. Every launch is a fresh, deterministic flight.

## Making chambers

- `tools/generate.gd` proposes random chambers and keeps only good puzzles (no portals miss; just one to four portal pairs win). The fifteen here were picked from its output, then named and ordered by hand.
- Check every chamber after a change:

```bash
godot --headless --path . --script res://tools/chamber_report.gd
```

- Sound is rendered by `tools/make_audio.py`, and icons by `tools/make_icons.gd`.

## Browser preview

The playable page linked at the top is the game's real web export (Godot,
single-threaded, so it runs on plain static hosting) inside a phone-frame page.
It lives on the `gh-pages` branch and is served by GitHub Pages. To rebuild it:

```bash
tools/make_web_preview.sh /tmp/preview
```

Then commit the contents of that folder to `gh-pages`. Progress in the browser
is saved in the browser's own storage.

## Credits and licences

Game design, chambers, code, art and audio in this repository are original to
this project. See [LICENSE.md](LICENSE.md) for terms and third-party notices:
the Godot Engine, and the Outfit and Space Grotesk fonts under the SIL Open
Font License. The design brief this was built from is kept as
[GAME_BLUEPRINT.md](GAME_BLUEPRINT.md).
