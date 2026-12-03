@tool
class_name SombraRoom
extends Node3D
## Root of a playable SOMBRA room. The shadow system uses a 20x20 room with receiver walls
## LEFT (x = -10), BACK (center_z - 10) and RIGHT (x = +10); the open side faces +Z.
## Place library objects (lanterns, boxes, gates, levers) anywhere under this node.
## Rooms must stay centered on x = 0 and unrotated, because the wall mapping is axis-aligned.

const HALF_SIZE := 10.0

## Offset from this node to the room center along Z. Lets authored rooms whose geometry was
## built in world coordinates (root at the origin) declare where their floor actually is.
@export var center_offset_z := 0.0:
	set(value):
		center_offset_z = value
		_refresh_outline()
## Body spawn point, relative to the room center. Used on start and by the R restart.
@export var spawn_offset := Vector3(0, 0.08, 7.0):
	set(value):
		spawn_offset = value
		_refresh_outline()
## Message shown when the body walks into this room. Leave empty for none.
@export_multiline var enter_message := ""
## The chapter ends when the body walks past this room's BACK wall (through an opened gate).
@export var is_final_room := false
@export_multiline var exit_message := "Beyond the machinery, a thin line of light."
## Sequence loaded (through GameState) after the exit message, e.g. "hub". Empty: stay.
@export var next_sequence := ""

@export_group("Camera")
## ORBIT: the original camera that orbits the room in 90° turns (arrow keys).
## FRONT: elevated, front-facing composition that reads the room left to right; it follows the
## body sideways and never rotates. Best for puzzles laid out along the BACK wall.
@export_enum("ORBIT", "FRONT") var camera_mode := "ORBIT"
## FRONT camera: height, distance in front of the room center and how much it follows the body.
## CLOSE: follows the body at a short distance (default). Off: frames the whole room.
@export var front_camera_close := true
## Shared by every level (no room overrides it). Same height as the hub camera
## (hub_world.gd CAMERA_OFFSET.y): keep both in step. Was 4.8 / 8.8, then 3.9 / 7.6.
@export var front_camera_height := 3.4
## Close: distance in front of the body. Wide: distance in front of the room center.
@export var front_camera_distance := 6.6
@export_range(0.0, 1.0, 0.05) var front_camera_follow := 0.85
## Height (m) the FRONT camera looks at. Negative: the default framing (about 1.3 m, the floor
## and the lower wall). Raise it in rooms with something tall to show (the Star Gate).
@export var front_camera_look_height := -1.0

@export_group("Shadow rules")
## Off in rooms flooded with light: no distinct silhouette forms, so Q cannot release the shadow.
@export var shadow_allowed := true
@export_multiline var no_shadow_message := "Too much light. Honestly, I don't know when I'm supposed to say this..."
## Walls where the body may release its shadow. Turn one off to force a projection route (for
## example: release on LEFT and cross the corner to BACK). Pair it with scenery that explains it
## (pipes, machinery or grilles covering the lower part of that wall).
@export var release_on_left := true
@export var release_on_back := true
@export var release_on_right := true
@export_group("Exit")
## Where the body leaves the room: BACK (through the back wall, toward the next room in the chain)
## or through an opening in the LEFT or RIGHT wall.
@export_enum("BACK", "LEFT", "RIGHT") var exit_side := "BACK"
## A Marker3D (usually in another room) where the body reappears after crossing the opening. For
## a LEFT/RIGHT exit, empty means crossing it ends the sequence (is_final_room / next_sequence); for
## BACK, empty means the usual walk into the next room of the chain.
@export var exit_to: NodePath
@export_group("Shadow rules")
@export_multiline var blocked_release_message := "You can't release the shadow here. Look somewhere else, little one."
@export_group("")

## Draw the room footprint and receiver walls in the editor (never in game).
@export var show_editor_outline := true:
	set(value):
		show_editor_outline = value
		_refresh_outline()

var _outline: MeshInstance3D

func get_center_z() -> float:
	return global_position.z + center_offset_z

func get_back_z() -> float:
	return get_center_z() - HALF_SIZE

