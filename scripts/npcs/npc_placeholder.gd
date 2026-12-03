@tool
class_name SombraNPCPlaceholder
extends Node3D
## Placeholder for one of the six NPCs (final iteration). Only a recognisable silhouette for now: it
## will be replaced by the final illustration or model. No dialogue or interaction yet (their
## texts are in docs/Guion_textos_y_dialogos.docx).
## To replace it: open the NPC's own scene (scenes/npcs/npc_0X_*.tscn), delete the "Placeholder"
## node and drop the final model in its place; every level keeps its position and orientation.

## Who it is (shown above it in the editor only, unless show_name_in_game).
@export var npc_name := "NPC":
	set(value):
		npc_name = value
		_refresh()
## Tint of the cloak (each NPC its own).
@export var cloak_color := Color(0.32, 0.3, 0.36):
	set(value):
		cloak_color = value
		_refresh()
## Sitting NPCs are lower (the one waiting on the rails).
@export var sitting := false:
	set(value):
		sitting = value
		_refresh()
@export var show_name_in_game := false

func _ready() -> void:
	_refresh()

func _refresh() -> void:
	if not is_inside_tree(): return
	var label := get_node_or_null("Name") as Label3D
	if label:
		label.text = npc_name
		label.visible = Engine.is_editor_hint() or show_name_in_game
	var cloak := get_node_or_null("Placeholder/Cloak") as MeshInstance3D
	if cloak and cloak.material_override is StandardMaterial3D:
		var m := (cloak.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
		m.albedo_color = cloak_color
		cloak.material_override = m
	var body := get_node_or_null("Placeholder") as Node3D
	if body: body.scale = Vector3(1.0, 0.62 if sitting else 1.0, 1.0)
