@tool
class_name SombraHintTrigger2D
extends Node2D
## Hand-drawn tutorial note for 2D levels (same paper card and same "learned" memory as
## SombraHintTrigger in the 3D levels). When the shadow comes within `radius` meters, the card
## with `drawing` and `caption` fades in; it fades out once the player performs `learned_action`,
## walks away, or after `max_time`. Leaving the radius re-arms it, so it shows again on every
## visit. Hidden during chases.

const CARD_SCENE := "res://scenes/ui/hint_card.tscn"

## Position (meters, y up) of the shadow, written every frame by the 2D runner.
static var focus_position := Vector2(INF, INF)

@export var hint_id := ""
@export var drawing: Texture2D
@export_multiline var caption := "Presiona E para activar"
@export var radius := 3.5:
	set(value):
		radius = value
		queue_redraw()
## InputMap action that counts as "learned", or a game event ("lever"). Empty: learned when shown
## long enough.
@export var learned_action := "interact"
@export var max_time := 0.0
@export var screen_position := Vector2(0.8, 0.68)
@export_range(-15.0, 15.0) var tilt_degrees := -3.0

var _card: Control
var _layer: CanvasLayer
var _shown := false
var _shown_time := 0.0
var _done := false

func _ready() -> void:
	if Engine.is_editor_hint(): return
	add_to_group("sombra_hint")

func wall_position() -> Vector2:
	return SombraWall2D.to_m(global_position)

func notify_event(event_name: String) -> void:
	if _shown and event_name == learned_action: _learn()

func _process(delta: float) -> void:
	if Engine.is_editor_hint(): return
	var game := get_node_or_null("/root/GameState")
	var near := wall_position().distance_to(focus_position) < radius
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
	if not ResourceLoader.exists(CARD_SCENE): return
	_layer = CanvasLayer.new()
	_layer.layer = 4
	add_child(_layer)
	_card = (load(CARD_SCENE) as PackedScene).instantiate() as Control
	_layer.add_child(_card)
	if _card.has_method("present"): _card.present(drawing, caption, screen_position, tilt_degrees)

func _hide() -> void:
	if not _shown: return
	_shown = false
	if _card == null: return
	var card := _card
	var layer := _layer
	_card = null
	_layer = null
	if card.has_method("dismiss"): card.dismiss(layer.queue_free)
	else: layer.queue_free()

func _draw() -> void:
	if not Engine.is_editor_hint(): return
	draw_arc(Vector2.ZERO, radius * SombraWall2D.PPM, 0.0, TAU, 48, Color(0.95, 0.9, 0.5), 2.0)
	draw_circle(Vector2.ZERO, 8.0, Color(0.95, 0.9, 0.5))
