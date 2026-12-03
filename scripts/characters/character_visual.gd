@tool
class_name SombraCharacterVisual
extends Node3D
## How a character LOOKS, separate from how it plays. Gameplay only calls update_motion(),
## update_side_motion() and set_silhouette(); swap the art without touching any controller.
##
## Two modes:
##  - SPRITES (2.5D art): set `sprite_frames`. An AnimatedSprite3D (billboarded around Y, lit by
##    the scene) plays "<state>_<dir>": state = idle / walk / push, dir = down / up / left / right,
##    chosen from the movement direction relative to the camera. Missing animations fall back to
##    "<state>", then "idle". The shadow figure uses the side views (walk / jump / fall).
##  - MODEL (3D fallback): leave `sprite_frames` empty; instances `model_scene` (the GLB) and adds
##    a soft walk wobble.
## The same component draws the shadow figure (set_silhouette): flat, one dark color, and only
## visible inside the light (shaders/shadow_silhouette.gdshader masks it with the frame's alpha).

@export var model_scene: PackedScene = preload("res://assets/main_character.glb")
@export var sprite_frames: SpriteFrames:
	set(value):
		sprite_frames = value
		if is_inside_tree(): _build()
## Sprite size: meters per pixel and offset (pixels) that puts the feet on the node origin.
@export var pixel_size := 0.006:
	set(value):
		pixel_size = value
		if _sprite: _sprite.pixel_size = value
@export var sprite_offset := Vector2(0, 0):
	set(value):
		sprite_offset = value
		if _sprite: _sprite.offset = value
@export var walk_fps_scale := 1.0

var _model: Node3D
var _sprite: AnimatedSprite3D
var _phase := 0.0
var _dir := "down"
var _side := "right"
var _silhouette_material: ShaderMaterial

func _ready() -> void:
	_build()

func _build() -> void:
	for child in get_children(true):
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
		_sprite.double_sided = true
		# Opaque prepass: soft antialiased edges, but still writes depth and casts a clean shadow.
		_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
		_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_sprite.set_meta("generated", true)
		add_child(_sprite, false, Node.INTERNAL_MODE_BACK)
		_sprite.frame_changed.connect(_sync_silhouette_frame)
		_sprite.animation_changed.connect(_sync_silhouette_frame)
		_play("idle")
	elif model_scene:
		_model = model_scene.instantiate()
		_model.position.y = 0.05
		_model.set_meta("generated", true)
		add_child(_model, false, Node.INTERNAL_MODE_BACK)

func is_sprite() -> bool:
	return _sprite != null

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
		# Final iteration 2: the RUP idles are single drawings; a slow breath keeps them alive.
		_sprite.scale = Vector3(1.0, 1.0 + (0.018 * sin(_phase * 2.3) if state == "idle" else 0.0), 1.0)
		return
	if _model == null: return
	if moving:
		_model.rotation.z = lerpf(_model.rotation.z, 0.035 * sin(_phase * 11.0), minf(1.0, delta * 8.0))
		_model.position.y = 0.05 + absf(sin(_phase * 11.0)) * 0.035
	else:
		_model.rotation.z = lerpf(_model.rotation.z, 0.012 * sin(_phase * 1.3), minf(1.0, delta * 2.0))
		_model.position.y = 0.05 + sin(_phase * 1.3) * 0.008

## Side-view motion for the shadow figure on a wall: `horizontal_speed` > 0 runs to screen right.
## Returns true when the sprite handled it (the caller should not flip or rotate the node).
func update_side_motion(horizontal_speed: float, grounded: bool, vertical_speed: float) -> bool:
	if _sprite == null: return false
	if absf(horizontal_speed) > 0.1: _side = "right" if horizontal_speed > 0.0 else "left"
	_dir = _side
	var state := "idle"
	if not grounded: state = "jump" if vertical_speed > 0.5 else "fall"
	elif absf(horizontal_speed) > 0.1: state = "walk"
	_play(state)
	_sprite.speed_scale = 1.0
	return true

