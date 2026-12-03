@tool
class_name SombraRedLight
extends Node3D
## The Extractor's red detection light. It paints a red circle on the floor; standing in it
## (with a clear line from the light, not hidden) fills an exposure meter. Leaving it drains the
## meter. When it fills, the light does `on_detect` (alert the monster or strike at once).
##
## Patterns:
##  SWEEP   — the circle glides back and forth between `sweep_from` and `sweep_to` (local floor
##            points); the light itself stays at this node (a lamp, the monster's eye).
##  WINDOWS — the light jumps between the child nodes named "Window*": each window shines along
##            its -Z axis (rotate the node to aim it) onto the floor for `window_time`, then the
##            next one flickers (`warning_time`) and takes over. A child "Pane" mesh in each
##            window glows while it is the active one.
##  FIXED   — shines along this node's -Z axis.
## A child SpotLight3D named "Lamp" is the visible light (aimed automatically each frame).
## Levers/plates: mechanism_mode DISABLE (switch off), PAUSE (off for pause_time), ENABLE.

signal detected

@export var active := true:
	set(value):
		active = value
		if is_inside_tree() and not Engine.is_editor_hint(): _apply_visibility()
@export_enum("SWEEP", "WINDOWS", "FIXED") var pattern := "SWEEP"
@export_group("Detection")
## Radius of the red circle on the floor, in meters.
@export var radius := 2.2
## Seconds the body may stay in the light before it is detected.
@export_range(0.1, 5.0, 0.05) var exposure_time := 1.1
## Meter drain speed when out of the light, relative to the fill speed.
@export_range(0.1, 3.0, 0.05) var drain_rate := 0.8
@export_enum("ALERT_MONSTER", "CATCH") var on_detect := "ALERT_MONSTER"
## Monster told where the body is (ALERT_MONSTER). Empty: the nearest SombraMonster.
@export var monster: NodePath
@export var floor_y := 0.0
@export_group("Sweep")
@export var sweep_from := Vector3(-6, 0, 0)
@export var sweep_to := Vector3(6, 0, 0)
@export_range(0.5, 30.0, 0.1) var sweep_period := 7.0
## Seconds the sweep is ahead of the others: lights with the same period stop moving in step.
@export_range(0.0, 30.0, 0.1) var sweep_offset := 0.0
## Seconds the circle rests at each end of the sweep.
@export_range(0.0, 5.0, 0.1) var sweep_hold := 0.8
@export_group("Windows")
@export_range(0.5, 20.0, 0.1) var window_time := 3.0
@export_range(0.0, 5.0, 0.1) var gap_time := 0.6
## Seconds of warning before a window takes over (final iteration: longer, and the warning now
## blinks on the exact floor spot that is about to be lit, not only on the window's glass).
@export_range(0.0, 3.0, 0.1) var warning_time := 1.3
## Seconds after a window lights up during which it does not count yet: the body standing where the
## warning blinked always gets a fair moment to step out.
@export_range(0.0, 2.0, 0.05) var arm_time := 0.35
@export_group("Control")
@export_enum("DISABLE", "PAUSE", "ENABLE") var mechanism_mode := "DISABLE"
@export_range(0.5, 30.0, 0.5) var pause_time := 6.0
@export var light_color := Color(1.0, 0.08, 0.05)
## Recorded motor hum of the light (3D, at the light, while it shines).
@export var motor_sound: AudioStream = preload("res://assets/audio/enemy/red_light_motor_1.mp3")
@export var motor_volume_db := 10.0
@export_group("")
var _motor: AudioStreamPlayer3D

var exposure := 0.0
## Set by the room controller: lights of rooms the body is not in rest.
var in_active_room := true
var _clock := 0.0
var _pause_left := 0.0
var _cooldown := 0.0
var _initial_active := true
var _ring: MeshInstance3D
var _ring_material: StandardMaterial3D
## WINDOWS: the blinking warning ring on the floor spot the next window is about to light.
var _warn_ring: MeshInstance3D
var _warn_material: StandardMaterial3D
var _warn_center := Vector3.ZERO
var _warning := false
var _armed := true
var _source := Vector3.ZERO
var _center := Vector3.ZERO
var _lit := true

