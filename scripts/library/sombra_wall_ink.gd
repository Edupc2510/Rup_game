@tool
class_name SombraWallInk
extends MeshInstance3D
## A drawing on a receiver wall (final iteration): the hanging cables, chains and beams of the
## shadow tutorial's "Detalles" (art/wall_details/), in the same ink as every shadow and ONLY where
## a lantern lights that wall — like the 2D tutorial, the light reveals it. Place it flat against a
## receiver wall (its -Z facing into the room, like a picture), top edge near the wall's top.
## The game (main.gd) feeds it the lit areas each time the light changes.

@export var drawing: Texture2D:
	set(value):
		drawing = value
		_build()
## Width on the wall in metres (the height follows the drawing's proportions).
@export_range(0.5, 20.0, 0.1) var width := 6.0:
	set(value):
		width = value
		_build()
@export_range(0.0, 1.0, 0.01) var opacity := 0.8:
	set(value):
		opacity = value
		_build()

const SHADER := preload("res://shaders/shadow_silhouette.gdshader")

func _ready() -> void:
	add_to_group("sombra_wall_ink")
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_build()

func _build() -> void:
	if drawing == null: return
	var quad := QuadMesh.new()
	var aspect := float(drawing.get_height()) / maxf(1.0, float(drawing.get_width()))
	quad.size = Vector2(width, width * aspect)
	mesh = quad
	var m := material_override as ShaderMaterial
	if m == null or m.shader != SHADER:
		m = ShaderMaterial.new()
		m.shader = SHADER
		material_override = m
	m.set_shader_parameter("use_sprite_texture", true)
	m.set_shader_parameter("sprite_texture", drawing)
	m.set_shader_parameter("shadow_color", Color(0.035, 0.04, 0.065, opacity))
	# In the editor (no game feeding the light) it shows at full strength to place it.
	if Engine.is_editor_hint():
		var all: Array[Vector4] = [Vector4(-1000, 1000, -1000, 1000)]
		var full: Array[float] = [1.0]
		for i in range(15):
			all.append(Vector4.ZERO)
			full.append(0.0)
		m.set_shader_parameter("zones", all)
		m.set_shader_parameter("zone_strength", full)
		m.set_shader_parameter("zone_count", 1)

## Called by the game with the lit areas (the same data the shadows get).
func set_light(back_z: float, rects: Array[Vector4], strengths: Array[float], count: int) -> void:
	var m := material_override as ShaderMaterial
	if m == null: return
	m.set_shader_parameter("back_z", back_z)
	m.set_shader_parameter("zones", rects)
	m.set_shader_parameter("zone_strength", strengths)
	m.set_shader_parameter("zone_count", count)