func get_spawn_position() -> Vector3:
	return Vector3(0.0, global_position.y, get_center_z()) + spawn_offset

func allows_release(wall: String) -> bool:
	if wall == "LEFT": return release_on_left
	if wall == "BACK": return release_on_back
	if wall == "RIGHT": return release_on_right
	return true

## True when `p` (relative to the room node) lies beyond this room's exit opening, half a meter
## past the wall plane. A BACK exit counts here only when it leads to a marker (exit_to).
func is_past_side_exit(p: Vector3) -> bool:
	if exit_side == "RIGHT": return p.x > HALF_SIZE + 0.5
	if exit_side == "LEFT": return p.x < -HALF_SIZE - 0.5
	return p.z - center_offset_z < -HALF_SIZE - 0.5

func contains_z(z: float, margin: float = 0.0) -> bool:
	return absf(z - get_center_z()) < HALF_SIZE - margin

func _ready() -> void:
	set_notify_transform(true)
	_refresh_outline()

func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED:
		_refresh_outline()
		update_configuration_warnings()

func _get_configuration_warnings() -> PackedStringArray:
	var warnings := PackedStringArray()
	if not is_inside_tree(): return warnings
	if absf(global_position.x) > 0.001:
		warnings.append("SOMBRA rooms must be centered on x = 0; the LEFT/RIGHT receiver walls are at x = -10 and x = +10.")
	if not global_basis.is_equal_approx(Basis.IDENTITY):
		warnings.append("SOMBRA rooms must not be rotated or scaled; the receiver walls are axis-aligned.")
	return warnings

func _refresh_outline() -> void:
	if not Engine.is_editor_hint() or not is_inside_tree():
		if _outline: _outline.queue_free(); _outline = null
		return
	if not show_editor_outline:
		if _outline: _outline.queue_free(); _outline = null
		return
	if _outline == null:
		_outline = MeshInstance3D.new()
		_outline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.vertex_color_use_as_albedo = true
		_outline.material_override = material
		# Not owned by the edited scene, so it is never saved into the level file.
		add_child(_outline, false, Node.INTERNAL_MODE_BACK)
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	var c := center_offset_z
	var h := HALF_SIZE
	var y := 0.03
	# Receiver walls in amber (LEFT, BACK, RIGHT), open camera side in gray.
	_line(mesh, Vector3(-h, y, c + h), Vector3(-h, y, c - h), Color(1.0, 0.62, 0.3))
	_line(mesh, Vector3(-h, y, c - h), Vector3(h, y, c - h), Color(1.0, 0.62, 0.3))
	_line(mesh, Vector3(h, y, c - h), Vector3(h, y, c + h), Color(1.0, 0.62, 0.3))
	_line(mesh, Vector3(h, y, c + h), Vector3(-h, y, c + h), Color(0.45, 0.45, 0.45))
	for wall_x in [-h, h]:
		_line(mesh, Vector3(wall_x, y, c + h), Vector3(wall_x, 10.0, c + h), Color(1.0, 0.62, 0.3))
		_line(mesh, Vector3(wall_x, y, c - h), Vector3(wall_x, 10.0, c - h), Color(1.0, 0.62, 0.3))
	# Spawn marker.
	var s := Vector3(spawn_offset.x, spawn_offset.y, c + spawn_offset.z)
	_line(mesh, s + Vector3(-0.4, 0.02, 0), s + Vector3(0.4, 0.02, 0), Color(0.4, 0.9, 1.0))
	_line(mesh, s + Vector3(0, 0.02, -0.4), s + Vector3(0, 0.02, 0.4), Color(0.4, 0.9, 1.0))
	_line(mesh, s, s + Vector3(0, 1.5, 0), Color(0.4, 0.9, 1.0))
	mesh.surface_end()
	_outline.mesh = mesh

func _line(mesh: ImmediateMesh, a: Vector3, b: Vector3, color: Color) -> void:
	mesh.surface_set_color(color)
	mesh.surface_add_vertex(a)
	mesh.surface_set_color(color)
	mesh.surface_add_vertex(b)
