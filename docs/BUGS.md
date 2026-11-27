# Known issues and open risks

Priorities: **P0** blocks release, **P1** should be resolved before a public
launch, **P2** is polish. Nothing here is hidden behind a passing test.

## P0

None known.

## P1

| # | Issue | Why it matters | What to do |
|---|---|---|---|
| 1 | Never played by a person on a phone. | The blueprint's top risks are unreadable portal behaviour and puzzles that feel like trial and error. Each chamber has only 1-3 solutions out of 30-60 pairs, and the ghost trail shows every miss. But no person has judged whether the solutions feel discoverable rather than lucky. | Run `docs/MANUAL_TEST.md`; reorder or replace chambers people find unfair (the generator makes more). |
| 2 | The chambers were generated, then curated. | `tools/generate.gd` proposed them and the report checks every one, but their layouts are less hand-shaped than authored puzzles would be. | Hand-tune the layouts that feel arbitrary after the manual test. |
| 3 | Fifteen chambers, not the blueprint's long-term twenty-four. | The release set (blueprint: 8 levels) is exceeded; the generator and report make adding more cheap. | Add chambers after launch. |
| 4 | Audio has not been listened to by a person. | All sounds and the music are synthesised by code and checked only numerically. | Listen on a phone speaker and headphones; tune `tools/make_audio.py`. |
| 5 | Bundle identifier is a placeholder (`com.harry0052.portalpanic`). | It cannot be changed after the first store upload. | Decide the final id before uploading. |
| 6 | Only a debug-signed APK was built. | Store builds need a release keystore, and iOS needs a Mac with Xcode. | Follow `docs/EXPORT.md`. |

## P2

| # | Issue | Notes |
|---|---|---|
| 7 | The night theme's walls are low contrast against its background. | Walls have an outline and the slots glow; check readability in the manual test. |
| 8 | "Trajectory ghost" shows the last flight, not a prediction. | A predicted path would give the answers away; the ghost explains every miss. |
| 9 | There is no on-screen debug overlay for state transitions (blueprint G0). | Transitions are logged (`App.state_log`) and checked by the flow test instead. |
| 10 | "Larger text" applies from the next screen, not instantly. | A toast says so. |
| 11 | English only. | All text is in `data/chambers.json` or the screen scripts. |

## Fixed during the build

- Next to a corner, a ball coming out of a portal could appear inside the neighbouring wall; caught by the clipping test. It now comes out of the portal's middle when its offset would overlap a wall.
