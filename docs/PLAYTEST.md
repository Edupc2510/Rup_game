# Playtest and validation record

Validated with the supplied Godot 4.7.2 executable on the GL Compatibility renderer.

- Imported `assets/main_character.glb`; Godot reports one renderable mesh instance. The imported scene has no skeleton or animation player. The visible character and deployed shadow both use this model. The body uses subtle procedural idle and walk motion.
- Rendered the first room at 1280×720 and inspected the actual frame. The player, single unlit lantern, grate, far-side lever, and clear stone receivers are visible. `artifacts/awakening_preview.png` is the captured review frame.
- Interaction feedback uses procedurally generated one-shot tones. The chapter currently has no continuous ambient room-tone bed.
- Ran `tests/smoke_check.gd` successfully. It checks the fixed orthographic camera, aimed wall spotlights, the six ends of the three-wall mapping, GLB mesh loading, exactly one first-room lantern, the bounded 6×6 receiver, shadow bounds and recall, the grate's physical collision and upward opening, body passage, the LEFT-wall projection basis, room-two lantern rotation toward BACK, stepped crate platforms, the high shadow-only lever, and final-door unlocking.
- Launched the project in rendered and headless modes. No GDScript parse/runtime errors remain in the successful checks.

## Gameplay approximation

Projected shadow rectangles follow the legacy box-footprint rule and collide through the shadow controller's rectangle tests. The gameplay receiver is one bounded square in room one, matching the visible wall wash and outline. The aimed SpotLight cone is focused on that receiver but does not calculate arbitrary mesh silhouettes or ray-tested occlusion. The supplied GLB contains no authored animation; motion is procedural at the model root.