## The shadow figure on a wall with a persistent orientation (iteration 8). `view` is kept by the
## controller: "down" (seen from the front), "up" (from the back), "left" or "right" (side). It
## only changes when the controller changes it (A/D, a new release), never because the figure
## stops, jumps or another key is pressed. Jump and fall have only side drawings: from the front
## or the back the figure keeps that pose in the air.
func update_wall_motion(horizontal_speed: float, grounded: bool, vertical_speed: float, view: String) -> bool:
	if _sprite == null: return false
	if view == "left" or view == "right": _side = view
	_dir = view if view != "" else _side
	var state := "idle"
	if not grounded: state = "jump" if vertical_speed > 0.5 else "fall"
	elif absf(horizontal_speed) > 0.1: state = "walk"
	_play(state)
	_sprite.speed_scale = 1.0
	return true

## Lying on its side (1) or standing (0), in between while getting up. A billboard always stands
## upright, so the sprite stops facing the camera while it is not standing (the FRONT camera
## looks along -Z, which the plain sprite faces anyway).
func set_lying(amount: float) -> void:
	var art := get_art()
	if art == null: return
	if _sprite: _sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y if amount <= 0.001 else BaseMaterial3D.BILLBOARD_DISABLED
	# The art's origin is at its feet (sprite_offset): it tips over round them, onto the floor.
	art.rotation_degrees.z = 88.0 * amount
	art.position.y = (0.05 if _model else 0.0) + 0.14 * amount

## The orientation the figure currently shows ("down", "up", "left", "right").
func get_view() -> String:
	return _dir

## Shows exactly the frame `other` shows, without animating by itself (the corner-fold copy).
func mirror_frame_of(other: SombraCharacterVisual) -> void:
	if _sprite == null or other == null or other._sprite == null: return
	if _sprite.animation != other._sprite.animation: _sprite.animation = other._sprite.animation
	if _sprite.is_playing(): _sprite.pause()
	if _sprite.frame != other._sprite.frame: _sprite.frame = other._sprite.frame
	_dir = other._dir

func _play(state: String) -> void:
	var frames := _sprite.sprite_frames
	for name in ["%s_%s" % [state, _dir], state, "idle_%s" % _dir, "idle", "default"]:
		if frames.has_animation(name):
			if _sprite.animation != name or not _sprite.is_playing(): _sprite.play(name)
			return

## Turns the art into the flat shadow figure drawn with `material` (ShaderMaterial of
## shaders/shadow_silhouette.gdshader). In SPRITES mode the frame's alpha cuts the outline and the
## quad lies on the node's XY plane (no billboard), so it stays flat against the wall.
func set_silhouette(material: Material, shadow_color: Color = Color(0.035, 0.04, 0.065, 0.9)) -> void:
	if _sprite:
		_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if material is ShaderMaterial:
			_silhouette_material = material
			_silhouette_material.set_shader_parameter("use_sprite_texture", true)
			_sprite.material_override = material
			_dir = _side
			_play("idle")
			_sync_silhouette_frame()
		else:
			_sprite.modulate = shadow_color
			_sprite.shaded = false
		return
	if _model == null: return
	for mesh in _model.find_children("*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).material_override = material
		(mesh as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## False for a copy that shares another figure's material (the corner fold): it must never
## write its own frame into the shared material.
var drives_material := true

func _sync_silhouette_frame() -> void:
	if not drives_material: return
	if _silhouette_material == null or _sprite == null: return
	var tex := _sprite.sprite_frames.get_frame_texture(_sprite.animation, _sprite.frame)
	_silhouette_material.set_shader_parameter("sprite_texture", tex)

func set_layers(layers: int) -> void:
	var art := get_art()
	if art == null: return
	if art is GeometryInstance3D: (art as GeometryInstance3D).layers = layers
	for mesh in art.find_children("*", "GeometryInstance3D", true, false):
		(mesh as GeometryInstance3D).layers = layers
