# Roadmap

Status against the directive's production phases.

| Phase | Status |
| --- | --- |
| 01 Foundation | Partly: environment inspected, Godot installed, structure, tokens. No moodboard, no reference research yet. |
| 02 Greybox | Done for one street: controller, camera, layout, collision, two eras, alignment. |
| 03 Signature interaction | Done: wheel, shaders, audio crossfade, recovery, camera choreography. |
| 04 Environment art | First pass: scanned surfaces, trees, rocks, props and museum pieces, rigged people, real terrain and skies, field recordings. Building geometry is still simple. |
| 05 Gameplay | First slice: one discovery, photography, journal, one narrative moment (about 5 minutes, not the 10-15 minute chapter). |
| 06 Web experience | Not started. |
| 07 Polish | Not started (reduce-motion toggle only). |
| 08 Launch | Not started. |

## Next, in priority order

1. Merge present-day facade pieces per building to cut draw calls below ~1,000.
2. Replace the code-built facades with a modular Blender kit (facade, window, balcony,
   column, cornice) on the same coordinates; keep the era shader.
3. Extend Chapter I to 10-15 minutes: Eleni's studio interior, two more
   photographs, one conversation per era.
4. Verify every row of `HISTORICAL_RESEARCH.md` against primary sources and lay
   out the street from licensed map data.
5. Settings (sensitivity, subtitles size, volume), save of photos and journal.
6. Compatibility-renderer web export as the base of the browser experience.

Directive documents not yet written: PRODUCT, GAME_DESIGN, ART_DIRECTION,
DESIGN_SYSTEM, MOTION_SYSTEM, SHADER_LIBRARY, ASSET_PIPELINE, PERFORMANCE,
TESTING, COMMERCIAL_STRATEGY, LAUNCH_PLAN, CHANGELOG, AGENTS,
HISTORICAL_SOURCES, LICENSE_REPORT, PERFORMANCE_BUDGET, creative direction.
Asset records are `ASSET_MANIFEST.json`, `ASSET_CATALOG.csv`, `ATTRIBUTIONS.md`
and `MISSING_ASSETS.md` in the project root.
