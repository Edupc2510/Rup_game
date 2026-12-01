@tool
class_name SombraSequenceDoor
extends Node3D
## Entrance to another sequence (an installation, the central core). The body presses E within
## `radius` to go through. It can require star fragments and closes for good once the fragment
## it guards was collected. `auto_enter` turns it into a trigger (falling into a hole, a tunnel).

## Sequence id from GameState.SEQUENCES ("installation_1", "boss"...).
@export var target_sequence := ""
## Hub spawn id used when the player comes back from that sequence.
@export var return_spawn_id := ""
## Entry point inside the target sequence (its Marker3D "Entry_<id>"); empty = its normal start.
@export var entry_point := ""
@export var radius := 2.4
@export var auto_enter := false
## Fragments needed (2 = the complete star).
@export_range(0, 2) var required_fragments := 0
## Fragment id obtained inside; once collected the door stays shut.
@export var guarded_fragment := ""
@export var prompt_text := "E   Entrar"
@export_multiline var locked_message := "Una cerradura en forma de estrella. Falta algo que encaje en ella."
@export_multiline var done_message := "Ya no queda nada ahí dentro."
## Optional nodes (lights, glows) shown only while the door can be used.
@export var available_visuals: Array[NodePath] = []

func _ready() -> void:
	if Engine.is_editor_hint(): return
	add_to_group("sombra_sequence_door")
	refresh_visuals()

func is_in_reach(point: Vector3) -> bool:
	return Vector2(point.x - global_position.x, point.z - global_position.z).length() < radius and absf(point.y - global_position.y) < 3.0

func is_done() -> bool:
	var game := get_node_or_null("/root/GameState")
	return game != null and guarded_fragment != "" and game.has_fragment(guarded_fragment)

func is_unlocked() -> bool:
	var game := get_node_or_null("/root/GameState")
	var count: int = game.fragment_count() if game else 0
	return count >= required_fragments

func refresh_visuals() -> void:
	var usable := is_unlocked() and not is_done()
	for path in available_visuals:
		var node := get_node_or_null(path)
		if node: node.visible = usable

## Returns the message to show, or "" when the transition started.
func try_enter() -> String:
	if is_done(): return done_message
	if not is_unlocked(): return locked_message
	var game := get_node_or_null("/root/GameState")
	if game == null: return ""
	if return_spawn_id != "": game.hub_spawn = return_spawn_id
	game.entry_point = entry_point
	game.go_to(target_sequence)
	return ""
