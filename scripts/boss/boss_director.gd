extends Node
## Final boss choreography for scenes/sequences/s6_extraction_core.tscn. Child of the main.gd
## root. Each phase belongs to one room; everything it touches is assigned in the Inspector.
## There is ONE Extractor in the level (the core's); the phases move it, never copy it.
##   Phase 1 (the antechamber): felt, not seen; it chokes the lanterns every `p1_surge_interval`
##     seconds; its eyes (red cameras) catch.
##   Phase 2 (the pump hall): its red windows; optional power surges (`p2_lanterns`).
##   Phase 3 (the gallery): it rises once at `p3_rise_point` and looks; its gaze (`p3_gaze`) catches
##     whoever is not in cover; then it sinks and goes back to the core.
##   Phase 4 (the core): placing the complete star opens the way out and the portal and wakes it:
##     the final chase (scripts/boss/final_chase.gd).

@export_group("Phase 1 · Presentation")
@export var p1_room := 1
@export var p1_lanterns: Array[NodePath] = []
@export var p1_surge_interval := 9.0
@export var p1_surge_duration := 2.4
@export_multiline var p1_intro := "Algo enorme respira tras la reja. Su ojo barre la sala: no dejes que te vea."
@export_multiline var p1_surge_message := "The machine smothers the light. Make the most of the moments it comes back."
@export_group("Phase 2 · Pressure")
@export var p2_room := 2
@export var p2_lanterns: Array[NodePath] = []
@export var p2_surge_interval := 12.0
@export var p2_surge_duration := 1.6
@export_multiline var p2_intro := "The pump room. The machine walks among the pipes."
@export_group("Phase 3 · Chase")
@export var p3_room := 3
@export var p3_monster: NodePath
@export var p3_delay := 1.4
## The chase starts when the body goes this far from the room center (toward the back).
@export var p3_trigger_offset := 3.0
## Seconds the machine keeps walking away after a failed search before hunting again.
@export var p3_resume_delay := 3.0
## Seconds the giant stays in sight before it sinks back (phase 3 appearance).
@export var p3_show_time := 7.0
## Height the camera looks at while the giant is in sight (it tilts up to show it).
@export var p3_camera_look := 4.6
## Where the giant rises in the gallery (a Marker3D): there is only ONE Extractor in the level
## (the core's); for its appearance it is brought here and taken back afterwards.
@export var p3_rise_point: NodePath
## Metres below the rise point it comes up from.
@export var p3_rise_depth := 12.0
## Its gaze while it looks (a SombraRedLight, inactive until then): the body must be in cover.
@export var p3_gaze: NodePath
## Final chase to the escape portal (scripts/boss/final_chase.gd), started by the star.
@export var final_chase: NodePath
@export_multiline var p3_intro := "The wall bursts. The machine breaks into the gallery. RUN!"
@export_group("Phase 4 · Core")
@export var p4_room := 4
@export var socket: NodePath
@export var core_monster: NodePath
@export var core_light: NodePath
@export var exit_gate: NodePath
@export var portal: NodePath
## Red detection lights of the core room: they die with the machine.
@export var p4_red_lights: Array[NodePath] = []
@export_multiline var p4_intro := "The heart of the machine. This is where it keeps everything it has torn away."
@export_multiline var finale_message := "The star blazes. The light gets into every gear and the machine is left without a shadow."
@export_multiline var portal_message := "Where the machine stood, a portal of light opens."

var _game: Node
var _room := -1
var _surge_timer := 0.0
var _warned := false
var _first_surge_done := false
var _finale_done := false
var _chase_armed := false
var _chase_started := false
var _resume_timer := 0.0

func _ready() -> void:
	_game = get_parent()
	var s := get_node_or_null(socket)
	if s: s.star_placed.connect(_on_star_placed)
	var p := get_node_or_null(portal) as Node3D
	# A portal with open() (the escape portal) stands dormant in view; an old one starts hidden.
	if p and not p.has_method("open"): p.visible = false
	if _game.has_signal("room_restarted"): _game.room_restarted.connect(_on_room_restarted)
	# One monster: the gallery giant stays out of sight until its moment.
	var m3 := get_node_or_null(p3_monster) as Node3D
	if m3: m3.visible = false

func _process(delta: float) -> void:
	if _game == null or not ("room_index" in _game): return
	if _game.room_index != _room:
		_room = _game.room_index
		_enter(_room)
	if _game.dying: return
	if _room == p1_room: _surges(delta, p1_lanterns, p1_surge_interval, p1_surge_duration)
	elif _room == p2_room: _surges(delta, p2_lanterns, p2_surge_interval, p2_surge_duration)
	elif _room == p3_room: _update_chase()

func _enter(index: int) -> void:
	_surge_timer = 0.0
	_warned = false
	if index == p1_room:
		_say(p1_intro, 5.0)
		_game._sfx("monster_growl", -2.0)
		_surge_timer = p1_surge_interval - 4.0
	elif index == p2_room: _say(p2_intro, 4.0)
	elif index == p3_room: _arm_chase()
	elif index == p4_room: _say(p4_intro, 4.5)

func _on_room_restarted(index: int) -> void:
	_surge_timer = 0.0
	_warned = false
	if index == p3_room:
		_end_appearance()
		_arm_chase()

## Phase 3 (iteration 7, iteration 9): the one time the Extractor is truly seen before the end.
## The gallery is quiet until the body crosses `p3_trigger_offset`; then the giant rises at
## `p3_rise_point`, its gaze (`p3_gaze`, a red light that catches) sweeps the gallery for
## `p3_show_time` — only cover (a machine between it and the body) or a locker saves the body —
## and it sinks back into the dark. It does not walk or hunt here.
func _arm_chase() -> void:
	_chase_armed = true
	_chase_started = false
	var monster := get_node_or_null(p3_monster) as Node3D
	if monster == null: return
	if monster is SombraMonster: (monster as SombraMonster).active = false
	monster.visible = false