func _ready() -> void:
	_initial_active = active
	if Engine.is_editor_hint(): return
	add_to_group("sombra_threat")
	add_to_group("sombra_red_light")
	_ring = MeshInstance3D.new()
	# Final iteration 2 (off-centre circles): a 2×2 plane, whose UVs span 0..1 around its centre.
	# The old CylinderMesh mapped its top cap to a corner region of the texture, so the circle
	# texture never sat on the light's point.
	var disc := PlaneMesh.new()
	disc.size = Vector2(2.0, 2.0)
	_ring.mesh = disc
	_ring.top_level = true
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring_material = StandardMaterial3D.new()
	_ring_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_ring_material.albedo_texture = _ring_texture()
	_ring_material.disable_fog = true
	_ring_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ring_material.render_priority = 1
	_ring.material_override = _ring_material
	add_child(_ring, false, Node.INTERNAL_MODE_BACK)
	_warn_ring = MeshInstance3D.new()
	_warn_ring.mesh = disc
	_warn_ring.top_level = true
	_warn_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_warn_material = _ring_material.duplicate()
	_warn_ring.material_override = _warn_material
	_warn_ring.visible = false
	add_child(_warn_ring, false, Node.INTERNAL_MODE_BACK)
	var lamp := _lamp()
	if lamp:
		lamp.top_level = true
		lamp.light_color = light_color
	# The hum of its motor (recorded), from the light itself, only while it shines.
	if motor_sound:
		_motor = AudioStreamPlayer3D.new()
		# Final iteration 2: three recorded motors; the default one is swapped for a random one per light.
		var src: AudioStream = motor_sound
		if motor_sound.resource_path.ends_with("red_light_motor_1.mp3"): src = load("res://assets/audio/enemy/red_light_motor_%d.mp3" % (randi() % 3 + 1))
		var s := src.duplicate()
		if s is AudioStreamMP3: (s as AudioStreamMP3).loop = true
		_motor.stream = s
		_motor.volume_db = motor_volume_db
		_motor.unit_size = 3.0
		_motor.max_distance = 16.0
		_motor.bus = "SFX"
		_motor.top_level = true
		add_child(_motor, false, Node.INTERNAL_MODE_BACK)
	_apply_visibility()

## 0..1 for the stealth meter.
func get_threat() -> float:
	return clampf(exposure / exposure_time, 0.0, 1.0) if active else 0.0

func is_chasing() -> bool:
	return false

## World center of the red circle right now, and whether it is shining.
func get_spot() -> Dictionary:
	return {"center": _center, "radius": radius, "lit": _lit and active and _pause_left <= 0.0}

func set_mechanism_active(on: bool) -> void:
	match mechanism_mode:
		"PAUSE": _pause_left = pause_time
		"ENABLE": active = on
		_: active = not on

func reset_state() -> void:
	_clock = 0.0
	_pause_left = 0.0
	exposure = 0.0
	_cooldown = 0.0
	active = _initial_active

func _process(delta: float) -> void:
	if Engine.is_editor_hint(): return
	if not in_active_room:
		exposure = 0.0
		return
	_clock += delta
	_pause_left = maxf(0.0, _pause_left - delta)
	_cooldown = maxf(0.0, _cooldown - delta)
	_update_pattern()
	var shining := active and _lit and _pause_left <= 0.0
	_update_visuals(shining)
	if not shining or not _armed:
		exposure = maxf(0.0, exposure - delta * drain_rate)
		return
	var player := get_tree().get_first_node_in_group("sombra_player") as Node3D
	if player and _player_in_light(player):
		exposure += delta
		if exposure >= exposure_time and _cooldown <= 0.0: _detect(player)
	else:
		exposure = maxf(0.0, exposure - delta * drain_rate)

