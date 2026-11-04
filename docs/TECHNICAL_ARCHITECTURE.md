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

The camera is orthographic and fixed for each room, with a full-room framing and no collision ray. It only changes its static view when the player enters or restarts the other room. The body moves in fixed world-horizontal axes, and the shadow still moves along surface `u`; the camera-facing wall is omitted so all receiver surfaces remain visible. Input actions are declared in InputMap (move, jump, switch, interact, restart), with Q duration tracked once in the controller/router to avoid duplicate input events.

### Audio and atmosphere

The workspace has no audio source assets. The first playable generates short one-shot tones for lantern, shadow, and lever feedback. A continuous room-tone bed is not wired yet; add a replaceable ambient stream at the room level when source audio is available. Visual dust and fog are room-level presentation nodes and do not affect gameplay validity.

## Proposed project layout

```text
assets/
  main_character.glb
scenes/
  main.tscn
  player/player.tscn
  shadow/shadow_actor.tscn
  rooms/room_one.tscn
  rooms/room_two.tscn
  interactables/light_source.tscn
  interactables/movable_box.tscn
  interactables/lever.tscn
  interactables/door.tscn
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

## First playable implementation note

The current chapter keeps the authored world assembly, player/body movement, shadow locomotion, puzzle interactions, camera, and procedural audio in `scripts/main.gd` to keep this first playable easy to run. Continuous-wall coordinate conversion and projection rectangle generation are isolated in `scripts/shadow_projection.gd`. The levels and props are assembled as named Godot runtime nodes rather than separate editor-authored scene files. This is a deliberate first-stage consolidation; the systems above remain the intended extraction boundaries as content grows.