var _serial := 0
var _tweens: Array[Tween] = []
var _home := Transform3D()
var _home_saved := false
var _look_saved := -1.0
var _appearing := false

## True while the giant is up in the gallery (rising, looking or sinking).
func is_appearing() -> bool:
	return _appearing

func _gaze(on: bool) -> void:
	var gaze := get_node_or_null(p3_gaze)
	if gaze: gaze.set("active", on)

## Puts everything of an appearance back (a death in the middle of it, or its end).
func _end_appearance() -> void:
	_serial += 1
	for tw in _tweens:
		if tw and tw.is_valid(): tw.kill()
	_tweens.clear()
	_gaze(false)
	var monster := get_node_or_null(p3_monster) as Node3D
	if monster and _home_saved:
		monster.visible = false
		monster.global_transform = _home
		var body := monster.get_node_or_null("Body") as Node3D
		if body: body.rotation.y = 0.0
	if _look_saved >= -0.5 and p3_room - 1 < _game.rooms.size():
		(_game.rooms[p3_room - 1] as SombraRoom).front_camera_look_height = _look_saved
	_look_saved = -1.0
	if _game: _game.cinematic_shake = 0.0
	_appearing = false

func _tween() -> Tween:
	var tw := create_tween()
	_tweens.append(tw)
	return tw

func _update_chase() -> void:
	var monster := get_node_or_null(p3_monster) as Node3D
	if monster == null or not is_instance_valid(_game.body): return
	var room: SombraRoom = _game._room()
	if _chase_armed and _game.body.global_position.z < room.get_center_z() + p3_trigger_offset:
		_chase_armed = false
		_chase_started = true
		_appearance(monster)

func _appearance(monster: Node3D) -> void:
	_serial += 1
	var serial := _serial
	_appearing = true
	if not _home_saved:
		_home = monster.global_transform
		_home_saved = true
	var point := get_node_or_null(p3_rise_point) as Node3D
	var rest := Transform3D(_home.basis, point.global_position) if point else _home
	# The camera lifts its gaze toward it for the moment.
	var room: SombraRoom = _game._room()
	_look_saved = room.front_camera_look_height
	room.front_camera_look_height = p3_camera_look
	monster.global_transform = rest.translated(Vector3(0, -p3_rise_depth, 0))
	monster.visible = true
	_game._sfx("monster_growl", 0.0)
	_say(p3_intro, 4.0)
	var tw := _tween().set_parallel(true)
	tw.tween_property(monster, "global_position:y", rest.origin.y, 3.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(_game, "cinematic_shake", 0.14, 1.6)
	await tw.finished
	if serial != _serial: return
	_game.cinematic_shake = 0.03
	# It looks around: its gaze sweeps the gallery floor, its head turns with it.
	_gaze(true)
	var body := monster.get_node_or_null("Body") as Node3D
	if body:
		var look := _tween()
		look.tween_property(body, "rotation:y", 0.7, p3_show_time * 0.3).set_trans(Tween.TRANS_SINE)
		look.tween_property(body, "rotation:y", -0.7, p3_show_time * 0.4).set_trans(Tween.TRANS_SINE)
		look.tween_property(body, "rotation:y", 0.0, p3_show_time * 0.3).set_trans(Tween.TRANS_SINE)
	await get_tree().create_timer(p3_show_time).timeout
	if not is_inside_tree() or serial != _serial: return
	_gaze(false)
	_game._sfx("monster_growl", -4.0)
	var down := _tween().set_parallel(true)
	down.tween_property(monster, "global_position:y", rest.origin.y - p3_rise_depth - 2.0, 3.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	down.tween_property(_game, "cinematic_shake", 0.0, 3.0)
	await down.finished
	if serial != _serial: return
	_end_appearance()

func _surges(delta: float, lanterns: Array[NodePath], interval: float, duration: float) -> void:
	_surge_timer += delta
	if not _warned and _surge_timer > interval - 1.2:
		_warned = true
		_game._sfx("monster_growl", -3.0)
	if _surge_timer < interval: return
	_surge_timer = 0.0
	_warned = false
	for path in lanterns:
		var lamp := get_node_or_null(path)
		if lamp and lamp.has_method("force_dark"): lamp.force_dark(duration)
	_game._sfx("lantern_off", -2.0)
	if not _first_surge_done:
		_first_surge_done = true
		_say(p1_surge_message, 4.0)

func _on_star_placed() -> void:
	if _finale_done: return
	_finale_done = true
	_say(finale_message, 5.0)
	_game._sfx("star_combine", -2.0)
	_game._sfx("portal_open", -3.0)
	for path in p4_red_lights:
		var red := get_node_or_null(path)
		if red: red.active = false
	var light := get_node_or_null(core_light) as Light3D
	if light:
		light.visible = true
		create_tween().tween_property(light, "light_energy", 16.0, 3.0)
	# The exit opens and, beyond it, the portal wakes; so does the Extractor.
	var gate := get_node_or_null(exit_gate)
	if gate and gate.has_method("open"): gate.open()
	var p := get_node_or_null(portal)
	if p and p.has_method("open"): p.open()
	await get_tree().create_timer(2.2).timeout
	if not is_inside_tree(): return
	var chase := get_node_or_null(final_chase)
	if chase and chase.has_method("begin"): chase.begin()
	else: _say(portal_message, 6.0)

func _say(text: String, seconds: float) -> void:
	if text != "": _game._show_message(text, seconds)
