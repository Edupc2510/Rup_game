@tool
class_name SombraHazard
extends Node3D
## Deadly volume: smoke vents (the body's main hazard), spikes, crushers, saws. While active, a
## body (and/or a shadow figure on a wall) inside the box `size` dies and restarts the room.
## The box is centered on this node, bottom at y = 0 (red outline in the editor).
##
## Readability (all automatic, all optional):
##  - "ActiveVisual" child: shown only while active (smoke column, sparks, lowered press).
##  - "WarningVisual" child: shown during the warning before it activates (sputtering puffs).
##  - "StateLamp" child (MeshInstance3D): green = safe, amber = about to fire, red = firing,
##    dark = switched off; blinks while a pause is about to end.
##  - Danger zone: a mark painted on the floor over the deadly area, same colors (body hazards).
##
## Control:
##  - mechanism_mode DISABLE: a lever/plate switches it off while active (default).
##  - mechanism_mode PAUSE: every lever pull stops it for `pause_time` seconds, then it resumes
##    (the shadow pulls a lever so the body can cross in the gap).
##  - mechanism_mode ENABLE: off until a lever/plate turns it on.
##  - blockable_by_crates: a pushable crate standing on the vent plugs it while it stays there.

## Box size in meters (local X, Y, Z).
@export var size := Vector3(2, 1, 2):
	set(value):
		size = value
		_refresh_outline()
@export var affects_body := true
@export var affects_shadow := false
## Shadow-world hazards (affects_shadow): draw them on the wall as a row of this many spikes,
## visible only where light falls, like every shadow. 0 = not drawn (a hazard with its own look).
@export_range(0, 60) var shadow_teeth := 0
## Seconds active and inactive per cycle (both > 0: intermittent). 0 = always active.
@export_range(0.0, 20.0, 0.05) var active_time := 0.0
@export_range(0.0, 20.0, 0.05) var inactive_time := 0.0
@export_range(0.0, 20.0, 0.05) var cycle_offset := 0.0
## Seconds of visible warning before it activates.
@export_range(0.0, 3.0, 0.05) var warning_time := 0.8
@export_multiline var death_message := "Your cloth isn't smoke-proof. Try again."
@export var enabled := true
@export_group("Control")
@export_enum("DISABLE", "PAUSE", "ENABLE") var mechanism_mode := "DISABLE"
@export_range(0.5, 30.0, 0.5) var pause_time := 6.0
@export var blockable_by_crates := false
## The vent center must lie this far inside a crate's footprint for the crate to plug it.
@export var block_margin := 0.15
@export_group("Presentation")
@export var show_danger_zone := true
@export var safe_color := Color(0.35, 0.8, 0.45)
@export var warning_color := Color(1.0, 0.65, 0.15)
@export var danger_color := Color(1.0, 0.15, 0.08)
@export_group("")

var _clock := 0.0
var _was_active := false
var _pause_left := 0.0
var _initial_enabled := true
var _active_visual: Node3D
var _warning_visual: Node3D
var _lamp_material: StandardMaterial3D
## Loop heard while it blows (body hazards).
@export var loop_sound: AudioStream = preload("res://assets/audio/sfx/smoke_vent_loop.mp3")
@export var loop_volume_db := 12.0
var _hiss: AudioStreamPlayer3D
var _zone: MeshInstance3D
var _zone_material: StandardMaterial3D
var _outline: MeshInstance3D

func _ready() -> void:
	_active_visual = get_node_or_null("ActiveVisual") as Node3D
	_warning_visual = get_node_or_null("WarningVisual") as Node3D
	_initial_enabled = enabled
	_refresh_outline()
	if Engine.is_editor_hint(): return
	add_to_group("sombra_hazard")
	var lamp := get_node_or_null("StateLamp") as MeshInstance3D
	if lamp:
		_lamp_material = StandardMaterial3D.new()
		_lamp_material.emission_enabled = true
		lamp.material_override = _lamp_material
	if show_danger_zone and affects_body: _build_danger_zone()
	# Final iteration 2: the recorded hiss of a smoke vent (3D), while it blows. Every body hazard
	# is a smoke or gas emission now (no physical spikes in the 3D world).
	if affects_body and loop_sound:
		_hiss = AudioStreamPlayer3D.new()
		var s := loop_sound.duplicate()
		if s is AudioStreamMP3: (s as AudioStreamMP3).loop = true
		_hiss.stream = s
		_hiss.volume_db = loop_volume_db
		_hiss.unit_size = 2.5
		_hiss.max_distance = 14.0
		_hiss.position = Vector3.UP * 0.6
		_hiss.bus = "SFX"
		add_child(_hiss)

## "off", "blocked", "paused", "safe", "warning" or "active".
func get_state() -> String:
	if not enabled: return "off"
	if _pause_left > 0.0: return "paused"
	if is_blocked(): return "blocked"
	if is_active(): return "active"
	if _until_active() < warning_time: return "warning"
	return "safe"

func is_active() -> bool:
	if not enabled or _pause_left > 0.0 or is_blocked(): return false
	if active_time <= 0.0 or inactive_time <= 0.0: return true
	return fmod(_clock + cycle_offset, active_time + inactive_time) < active_time

## Seconds left in the current pause (a lever stopped it), 0 when not paused.
func pause_remaining() -> float:
	return _pause_left

