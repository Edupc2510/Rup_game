# Playtest and validation record

Validated with the supplied Godot 4.7.2 executable on the GL Compatibility renderer.

- Imported `assets/main_character.glb`; Godot reports one renderable mesh instance. The imported scene has no skeleton or animation player. The visible character and deployed shadow both use this model. The body uses subtle procedural idle and walk motion.
- Rendered the first room at 1280×720 and inspected the actual frame. The player, lanterns, grate, far-side lever, stone chamber, and practical light pools are visible. `artifacts/awakening_preview.png` is the captured review frame.
- Interaction feedback uses procedurally generated one-shot tones. The chapter currently has no continuous ambient room-tone bed.
- Ran `tests/smoke_check.gd` successfully. It checks the six ends of the three-wall mapping, GLB mesh loading, grate collision, shadow deployment near the lit lantern, controlled shadow traversal from the LEFT wall around to the BACK wall, shadow-only mechanism use, recall after leaving light, physical passage through the first opened door, room-two deployment, crate projection changes after pushing/rotating a lantern, the second shadow mechanism, and physical exit through the second opened door.
- Launched the project in rendered and headless modes. No GDScript parse/runtime errors remain in the successful checks.

## Gameplay approximation

Projected shadow rectangles follow the legacy box-footprint rule and collide through the shadow controller's rectangle tests. Their logical illumination areas are independent of rendered OmniLight illumination. The first playable does not calculate arbitrary mesh silhouettes or ray-tested light occlusion. The supplied GLB contains no authored animation; motion is procedural at the model root.
