# SOMBRA

## Juego completo

La escena principal es `scenes/sequences/title.tscn`. El orden de juego es:

1. Tutorial de sombra (fábrica exterior y persecución), en 2D: `scenes/sequences/s1_shadow_tutorial.tscn`. La versión 3D anterior está archivada en `archive/shadow_tutorial_3d/`.
2. Tutorial del cuerpo (cueva iluminada, calderas y sigilo).
3. Mundo subterráneo (el cráter).
4. Dos instalaciones con un fragmento de estrella cada una. La primera es la demo original.
5. El Núcleo de Extracción (jefe final).
6. El portal y el final.

Todo está explicado para el equipo en `docs/LEVEL_EDITOR_GUIDE.md` (sección *Juego completo*).

**Controles:**
- **WASD**: caminar o empujar.
- **E**: interactuar o esconderse.
- **Q**: soltar la sombra o volver al cuerpo. Mantenida, recoge la sombra.
- **A/D y Espacio**: mover y saltar con la sombra.
- **← →**: girar la cámara.
- **R**: reiniciar la sala.

**Desarrollo** (solo en builds de depuración):
- **F1**: menú para empezar cualquier secuencia.
- **F5**: reiniciar la secuencia.
- `-- --seq=hub` desde la línea de comandos.

Pruebas completas:
`& .\Godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/sequences_check.gd`

La demo original de 4 salas sigue disponible en `scenes/main.tscn`; los tests antiguos la usan.

---

SOMBRA is a Godot 4.7.2 atmospheric puzzle adventure prototype. Open this folder in Godot or run `scenes/main.tscn` as the project main scene. The two authored, editor-ready rooms are `scenes/rooms/level_01.tscn` and `scenes/rooms/level_02.tscn`; reusable objects (lanterns, crates, gates, levers, floors and walls) live in `scenes/library/`, grouped by category. See `docs/LEVEL_EDITOR_GUIDE.md` to build levels in the editor and `scenes/test/library_test_room.tscn` to try every object. The project renders with Forward+; `docs/VISUAL_DIRECTION.md` describes the art direction, lighting rules and PBR materials (CC0 textures and models from Poly Haven, credited in `assets/third_party/polyhaven/CREDITS.md`).

## Controls

- **WASD**: move the body; push crates (and the second-room lantern) by walking into them.
- **E**: switch the first lantern, rotate the second, or use a nearby shadow lever.
- **Q tap**: release the shadow or switch control back to the body.
- **Hold Q for 0.4 seconds**: recall the deployed shadow.
- **A/D while controlling the shadow**: move within the lit square on its receiving wall. The shadow cannot travel across unlit walls.
- **Space**: jump as the shadow.
- **Left/Right arrows**: orbit the camera around the room in smooth 90° turns.
- **R**: reset the current room's puzzle.

In body mode, the camera orbits the room center without following the character. Each quarter turn smoothly rotates it by exactly 90 degrees, and the nearest receiver wall disappears from view. In shadow mode, the camera faces the active receiver directly and hides visual blockers along the view while keeping their collisions active. Prompts appear only near relevant interactions. The first room has one lantern, which starts unlit. Turn it on to project a clearly bounded 6x6 square onto the far wall, release the shadow, and reach the lever from within that square. The lever raises the grate so the body can pass. In the second chamber, turn the focused lantern toward the back wall, push the small crate beside the tall one, and use their stepped projections to reach the high shadow lever that unlocks the last door. Crates are pushed along the face you walk into; the second lantern can also be pushed to move its light square. A released shadow keeps falling under gravity while you control the body.

## Project files

- `references/demo_luz_actualizado.html`: untouched legacy gameplay reference supplied with the workspace.
- `docs/MIGRATION_SPEC.md`: source behavior analysis and migration decisions.
- `docs/TECHNICAL_ARCHITECTURE.md`: runtime responsibilities and project structure.
- `scripts/main.gd`: playable chapter assembly and actor, interaction, camera, audio, and room flow.
- `scripts/shadow_projection.gd`: three-wall mapping, illumination-zone tests, and box-platform projection data.
- `scripts/library/`: `SombraRoom`, `SombraLantern`, `SombraMovableBox`, `SombraGate` and `SombraLever`, the scripts behind the library objects.
- `tests/library_check.gd`: standalone checks of every library object plus a full play-through of the test room.
- `tests/smoke_check.gd`: Godot headless gameplay and asset checks.
- `assets/main_character.glb`: imported body and shadow silhouette source; original asset is preserved.

Interaction feedback uses procedural one-shot sounds. Continuous room ambience remains a presentation follow-up.

Run the smoke checks from PowerShell with the supplied executable:

```powershell
& .\Godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/smoke_check.gd
```
