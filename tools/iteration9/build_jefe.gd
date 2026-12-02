extends "res://tools/iteration9/build_instalacion_2.gd"
## Iteration 9 (authoring): the boss level, «El núcleo de extracción», rebuilt around red light,
## dread and ONE giant. REPLACES rooms 01-03 of scenes/sequences/s6_extraction_core.tscn (their
## Presence nodes are kept); rooms 04 (the core) and 05 (the portal), the final chase and the
## director stay, re-pointed to the new rooms. Rooms 1-3 read LEFT TO RIGHT; room 3 leaves through
## its back door into the core (as before). Edit the result by hand in Godot afterwards.
##   Godot --headless --path . --script res://tools/iteration9/build_jefe.gd
##
## There is only one Extractor in the whole level: Rooms/04_TheCore/Extractor_Core. It is felt in
## rooms 1 and 2 (steps, its shadow, its eyes and windows), rises once in room 3 (BossDirector moves
## it to Aparicion and back) and wakes in the core for the final chase.
##
## Room 1 «La antesala»  the floor broke into its lair at the back left (red glow below). Two of its
##        eyes (old robotic cameras) sweep the way. E lights the lantern; the body pushes the tall
##        crate against the wall beside the fixed one, out of the eyes' reach; the shadow climbs to
##        the lever (the door opens). Every few seconds it chokes the lantern (BossDirector).
## Room 2 «La sala de bombas»  its red windows light the floor in turn: the left wall's release
##        spot, the plate and the way out. Two levers open the door: one on the left wall (lantern
##        lit with E), one on the back wall behind spikes (its lamp only burns while someone stands
##        on the plate; the body pushes a crate over the spikes as a step). A pit at the front.
## Room 3 «La galería»  past the entrance it rises from the pit at the back and looks: its gaze sweeps
##        the gallery and catches whoever is not behind a machine or in a locker. Then it sinks. The
##        shadow pauses the smoke curtain before the back door; the body runs through.

const BOSS_SCENE := "res://scenes/sequences/s6_extraction_core.tscn"
const BOSS_OLD := ["01_Antechamber", "02_PumpHall", "03_ExtractionGallery"]
const BOSS_NEW := ["01_LaAntesala", "02_LaSalaDeBombas", "03_LaGaleria"]
const CONCRETE := "damaged_concrete"
const ALARM := Color(1.0, 0.16, 0.08)
const CORE_COLD := Color(0.62, 0.7, 0.85)

var _presence: Array[Node3D] = []

