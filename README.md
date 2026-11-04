# SOMBRA

SOMBRA is a Godot 4.7.2 atmospheric puzzle adventure prototype. Open this folder in Godot or run `scenes/main.tscn` as the project main scene.

## Controls

- **WASD**: move the body; push crates by walking into them.
- **E**: switch the first lantern, rotate the second, or use a nearby shadow lever.
- **Q tap**: release the shadow or switch control back to the body.
- **Hold Q for 0.4 seconds**: recall the deployed shadow.
- **A/D while controlling the shadow**: move within the lit square on its receiving wall. The shadow cannot travel across unlit walls.
- **Space**: jump as the shadow.
- **R**: reset the current room's puzzle.

The camera stays fixed in a wide room view and changes position only when entering or restarting a room. Prompts appear only near relevant interactions. The first room has one lantern, which starts unlit. Turn it on to project a clearly bounded 6×6 square onto the far wall, release the shadow, and reach the lever from within that square. The lever raises the grate so the body can pass. In the second chamber, turn the focused lantern toward the back wall, push the crates, and use their stepped projections to reach the high shadow lever that unlocks the last door.

## Project files

- `references/demo_luz_actualizado.html`: untouched legacy gameplay reference supplied with the workspace.
- `docs/MIGRATION_SPEC.md`: source behavior analysis and migration decisions.
- `docs/TECHNICAL_ARCHITECTURE.md`: runtime responsibilities and project structure.
- `scripts/main.gd`: playable chapter assembly and actor, interaction, camera, audio, and room flow.
- `scripts/shadow_projection.gd`: three-wall mapping, illumination-zone tests, and box-platform projection data.
- `tests/smoke_check.gd`: Godot headless gameplay and asset checks.
- `assets/main_character.glb`: imported body and shadow silhouette source; original asset is preserved.

Interaction feedback uses procedural one-shot sounds. Continuous room ambience remains a presentation follow-up.

Run the smoke checks from PowerShell with the supplied executable:

```powershell
& .\Godot\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/smoke_check.gd
```