func is_blocked() -> bool:
	if not blockable_by_crates or not is_inside_tree(): return false
	for node in get_tree().get_nodes_in_group("pushable"):
		if not node.has_method("get_collision_aabb"): continue
		var bounds: AABB = node.get_collision_aabb()
		var c := global_position
		if c.x > bounds.position.x + block_margin and c.x < bounds.end.x - block_margin \
				and c.z > bounds.position.z + block_margin and c.z < bounds.end.z - block_margin \
				and absf(bounds.position.y - c.y) < 0.5:
			return true
	return false

## Mechanism protocol (levers, plates): see mechanism_mode.
func set_mechanism_active(active: bool) -> void:
	match mechanism_mode:
		"PAUSE": _pause_left = pause_time
		"ENABLE": enabled = active
		_: enabled = not active

func contains_point(world_point: Vector3, margin: float = 0.0) -> bool:
	var p := global_transform.affine_inverse() * world_point
	return absf(p.x) < size.x * 0.5 + margin and absf(p.z) < size.z * 0.5 + margin and p.y > -margin and p.y < size.y + margin

func reset_state() -> void:
	_clock = 0.0
	_pause_left = 0.0
	enabled = _initial_enabled

func _until_active() -> float:
	if active_time <= 0.0 or inactive_time <= 0.0: return 0.0
	var t := fmod(_clock + cycle_offset, active_time + inactive_time)
	return active_time + inactive_time - t

func _process(delta: float) -> void:
	if Engine.is_editor_hint(): return
	_clock += delta
	_pause_left = maxf(0.0, _pause_left - delta)
	var state := get_state()
	var now_active := state == "active"
	if _hiss:
		var near := true
		var player := get_tree().get_first_node_in_group("sombra_player") as Node3D
		if player: near = player.global_position.distance_to(global_position) < 16.0
		if now_active and near and not _hiss.playing: _hiss.play()
		elif (not now_active or not near) and _hiss.playing: _hiss.stop()
	if now_active and not _was_active:
		var sound := get_node_or_null("Sound") as AudioStreamPlayer3D
		if sound and sound.stream: sound.play()
	_was_active = now_active
	if _active_visual: _active_visual.visible = now_active
	if _warning_visual: _warning_visual.visible = state == "warning"
	var color := safe_color
	var energy := 1.0
	match state:
		"active": color = danger_color; energy = 3.0
		"warning": color = warning_color; energy = 2.0 if fmod(_clock * 6.0, 1.0) < 0.5 else 0.6
		"off", "blocked": color = Color(0.15, 0.15, 0.15); energy = 0.0
		"paused":
			color = safe_color
			if _pause_left < 2.0: energy = 2.0 if fmod(_clock * 4.0, 1.0) < 0.5 else 0.2
	if _lamp_material:
		_lamp_material.albedo_color = color
		_lamp_material.emission = color
		_lamp_material.emission_energy_multiplier = energy
	if _zone_material:
		var a := 0.0
		if state == "active": a = 0.45
		elif state == "warning": a = 0.18 + 0.12 * sin(_clock * 18.0)
		elif state == "safe" or state == "paused": a = 0.07
		_zone_material.albedo_color = Color(color.r, color.g, color.b, a)

func _build_danger_zone() -> void:
	_zone = MeshInstance3D.new()
	var quad := PlaneMesh.new()
	quad.size = Vector2(size.x, size.z)
	_zone.mesh = quad
	_zone.position = Vector3(0, 0.025, 0)
	_zone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_zone_material = StandardMaterial3D.new()
	_zone_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_zone_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_zone_material.albedo_texture = _zone_texture()
	_zone_material.disable_fog = true
	_zone.material_override = _zone_material
	add_child(_zone, false, Node.INTERNAL_MODE_BACK)

static var _zone_tex: Texture2D
## Hatched border mark, like hazard paint on an industrial floor.
static func _zone_texture() -> Texture2D:
	if _zone_tex: return _zone_tex
	var n := 64
	var image := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in range(n):
		for x in range(n):
			var edge := mini(mini(x, n - 1 - x), mini(y, n - 1 - y))
			var stripe := ((x + y) / 6) % 2 == 0
			var v := 1.0 if edge < 5 and stripe else (0.55 if edge < 5 else 0.3)
			image.set_pixel(x, y, Color(1, 1, 1, v))
	_zone_tex = ImageTexture.create_from_image(image)
	return _zone_tex

func _refresh_outline() -> void:
	if not Engine.is_editor_hint() or not is_inside_tree(): return
	if _outline == null:
		_outline = MeshInstance3D.new()
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = Color(1, 0.2, 0.15)
		_outline.material_override = material
		add_child(_outline, false, Node.INTERNAL_MODE_BACK)
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	var h := size * 0.5
	var corners: Array[Vector3] = []
	for y in [0.0, size.y]:
		corners.append(Vector3(-h.x, y, -h.z)); corners.append(Vector3(h.x, y, -h.z))
		corners.append(Vector3(h.x, y, h.z)); corners.append(Vector3(-h.x, y, h.z))
	for i in range(4):
		for pair in [[i, (i + 1) % 4], [i + 4, (i + 1) % 4 + 4], [i, i + 4]]:
			mesh.surface_add_vertex(corners[pair[0]])
			mesh.surface_add_vertex(corners[pair[1]])
	mesh.surface_end()
	_outline.mesh = mesh
