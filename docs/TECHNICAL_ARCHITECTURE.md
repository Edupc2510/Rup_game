# SOMBRA technical architecture

## Engine and project baseline

- Engine: the workspace-supplied Godot 4.7.2 executable.
- Rendering: Forward+ or Compatibility chosen after the first headless import/runtime check; avoid dependencies on external packages.
- Main project: `project.godot`; playable entry: `scenes/main.tscn` with level management selecting the current room.
- Source asset: `assets/main_character.glb`, imported without editing the original file.

## Runtime systems

### Level and puzzle ownership

`LevelManager` owns current room, room reset, and transitions. Each room scene owns its static architecture, authored interactables, lights, shadow receivers, spawn, and puzzle state. `Door` and `Lever` expose explicit state/signals. The room wires a valid shadow activation to the door; body interactions are rejected by the grate and by mechanism permissions.

### Physical character

`PlayerController` is a `CharacterBody3D`, owns body movement, jump policy, collision, camera-relative normalized WASD, and nearby interaction selection. Its visual child instances the imported GLB. Animation availability is taken from the import; the source GLB metadata reports no skeleton or animations, so use subtle transform-level idle/walk motion only if visually appropriate. Collision remains independent of visual mesh bounds.

### Shadow entity and projection mapping

`ShadowController` has independent logical state `(u, feet_y, velocity_u, velocity_y, grounded)` and maps that state through `ShadowSurfaceSystem`. The coordinate mapping supports three connected wall surfaces in perimeter order, but each deployed shadow is constrained to the active lantern's single lit rectangle. In room one this is a visibly bounded 6×6 square on the far wall; the body-sized shadow must stay fully inside it, and switching the lantern off recalls the shadow. A boundary point belongs consistently to one side to avoid discontinuous visual rotation. The visible shadow reuses the imported character scene, rendered as a dark, low-roughness silhouette slightly offset from the receiver; gameplay does not depend on the material/decal.

The source mapping for `WALL_LIMIT=10` is:

| Surface | `u` range | world mapping |
| --- | ---: | --- |
| LEFT | 0–20 | `x=-10+offset`, `z=10-u` |
| BACK | 20–40 | `x=u-30`, `z=-10+offset` |
| RIGHT | 40–60 | `x=10-offset`, `z=u-50` |

`ShadowProjectionSystem` is data-first and independent from rendering. A lamp's receiver and footprint define a logical `IlluminationZone`. Eligible occluder/box bounds project to clipped `ShadowPlatform` rectangles, which own collision data and optional visual overlays. Changes to lamp transform/orientation, box transform, or receiver bounds mark affected projections dirty; ordinary physics frames consume cached data. The initial implementation uses the legacy rectangle approximation with occlusion validation, then synchronizes collision shapes only on dirty updates.

### Lighting and interactables

`LightSource` owns an aimed `SpotLight3D`, receiver orientation, finite gameplay zone, and on/off state. Its beam points at the selected wall rather than filling the floor; receiver washes and box platforms share the same local surface basis on BACK, LEFT, and RIGHT. Room one contains one switchable lantern and one bounded 6×6 logical/rendered receiver area. Body E toggles it; shadow E activates the lever only while the shadow is inside that square. The lever raises the physical grate. `MovableBox` uses physics collision and controlled pushing; it emits a projection-dirty signal after movement. Room two's two movable box projections form increasing-height shadow steps to a high lever; the shadow lever releases the locked final door.

### Camera and input

In body mode, the perspective camera orbits the room center at a low height and does not follow the character. Left/Right set exact quarter-turn targets and the camera eases between them. The receiver wall nearest the camera is hidden visually while retaining collision. In shadow mode, the camera moves to a frontal view of the active receiver; raycast-detected visual blockers are temporarily hidden, with their physics unchanged. Input actions are declared in InputMap (move, jump, switch, interact, restart, camera left/right), with Q duration tracked once in the controller/router to avoid duplicate input events.

### Audio and atmosphere

The workspace has no audio source assets. The first playable generates short one-shot tones for lantern, shadow, and lever feedback. A continuous room-tone bed is not wired yet; add a replaceable ambient stream at the room level when source audio is available. Visual dust and fog are room-level presentation nodes and do not affect gameplay validity.

## Proposed project layout

```text
assets/
  main_character.glb
scenes/
  main.tscn
  rooms/level_01.tscn
  rooms/level_02.tscn
  props/stone_floor_segment.tscn
  props/stone_floor_connector.tscn
  props/first_lantern.tscn
  props/moveable_lantern.tscn
  props/pushable_crate_small.tscn
  props/pushable_crate_tall.tscn
  props/shadow_lever_1.tscn
  props/shadow_lever_2.tscn
  props/impassable_iron_grate.tscn
  props/sealed_door_2.tscn
scripts/
  level_manager.gd
  player_controller.gd
  shadow_controller.gd
  shadow_surface_system.gd
  shadow_projection_system.gd
  light_source.gd
  movable_box.gd
  interactable.gd
  lever.gd
  door.gd
  camera_controller.gd
  audio_manager.gd
materials/
docs/
```

Implementation may consolidate small scripts when the resulting ownership remains clear. Scenes should be editable in the Godot editor and use typed GDScript where practical. Collision layers distinguish body/world, movable props, shadow platforms, and interaction detection.

## Performance and validation

- Avoid generating geometry every frame. Projection updates are event-driven or dirty-flagged and only rebuild affected light/receiver pairs.
- Use conservative simple collision shapes for movable props, grate, doors, and shadow rectangles.
- Verify with the supplied Godot executable in headless editor/import mode and run the game window for visual and input checks. Keep screenshots/logs only if useful; do not claim a check was performed unless it was executed.
- Room reset restores authored transforms and puzzle state; it must not restart the application.

## Authored level scene implementation

`scenes/main.tscn` now instances `scenes/rooms/level_01.tscn` and `level_02.tscn` directly under `Rooms`. Each level owns its floor and connector floor segments, partitioning the original continuous floor without gaps or overlaps. These saved scenes contain room meshes, collision bodies, dust emitters, details, receiver walls, grate, lanterns, crates, levers, and door. Reusable props are separate scenes under `scenes/props/`; the two crate sizes have separate resources to preserve their authored dimensions. Room transforms, meshes, collision shapes, and material resources are editable in the editor.

`scripts/main.gd` no longer constructs either room. On startup it binds to authored nodes and reads their metadata to register runtime groups and build small lamp/box reference dictionaries. It still owns body and shadow control, interaction permissions, camera, room transitions, dynamic illumination and projected shadow collision. Projected overlays and collision geometry are intentionally created at runtime because they change when lights and crates move. The wall coordinate and rectangle math remains isolated in `scripts/shadow_projection.gd`.

`docs/LEVEL_SCENE_MIGRATION.md` records the old construction path, the dependencies retained by the binder, and the authored/runtime boundary. `tests/smoke_check.gd` validates both the standalone scene resources and the complete two-room puzzle flow.
