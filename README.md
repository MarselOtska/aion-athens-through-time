# AION - Athens Through Time

Walk through history. A first-person exploration prototype in Godot 4.8:
one Athens street, present day and 430 BCE, in the same coordinates. Hold
a bronze wheel and the city changes era in a wave that radiates from you.

This is milestone 1 of the AION directive: the smallest complete version of
the central experience. It is not the full game, the website or the browser
experience (see `docs/ROADMAP.md`).

![The street mid-transition between the present day and 430 BCE](docs/screenshots/02_transition_wave.png)

| Present day | 430 BCE |
| --- | --- |
| ![Present-day street](docs/screenshots/01_present_day.png) | ![Classical street](docs/screenshots/03_classical.png) |
| **Lining up Eleni's photograph** | **The two halves developing** |
| ![Viewfinder with overlay](docs/screenshots/04_viewfinder_aligned.png) | ![Finished photograph](docs/screenshots/05_photograph_completed.png) |

Work in progress. The historical content comes from general knowledge and has
not been checked against sources yet; see `docs/HISTORICAL_RESEARCH.md`.

## Run

```
brew install --cask godot        # Godot 4.8 (tested with 4.8.stable)
godot --path .                   # play
godot --path . -- --autotest     # scripted playthrough, screenshots in test_output/
```

## Controls

| Action | Keyboard / mouse | Gamepad |
| --- | --- | --- |
| Walk / stroll faster | WASD or arrows / Shift | left stick / L3 |
| Look | mouse | right stick |
| Turn the Chronos Wheel | hold T | Y |
| Raise / lower camera | C or right mouse | LB |
| Take photograph | Space or left mouse (camera raised) | RB |
| Examine | E | A |
| Journal | J | Back |
| Reduce motion (no ripple, roll, head bob) | F1 | |
| Skip intro / release mouse | Esc or Enter | |

## What is in milestone 1

- Present-day street (composite inspired by Monastiraki and Plaka): marble
  pavers, neoclassical and 1960s facades, shutters, balconies, bougainvillea,
  laundry, kiosk, cafe, bitter-orange trees, scooters, a Byzantine church in
  the square, Greek signage, the Acropolis with today's ruined Parthenon and
  restoration crane.
- The same street in 430 BCE: a painted Doric stoa, the Altar of the Twelve
  Gods, mudbrick houses, a potter's yard, herms, plane trees, market stalls,
  torches and braziers, the complete Parthenon and the Athena Promachos.
- Shared anchors present in both eras: the Rock, an old olive tree, a cat.
- Chronos Wheel with an explicit state machine
  (IDLE, PREPARING, PRELOADING, TRANSITIONING, VALIDATING_POSITION,
  RECOVERING, COMPLETING), a world-space noisy dissolve front with a glowing
  Fresnel edge, GPU particle ring, screen ripple, camera FOV punch and roll,
  sun / sky / fog shift, light and label hand-over, audio bus crossfade with a
  low-pass sweep, and collision recovery so the player is never left inside
  the new era's geometry.
- Procedural audio (no audio files): city and Agora beds, a bouzouki-like
  street musician who becomes a kithara player on the same corner, chisel
  taps, swifts, footsteps that change with the ground, shutter, wind-up and
  transition sounds.
- Story moment, Chapter I "The Boundary": Eleni's unfinished photograph
  No. 41, her chalk mark, rephotography with a live overlay and match score,
  and a finale where her print and yours develop into one image.
- Discovery: the Agora boundary stone, examined in both eras, logged in the
  journal with a confidence tag (DOCUMENTED / RECONSTRUCTED / HYPOTHETICAL /
  FICTIONAL).
- Photographs are saved as PNG to `user://photos/`
  (macOS: `~/Library/Application Support/Godot/app_userdata/AION - Athens Through Time/photos/`).

## Verified

`godot --path . -- --autotest` drives the whole loop and exits non-zero on
failure. Last run on this machine (Apple Silicon, Forward+, 1600x900):

```
PASS  starts in the present day
PASS  classical layer hidden while idle
PASS  Eleni's photograph rendered
PERF present-day street: 52.1 fps avg, 3079 draw calls, 4961 objects
PASS  era switched to 430 BCE
PASS  collision recovery triggered inside the altar wall
PASS  player is clear of classical geometry
PASS  present-day layer hidden after transition
PERF classical street: 50.1 fps avg, 1066 draw calls, 3018 objects
PASS  discovery recorded in the journal
PASS  viewfinder alignment over threshold
PASS  photograph saved
PASS  narrative moment reached
PASS  control returned after the chapter ending
PASS  wheel turns back to the present
AUTOTEST PASS: 13 passed, 0 failed
```

The frame rate is measured with vsync on; it is a smoke number, not a
profile. The present-day street is draw-call heavy (see Known limitations).

## Known limitations

- All geometry is procedural blockout built from primitives plus one
  procedural surface shader. It has a consistent look, but it is greybox-plus,
  not final environment art. People are faceless stylised figures.
- The present day issues ~3,000 draw calls; facade pieces should be merged per
  building or moved to MultiMesh before the district grows.
- Typography uses macOS system fonts (Iowan Old Style, Avenir Next) through
  SystemFont with fallbacks; other platforms will fall back to their serif /
  sans.
- Positions and scale are composed for the camera, not surveyed: the Rock is
  closer than in reality and the stoa, altar and boundary stone are placed on
  one street for the story. Every such case is labelled in the journal.
- Only two eras. The other four marks on the wheel are engraved but locked.
- No web build, website, save system, localisation or settings menu yet.

## Layout

```
project.godot              engine config, shader globals for the transition
scenes/main.tscn           single scene, everything else is built in code
scripts/main.gd            composition root, input map, post-process hook
scripts/world/district.gd  both eras of the street, toggles, ambient motion
scripts/chronos/           wheel state machine, sky/sun/fog per era
scripts/player/player.gd   first-person photographer
scripts/audio/             offline synthesis and the two soundscapes
scripts/ui/hud.gd          dial, viewfinder, subtitles, photo card, journal
scripts/story/story.gd     Chapter I, interactions, rephotography
scripts/autotest.gd        scripted playthrough
shaders/                   era surface, transition ripple, photo print
docs/                      architecture, history notes, decisions, roadmap
```
