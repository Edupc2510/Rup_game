extends Node
## Final boss choreography for scenes/sequences/s6_extraction_core.tscn. Child of the main.gd
## root. Each phase belongs to one room; everything it touches is assigned in the Inspector.
##   Phase 1 (presentation): the Extractor watches from behind a grate and chokes the lanterns
##     every `p1_surge_interval` seconds; its searchlight kills on sight (ranged_catch).
##   Phase 2 (puzzles under pressure): it patrols the pump hall and keeps cutting the power.
##   Phase 3 (final chase): it hunts the body through the extraction corridor.
##   Phase 4 (the core): placing the complete star overloads the core, the machine dies and the
##     portal opens (the room is is_final_room with next_sequence = "ending").

@export_group("Phase 1 · Presentation")
@export var p1_room := 1
@export var p1_lanterns: Array[NodePath] = []
@export var p1_surge_interval := 9.0
@export var p1_surge_duration := 2.4
@export_multiline var p1_intro := "Algo enorme respira tras la reja. Su ojo barre la sala: no dejes que te vea."
@export_multiline var p1_surge_message := "La máquina ahoga la luz. Aprovecha los momentos en que vuelve."
@export_group("Phase 2 · Pressure")
@export var p2_room := 2
@export var p2_lanterns: Array[NodePath] = []
@export var p2_surge_interval := 12.0
@export var p2_surge_duration := 1.6
@export_multiline var p2_intro := "La sala de bombas. La máquina camina entre las tuberías."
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
## Final chase to the escape portal (scripts/boss/final_chase.gd), started by the star.
@export var final_chase: NodePath
@export_multiline var p3_intro := "La pared revienta. La máquina entra en la galería. ¡CORRE!"
@export_group("Phase 4 · Core")
@export var p4_room := 4
@export var socket: NodePath
@export var core_monster: NodePath
@export var core_light: NodePath
@export var exit_gate: NodePath
@export var portal: NodePath
## Red detection lights of the core room: they die with the machine.
@export var p4_red_lights: Array[NodePath] = []
@export_multiline var p4_intro := "El corazón de la máquina. Aquí guarda todo lo que ha arrancado."
@export_multiline var finale_message := "La estrella arde. La luz entra en cada engranaje y la máquina se queda sin sombra."
@export_multiline var portal_message := "Donde estaba la máquina, se abre un portal de luz."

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
	if index == p3_room: _arm_chase()

## Phase 3 (iteration 7): the one time the Extractor is truly seen before the end. The gallery is
## quiet until the body crosses `p3_trigger_offset`; then the giant rises at the far end of the
## gallery, its red sensor sweeps the room, and after `p3_show_time` it sinks back into the dark.
## It does not hunt here: the moment is for awe; the danger remains the room's own mechanisms.
func _arm_chase() -> void:
	_chase_armed = true
	_chase_started = false
	var monster := get_node_or_null(p3_monster) as Node3D
	if monster == null: return
	if monster is SombraMonster: (monster as SombraMonster).active = false
	monster.visible = false

func _update_chase() -> void:
	var monster := get_node_or_null(p3_monster) as Node3D
	if monster == null or not is_instance_valid(_game.body): return
	var room: SombraRoom = _game._room()
	if _chase_armed and _game.body.global_position.z < room.get_center_z() + p3_trigger_offset:
		_chase_armed = false
		_chase_started = true
		_appearance(monster)

func _appearance(monster: Node3D) -> void:
	var rest := monster.position
	# The camera lifts its gaze toward it for the moment.
	var room: SombraRoom = _game._room()
	var old_look: float = room.front_camera_look_height
	room.front_camera_look_height = p3_camera_look
	monster.position = rest + Vector3(0, -12.0, 0)
	monster.visible = true
	_game._sfx("monster_growl", 0.0)
	_say(p3_intro, 4.0)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(monster, "position", rest, 3.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(_game, "cinematic_shake", 0.14, 1.6)
	await tw.finished
	_game.cinematic_shake = 0.03
	# It looks around: the sensor sweeps across the gallery.
	var body := monster.get_node_or_null("Body") as Node3D
	if body:
		var look := create_tween()
		look.tween_property(body, "rotation:y", 0.7, p3_show_time * 0.3).set_trans(Tween.TRANS_SINE)
		look.tween_property(body, "rotation:y", -0.7, p3_show_time * 0.4).set_trans(Tween.TRANS_SINE)
		look.tween_property(body, "rotation:y", 0.0, p3_show_time * 0.3).set_trans(Tween.TRANS_SINE)
	await get_tree().create_timer(p3_show_time).timeout
	if not is_inside_tree(): return
	_game._sfx("monster_growl", -4.0)
	var down := create_tween().set_parallel(true)
	down.tween_property(monster, "position", rest + Vector3(0, -14.0, 0), 3.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	down.tween_property(_game, "cinematic_shake", 0.0, 3.0)
	await down.finished
	monster.visible = false
	monster.position = rest
	room.front_camera_look_height = old_look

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
