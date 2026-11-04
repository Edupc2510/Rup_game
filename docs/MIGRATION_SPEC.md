# SOMBRA migration specification

## Reference inspected

The requested `references/legacy_prototype.html` is not present in this workspace. The supplied reference is `references/demo_luz_actualizado.html` (34,316 bytes); its complete source was read before implementation. The HTML is preserved unchanged. It is a Three.js prototype, despite loading `modelo.glb`; it is not the requested production project. The workspace initially contained no `project.godot`, Godot scenes, or scripts. Godot 4.7.2 is supplied in `Godot/`.

## What the prototype actually implements

- A square room with physical bounds `WALL_LIMIT = 10`, floor at `y = 0`, and three receiving walls: LEFT at `x = -10`, BACK at `z = -10`, and RIGHT at `x = 10`. The fourth wall is deliberately omitted from the shadow route.
- A continuous perimeter coordinate `u` with 20 units per wall. LEFT maps `z=10..-10` to `u=0..20`; BACK maps `x=-10..10` to `u=20..40`; RIGHT maps `z=-10..10` to `u=40..60`. `getWallU()` and `uToXZ()` are inverse piecewise mappings, with small wall offsets to avoid z-fighting. Adjacent wall boundaries connect continuously.
- Lamps have a `facing` string in `BACK`, `RIGHT`, `LEFT`. E cycles through that order when the physical player is within 2.5 units. For each lamp, `calculateShadowPlatforms()` maps its horizontal position to `u`, creates a rectangular illumination zone of width 12 and height 12 centered at `y=6`, and places a translucent visual plane on the selected wall. The PointLight is separate from this logical zone.
- Each box contributes a platform rectangle on the lamp-facing wall when its horizontal `u` interval and vertical bounds intersect the lamp zone. The platform interval comes from the box footprint; its vertical span is the box's world-space vertical extent. These logical rectangles are also drawn as black planes. The implementation recreates all projected planes and all logical arrays every animation frame.
- `isPositionIlluminated(u,y)` is only a rectangle containment check against those zones. It does not ray-test occlusion, account for light falloff, or test the physical character as an occluder. Lamp rotation changes the receiving wall, not the lamp transform or actual point-light direction.
- Q press/release deploys or changes control to an already deployed shadow. Deployment chooses the nearest of the three walls to the body, then checks whether the body's approximate head height (`body y + 0.75`) lies in a logical light zone. A successful deployment stores `u`, sets the shadow feet to `py - height/2`, and starts independent shadow control. A short Q press while controlling the shadow returns control to the body but leaves the deployed shadow in place. Holding Q for 400 ms recalls it, including when controlling the body. A deployed shadow that leaves all illumination zones is immediately recalled.
- Shadow physics uses `u` horizontal movement (`A/D`, speed 4), jump impulse 10, gravity 25, width 0.8, height 1.5. It resolves horizontal and vertical overlaps against the platform rectangles, constrains the player to its current light zone when crossing to another zone is impossible, and clamps feet to the floor. W/S do not move the shadow. While shadow-controlled, camera orientation follows the current wall.
- The body uses normalized camera-relative WASD movement at speed 4.5; movement into a lamp/box reduces speed to 1.5 and collision resolution pushes movable objects axis-by-axis, with room bounds at +/-10. There is no gravity, jump, or general collision engine. No grate collision exists.
- The camera rotates by 90-degree targets on left/right arrows, eases toward the angle, and orbits a fixed room center at radius 18. It follows the shadow height in shadow mode.
- The HTML's cylinder named `pressurePlate` is activated by the *physical player or any box* within a distance threshold. It is not shadow-interactable. `isPlateActive` opens/hides the exit blocker and colors the plate. This is a prototype shortcut, and contradicts the requested grate-and-shadow-lever progression; it must not be carried into the first-room puzzle. The exit wall geometry is visual-only and there is no complete physical door passage.
- The fallback plush is procedural primitives. `modelo.glb` is requested by a relative URL and is not the supplied asset name/path. The supplied `assets/main_character.glb` is GLB v2, 63,034,204 bytes, with one scene, one node, one mesh, one material, no animation, and no skin/skeleton according to its container JSON. Godot import/render inspection remains part of validation.

## Migration decisions

1. Keep the continuous three-wall perimeter coordinate as the shadow's primary horizontal coordinate. Convert to world position using a reusable receiving-surface definition. Add physical collision to the receiving walls and keep the fourth wall outside the initial shadow route.
2. Separate rendering from gameplay: lights and soft visual projection are presentation; illumination zones are logical deployment/validity regions; projected box silhouettes are collision platforms. Model platform bounds as data and update only when relevant lamp/box state changes.
3. Preserve the source's box-footprint projection rule as the baseline: the box's interval along the receiver and vertical extent become a platform rectangle. The Godot chapter clips each rectangle to its finite logical light zone, stores it as collision data for the shadow controller, and draws a separate wall overlay. The first playable does not ray-test the lamp-to-wall segment; it retains the prototype's rectangular logical-light approximation so the mechanic stays predictable. A ray-based light/shadow model can replace this projection helper without changing shadow locomotion.
4. Preserve short-Q semantics (deploy/toggle control; return control while leaving the shadow) and the 400 ms hold recall. Add input edge handling and feedback. Keep shadow A/D and Space as legacy shadow traversal, with normalized camera-relative WASD for the physical body.
5. Use collision-aware CharacterBody3D movement for the body and a dedicated kinematic shadow controller on mapped wall coordinates. Keep interaction permissions explicit: physical body activates the first-room lantern; shadow activates the far-side lever; physical body cannot interact through the grate.
6. Make the first room's grate a real StaticBody3D barrier. Place a receiving surface and valid light zone across it; only the shadow traverses that route. The lever opens the door. The original HTML has no such puzzle, so this is an intentional level-design addition rather than a claimed legacy behavior.
7. Room two extends the migrated relationship with movable boxes and orientable lights. Box/light changes dirty the projection data and rebuild only affected platform colliders.

## Known source limitations and risk

The prototype's logical light is a broad axis-aligned rectangle, not illumination computed from the PointLight. Box projection ignores light-to-box shadow geometry and does not distinguish occluders behind the light. Platforms from multiple lamps may overlap. The shadow can stick to an existing illuminated position when switched from the body, independent of body location. All collision is custom and all generated visuals are rebuilt per frame. There is no real grate, usable lever, working door traversal, restart-per-room flow, animation, or audio. The migration keeps the characteristic mapping, controls, deployment/recall behavior, and rectangle-platform idea while replacing the unstable per-frame rebuild and adding the missing chapter puzzle.

## Validation gates

- Import the provided GLB in Godot 4.7.2 and record its rendered bounds/orientation/materials; do not substitute a primitive as the final player visual.
- Verify piecewise mapping at all three wall spans and both joins.
- Verify deployment requires a lit receiving position and recall occurs after the valid region is lost.
- Verify platform data/collision responds to box and lamp changes, without per-frame recreation.
- Verify body collision against the grate, shadow traversal past it, shadow-only lever permission, and body passage only after the door opens.
- Execute the project in Godot and record runtime/editor errors and actual playable checks in the project handoff.
