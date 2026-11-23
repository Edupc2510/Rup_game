@tool
class_name SombraCharacterVisual
extends Node3D
## How a character LOOKS, separate from how it plays. Gameplay only calls update_motion() and
## set_silhouette(); swap the art without touching any controller.
##
## Two modes:
##  - MODEL (current placeholder): instances `model_scene` (the GLB) and adds a soft walk wobble.
##  - SPRITES (final 2.5D art): set `sprite_frames`. An AnimatedSprite3D (billboarded around Y,
##    lit by the scene) plays "<state>_<dir>": state = idle / walk / push, dir = down / up /
##    left / right, chosen from the movement direction relative to the camera. Missing
##    animations fall back to "<state>", then "idle".
## The same component draws the shadow figure (silhouette = true): flat, one dark color.

@export var model_scene: PackedScene = preload("res://assets/main_character.glb")
@export var sprite_frames: SpriteFrames
## Sprite size: meters per pixel and offset of the feet.
@export var pixel_size := 0.006
@export var sprite_offset := Vector2(0, 0)
@export var walk_fps_scale := 1.0

var _model: Node3D
var _sprite: AnimatedSprite3D
var _phase := 0.0
var _dir := "down"

func _ready() -> void:
	_build()

func _build() -> void:
	for child in get_children():
		if child.has_meta("generated"): child.free()
	_model = null
	_sprite = null
	if sprite_frames:
		_sprite = AnimatedSprite3D.new()
		_sprite.sprite_frames = sprite_frames
		_sprite.pixel_size = pixel_size
		_sprite.offset = sprite_offset
		_sprite.centered = true
		_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		_sprite.shaded = true
		_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		_sprite.set_meta("generated", true)
		add_child(_sprite, false, Node.INTERNAL_MODE_BACK)
	elif model_scene:
		_model = model_scene.instantiate()
		_model.position.y = 0.05
		_model.set_meta("generated", true)
		add_child(_model, false, Node.INTERNAL_MODE_BACK)

## The node holding the meshes (MODEL mode) or the sprite (SPRITES mode).
func get_art() -> Node3D:
	return _sprite if _sprite else _model

## Called every frame by the controller. `velocity` in world space, `camera_yaw` = the camera's
## rotation around Y (for sprite directions).
func update_motion(velocity: Vector3, pushing: bool, camera_yaw: float, delta: float) -> void:
	var flat := Vector2(velocity.x, velocity.z)
	var moving := flat.length() > 0.2
	_phase += delta
	if _sprite:
		if moving:
			var local := flat.rotated(camera_yaw)
			if absf(local.x) > absf(local.y): _dir = "right" if local.x > 0.0 else "left"
			else: _dir = "down" if local.y > 0.0 else "up"
		var state := "push" if pushing and moving else ("walk" if moving else "idle")
		_play(state)
		_sprite.speed_scale = walk_fps_scale if moving else 1.0
		return
	if _model == null: return
	if moving:
		_model.rotation.z = lerpf(_model.rotation.z, 0.035 * sin(_phase * 11.0), minf(1.0, delta * 8.0))
		_model.position.y = 0.05 + absf(sin(_phase * 11.0)) * 0.035
	else:
		_model.rotation.z = lerpf(_model.rotation.z, 0.012 * sin(_phase * 1.3), minf(1.0, delta * 2.0))
		_model.position.y = 0.05 + sin(_phase * 1.3) * 0.008

func _play(state: String) -> void:
	var frames := _sprite.sprite_frames
	for name in ["%s_%s" % [state, _dir], state, "idle_%s" % _dir, "idle", "default"]:
		if frames.has_animation(name):
			if _sprite.animation != name or not _sprite.is_playing(): _sprite.play(name)
			return

## Turns the art into the flat shadow figure drawn with `material` (ShaderMaterial of
## shaders/shadow_silhouette.gdshader), or a dark modulate for sprites.
func set_silhouette(material: Material, shadow_color: Color = Color(0.035, 0.04, 0.065, 0.9)) -> void:
	if _sprite:
		_sprite.modulate = shadow_color
		_sprite.shaded = false
		return
	if _model == null: return
	for mesh in _model.find_children("*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).material_override = material
		(mesh as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func set_layers(layers: int) -> void:
	var art := get_art()
	if art == null: return
	if art is GeometryInstance3D: (art as GeometryInstance3D).layers = layers
	for mesh in art.find_children("*", "GeometryInstance3D", true, false):
		(mesh as GeometryInstance3D).layers = layers
