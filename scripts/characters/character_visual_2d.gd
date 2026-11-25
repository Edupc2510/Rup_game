@tool
class_name SombraCharacterVisual2D
extends Node2D
## The protagonist in 2D scenes: the SAME animated drawings as SombraCharacterVisual (3D), from
## assets/characters/protagonist_2d/protagonist_frames.tres, played by an AnimatedSprite2D.
## Gameplay only calls update_side_motion() and set_silhouette(); swap the art without touching
## the controller. The node's origin is at the character's feet.

@export var sprite_frames: SpriteFrames = preload("res://assets/characters/protagonist_2d/protagonist_frames.tres"):
	set(value):
		sprite_frames = value
		if is_inside_tree(): _build()
## Pixel scale of the 512 px frames (0.18 ≈ the same 1.5 m figure as in 3D, at 80 px per meter).
@export var sprite_scale := 0.1816:
	set(value):
		sprite_scale = value
		if _sprite: _sprite.scale = Vector2.ONE * value
## Offset (frame pixels) that puts the feet on the node origin.
@export var sprite_offset := Vector2(0, -236):
	set(value):
		sprite_offset = value
		if _sprite: _sprite.offset = value
## Holds one still frame (the limp body) instead of animating.
@export var frozen := false
@export var start_animation := "idle_right"

var _sprite: AnimatedSprite2D
var _side := "right"

func _ready() -> void:
	_build()

func _build() -> void:
	for child in get_children(true):
		if child.has_meta("generated"): child.free()
	_sprite = null
	if sprite_frames == null: return
	_sprite = AnimatedSprite2D.new()
	_sprite.sprite_frames = sprite_frames
	_sprite.centered = true
	_sprite.offset = sprite_offset
	_sprite.scale = Vector2.ONE * sprite_scale
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	# The child draws with this node's material (the silhouette shader).
	_sprite.use_parent_material = true
	_sprite.set_meta("generated", true)
	add_child(_sprite, false, Node.INTERNAL_MODE_BACK)
	if start_animation.ends_with("_left"): _side = "left"
	if sprite_frames.has_animation(start_animation): _sprite.play(start_animation)
	else: _play("idle")
	if frozen: _sprite.pause()

func get_sprite() -> AnimatedSprite2D:
	return _sprite

## Side-view motion on the wall: `horizontal_speed` > 0 runs to screen right; `vertical_speed`
## in meters/s with y up. Returns true when handled.
func update_side_motion(horizontal_speed: float, grounded: bool, vertical_speed: float) -> bool:
	if _sprite == null or frozen: return false
	if absf(horizontal_speed) > 0.1: _side = "right" if horizontal_speed > 0.0 else "left"
	var state := "idle"
	if not grounded: state = "jump" if vertical_speed > 0.5 else "fall"
	elif absf(horizontal_speed) > 0.1: state = "walk"
	_play(state)
	return true

func _play(state: String) -> void:
	var frames := _sprite.sprite_frames
	for anim in ["%s_%s" % [state, _side], state, "idle_%s" % _side, "idle", "default"]:
		if frames.has_animation(anim):
			if _sprite.animation != anim or not _sprite.is_playing(): _sprite.play(anim)
			return

## Draws the figure as a flat shadow with `shadow_material` (shaders/shadow_silhouette_2d.gdshader):
## the frame's alpha is the outline. Null restores the colored drawing.
func set_silhouette(shadow_material: Material) -> void:
	material = shadow_material