func _initialize() -> void:
	_parse_args()
	drop_glow = Color(1.0, 0.18, 0.06)
	drop_energy = 2.2
	var scene := (load(BOSS_SCENE) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	scene_owner = scene
	var rooms := scene.get_node("Rooms")
	# Keep the giant's presence (steps behind the walls, its shadow) of the old rooms 1 and 2.
	for k in range(2):
		var old_room := rooms.get_node_or_null(BOSS_OLD[k])
		var p: Node3D = old_room.get_node_or_null("Presence") if old_room else null
		if p:
			old_room.remove_child(p)
			_presence.append(p)
		else:
			var r_new := rooms.get_node_or_null(BOSS_NEW[k])
			_presence.append(r_new.get_node_or_null("Presence") if r_new else null)
			if _presence[k]: _presence[k].get_parent().remove_child(_presence[k])
	for n in BOSS_OLD + BOSS_NEW:
		var old := rooms.get_node_or_null(n)
		if old: old.free()
	var r1 := _antesala(rooms)
	var r2 := _bombas(rooms)
	var r3 := _galeria(rooms)
	rooms.move_child(r1, 0)
	rooms.move_child(r2, 1)
	rooms.move_child(r3, 2)
	r1.set("exit_to", r1.get_path_to(r2.get_node("Entrada/Entry")))
	r2.set("exit_to", r2.get_path_to(r3.get_node("Entrada/Entry")))
	_rewire(scene, r1, r3)
	var out := PackedScene.new()
	var err := out.pack(scene)
	if err != OK: push_error("Could not pack the boss level (%d)" % err)
	else:
		ResourceSaver.save(out, BOSS_SCENE)
		# The gallery curtain is steady until the lever pauses it (0 s = the script default).
		for k in range(3): _write_props(BOSS_SCENE, "Cortina_%d" % k, ["active_time = 0.0", "inactive_time = 0.0"])
		print("  rebuilt rooms 1-3 of ", BOSS_SCENE)
	for p in _presence:
		if p and p.get_parent() == null: p.free()
	scene.free()
	quit(0)

## The director and the giant: one Extractor (the core's) for the whole level.
func _rewire(scene: Node, r1: Node3D, r3: Node3D) -> void:
	var director := scene.get_node("BossDirector")
	var core_monster := scene.get_node("Rooms/04_TheCore/Extractor_Core")
	director.set("p1_lanterns", paths(director, [r1.get_node("Puzzle/Linterna")]))
	director.set("p1_surge_interval", 11.0)
	director.set("p1_surge_duration", 2.0)
	director.set("p1_intro", "Algo enorme respira bajo el suelo roto. Sus ojos cuelgan del techo: que no te vean.")
	director.set("p1_surge_message", "Algo ahoga la luz desde abajo. Aprovecha cuando vuelve.")
	director.set("p2_lanterns", paths(director, []))
	director.set("p2_surge_interval", 9999.0)
	director.set("p2_intro", "La sala de bombas. Sus ventanas se encienden por turnos; sus pasos, detrás de la pared.")
	director.set("p3_monster", director.get_path_to(core_monster))
	director.set("p3_rise_point", director.get_path_to(r3.get_node("Aparicion")))
	director.set("p3_gaze", director.get_path_to(r3.get_node("Mirada")))
	director.set("p3_trigger_offset", 4.5)
	director.set("p3_show_time", 7.0)
	director.set("p3_camera_look", 3.6)
	director.set("p3_intro", "El suelo tiembla. Desde el pozo, algo inmenso se asoma... ¡Escóndete tras las máquinas!")

# =============================================================================================
# Shared pieces
# =============================================================================================
## A room of the core: concrete walls, the floor replaced by the room's own (see _broken_floor).
func _core_room(rooms: Node, room_name: String, cz: float, o: Dictionary) -> Node3D:
	var opts := {"connector": o.get("connector", false), "back_segments": o.get("back", [[-10.0, 10.0]]), "lintels": o.get("lintels", []),
		"spawn": o.get("spawn", Vector3(-8.6, 0.08, 6.2)), "first": o.get("first", false), "wall_mat": pbr(CONCRETE)}
	for key in ["enter_message"]:
		if o.has(key): opts[key] = o[key]
	var r := room(rooms, room_name, cz, opts)
	if not o.get("first", false): _front_boundary(r, Vector2.ZERO)
	return r

## The look of the core's rooms: rusted posts in the corners, trusses and pipes up high, grime, a
## few red emergency lamps (the only colour besides the cold light through the way out).
func _core_dress(r: Node3D, seed: int, exit_at: Vector3, out: Vector3) -> void:
	var g := node3d(r, "Dressing")
	var rust := pbr("rusted_metal")
	for corner in [Vector3(-9.75, 5, 9.7), Vector3(9.75, 5, 9.7), Vector3(-9.72, 5, -9.72), Vector3(9.72, 5, -9.72)]:
		box(g, "CornerPost_%s%s" % ["Front" if corner.z > 0 else "Back", "Left" if corner.x < 0 else "Right"], Vector3(0.45, 10, 0.45), corner, rust)
	for z in [-6.0, 1.0]:
		var truss := inst(g, LIB + "Industrial/kit_girder_truss.tscn", "Truss_%d" % int(z), Vector3(0, 9.0, z)) as Node3D
		truss.scale = Vector3(5.0, 1.0, 1.0)
	var left := inst(g, LIB + "Industrial/kit_pipe_rack.tscn", "PipeRackLeft", Vector3(-9.75, 8.4, 1.0 + seed), 90.0) as Node3D
	left.scale = Vector3(2.0, 1.0, 1.0)
	for k in range(3):
		var grime := inst(g, LIB + "Environment/wall_grime_decal.tscn", "BackGrime_%d" % k, Vector3(-6.0 + k * 6.0, 0.8, -10.0)) as Node3D
		grime.rotation_degrees = Vector3(90, 0, 0)
	# Emergency lamps: small red cages high on the walls, each with a dim red pool.
	for k in range(2):
		var at := Vector3(-6.5 + k * 11.0 - seed, 7.6, -9.7)
		box(g, "AlarmCage_%d" % k, Vector3(0.36, 0.3, 0.22), at, rust)
		ball(g, "AlarmBulb_%d" % k, 0.1, at + Vector3(0, -0.02, 0.12), glow(ALARM, 5.0))
		omni(g, "AlarmGlow_%d" % k, at + Vector3(0, -0.6, 0.8), ALARM, 1.1, 7.0)
	# Cold light through the way out: it shows where to go.
	if exit_at != Vector3.ZERO:
		var light := spot(g, "DoorwayLight", exit_at + out * 2.8 + Vector3(0, 2.7, 0), exit_at - out * 9.0 + Vector3(0, 0, 1.5), CORE_COLD, 12.0, 20.0, 40.0, true)
		light.light_volumetric_fog_energy = 0.6
		light.spot_attenuation = 0.6
		light.shadow_caster_mask = 4294443007
		omni(g, "DoorwayGlow", exit_at + out * 2.0 + Vector3(0, 2.2, 0), CORE_COLD, 3.5, 5.5)
	omni(g, "Fill", Vector3(0, 7.5, 4.0), Color(0.55, 0.6, 0.72), 0.9, 18.0)

## One of its eyes: the robotic camera of the body tutorial, sweeping between two floor points
## (room-local x, z) at its own pace.
func _sweeping_eye(parent: Node3D, eye_name: String, pos: Vector3, from: Vector2, to: Vector2, period: float, offset: float) -> Node3D:
	var e := _eye(parent, eye_name, pos, period, offset)
	e.set("sweep_from", Vector3(from.x - pos.x, -pos.y, from.y - pos.z))
	e.set("sweep_to", Vector3(to.x - pos.x, -pos.y, to.y - pos.z))
	return e

func _put_presence(r: Node3D, index: int, room_number: int, pos: Vector3) -> void:
	if index >= _presence.size() or _presence[index] == null: return
	var p := _presence[index]
	p.owner = null
	r.add_child(p)
	_own(p)
	p.position = pos
	p.set("room", room_number)

# =============================================================================================
# Room 1 — La antesala
# =============================================================================================
func _antesala(rooms: Node) -> Node3D:
	var r := _core_room(rooms, "01_LaAntesala", 0.0, {"first": true, "spawn": Vector3(-8.0, 0.08, 7.4),
		"enter_message": "La antesala del núcleo. El suelo se ha hundido al fondo; abajo, algo brilla en rojo."})
	r.set("exit_side", "RIGHT")
	# The floor broke into its lair at the back left.
	var corners := [Vector2(-10, 10), Vector2(-10, -1.2), Vector2(-4.0, -1.8), Vector2(1.2, -2.6), Vector2(1.8, -10), Vector2(10, -10), Vector2(10, 10)]
	_broken_floor(r, corners, [false, true, true, true, false, false, false], 5)
	var lair := node3d(r, "Guarida")
	particles(lair, "Vapor", Vector3(-4.5, -3.0, -6.0), Color(0.5, 0.42, 0.4, 0.35), 40, 1.4, 25.0, 5.0, 1.6)
	omni(lair, "Brasa", Vector3(-4.5, -2.5, -6.5), ALARM, 3.0, 11.0)
	var p := node3d(r, "Puzzle")
	# Far from the right wall, so its light takes in the lever on the tower: under the first eye.
	lantern(p, "Linterna", Vector3(-1.0, 0.05, 3.0), {"facing": "RIGHT", "lit": false, "interaction": 1, "light_size": 10.0})
	_crate(p, "CajaFija", Vector3(8.2, 0, 3.4), false, false)
	_crate(p, "CajaAlta", Vector3(6.0, 0, 1.6), true, true)
	var door := _barred_gate(r, "Puerta", -6.4)
	door.set("required_inputs", 1)
	var lever := pillar_lever(p, "Palanca", Vector3(6.4, 0, 0.0), true, [door])
	lever.set("projected_wall", "RIGHT")
	lever.set("activation_message", "La puerta enrejada sube. Algo, abajo, se mueve.")
	# Its eyes: one sweeps the way in from the front, one the way out along the right wall.
	var eyes := node3d(r, "Ojos")
	_sweeping_eye(eyes, "Ojo_1", Vector3(-2.5, 4.4, 3.0), Vector2(-2.5, 8.0), Vector2(-2.5, -0.5), 6.0, 0.0)
	_sweeping_eye(eyes, "Ojo_2", Vector3(5.8, 4.4, -3.6), Vector2(2.5, -3.6), Vector2(9.0, -3.6), 6.5, 1.0)
	_side_opening(r, "RIGHT", Vector2(-7.6, -5.2), 3.2, pbr(CONCRETE), "Salida", "industrial", 0)
	_put_presence(r, 0, 1, Vector3(0, 6.0, -9.0))
	_core_dress(r, 0, Vector3(10.2, 0, -6.4), Vector3.RIGHT)
	hint(r, "cover", Vector3(8.4, 0, 5.2), "hint_danger", "Antes de pasar a la sombra, deja el cuerpo donde no llegue la luz roja.", "", 2.4)
	return r

# =============================================================================================
# Room 2 — La sala de bombas
# =============================================================================================
func _bombas(rooms: Node) -> Node3D:
	var r := _core_room(rooms, "02_LaSalaDeBombas", -24.0, {"spawn": Vector3(-8.6, 0.08, 6.2),
		"enter_message": "Sus ventanas rojas se encienden por turnos. Detrás de la pared, pasos."})
	r.set("exit_side", "RIGHT")
	var corners := [Vector2(-10, 10), Vector2(-10, -10), Vector2(10, -10), Vector2(10, 2.2), Vector2(2.4, 3.0), Vector2(-1.6, 2.4), Vector2(-2.2, 10)]
	_broken_floor(r, corners, [false, false, false, true, true, true, false], 9)
	var p := node3d(r, "Puzzle")
	var door := _barred_gate(r, "Puerta", -6.4)
	door.set("required_inputs", 2)
	# Left wall: the lantern (E), two fixed blocks of an old pump, the first lever.
	lantern(p, "LinternaIzquierda", Vector3(-2.5, 0.05, -1.0), {"facing": "LEFT", "lit": false, "interaction": 1, "light_size": 10.0})
	_crate(p, "BloqueBajo", Vector3(-9.1, 0, 0.0), false, false)
	_crate(p, "BloqueAlto", Vector3(-9.1, 0, -1.8), true, false)
	var lever_a := pillar_lever(p, "PalancaA", Vector3(-7.0, 0, -3.3), true, [door])
	lever_a.set("projected_wall", "LEFT")
	lever_a.set("activation_message", "Una palanca. Falta la otra.")
	# Back wall: its lamp burns only while someone stands on the plate.
	var back := lantern(p, "LinternaFondo", Vector3(2.0, 0.05, -4.0), {"facing": "BACK", "lit": false, "interaction": 0, "light_size": 8.0})
	plate(p, "Placa", Vector3(-0.6, 0, -8.4), [back])
	_wall_spikes(p, "Pinchos", Vector3(3.4, 0, -9.6), 2.4, "BACK")
	_crate(p, "Caja", Vector3(3.4, 0, -2.2), false, true)
	var lever_b := pillar_lever(p, "PalancaB", Vector3(5.6, 0, -8.6), false, [door])
	lever_b.set("projected_wall", "BACK")
	lever_b.set("activation_message", "Una palanca. Falta la otra.")
	# Its windows: they light the left release spot, the plate and the way out, in turn.
	red_windows(r, "VentanasRojas", [
		[Vector3(-3.0, 7.0, -9.7), Vector3(-6.6, 0, 1.6)],
		[Vector3(-0.6, 7.0, -9.7), Vector3(-0.6, 0, -8.0)],
		[Vector3(6.0, 7.0, -9.7), Vector3(7.8, 0, -4.6)]],
		{"radius": 2.0, "window_time": 2.6, "gap_time": 0.7, "on_detect": "CATCH", "exposure_time": 0.9, "warning_time": 0.9})
	var entrada := _side_opening(r, "LEFT", Vector2(5.0, 7.4), 3.2, pbr(CONCRETE), "Entrada", "industrial", 1)
	_entry(entrada, Vector3(-8.6, 0.08, 6.2), -90.0)
	_side_opening(r, "RIGHT", Vector2(-7.6, -5.2), 3.2, pbr(CONCRETE), "Salida", "industrial", 3)
	_put_presence(r, 1, 2, Vector3(0, 7.0, -8.6))
	_core_dress(r, 1, Vector3(10.2, 0, -6.4), Vector3.RIGHT)
	hint(r, "windows", Vector3(-7.4, 0, 4.2), "hint_noise", "Sus ventanas se encienden por turnos. Antes de soltar la sombra, mira dónde caerá la siguiente luz.", "", 2.4)
	hint(r, "plate", Vector3(-0.6, 0, -5.6), "hint_plate", "Esa lámpara solo arde mientras alguien pisa la placa.", "", 2.0)
	return r

# =============================================================================================
# Room 3 — La galería
# =============================================================================================
func _galeria(rooms: Node) -> Node3D:
	var cz := -48.0
	# Out through the back (a corridor to the core, as before); in on the left.
	var r := _core_room(rooms, "03_LaGaleria", cz, {"connector": true, "back": [[-10.0, 3.5], [7.5, 10.0]], "lintels": [[3.5, 7.5]],
		"spawn": Vector3(-8.6, 0.08, 6.2), "enter_message": "Una galería de extracción. Al fondo, un pozo sin fondo."})
	r.set("exit_side", "BACK")
	var corners := [Vector2(-10, 10), Vector2(-10, -10), Vector2(-3.0, -10), Vector2(-2.6, -5.6), Vector2(3.2, -5.2), Vector2(3.0, -10),
		Vector2(10, -10), Vector2(10, 5.6), Vector2(2.0, 6.6), Vector2(-5.2, 5.8), Vector2(-5.6, 10)]
	_broken_floor(r, corners, [false, false, true, true, true, false, false, true, true, true, false], 13)
	var well := node3d(r, "Pozo")
	omni(well, "Brasa", Vector3(0.0, -3.0, -8.0), ALARM, 3.5, 12.0)
	particles(well, "Vapor", Vector3(0.0, -3.0, -8.0), Color(0.45, 0.4, 0.4, 0.3), 36, 1.2, 20.0, 5.0, 1.8)
	# Cover from its gaze: machines tall enough to hide behind, and two lockers.
	var cover := node3d(r, "Cobertura")
	for item in [["Maquina_1", Vector3(-6.0, 0, 1.0), 3.0], ["Maquina_2", Vector3(0.0, 0, 0.0), 3.2], ["Maquina_3", Vector3(6.0, 0, 1.0), 3.0]]:
		_machine(cover, item[0], item[1], item[2])
	inst(cover, LIB + "Hiding/locker.tscn", "Taquilla_A", Vector3(-9.3, 0, -2.0), 90.0)
	inst(cover, LIB + "Hiding/locker.tscn", "Taquilla_B", Vector3(9.3, 0, -2.6), -90.0)
	# Where it rises, and its gaze (a red light that only burns while it looks).
	marker(r, "Aparicion", Vector3(0.0, -3.4, -8.6))
	var gaze := inst(r, LIB + "Hazards/red_searchlight.tscn", "Mirada", Vector3(0.0, 6.4, -7.0)) as Node3D
	gaze.set("active", false)
	gaze.set("pattern", "SWEEP")
	gaze.set("on_detect", "CATCH")
	gaze.set("radius", 5.0)
	gaze.set("exposure_time", 0.6)
	gaze.set("sweep_from", Vector3(-7.0, -6.4, 8.0))
	gaze.set("sweep_to", Vector3(7.0, -6.4, 8.0))
	gaze.set("sweep_period", 3.5)
	gaze.set("sweep_hold", 0.4)
	for n in ["Housing", "Lens"]:
		var part := gaze.get_node_or_null(n) as Node3D
		if part: part.visible = false
	# The shadow puzzle at the back left: a fixed crate, the tall crate the body pushes, the lever
	# that pauses the smoke curtain before the back door.
	var p := node3d(r, "Puzzle")
	lantern(p, "LinternaGaleria", Vector3(-6.4, 0.05, -2.0), {"facing": "BACK", "lit": true, "interaction": 0, "light_size": 8.0})
	_crate(p, "CajaFija", Vector3(-7.5, 0, -8.4), false, false)
	_crate(p, "CajaAlta", Vector3(-5.7, 0, -4.4), true, true)
	var curtain := []
	for k in range(3):
		var v := inst(p, LIB + "Hazards/smoke_vent.tscn", "Cortina_%d" % k, Vector3(4.35 + k * 2.3, 0, -6.2)) as Node3D
		v.scale = Vector3(2.3 / 1.8, 1.0, 2.0 / 1.8)
		v.set("size", Vector3(1.8, 3.0, 1.8))
		v.set("blockable_by_crates", false)
		v.set("mechanism_mode", "PAUSE")
		v.set("pause_time", 8.0)
		v.set("death_message", "La cortina de humo no se abre sola: la sombra puede pararla.")
		curtain.append(v)
	var lever := pillar_lever(p, "PalancaHumo", Vector3(-4.0, 0, -8.4), true, curtain)
	lever.set("projected_wall", "BACK")
	lever.set("one_shot", false)
	lever.set("activation_message", "El humo se detiene. ¡Vuelve al cuerpo y corre!")
	var entrada := _side_opening(r, "LEFT", Vector2(5.0, 7.4), 3.2, pbr(CONCRETE), "Entrada", "industrial", 2)
	_entry(entrada, Vector3(-8.6, 0.08, 6.2), -90.0)
	_core_dress(r, 2, Vector3(5.5, 0, -10.2), Vector3.FORWARD)
	hint(r, "hide", Vector3(-7.6, 0, 4.4), "hint_hide", "Si algo te busca con la mirada, ponte detrás de una máquina o métete en una taquilla (E).", "", 2.4)
	return r

## A big machine to hide behind: a block of rusted steel with pipes and a gauge, 2.6 m tall.
func _machine(parent: Node3D, machine_name: String, at: Vector3, width: float) -> void:
	var g := node3d(parent, machine_name, at)
	var rust := pbr("rusted_metal")
	box(g, "Bloque", Vector3(width, 2.6, 1.4), Vector3(0, 1.3, 0), rust, true)
	box(g, "Tapa", Vector3(width + 0.2, 0.16, 1.6), Vector3(0, 2.68, 0), pbr("damaged_concrete"))
	for k in range(int(width / 0.9)):
		cyl(g, "Tubo_%d" % k, 0.1, 0.1, 2.9, Vector3(-width * 0.5 + 0.45 + k * 0.9, 1.45, 0.78), col(IRON, 0.6, 0.8))
	ball(g, "Testigo", 0.07, Vector3(width * 0.35, 2.1, 0.72), glow(ALARM, 3.0))
