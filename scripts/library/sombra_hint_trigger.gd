@tool
class_name SombraHintTrigger
extends Node3D
## Hand-drawn tutorial note. Place it in a level where a mechanic is introduced: when the player
## (the body, or the shadow while it is controlled) comes within `radius`, a paper card with
## `drawing` and `caption` fades in; it fades out once the player performs `learned_action` (the
## mechanic was used), walks away, or after `max_time`. Leaving the radius re-arms it, so the
## note shows again every time the player comes back.
## Hints stay hidden during chases.
##
## To use your own drawings: replace the PNG in assets/hints/ (same file name), or drag another
## texture onto `drawing`. The card layout itself is scenes/ui/hint_card.tscn.

const CARD_SCENE := "res://scenes/ui/hint_card.tscn"

## Position of the active player, written every frame by the game controllers.
static var focus_position := Vector3(INF, INF, INF)

## Unique id: once learned, every trigger with this id stays silent.
@export var hint_id := ""
@export var drawing: Texture2D
@export_multiline var caption := "Presiona E para activar"
@export var radius := 3.5:
	set(value):
		radius = value
		_refresh_outline()
## InputMap action that counts as "learned" (interact, jump, shadow_switch, move_forward...),
## or one of the game events: "push", "hide", "plate". Empty: learned when shown long enough.
@export var learned_action := "interact"
## Seconds the card stays at most (0 = while the player is near).
@export var max_time := 0.0
## Card placement on screen (0..1 anchors of the card center).
@export var screen_position := Vector2(0.8, 0.68)
@export_range(-15.0, 15.0) var tilt_degrees := -3.0
## Draw the note inside the scene (like a sign on the wall) instead of as a paper card on screen.
@export var show_in_world := false
@export var world_offset := Vector3(0, 3.2, 0)
## Width of the drawing in the world, in meters.
@export var world_size := 2.4

var _card: Control
var _layer: CanvasLayer
var _world: Node3D
var _shown := false
var _shown_time := 0.0
var _done := false
var _outline: MeshInstance3D

func _ready() -> void:
	_refresh_outline()
	if Engine.is_editor_hint(): return
	add_to_group("sombra_hint")

## Game events (push/hide/plate) call this through the group.
func notify_event(event_name: String) -> void:
	if _shown and event_name == learned_action: _learn()

func _process(delta: float) -> void:
	if Engine.is_editor_hint(): return
	var game := get_node_or_null("/root/GameState")
	var near := global_position.distance_to(focus_position) < radius
	if not near:
		# Leaving the area re-arms the hint: it shows again on the next visit.
		_done = false
		_shown_time = 0.0
	if _done: return
	var suppressed: bool = game != null and game.chasers > 0
	if near and not suppressed:
		if not _shown: _show()
		_shown_time += delta
		if learned_action != "" and InputMap.has_action(learned_action) and Input.is_action_just_pressed(learned_action): _learn()
		elif learned_action == "" and _shown_time > 4.0: _learn()
		elif max_time > 0.0 and _shown_time > max_time: _learn()
	elif _shown:
		_hide()

func _learn() -> void:
	_done = true
	var game := get_node_or_null("/root/GameState")
	if game: game.learn_hint(hint_id)
	_hide()

func _show() -> void:
	_shown = true
	if show_in_world:
		_show_in_world()
		return
	if not ResourceLoader.exists(CARD_SCENE): return
	_layer = CanvasLayer.new()
	_layer.layer = 4
	add_child(_layer)
	_card = (load(CARD_SCENE) as PackedScene).instantiate() as Control
	_layer.add_child(_card)
	if _card.has_method("present"): _card.present(drawing, caption, screen_position, tilt_degrees)

## Drawn into the scene, like a note pinned to the wall: the drawing and its caption float at
## `world_offset` from this node, facing the camera's side of the room.
func _show_in_world() -> void:
	_world = Node3D.new()
	_world.top_level = true
	add_child(_world)
	_world.global_position = global_position + world_offset
	var paper := Sprite3D.new()
	paper.texture = load("res://assets/hints/paper.png")
	paper.pixel_size = world_size * 1.2 / 320.0
	paper.shaded = false
	paper.position = Vector3(0, -world_size * 0.22, -0.02)
	paper.rotation_degrees.z = tilt_degrees
	paper.modulate.a = 0.0
	_world.add_child(paper)
	var sprite := Sprite3D.new()
	sprite.texture = drawing
	sprite.pixel_size = world_size / 256.0
	sprite.shaded = false
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	sprite.modulate = Color(1, 1, 1, 0.0)
	sprite.rotation_degrees.z = tilt_degrees
	_world.add_child(sprite)
	var label := Label3D.new()
	label.text = caption
	label.font_size = 72
	label.pixel_size = world_size / 1100.0
	label.width = 1000.0
	label.autowrap_mode = TextServer.AUTOWRAP_WORD
	label.modulate = Color(0.16, 0.12, 0.1, 0.0)
	label.outline_size = 0
	label.position = Vector3(0, -world_size * 0.48, 0.01)
	_world.add_child(label)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(sprite, "modulate:a", 1.0, 0.5)
	tween.tween_property(label, "modulate:a", 1.0, 0.5)
	tween.tween_property(paper, "modulate:a", 0.97, 0.5)

func _hide() -> void:
	if not _shown: return
	_shown = false
	if _world:
		var world := _world
		_world = null
		var tween := create_tween()
		tween.tween_property(world, "scale", Vector3.ONE * 0.9, 0.4)
		tween.tween_callback(world.queue_free)
		return
	if _card == null: return
	var card := _card
	var layer := _layer
	_card = null
	_layer = null
	if card.has_method("dismiss"): card.dismiss(layer.queue_free)
	else: layer.queue_free()

func _refresh_outline() -> void:
	if not Engine.is_editor_hint() or not is_inside_tree(): return
	if _outline == null:
		_outline = MeshInstance3D.new()
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = Color(0.95, 0.9, 0.5)
		_outline.material_override = material
		add_child(_outline, false, Node.INTERNAL_MODE_BACK)
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for i in range(32):
		var a := TAU * i / 32.0
		var b := TAU * (i + 1) / 32.0
		mesh.surface_add_vertex(Vector3(cos(a), 0.05, sin(a)) * Vector3(radius, 1, radius))
		mesh.surface_add_vertex(Vector3(cos(b), 0.05, sin(b)) * Vector3(radius, 1, radius))
	mesh.surface_end()
	_outline.mesh = mesh