func _player_in_light(player: Node3D) -> bool:
	if bool(player.get_meta("hidden", false)): return false
	var flat := Vector2(player.global_position.x - _center.x, player.global_position.z - _center.z)
	if flat.length() > radius: return false
	var query := PhysicsRayQueryParameters3D.create(_source, player.global_position + Vector3.UP * 0.8, 1)
	if player is CollisionObject3D: query.exclude = [(player as CollisionObject3D).get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func _detect(player: Node3D) -> void:
	_cooldown = 3.0
	exposure = 0.0
	detected.emit()
	if on_detect == "CATCH":
		get_tree().call_group("sombra_game", "on_player_caught", self)
		return
	var m := get_node_or_null(monster) as SombraMonster
	if m == null:
		var best := INF
		for node in get_tree().get_nodes_in_group("sombra_monster"):
			var d := (node as Node3D).global_position.distance_to(player.global_position)
			if d < best and node.active:
				best = d
				m = node
	if m:
		m.wake(player.global_position)
		m.force_chase()

func _update_pattern() -> void:
	_lit = true
	match pattern:
		"SWEEP":
			_source = global_position
			var period := maxf(0.5, sweep_period)
			var t := fmod(_clock + sweep_offset, period) / period
			# Ping-pong with a short rest at each end, eased so the turn is readable.
			var hold := clampf(sweep_hold / period, 0.0, 0.4)
			var phase := 0.0
			if t < 0.5:
				phase = clampf((t - hold * 0.5) / (0.5 - hold), 0.0, 1.0)
			else:
				phase = 1.0 - clampf((t - 0.5 - hold * 0.5) / (0.5 - hold), 0.0, 1.0)
			phase = phase * phase * (3.0 - 2.0 * phase)
			_center = global_transform * sweep_from.lerp(sweep_to, phase)
			_center.y = floor_y
		"WINDOWS":
			var windows := _windows()
			if windows.is_empty(): return
			var slot := window_time + gap_time
			var cycle := slot * windows.size()
			var t := fmod(_clock, cycle)
			var index := int(t / slot) % windows.size()
			var local := t - index * slot
			var window := windows[index]
			_source = window.global_position
			_center = _floor_hit(window)
			_lit = local < window_time
			_armed = local >= arm_time
			# The warning: the next window's floor spot blinks for `warning_time` before it lights.
			var next_window := windows[(index + 1) % windows.size()]
			_warning = slot - local < warning_time + gap_time and windows.size() > 1
			_warn_center = _floor_hit(next_window)
			for i in range(windows.size()):
				var pane := windows[i].get_node_or_null("Pane") as MeshInstance3D
				if pane == null: continue
				var glow := 0.0
				if i == index and _lit: glow = 1.0
				# The next window flickers just before it takes over: the tell.
				var next := (index + 1) % windows.size()
				if i == next and slot - local < warning_time + gap_time: glow = 0.35 if fmod(_clock * 8.0, 1.0) < 0.5 else 0.05
				_set_pane_glow(pane, glow)
		_:
			_source = global_position
			_center = _floor_hit(self)

func _floor_hit(node: Node3D) -> Vector3:
	var origin := node.global_position
	var dir := -node.global_basis.z
	if dir.y > -0.05: dir.y = -0.05
	var t := (floor_y - origin.y) / dir.y
	return origin + dir * t

func _windows() -> Array[Node3D]:
	var result: Array[Node3D] = []
	for child in get_children():
		if child is Node3D and String(child.name).begins_with("Window"): result.append(child)
	return result

func _set_pane_glow(pane: MeshInstance3D, glow: float) -> void:
	var m := pane.material_override as StandardMaterial3D
	if m == null or not m.has_meta("own"):
		m = StandardMaterial3D.new()
		m.set_meta("own", true)
		m.emission_enabled = true
		pane.material_override = m
	m.albedo_color = light_color * (0.25 + glow)
	m.emission = light_color
	m.emission_energy_multiplier = glow * 4.0

func _update_visuals(shining: bool) -> void:
	if _motor:
		_motor.global_position = _source
		var want := shining and in_active_room
		if want and not _motor.playing: _motor.play()
		elif not want and _motor.playing: _motor.stop()
	if _warn_ring:
		var paused := not active or _pause_left > 0.0
		var blink := fmod(_clock * 5.0, 1.0) < 0.55
		_warn_ring.visible = _warning and not paused and pattern == "WINDOWS"
		_warn_ring.global_transform = Transform3D(Basis.from_scale(Vector3(radius, 1, radius)), _warn_center + Vector3.UP * 0.035)
		_warn_material.albedo_color = Color(light_color.r, light_color.g * 2.0 + 0.2, light_color.b, 0.9 if blink else 0.18)
	if _ring:
		_ring.visible = shining
		_ring.global_transform = Transform3D(Basis.from_scale(Vector3(radius, 1, radius)), _center + Vector3.UP * 0.03)
		var pulse := 0.55 + 0.45 * get_threat()
		_ring_material.albedo_color = Color(light_color.r, light_color.g, light_color.b, pulse)
	# Optional child "Aim": the eye's head (a camera, a lens) turns to look at the red circle.
	var aim := get_node_or_null("Aim") as Node3D
	if aim:
		var look := _center - aim.global_position
		if look.length() > 0.1 and absf(look.normalized().y) < 0.995:
			aim.global_basis = Basis.looking_at(look, Vector3.UP).scaled(aim.global_basis.get_scale())
	var lamp := _lamp()
	if lamp:
		lamp.visible = shining
		var to := _center - _source
		if to.length() > 0.1:
			var up := Vector3.UP if absf(to.normalized().y) < 0.98 else Vector3.FORWARD
			lamp.global_transform = Transform3D(Basis.looking_at(to, up), _source)
			# Range well past the floor: a spot fades toward its range, so the circle stays bright.
			lamp.spot_range = to.length() * 1.6 + 3.0
			lamp.spot_angle = clampf(rad_to_deg(atan(radius / to.length())) + 2.0, 3.0, 60.0)

func _apply_visibility() -> void:
	if _ring: _ring.visible = active
	if _warn_ring and not active: _warn_ring.visible = false
	var lamp := _lamp()
	if lamp: lamp.visible = active

func _lamp() -> SpotLight3D:
	return get_node_or_null("Lamp") as SpotLight3D

static var _ring_tex: Texture2D
static func _ring_texture() -> Texture2D:
	if _ring_tex: return _ring_tex
	var n := 128
	var image := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in range(n):
		for x in range(n):
			var d := Vector2(x - n * 0.5 + 0.5, y - n * 0.5 + 0.5).length() / (n * 0.5)
			var core := clampf(1.0 - d, 0.0, 1.0) * 0.35
			var rim := clampf(1.0 - absf(d - 0.93) / 0.07, 0.0, 1.0)
			image.set_pixel(x, y, Color(1, 1, 1, clampf(core + rim, 0.0, 1.0) * float(d <= 1.0)))
	_ring_tex = ImageTexture.create_from_image(image)
	return _ring_tex
