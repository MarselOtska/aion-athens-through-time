# Decisions

1. **Procedural primitives plus one shader instead of imported art.** The
   machine had no assets and the directive forbids unlicensed reuse. Code
   geometry keeps the prototype licence-clean and lets both eras share exact
   coordinates. Cost: blockout fidelity and many draw calls.
2. **Per-pixel discard by world-space distance for the time transition.**
   Simple, works in Forward+ and Compatibility, makes shadows follow the
   geometry, and needs no duplicated render passes. Lights, labels and
   particles get the same rule on the CPU.
3. **Collision via layers and the player's mask, not by enabling bodies.**
   No physics bodies are created or freed during the transition, so the swap
   cannot hitch; the overlap test plus ring search handles trapping.
4. **First person.** The protagonist is a photographer; first person makes
   the rephotography mechanic exact and avoids an unfinished character model.
5. **Offline-synthesised audio.** No audio library to license, small repo,
   and both musicians can share one spatial position across eras.
6. **Eleni's photograph is rendered in-engine at load** from her exact
   viewpoint in 430 BCE, so the viewfinder overlay lines up perfectly with
   the world.
7. **Typed GDScript only.** Nothing has been profiled that would justify C#
   or GDExtension.
8. **No third-party add-ons.** Native CharacterBody3D, GPUParticles3D,
   SubViewport and AudioServer were sufficient.
