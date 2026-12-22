# AION - Athens Through Time

Created by **[Marsel Otska](https://github.com/MarselOtska)**

[Repository](https://github.com/MarselOtska/aion-athens-through-time) |
[Screenshots](docs/screenshots) |
[Asset credits](ATTRIBUTIONS.md) |
[Roadmap](docs/ROADMAP.md)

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
- Sixteen rigged people, eight per era, with motion-captured clips. The
  people of 430 BCE wear original garments made for this project.
- Real relief around Athens from open elevation data, photographed skies,
  scanned stone, plaster and tile, trees, and museum scans (an Attic
  amphora, a Corinthian helmet, Athena Giustiniani).
- Field recordings: an Athens market, swifts, cicadas, doves, distant bells,
  a stonemason, a lyre, footsteps on stone and earth. Only the bouzouki, the
  wheel and the shutter are synthesised.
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
PERF present-day street: 81.1 fps avg, 2537 draw calls, 4986 objects
PASS  era switched to 430 BCE
PASS  collision recovery triggered inside the altar wall
PASS  player is clear of classical geometry
PASS  present-day layer hidden after transition
PERF classical street: 76.6 fps avg, 936 draw calls, 3501 objects
PASS  discovery recorded in the journal
PASS  viewfinder alignment over threshold
PASS  photograph saved
PASS  narrative moment reached
PASS  control returned after the chapter ending
PASS  wheel turns back to the present
AUTOTEST PASS: 13 passed, 0 failed
```

The frame rate is measured with vsync off at one viewpoint per era on an
Apple M4; it is a smoke number, not a profile.

## Known limitations

- Buildings are simple shapes with scanned surfaces, not modelled
  architecture. The Parthenon is a simplified model. The scooters and
  the instruments are simple geometry, and the cat is a tinted statue scan
  that does not move.
- Garments are rigid at the hem and hands do not finger the strings.
- The helmet and amphora are real objects but older than 430 BCE (c. 625-550
  and 515-510 BCE).
- The present day issues about 2,500 draw calls; facade pieces should be
  merged per building before the district grows.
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
scripts/audio/             the two soundscapes and the synthesised sounds
scripts/ui/hud.gd          dial, viewfinder, subtitles, photo card, journal
scripts/story/story.gd     Chapter I, interactions, rephotography
scripts/autotest.gd        scripted playthrough
shaders/                   era surface, transition ripple, photo print
assets/                    models, people, surfaces, skies, sounds, terrain
tools/                     how each asset was converted from its source
docs/                      architecture, history notes, decisions, roadmap
```

## Credits

Creator: [Marsel Otska](https://github.com/MarselOtska).

The world is built with third-party work from these public sources:

- [Poly Haven](https://polyhaven.com): models, surfaces and skies (CC0)
- [Microsoft Rocketbox](https://github.com/microsoft/Microsoft-Rocketbox): characters and motion clips (MIT)
- [Cleveland Museum of Art](https://www.clevelandart.org) and [SMK Open](https://open.smk.dk): scans of ancient objects (CC0)
- [Tilezen terrain tiles](https://github.com/tilezen/joerd): elevation around Athens (open data, attribution required)
- [Freesound](https://freesound.org): field recordings (CC0)

Every third-party asset, its creator and its licence are in `ATTRIBUTIONS.md`
and `ASSET_MANIFEST.json`. What could not be obtained is in
`MISSING_ASSETS.md`.
