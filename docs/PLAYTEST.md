# Playtest and validation record

Validated with the supplied Godot 4.7.2 executable on the GL Compatibility renderer.

- Imported `assets/main_character.glb`; Godot reports one renderable mesh instance. The imported scene has no skeleton or animation player. The visible character and deployed shadow both use this model. The body uses subtle procedural idle and walk motion.
- Rendered the first room at 1280×720 and inspected the actual frame. The player, single lantern, grate, far-side lever, stone chamber, and practical light pools are visible. `artifacts/awakening_preview.png` is the captured review frame.
- Interaction feedback uses procedurally generated one-shot tones. The chapter currently has no continuous ambient room-tone bed.
- Ran `tests/smoke_check.gd` successfully. It checks the six ends of the three-wall coordinate mapping, GLB mesh loading, exactly one first-room lantern, the bounded 6×6 square receiver, shadow movement constrained to that square, shadow recall when its lamp is switched off, the grate's physical collision and upward opening after shadow-only lever use, body passage after the grate lifts, and the second room's single lamp, crate projection, shadow mechanism, and exit.
- Launched the project in rendered and headless modes. No GDScript parse/runtime errors remain in the successful checks.

## Gameplay approximation

Projected shadow rectangles follow the legacy box-footprint rule and collide through the shadow controller's rectangle tests. The gameplay receiver is one bounded 6×6 square in room one, matching the visible wall wash and illuminated outline; it is independent of the lantern's broad physical falloff. The first playable does not calculate arbitrary mesh silhouettes or ray-tested light occlusion. The supplied GLB contains no authored animation; motion is procedural at the model root.
