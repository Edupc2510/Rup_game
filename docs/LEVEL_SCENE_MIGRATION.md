# Level scene migration and dependency map

## Current construction and runtime ownership

Before the scene migration, `scenes/main.tscn` contained only the SOMBRA root with `scripts/main.gd`. During `_ready()`, that script created materials and the environment, then `_build_world()` created `Rooms`, a shared floor, and both room trees. `_build_room_one()` and `_build_room_two()` called geometry helpers that created mesh instances and collisions. The same helpers created the lamps, boxes, levers, grate, and door. The player, shadow visual, camera, UI, and projection root were created separately by the controller.

`scripts/shadow_projection.gd` is independent data logic. It maps LEFT/BACK/RIGHT receiver positions to the continuous perimeter coordinate and creates illumination and platform rectangles. `main.gd` consumes that data to update shadow movement, illumination validity, visual overlays, and collision. Projection meshes and collision therefore remain runtime-owned; they are not authored level architecture.

## Runtime dependency graph

```text
scenes/main.tscn
└── scripts/main.gd (level/session controller)
    ├── Level 01 scene ── authored room geometry, receiver walls, props and metadata
    ├── Level 02 scene ── authored room geometry, receiver walls, props and metadata
    ├── Player and shadow actors ── movement, collision and control switching
    ├── Camera and UI ── room-index and physical/shadow mode
    ├── ProjectedShadowPlatforms ── rebuilt on lamp/box/room changes
    └── scripts/shadow_projection.gd ── three-wall mapping and rectangle math
```

### Dependencies that must remain stable

- The controller's room index is 1 or 2. Room centers are at `z=0` and `z=-24`; receiver back planes are at `z=-10.25` and `z=-34.25`, with shadow-math baselines `-10` and `-34`.
- LEFT, BACK and RIGHT receiver geometry retains the existing positions and dimensions. Camera visibility groups (`room_wall_LEFT/BACK/RIGHT`) hide a receiver visually while leaving its collision in place. Room one's doorway divider visuals use `room1_divider`.
- Lamps expose root metadata `lamp`, `movable`, `facing`, and `lit`; their named children include `Ember`, `VisibleLightBeam`, `LanternLight`, `BeamOuter`, and `BeamCore`. The controller links these to runtime light, beam, glow, and projection state.
- Pushable boxes expose the `pushable` group and `box_size` metadata. Their root transforms are recorded at load as restart positions. The crate visual descendants stay in `shadow_fade_occluder` so shadow-camera visibility fading remains presentation-only.
- The first grate is the `ImpassableIronGrate` static body with child `GrateCollision`; its closed collision blocks the physical body while the shadow uses logical coordinates. Lifting disables only this shape and animates the authored grate node upward.
- The room two exit is in group `room2_door` and has `DoorCollision`. Its original transform is the locked state. The shadow lever controls the door animation and collision.
- Lever visuals retain `room_wall_BACK` and, in room one, `room1_divider` so camera visibility follows existing rules. Interaction remains controlled by the existing shadow-only position checks, not by proximity to a body-side visual.
- The controller still owns interaction permissions, physical pushing, body collision, shadow collision against generated projection rectangles, lamp aiming/toggling, door and grate animation, and the room transition. These remain code-driven behavior.

## Migration boundary

Room architecture, the exact floor footprint, and authored object transforms belong in `scenes/rooms/level_01.tscn` and `level_02.tscn`. The original continuous foundation is represented as touching 20-unit room floor segments and 4-unit connector segments, preserving its full extent while making each room self-contained. Reused authored props belong in `scenes/props/`. Their mesh, collision, transform, and material resources are serialized in scenes or external `.tres` resources so they can be selected and edited without running the game. Runtime code may discover these authored nodes and build lightweight references from their metadata; it must not recreate their geometry.

Illumination zones, projected shadow platforms, their visual overlays/collision, the player, camera, UI, and transient audio remain runtime-owned. They depend on authored lamp transforms, receiver coordinates, and box bounds. Only their results are generated dynamically.

Crate meshes use a dedicated render layer that remains included in camera and light visibility masks but is excluded from each relevant light's shadow-caster mask. This keeps crate lighting while preventing perspective shadow maps from competing with the generated 1:1 gameplay projection.

## Validation gates

1. Open each level scene in Godot without running it; verify visible selectable room nodes and editable transforms/materials.
2. Instantiate Level 01 in the main scene and verify exactly one lantern, one grate, the original receiver dimensions, and no duplicate generated architecture. Run the existing first room interaction tests.
3. Repeat for Level 02, including movable crates, lamp orientation, generated shadow platforms, shadow-only high lever, and locked exit.
4. Complete the transition and exit from the main scene, then test restarting each room so authored initial transforms restore correctly.
