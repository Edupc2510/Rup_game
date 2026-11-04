# SOMBRA

SOMBRA is a Godot 4.7.2 atmospheric puzzle adventure prototype. Open this folder in Godot or run `scenes/main.tscn` as the project main scene.

## Controls

- **WASD**: move the body; push crates by walking into them.
- **E**: light or turn a nearby lantern; use a nearby shadow lever while controlling the shadow.
- **Q tap**: release the shadow or switch control back to the body.
- **Hold Q for 0.4 seconds**: recall the deployed shadow.
- **A/D while controlling the shadow**: move around the three connected receiving walls.
- **Space**: jump as the shadow.
- **Left/Right arrows**: rotate the camera in quarter turns.
- **R**: reset the current room's puzzle.

Prompts appear only near relevant interactions. The first lantern starts unlit. Light it, release the shadow, reach the far wall lever, then walk the body through the opened doorway. In the second chamber, turn the lantern and push a crate to alter the traversable shadow projection before reaching the second mechanism.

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
