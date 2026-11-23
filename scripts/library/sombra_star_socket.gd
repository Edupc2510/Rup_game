@tool
class_name SombraStarSocket
extends Node3D
## Star-shaped lock. The body presses E within `radius` while carrying the complete star (both
## fragments): the star appears in the socket ("Star" child is shown) and `star_placed` fires.
## Generic interactable: any game controller calls can_interact / interact / prompt_text.

signal star_placed

@export var radius := 2.2
@export var prompt_text := "E   Colocar la estrella"
@export_multiline var missing_message := "Una cerradura con forma de estrella. Hace falta la estrella entera."
## Optional: must be open first (e.g. a shutter a lever raises). Empty = always reachable.
@export var requires_open: NodePath

var placed := false

func _ready() -> void:
	if Engine.is_editor_hint(): return
	add_to_group("sombra_interactable")
	var star := get_node_or_null("Star") as Node3D
	if star: star.visible = false

func can_interact(point: Vector3) -> bool:
	if placed: return false
	var gate := get_node_or_null(requires_open)
	if gate and "is_open" in gate and not gate.is_open: return false
	return Vector2(point.x - global_position.x, point.z - global_position.z).length() < radius

## Returns a message for the player ("" when nothing to say).
func interact() -> String:
	var game := get_node_or_null("/root/GameState")
	if game and not game.has_star(): return missing_message
	placed = true
	var star := get_node_or_null("Star") as Node3D
	if star:
		star.visible = true
		star.scale = Vector3.ONE * 0.1
		create_tween().tween_property(star, "scale", Vector3.ONE, 0.8).set_trans(Tween.TRANS_BACK)
	star_placed.emit()
	return ""

func reset_state() -> void:
	placed = false
	var star := get_node_or_null("Star") as Node3D
	if star: star.visible = false
