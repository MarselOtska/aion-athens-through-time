# Architecture

One scene (`scenes/main.tscn`) with a composition root (`scripts/main.gd`).
Systems are plain nodes created in code and wired with signals; there are no
autoload singletons.

```mermaid
flowchart LR
  Main --> District
  Main --> EraEnvironment
  Main --> Player
  Main --> Soundscape
  Main --> Hud
  Main --> ChronosWheel
  Main --> Story
  ChronosWheel -- shader globals --> RenderingServer
  ChronosWheel -- apply(t) --> EraEnvironment
  ChronosWheel -- set_mix / set_muffle --> Soundscape
  ChronosWheel -- apply_toggles --> District
  ChronosWheel -- era_changed --> Story
  Story --> Hud
  Player -- footstep --> Soundscape
```

## How two eras share one place

- Every mesh uses `shaders/era_surface.gdshader` with an `era` uniform
  (0 present, 1 classical, 0.5 shared).
- Four global shader uniforms (`aion_origin`, `aion_radius`, `aion_from`,
  `aion_to`, declared in `project.godot`) describe the transition: inside a
  noisy sphere around the origin the target era shows, outside the source era.
  Fragments of the wrong era are discarded, including in the shadow pass, so
  shadows change with the geometry.
- Lights, Label3D signs and particles cannot discard pixels. `District`
  keeps them in a toggle list and flips each one when the front passes its
  position (`apply_toggles`).
- Collision: layer 1 shared, 2 present, 3 classical, 4 player. Both layers'
  bodies always exist; the player's mask selects the era.

## Chronos Wheel state machine

```mermaid
stateDiagram-v2
  [*] --> IDLE
  IDLE --> PREPARING: hold T for 0.7 s
  PREPARING --> PRELOADING: wind-up, ripple and FOV punch (0.45 s)
  PRELOADING --> TRANSITIONING: target layer shown 2 frames early
  TRANSITIONING --> VALIDATING_POSITION: front reaches 380 m (3.8 s)
  VALIDATING_POSITION --> RECOVERING: capsule overlaps target era
  VALIDATING_POSITION --> COMPLETING: clear
  RECOVERING --> COMPLETING: moved to nearest free spot or safe anchor
  COMPLETING --> IDLE: old layer hidden, effects eased out
```

Recovery searches rings of candidates around the player (0.45 m steps, 20
angles each), snaps each to the era's ground with a ray, rejects ledges over
0.7 m and anything outside the district bounds, and tests a capsule overlap.
If nothing is free it falls back to the nearest authored safe anchor.

## Player progression (Chapter I)

```mermaid
flowchart TD
  Intro[Intro: Eleni's 41 photographs] --> Explore[Present-day street]
  Explore --> Chalk[Find the chalk mark]
  Chalk --> PhotoNow[Rephotograph in the present: columns missing]
  Explore --> Wheel[Turn the wheel]
  PhotoNow --> Wheel
  Wheel --> Classical[430 BCE]
  Classical --> Stone[Boundary stone, both eras]
  Classical --> Match[Rephotograph at Eleni's mark]
  Match --> Finale[Prints develop into one image]
  Stone -. adds a line .-> Finale
  Finale --> Free[Free roam, wheel both ways]
```

## Audio

All sounds are synthesised once at load (`scripts/audio/synth.gd`) into
`AudioStreamWAV` buffers at 22.05 kHz: Karplus-Strong plucked strings for the
two musicians, filtered noise beds, modal bell partials. Buses: `Modern`,
`Classical` (each with a low-pass used during the transition) and `SFX`.
