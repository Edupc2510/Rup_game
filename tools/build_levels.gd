extends "res://tools/builder_base.gd"
## AUTHORING TOOL — writes the first version of every sequence scene in scenes/sequences/.
## After that, the scenes are edited by hand in Godot: geometry, lights, props and puzzle pieces
## are ordinary nodes. Re-running does NOT overwrite them (use -- --force only to start over).
##   Godot --headless --path . --script res://tools/build_levels.gd

const SEQ := "res://scenes/sequences/"
const ROOM_SCRIPT := "res://scripts/library/sombra_room.gd"
const MAIN_SCRIPT := "res://scripts/main.gd"
const AMBER := Color(1.0, 0.68, 0.38)
const COLD := Color(0.55, 0.65, 0.8)
const IRON := Color(0.1, 0.1, 0.11)

func _initialize() -> void:
	_parse_args()
	# The live shadow tutorial is the hand-made 2D scene; this only rebuilds the old 3D backup.
	build("res://archive/shadow_tutorial_3d/s1_shadow_tutorial_3d.tscn", _s1_shadow_tutorial)
	build(SEQ + "s2_body_tutorial.tscn", _s2_body_tutorial)
	build(SEQ + "s2b_interaction_tutorial.tscn", _s2b_interaction_tutorial)
	build(SEQ + "s3_underground_hub.tscn", _s3_hub)
	build(SEQ + "s4_installation_1.tscn", _s4_installation_1)
	build(SEQ + "s5_installation_2.tscn", _s5_installation_2)
	build(SEQ + "s6_extraction_core.tscn", _s6_extraction_core)
	print("Levels done.")
	quit(0)

# =============================================================================================
# Shared pieces
# =============================================================================================
func look(parent: Node, env_path: String = "res://materials/environment/sombra_environment.tres") -> void:
	var group := node3d(parent, "Look")
	var env := WorldEnvironment.new()
	env.environment = load(env_path)
	add(group, env, "WorldEnvironment")
	inst(group, LIB + "Environment/cinematic_overlay.tscn", "CinematicOverlay")

func hint(parent: Node, id: String, pos: Vector3, drawing: String, caption: String, learned: String, radius: float = 3.5) -> Node:
	var h := inst(parent, LIB + "Tutorial/hint_note.tscn", "Hint_" + id, pos)
	h.set("hint_id", id)
	h.set("drawing", load("res://assets/hints/%s.png" % drawing))
	h.set("caption", caption)
	h.set("learned_action", learned)
	h.set("radius", radius)
	return h

## A 20x20 SombraRoom centered at z = cz (see docs/LEVEL_EDITOR_GUIDE.md for the rules).
func room(parent: Node, room_name: String, cz: float, o: Dictionary = {}) -> Node3D:
	var r := with_script(Node3D.new(), ROOM_SCRIPT) as Node3D
	r.position = Vector3(0, 0, cz)
	add(parent, r, room_name)
	r.set("spawn_offset", o.get("spawn", Vector3(0, 0.08, 7.0)))
	r.set("camera_mode", "FRONT")
	for key in ["enter_message", "is_final_room", "exit_message", "next_sequence", "shadow_allowed", "no_shadow_message",
			"release_on_left", "release_on_back", "release_on_right", "blocked_release_message", "camera_mode"]:
		if o.has(key): r.set(key, o[key])
	inst(r, LIB + "Environment/stone_floor.tscn", "RoomFloor")
	var wall_mat: Material = o.get("wall_mat", pbr("aged_plaster_wall"))
	var left := box(r, "LeftReceiver", Vector3(0.5, 10, 20), Vector3(-10.25, 5, 0), wall_mat, true)
	left.set_meta("receiver_wall", "LEFT")
	var right := box(r, "RightReceiver", Vector3(0.5, 10, 20), Vector3(10.25, 5, 0), wall_mat, true)
	right.set_meta("receiver_wall", "RIGHT")
	var divider: bool = o.get("divider", true)
	var segments: Array = o.get("back_segments", [[-10.0, 3.5], [7.5, 10.0]])
	var lintels: Array = o.get("lintels", [[3.5, 7.5]])
	var i := 0
	for seg in segments:
		var piece := box(r, "BackReceiver_%d" % i, Vector3(seg[1] - seg[0], 10, 0.5), Vector3((seg[0] + seg[1]) * 0.5, 5, -10.25), wall_mat, true)
		piece.set_meta("receiver_wall", "BACK")
		if divider: piece.set_meta("room1_divider", true)
		i += 1
	for seg in lintels:
		var lintel := box(r, "BackLintel_%d" % i, Vector3(seg[1] - seg[0], 3, 0.5), Vector3((seg[0] + seg[1]) * 0.5, 8.5, -10.25), wall_mat, true)
		lintel.set_meta("receiver_wall", "BACK")
		if divider: lintel.set_meta("room1_divider", true)
		i += 1
	box(r, "LowVaultCeiling", Vector3(20.5, 0.75, 20.5), Vector3(0, 10.4, 0), col(Color(0.07, 0.07, 0.08)))
	for k in range(5): box(r, "CeilingCrossBeam_%d" % k, Vector3(20.2, 0.18, 0.3), Vector3(0, 9.98, -8 + k * 4), pbr("rusted_metal"))
	var cornice := box(r, "BackCornice", Vector3(20, 0.18, 0.32), Vector3(0, 9.65, -9.55), pbr("rusted_metal"))
	cornice.set_meta("receiver_wall", "BACK")
	if divider: cornice.set_meta("room1_divider", true)
	if o.get("first", false): solid(r, "FrontCameraBoundary", Vector3(20.5, 10, 0.3), Vector3(0, 5, 10.4))
	if o.get("connector", true):
		inst(r, LIB + "Environment/stone_floor_connector.tscn", "ExitConnectorFloor", Vector3(0, 0, -12))
		box(r, "ConnectorRailLeft", Vector3(0.5, 10, 4), Vector3(-10.25, 5, -12), wall_mat, true)
		box(r, "ConnectorRailRight", Vector3(0.5, 10, 4), Vector3(10.25, 5, -12), wall_mat, true)
	if o.get("backstop", false): solid(r, "ExitBackstop", Vector3(20, 10, 0.3), Vector3(0, 5, -14.2))
	inst(r, LIB + "Props/dust_motes.tscn", "DustMotes", Vector3(0, 4.6, 0))
	return r

func door(r: Node3D, door_name: String = "ExitDoor") -> Node:
	var d := inst(r, LIB + "Gates/sealed_door.tscn", door_name, Vector3(5.5, 0, -9.8))
	d.set_meta("keep_in_shadow_view", true)
	return d

func lantern(r: Node3D, lantern_name: String, pos: Vector3, props: Dictionary) -> Node:
	return inst(r, LIB + "Static_Lanterns/static_lantern.tscn", lantern_name, pos, 0.0, props)

func crate(r: Node3D, crate_name: String, pos: Vector3, tall: bool = false) -> Node:
	return inst(r, LIB + ("Movable_Boxes/movable_crate_tall.tscn" if tall else "Movable_Boxes/movable_crate.tscn"), crate_name, pos)

## A pillar lever on a post (tall: lever at 3.9 m; short: 0.9 m), targets assigned.
func pillar_lever(r: Node3D, lever_name: String, pos: Vector3, tall: bool, targets: Array) -> Node:
	inst(r, LIB + ("Levers/lever_tower.tscn" if tall else "Levers/machine_stand.tscn"), lever_name + "_Post", Vector3(pos.x, 0, pos.z), 0.0 if absf(pos.x) < 9.0 else 90.0)
	var lever := inst(r, LIB + "Levers/pillar_lever.tscn", lever_name, Vector3(pos.x, 3.9 if tall else 0.9, pos.z))
	lever.set("targets", paths(lever, targets))
	return lever

func plate(r: Node3D, plate_name: String, pos: Vector3, targets: Array) -> Node:
	var p := inst(r, LIB + "Levers/pressure_plate.tscn", plate_name, pos)
	p.set("targets", paths(p, targets))
	return p

func monster(parent: Node, monster_name: String, pos: Vector3, rot_y: float, props: Dictionary) -> Node:
	return inst(parent, LIB + "Enemy/extractor.tscn", monster_name, pos, rot_y, props)

func room_light(r: Node3D, light_name: String, pos: Vector3, color: Color, energy: float, light_range: float) -> void:
	omni(r, light_name, pos, color, energy, light_range)

# =============================================================================================
# SEQUENCE 1 — Shadow tutorial: the factory wall
# =============================================================================================
func _s1_shadow_tutorial() -> Node:
	var s := begin(Node3D.new(), "ShadowTutorial", "res://archive/shadow_tutorial_3d/scripts/shadow_runner.gd")
	s.set("start_x", 2.0)
	look(s)
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-38, 28, 0)
	moon.light_color = COLD
	moon.light_energy = 0.5
	moon.shadow_enabled = true
	add(s.get_node("Look"), moon, "Moonlight")
	# ---- Architecture: the long factory wall (receiver plane z = 0) and what surrounds it.
	var arch := node3d(s, "Architecture")
	var concrete := pbr("damaged_concrete")
	var rust := pbr("rusted_metal")
	for k in range(9):
		var x0 := -14.0 + k * 24.0
		box(arch, "FactoryWall_%d" % k, Vector3(24, 16, 1.0), Vector3(x0 + 12.0, 1.5, -0.5), pbr("aged_plaster_wall"))
		box(arch, "Pilaster_%d" % k, Vector3(0.9, 16, 0.5), Vector3(x0, 1.5, -0.15), concrete)
		box(arch, "Gutter_%d" % k, Vector3(24, 0.4, 0.6), Vector3(x0 + 12.0, 9.6, -0.1), rust)
	# Floor in front of the wall, broken where the wall has pits (the shadow falls there).
	var floor_spans := [[-14.0, 56.0], [79.0, 142.0], [164.0, 176.0], [186.0, 202.0]]
	var f := 0
	for span in floor_spans:
		box(arch, "Floor_%d" % f, Vector3(span[1] - span[0], 1.0, 12.0), Vector3((span[0] + span[1]) * 0.5, -0.5, 6.0), pbr("stained_concrete_floor"))
		f += 1
	for pit in [[56.0, 79.0], [142.0, 164.0], [176.0, 186.0]]:
		box(arch, "PitDark_%d" % int(pit[0]), Vector3(pit[1] - pit[0], 0.2, 12.0), Vector3((pit[0] + pit[1]) * 0.5, -7.0, 6.0), ink(Color(0, 0, 0, 1)))
	# Far factory silhouettes above the wall.
	var far := node3d(s, "FarFactory")
	for k in range(10):
		var x := -10.0 + k * 22.0
		cyl(far, "Chimney_%d" % k, 1.6, 2.4, 34.0 + (k % 3) * 8.0, Vector3(x, 10.0, -30.0 - (k % 2) * 12.0), col(Color(0.05, 0.055, 0.065)))
		box(far, "Shed_%d" % k, Vector3(16, 14 + (k % 4) * 3, 10), Vector3(x + 9.0, 4.0, -22.0), col(Color(0.045, 0.05, 0.06)))
	omni(far, "FurnaceGlow", Vector3(90, 12, -24), Color(1.0, 0.35, 0.15), 6.0, 40.0)
	# Foreground: pipes and gears that frame the view (never between camera and the shadow path).
	var fg := node3d(s, "Foreground")
	for k in range(6):
		var x := 18.0 + k * 34.0
		cyl(fg, "ForegroundPipe_%d" % k, 0.35, 0.35, 18.0, Vector3(x, 4.0, 8.5), rust)
		inst(fg, LIB + "Industrial/gear_wheel.tscn", "Gear_%d" % k, Vector3(x + 9.0, 1.6, 3.5), 0.0)
	# The body: limp on the floor in the first light. The shadow leaves without it.
	var body := inst(s, "res://assets/main_character.glb", "InertBody", Vector3(0.6, 0.15, 2.2))
	(body as Node3D).rotation_degrees = Vector3(-78, 20, 0)
	# ---- Gameplay: lit areas, silhouettes, levers, hazards, checkpoints, chase, exit.
	# Lit areas side by side: the whole route is lit. The challenge is the ground itself — holes
	# (lit areas without floor) between solid stretches, girders over the pits, spikes.
	var lights := node3d(s, "LitAreas")
	var areas := [
		[3.0, 14.0, true], [16.0, 12.0, true], [23.25, 2.5, false], [31.25, 13.5, true], [39.25, 2.5, false],
		[48.25, 15.5, true], [67.5, 23.0, false], [89.5, 21.0, true],
		[112.0, 24.0, true], [125.0, 2.0, false], [134.0, 16.0, true], [153.0, 22.0, false], [170.0, 12.0, true], [181.0, 10.0, false]]
	for k in range(areas.size()):
		var a: Array = areas[k]
		var lamp := inst(lights, "res://archive/shadow_tutorial_3d/library/Runner/runner_lamp.tscn", "Lamp_%02d" % k, Vector3(a[0], 0, 0))
		lamp.set("size", Vector2(a[1], 8.0))
		lamp.set("has_floor", a[2])
	var casters := node3d(s, "Silhouettes")
	var c := 0
	for item in [[8.0, 0.0, false], [12.2, 0.0, false], [14.6, 0.0, true], [47.4, 0.0, false], [108.0, 0.0, false], [117.0, 0.0, false]]:
		inst(casters, "res://archive/shadow_tutorial_3d/library/Runner/" + ("runner_crate_tall.tscn" if item[2] else "runner_crate.tscn"), "Crate_%02d" % c, Vector3(item[0], item[1], 1.8))
		c += 1
	var g := 0
	for item in [[30.0, 1.4], [59.0, 0.4], [63.5, 1.2], [67.5, 0.6], [71.5, 1.8], [75.5, 0.8], [145.0, 0.4], [149.0, 1.0], [153.0, 0.4], [157.0, 1.2], [161.0, 0.6]]:
		inst(casters, "res://archive/shadow_tutorial_3d/library/Runner/runner_girder.tscn", "Girder_%02d" % g, Vector3(item[0], item[1], 1.2))
		g += 1
	var shutter_a := inst(casters, "res://archive/shadow_tutorial_3d/library/Runner/runner_shutter.tscn", "Shutter_A", Vector3(52.0, 0, 0.6))
	var shutter_b := inst(casters, "res://archive/shadow_tutorial_3d/library/Runner/runner_shutter.tscn", "Shutter_B", Vector3(138.0, 0, 0.6))
	# Lever stands: the machines the levers sit on. Their silhouettes are drawn (not solid).
	for item in [["StandA", 48.0, 2.9], ["StandB", 134.0, 0.6]]:
		var stand := inst(casters, "res://archive/shadow_tutorial_3d/library/Runner/runner_crate.tscn", item[0], Vector3(item[1], 0, 1.4))
		stand.set("size", Vector2(0.7, item[2]))
		stand.set("solid", false)
	var levers := node3d(s, "Levers")
	var lever_a := inst(levers, "res://archive/shadow_tutorial_3d/library/Runner/runner_lever.tscn", "Lever_A", Vector3(48.0, 3.2, 0.0))
	lever_a.set("targets", paths(lever_a, [shutter_a]))
	lever_a.set("activation_message", "La persiana de hierro sube con un chirrido.")
	var lever_b := inst(levers, "res://archive/shadow_tutorial_3d/library/Runner/runner_lever.tscn", "Lever_B", Vector3(134.0, 1.0, 0.0))
	lever_b.set("targets", paths(lever_b, [shutter_b]))
	lever_b.set("activation_message", "¡Sigue!")
	var hazards := node3d(s, "Hazards")
	inst(hazards, LIB + "Hazards/wall_spikes.tscn", "Spikes_A", Vector3(87.5, 0, 0)).set("size", Vector3(2.0, 0.7, 1.4))
	inst(hazards, LIB + "Hazards/wall_spikes.tscn", "Spikes_A2", Vector3(94.5, 0, 0)).set("size", Vector3(2.0, 0.7, 1.4))
	inst(hazards, LIB + "Hazards/wall_spikes.tscn", "Spikes_B", Vector3(114.2, 0, 0)).set("size", Vector3(2.0, 0.7, 1.4))
	inst(hazards, LIB + "Hazards/wall_spikes.tscn", "Spikes_C", Vector3(130.0, 0, 0)).set("size", Vector3(2.0, 0.7, 1.4))
	var events := node3d(s, "Events")
	for x in [25.0, 55.0, 80.0, 101.0, 126.0, 141.5, 164.5]:
		inst(events, "res://archive/shadow_tutorial_3d/library/Runner/runner_marker.tscn", "Checkpoint_%d" % int(x), Vector3(x, 0, 0))
	var chase := inst(events, "res://archive/shadow_tutorial_3d/library/Runner/runner_marker.tscn", "ChaseStart", Vector3(104.0, 0, 0))
	chase.set("kind", 1)
	chase.set("text", "Un rugido metálico a tu espalda. Algo enorme ha visto la sombra. ¡CORRE!")
	var msg := inst(events, "res://archive/shadow_tutorial_3d/library/Runner/runner_marker.tscn", "FactoryMessage", Vector3(40.0, 0, 0))
	msg.set("kind", 2)
	msg.set("text", "Más adelante, la fábrica respira. Algo se mueve en la oscuridad.")
	var exit := inst(events, "res://archive/shadow_tutorial_3d/library/Runner/runner_marker.tscn", "TheHole", Vector3(181.0, 0, 0))
	exit.set("kind", 3)
	exit.set("width", 10.0)
	exit.set("text", "El suelo se abre bajo la sombra. Todo cae... muy hondo.")
	exit.set("next_sequence", "body_tutorial")
	inst(s, "res://archive/shadow_tutorial_3d/library/Enemy/extractor_silhouette.tscn", "MonsterSilhouette", Vector3(-30, 0, 0.05))
	# The end of the wall: a collapse closes the way, the only way left is down the hole.
	var world := node3d(s, "ShadowWorld")
	var shade := ink(Color(0.035, 0.04, 0.065, 1.0))
	box(world, "EndRubble", Vector3(16, 14, 0.05), Vector3(194, 2.5, 0.06), shade)
	for k in range(5):
		box(world, "RubbleShard_%d" % k, Vector3(1.6 + k * 0.4, 1.2, 0.05), Vector3(186.4 + k * 0.3, 2.0 + k * 1.7, 0.06), shade, false, Vector3(0, 0, 25.0 - k * 17.0))
	omni(world, "HoleGlow", Vector3(181, -5, 2), Color(1.0, 0.6, 0.3), 5.0, 9.0)
	particles(world, "FallingDust", Vector3(181, 4, 0.5), Color(0.9, 0.85, 0.75, 0.35), 30, 0.2, 10.0, 3.0, 0.08)
	var hints := node3d(s, "Hints")
	hint(hints, "shadow_move", Vector3(3, 1, 0), "hint_move", "A / D para mover la sombra por la luz", "move_right", 4.0)
	hint(hints, "shadow_jump", Vector3(6.5, 1, 0), "hint_jump", "ESPACIO para saltar sobre las sombras de los objetos", "jump", 2.6)
	hint(hints, "light", Vector3(20.5, 1, 0), "hint_jump", "El suelo de sombra se rompe. Salta antes del borde.", "", 3.0)
	hint(hints, "lever", Vector3(46.5, 1.5, 0), "hint_lever", "E junto a una palanca para accionarla", "interact", 3.0)
	hint(hints, "fall", Vector3(55.0, 1, 0), "hint_jump", "Si no alcanzas una plataforma, caes. Calcula el salto.", "", 3.0)
	hint(hints, "danger", Vector3(84.0, 1, 0), "hint_danger", "Los pinchos desgarran la sombra: sáltalos", "", 3.5)
	hint(hints, "the_hole", Vector3(172.0, 1, 0), "hint_jump", "El camino se derrumba. Solo queda dejarse caer.", "", 3.5)
	return s

## A low wall of machinery across the room at local z, wall to wall, open only at `gaps`
## ([x_from, x_to] pairs). Each gap is where a smoke vent or pipe guards the way.
func machine_row(r: Node3D, row_name: String, z: float, gaps: Array, height: float = 1.3) -> void:
	var cuts: Array = [-10.0]
	for gap in gaps: cuts.append_array([gap[0], gap[1]])
	cuts.append(10.0)
	var rust := pbr("rusted_metal")
	for i in range(0, cuts.size(), 2):
		var x0: float = cuts[i]
		var x1: float = cuts[i + 1]
		if x1 - x0 < 0.05: continue
		box(r, "%s_%d" % [row_name, i / 2], Vector3(x1 - x0, height, 1.0), Vector3((x0 + x1) * 0.5, height * 0.5, z), rust, true)
		for k in range(int((x1 - x0) / 2.5)):
			cyl(r, "%s_%d_Pipe%d" % [row_name, i / 2, k], 0.12, 0.12, height + 0.6, Vector3(x0 + 1.2 + k * 2.5, (height + 0.6) * 0.5, z + 0.55), col(IRON, 0.6, 0.8))

## Red detection windows: `windows` = [[window position, floor point it lights], ...] in the
## room's local space. Each window is a node you can move/rotate in the editor afterwards.
func red_windows(r: Node3D, light_name: String, windows: Array, props: Dictionary = {}) -> Node:
	var light := with_script(Node3D.new(), "res://scripts/library/sombra_red_light.gd") as Node3D
	add(r, light, light_name)
	light.set("pattern", "WINDOWS")
	light.set("floor_y", 0.0)
	for key in props: light.set(key, props[key])
	var lamp := SpotLight3D.new()
	lamp.light_color = Color(1.0, 0.08, 0.05)
	lamp.light_energy = 10.0
	lamp.light_volumetric_fog_energy = 3.0
	lamp.shadow_enabled = true
	add(light, lamp, "Lamp")
	for i in range(windows.size()):
		var at: Vector3 = windows[i][0]
		var target: Vector3 = windows[i][1]
		var window := Node3D.new()
		window.transform = Transform3D(Basis.looking_at(target - at, Vector3.UP), at)
		add(light, window, "Window%d" % i)
		# The window itself is architecture: a deep concrete opening with bars, upright in the
		# wall (the aim node above is tilted). Inside, the machine's eye glows when it looks out.
		var frame := inst(light, LIB + "Industrial/kit_observation_window.tscn", "Frame_%d" % i, at + Vector3(0, -0.8, -0.05))
		if absf(at.x) > 9.0: (frame as Node3D).rotation_degrees.y = 90.0 if at.x < 0.0 else -90.0
		var pane := ball(window, "Pane", 0.22, Vector3(0, 0, 0.35), glow(Color(1.0, 0.1, 0.06), 0.4))
		pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return light

## Shared composition layers of a room (level-1 standard): a foreground railing at the camera edge
## with the entrance left open, corner posts, ceiling trusses with warm hanging lamps, high pipe
## racks on the side walls, grime on the back wall and floor seams.
func dress_room(r: Node3D, o: Dictionary = {}) -> void:
	var d := node3d(r, "Dressing")
	var rust := pbr("rusted_metal")
	var gap: float = o.get("entrance_x", 5.5)
	if o.get("foreground", true):
		for k in range(10):
			var x := -9.0 + k * 2.0
			if absf(x - gap) < 2.6: continue
			inst(d, LIB + "Environment/iron_railing.tscn", "ForeRail_%d" % k, Vector3(x, 0, 9.75))
	for x in [-9.7, 9.7]:
		box(d, "CornerPost_%d" % int(x), Vector3(0.5, 10, 0.6), Vector3(x, 5, 9.6), rust, true)
	for z in [-6.5, 0.0, 6.5]:
		var truss := inst(d, LIB + "Industrial/kit_girder_truss.tscn", "Truss_%d" % int(z), Vector3(0, 8.9, z), 0.0)
		(truss as Node3D).scale = Vector3(5.0, 1.0, 1.0)
	for p in o.get("lamps", [Vector3(-4.5, 9.8, 4.0), Vector3(5.0, 9.8, -2.0)]):
		inst(d, LIB + "Props/hanging_lamp.tscn", "HangingLamp_%d_%d" % [int(p.x), int(p.z)], p)
		omni(d, "LampPool_%d_%d" % [int(p.x), int(p.z)], p + Vector3(0, -3.0, 0), Color(1.0, 0.72, 0.45), 2.6, 9.0)
	# Motivated cold light (the 'ambience' reference, like demo level 1): a shaft through a crack in
	# the vault and a high side window. Both cast real shadows on the FLOOR (trusses, rows, crates,
	# the body) and never on the receiver walls, so lantern squares stay the only places to cast.
	var shaft: Vector3 = o.get("shaft", Vector3(-3.0, 9.7, 1.0))
	if shaft != Vector3.ZERO:
		var s := spot(d, "CeilingCrackShaft", shaft, Vector3(shaft.x + 0.8, 0.0, shaft.z + 0.6), Color(0.68, 0.78, 1.0), 22.0, 13.0, 22.0, true)
		s.light_volumetric_fog_energy = 1.4
		s.spot_angle_attenuation = 2.2
	var window: Vector3 = o.get("window", Vector3(-9.4, 7.2, -3.0))
	if window != Vector3.ZERO:
		var target := Vector3(window.x * 0.15, 0.0, window.z + 3.5)
		var w := spot(d, "HighWindowKey", window, target, Color(0.62, 0.72, 0.95), 14.0, 22.0, 30.0, true)
		w.light_volumetric_fog_energy = 0.7
		w.spot_angle_attenuation = 1.4
	if o.get("side_pipes", true):
		var left := inst(d, LIB + "Industrial/kit_pipe_rack.tscn", "PipeRackLeft", Vector3(-9.75, 8.2, 2.0), 90.0)
		(left as Node3D).scale = Vector3(2.2, 1.0, 1.0)
		var right := inst(d, LIB + "Industrial/kit_pipe_rack.tscn", "PipeRackRight", Vector3(9.75, 8.2, -2.0), -90.0)
		(right as Node3D).scale = Vector3(2.2, 1.0, 1.0)
	for k in range(3):
		var grime := inst(d, LIB + "Environment/wall_grime_decal.tscn", "BackGrime_%d" % k, Vector3(-6.0 + k * 6.0, 0.8, -10.0))
		(grime as Node3D).rotation_degrees = Vector3(90, 0, 0)
	for k in range(4):
		box(d, "FloorSeam_%d" % k, Vector3(20, 0.012, 0.05), Vector3(0, 0.006, -7.5 + k * 5.0), col(Color(0.05, 0.05, 0.05)))

## A small scene that tells a story: who worked or lived here. Placed by hand per room.
func vignette(r: Node3D, kind: String, pos: Vector3, rot_y: float = 0.0) -> void:
	var v := node3d(r, "Vignette_%s_%d_%d" % [kind, int(pos.x), int(pos.z)], pos, Vector3(0, rot_y, 0))
	match kind:
		"workshop":
			inst(v, LIB + "Props/workbench.tscn", "Workbench")
			inst(v, LIB + "Props/bench_vice.tscn", "Vice", Vector3(-0.7, 1.5, 0.0))
			inst(v, LIB + "Props/oil_tin.tscn", "OilTin", Vector3(0.8, 1.5, 0.1))
			inst(v, LIB + "Props/pipe_wrench.tscn", "Wrench", Vector3(0.2, 1.5, 0.2), 30.0)
			inst(v, LIB + "Props/sledgehammer.tscn", "Sledgehammer", Vector3(1.5, 0, 0.5), 70.0)
		"machine":
			inst(v, LIB + "Industrial/kit_machine_press.tscn", "Press")
			inst(v, LIB + "Industrial/kit_control_cabinet.tscn", "Cabinet", Vector3(2.0, 0, 0.3))
			omni(v, "IndicatorGlow", Vector3(0.7, 1.4, -1.2), Color(1.0, 0.2, 0.1), 0.6, 3.0)
		"boiler":
			inst(v, LIB + "Industrial/kit_boiler_tank.tscn", "Boiler")
			inst(v, LIB + "Props/oil_tin.tscn", "OilTin", Vector3(1.2, 0, 0.6))
			inst(v, LIB + "Props/oil_tin.tscn", "OilTin2", Vector3(1.4, 0, 0.1), 40.0)
		"storage":
			inst(v, LIB + "Props/old_shelf.tscn", "Shelf")
			inst(v, LIB + "Props/cardboard_box.tscn", "Box", Vector3(1.3, 0, 0.4))
			inst(v, LIB + "Props/cardboard_box.tscn", "Box2", Vector3(1.3, 0.62, 0.4), 15.0)
			inst(v, LIB + "Props/vintage_suitcases.tscn", "Suitcases", Vector3(-2.0, 0, 0.3))

func smoke_vent(r: Node3D, vent_name: String, pos: Vector3, width: float, on: float, off: float, offset: float = 0.0, props: Dictionary = {}) -> Node:
	var v := inst(r, LIB + "Hazards/smoke_vent.tscn", vent_name, pos)
	v.set("size", Vector3(width, 3.0, 1.8))
	v.set("active_time", on)
	v.set("inactive_time", off)
	v.set("cycle_offset", offset)
	for key in props: v.set(key, props[key])
	return v

# =============================================================================================
# SEQUENCE 2 — Body tutorial: smoke is the body's enemy (lit cave, smoke conduits, storeroom)
# =============================================================================================
func _s2_body_tutorial() -> Node:
	var s := begin(Node3D.new(), "BodyTutorial", MAIN_SCRIPT)
	s.set("show_start_screen", false)
	var rooms := node3d(s, "Rooms")
	var stone := col(Color(0.2, 0.19, 0.18), 0.98)
	# ---- Room A: the lit cave. Walk, push, plate, no jumping, the first smoke vent.
	var a := room(rooms, "A_LitCave", 0.0, {"first": true, "shadow_allowed": false, "wall_mat": pbr("aged_stone"), "camera_mode": "FRONT",
		"enter_message": "Caíste muy hondo. Al tocar el suelo, la sombra volvió a coserse al cuerpo."})
	for k in range(6):
		box(a, "Boulder_%d" % k, Vector3(2.2 + k % 3, 1.6 + (k % 2), 2.0), Vector3(-8.6 + (k % 2) * 17.2, 0.8, 6.0 - k * 2.6), stone, true, Vector3(0, k * 23.0, 7))
	for k in range(8):
		cyl(a, "Stalactite_%d" % k, 0.3, 0.0, 2.0 + (k % 3), Vector3(-7 + k * 2.0, 9.0, -6 + (k % 4) * 3.0), stone)
	box(a, "Rubble", Vector3(3.0, 0.8, 2.6), Vector3(-3.6, 0.4, 8.4), stone, false, Vector3(0, 20, 6))
	spot(a, "FallShaftLight", Vector3(-1.5, 9.8, 7.0), Vector3(-1.5, 0, 7.0), Color(0.9, 0.9, 1.0), 6.0, 14.0, 30.0, true)
	room_light(a, "CaveLight_1", Vector3(-5, 6, 2), AMBER, 4.8, 17.0)
	room_light(a, "CaveLight_2", Vector3(5, 6, -4), AMBER, 4.8, 17.0)
	room_light(a, "CaveLight_3", Vector3(0, 7, 6), Color(1.0, 0.85, 0.65), 3.5, 16.0)
	var door_a := door(a)
	crate(a, "Crate", Vector3(-4, 0, 3))
	plate(a, "Plate", Vector3(-4, 0, -4), [door_a])
	cyl(a, "LowPipe", 0.4, 0.4, 7.4, Vector3(6.25, 0.4, -1.0), pbr("rusted_metal"), Vector3(0, 0, 90), true)
	smoke_vent(a, "FirstVent", Vector3(5.5, 0, -7.6), 4.2, 1.8, 2.6)
	hint(a, "move", Vector3(0, 0, 6.5), "hint_move", "W A S D para caminar", "move_forward", 3.0)
	hint(a, "push", Vector3(-4, 0, 4.8), "hint_push", "Camina contra una caja para empujarla", "push", 2.6)
	hint(a, "plate", Vector3(-4, 0, -2.2), "hint_plate", "Las placas abren puertas mientras algo pesa sobre ellas", "", 3.0)
	hint(a, "no_jump", Vector3(5.0, 0, 1.2), "hint_no_jump", "El cuerpo no puede saltar: rodea los obstáculos", "", 2.6)
	var smoke_note := hint(a, "smoke", Vector3(5.5, 0, -4.8), "hint_danger", "El humo quema la tela. Mira la luz del conducto: verde, se puede pasar; ámbar, va a soplar.", "", 3.2)
	smoke_note.set("show_in_world", true)
	smoke_note.set("world_offset", Vector3(-2.2, 4.6, -4.5))
	# ---- Room B: the smoke conduits. Three rows, three rhythms, safe ground between them.
	var b := room(rooms, "B_SmokeConduits", -24.0, {"shadow_allowed": false, "spawn": Vector3(5.5, 0.08, 8.5), "camera_mode": "FRONT",
		"enter_message": "Conductos viejos. Cada uno respira a su ritmo."})
	machine_row(b, "RowA", 4.0, [[-6.8, -3.2]])
	smoke_vent(b, "VentA", Vector3(-5.0, 0, 4.0), 3.6, 2.0, 2.4)
	machine_row(b, "RowB", -0.5, [[0.2, 3.8]])
	var pipe := inst(b, LIB + "Hazards/smoke_pipe.tscn", "PipeB", Vector3(2.0, 0, -0.5))
	pipe.set("size", Vector3(3.6, 2.4, 1.8))
	pipe.set("active_time", 1.4)
	pipe.set("inactive_time", 1.8)
	pipe.set("cycle_offset", 1.0)
	machine_row(b, "RowC", -5.0, [[-3.8, -0.2]])
	smoke_vent(b, "PluggableVent", Vector3(-2.0, 0, -5.0), 3.6, 0.0, 0.0, 0.0, {"death_message": "Este conducto no para nunca. Algo pesado podría taparlo."})
	crate(b, "PlugCrate", Vector3(-2.0, 0, -2.6))
	room_light(b, "BoilerGlow_1", Vector3(-6, 5, 1), Color(1.0, 0.5, 0.25), 2.6, 12.0)
	room_light(b, "BoilerGlow_2", Vector3(6, 5, 5), Color(1.0, 0.55, 0.3), 2.4, 12.0)
	room_light(b, "Fill", Vector3(0, 8, -7), Color(0.95, 0.85, 0.7), 2.0, 14.0)
	hint(b, "rhythm", Vector3(5.5, 0, 6.5), "hint_blink", "Cada conducto tiene su ritmo. Espera en el suelo seguro entre una fila y otra.", "", 3.0)
	hint(b, "plug", Vector3(-2.0, 0, -1.2), "hint_push", "Una caja encima tapa un conducto de humo", "push", 2.6)
	# ---- Room C: the Extractor's storeroom. Noise, smoke and hiding.
	var cz := -48.0
	var c := room(rooms, "C_ExtractorStore", cz, {"spawn": Vector3(5.5, 0.08, 8.5), "is_final_room": true, "next_sequence": "interaction_tutorial",
		"shadow_allowed": false, "backstop": true, "camera_mode": "FRONT",
		"back_segments": [[-10.0, -8.0], [-2.0, 3.5], [7.5, 10.0]], "lintels": [[-8.0, -2.0], [3.5, 7.5]],
		"enter_message": "El almacén de la máquina. Huele a aceite quemado y a algo más.",
		"exit_message": "Más allá, la sala de máquinas. Allí la sombra volverá a ser útil."})
	box(c, "LairFloor", Vector3(8, 0.5, 8), Vector3(-5, -0.25, -14), stone)
	box(c, "LairWallL", Vector3(0.5, 10, 8), Vector3(-9.25, 5, -14), stone)
	box(c, "LairWallR", Vector3(0.5, 10, 8), Vector3(-0.75, 5, -14), stone)
	box(c, "LairBack", Vector3(8, 10, 0.5), Vector3(-5, 5, -18.25), stone)
	omni(c, "LairEmber", Vector3(-5, 2, -15), Color(1.0, 0.2, 0.08), 2.5, 7.0)
	var lair := marker(c, "LairPoint", Vector3(-5, 0, -15))
	var m := monster(c, "Extractor", Vector3(-5, 0, -15), 0.0, {"start_dormant": true, "walk_speed": 1.8,
		"investigate_speed": 2.4, "chase_speed": 3.3, "vision_range": 11.0, "search_time": 5.0, "hearing_range": 40.0, "alert_decay": 5.0,
		"bounds": Rect2(-9.0, cz - 16.0, 18.0, 25.0)})
	m.set("dormant_point", m.get_path_to(lair))
	var door_c := door(c)
	crate(c, "Crate", Vector3(-5, 0, 1))
	plate(c, "Plate", Vector3(4, 0, -6), [door_c])
	smoke_vent(c, "StoreVent", Vector3(4, 0, -2.4), 2.6, 1.6, 3.6)
	inst(c, LIB + "Hiding/locker.tscn", "Locker_A", Vector3(-9.3, 0, -3.0), 90.0)
	inst(c, LIB + "Hiding/locker.tscn", "Locker_B", Vector3(9.3, 0, -1.0), -90.0)
	inst(c, LIB + "Hiding/locker.tscn", "Locker_C", Vector3(-0.6, 0, -9.3), 0.0)
	for n in range(3): crate(c, "ShelfCrate_%d" % n, Vector3(7.5, 0, 3.5 - n * 2.2)).set("pushable", false)
	room_light(c, "StoreLight_1", Vector3(-4, 7, 2), Color(0.9, 0.85, 0.7), 1.9, 12.0)
	room_light(c, "StoreLight_2", Vector3(5, 7, -5), Color(0.9, 0.85, 0.7), 1.7, 12.0)
	hint(c, "noise", Vector3(-5, 0, 3.2), "hint_noise", "Arrastrar cajas hace ruido. Si el ojo se abre del todo, algo vendrá.", "", 3.0)
	hint(c, "hide", Vector3(-8.2, 0, -3.0), "hint_hide", "E para esconderte en un armario", "hide", 2.6)
	# Composition: foreground layer, ceiling, lamps and lived-in corners (see dress_room).
	dress_room(a, {"side_pipes": false, "lamps": []})
	dress_room(b)
	vignette(b, "machine", Vector3(-7.3, 0, 7.4), 90.0)
	vignette(b, "boiler", Vector3(8.2, 0, 6.8))
	dress_room(c)
	vignette(c, "storage", Vector3(-7.6, 0, 7.6), 90.0)
	vignette(c, "workshop", Vector3(8.0, 0, 7.6), -90.0)
	look(s, "res://materials/environment/body_tutorial_environment.tres")
	return s

# =============================================================================================
# SEQUENCE 2b — Body + shadow: the engine rooms. The shadow stops the smoke for the body.
# =============================================================================================
func _s2b_interaction_tutorial() -> Node:
	var s := begin(Node3D.new(), "InteractionTutorial", MAIN_SCRIPT)
	s.set("show_start_screen", false)
	var rooms := node3d(s, "Rooms")
	var plaster := pbr("aged_plaster_wall")
	# ---- Room 1: the shadow switches the smoke off; the body crosses in the gap.
	var r1 := room(rooms, "01_TheShadowStopsTheSmoke", 0.0, {"first": true, "wall_mat": plaster, "camera_mode": "FRONT",
		"enter_message": "La sala de máquinas. Hay luz otra vez: la sombra puede volver a salir."})
	var vents: Array = []
	for k in range(3):
		vents.append(smoke_vent(r1, "CurtainVent_%d" % k, Vector3(2.85 + k * 2.65, 0, -7.0), 2.65, 0.0, 0.0, 0.0,
			{"mechanism_mode": "PAUSE", "pause_time": 7.0, "death_message": "El humo no se detiene solo. Busca qué lo controla."}))
	machine_row(r1, "Barrier", -7.0, [[1.5, 9.5]])
	lantern(r1, "Lantern", Vector3(-4, 0.05, 2), {"facing": "BACK", "lit": false, "interaction": 1, "light_size": 8.0})
	var lever1 := pillar_lever(r1, "SmokeLever", Vector3(-2.0, 0, -6.0), false, vents)
	lever1.set("one_shot", false)
	lever1.set("activation_message", "El humo se detiene. Vuelve al cuerpo (Q) y cruza antes de que vuelva.")
	room_light(r1, "Fill", Vector3(4, 7, 4), Color(0.95, 0.85, 0.7), 1.4, 14.0)
	hint(r1, "lantern", Vector3(-4, 0, 3.6), "hint_light", "E junto a la linterna para encenderla", "interact", 2.4)
	hint(r1, "release", Vector3(-3, 0, -5.0), "hint_release", "Q suelta la sombra sobre la pared iluminada. Q otra vez vuelve al cuerpo.", "shadow_switch", 3.0)
	var wall_note := hint(r1, "shadow_lever", Vector3(1.0, 0, -5.0), "hint_lever", "La sombra alcanza palancas que el cuerpo no puede tocar. Esta apaga el humo un momento.", "", 3.0)
	wall_note.set("show_in_world", true)
	wall_note.set("world_offset", Vector3(1.5, 6.0, -4.3))
	# ---- Room 2: the body prepares the wall for the shadow (crates into the light).
	var r2 := room(rooms, "02_TheBodyBuildsTheWay", -24.0, {"wall_mat": plaster, "spawn": Vector3(5.5, 0.08, 8.5), "camera_mode": "FRONT",
		"enter_message": "Una palanca demasiado alta. La sombra necesitará escalones."})
	var d2 := door(r2)
	lantern(r2, "Lantern", Vector3(0, 0.05, 2), {"facing": "BACK", "lit": true, "interaction": 0, "light_size": 10.0})
	crate(r2, "StepCrate", Vector3(-8.0, 0, -7.5))
	crate(r2, "TallCrate", Vector3(8.0, 0, -7.5), true)
	pillar_lever(r2, "HighLever", Vector3(3.0, 0, -6.0), true, [d2])
	smoke_vent(r2, "PushVent", Vector3(9.1, 0, -7.5), 1.8, 1.8, 2.6)
	room_light(r2, "Fill", Vector3(-4, 7, 4), Color(0.95, 0.85, 0.7), 1.4, 14.0)
	hint(r2, "steps", Vector3(-6.0, 0, -5.0), "hint_push", "Empuja las cajas hasta la luz: su sombra será un escalón para la sombra", "push", 3.0)
	# ---- Room 3: the shadow rides a crate the body pushes, between smoke vents.
	var r3 := room(rooms, "03_Together", -48.0, {"wall_mat": plaster, "spawn": Vector3(5.5, 0.08, 8.5), "camera_mode": "FRONT",
		"is_final_room": true, "next_sequence": "hub", "backstop": true,
		"enter_message": "Ninguna de las dos partes puede sola.",
		"exit_message": "Al otro lado, el aire se abre: un mundo entero bajo la tierra."})
	var d3 := door(r3)
	# Set back near the camera so its beam spreads over the ledge (release spot) and the high lever.
	lantern(r3, "Lantern", Vector3(-1.5, 0.05, 6), {"facing": "BACK", "lit": true, "interaction": 0, "light_size": 18.0})
	crate(r3, "Ledge", Vector3(-5.5, 0, -7.5)).set("pushable", false)
	crate(r3, "RideCrate", Vector3(-3.6, 0, -7.0), true)
	pillar_lever(r3, "HighLever", Vector3(4.5, 0, -5.4), true, [d3])
	smoke_vent(r3, "LaneVent_A", Vector3(0.0, 0, -5.4), 1.8, 1.8, 3.0)
	smoke_vent(r3, "LaneVent_B", Vector3(2.4, 0, -5.4), 1.8, 1.8, 3.0, 1.5)
	room_light(r3, "Fill", Vector3(-4, 7, 4), Color(0.95, 0.85, 0.7), 1.4, 14.0)
	hint(r3, "ride", Vector3(-3.6, 0, -3.8), "hint_push", "Si la sombra está sobre una caja, el cuerpo puede empujarla: la sombra viaja con ella.", "", 3.2)
	dress_room(r1)
	vignette(r1, "workshop", Vector3(-7.6, 0, 7.4), 90.0)
	vignette(r1, "machine", Vector3(7.3, 0, 6.6), -90.0)
	dress_room(r2)
	vignette(r2, "boiler", Vector3(-7.8, 0, 6.4))
	vignette(r2, "storage", Vector3(7.8, 0, 6.8), -90.0)
	dress_room(r3)
	vignette(r3, "machine", Vector3(-7.3, 0, 6.8), 90.0)
	vignette(r3, "workshop", Vector3(8.0, 0, 7.2), -90.0)
	look(s, "res://materials/environment/body_tutorial_environment.tres")
	return s

# =============================================================================================
# SEQUENCE 3 — The underground crater (open world)
# =============================================================================================
func _s3_hub() -> Node:
	var s := begin(Node3D.new(), "UndergroundWorld", "res://scripts/hub/hub_world.gd")
	look(s, "res://materials/environment/crater_environment.tres")
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-62, -35, 0)
	moon.light_color = Color(0.5, 0.6, 0.75)
	moon.light_energy = 0.45
	moon.shadow_enabled = true
	add(s.get_node("Look"), moon, "CraterSkylight")
	var ground := node3d(s, "Ground")
	var dirt := col(Color(0.16, 0.15, 0.14), 0.98)
	cyl(ground, "CraterFloor", 62.0, 62.0, 1.0, Vector3(0, -0.5, 0), pbr("aged_stone"), Vector3.ZERO, true, 48)
	# Paths: worn concrete strips between the places that matter.
	var path_mat := pbr("stained_concrete_floor")
	for p in [[Vector3(-34, 0.01, 28), Vector3(0, 0.01, 0)], [Vector3(0, 0.01, 0), Vector3(-36, 0.01, -14)], [Vector3(0, 0.01, 0), Vector3(20, 0.01, -10)],
			[Vector3(0, 0.01, 0), Vector3(0, 0.01, -26)], [Vector3(0, 0.01, 0), Vector3(6, 0.01, 24)]]:
		var a: Vector3 = p[0]
		var b: Vector3 = p[1]
		var mid := (a + b) * 0.5
		var length := a.distance_to(b)
		box(ground, "Path_%d_%d" % [int(b.x), int(b.z)], Vector3(3.2, 0.04, length), mid, path_mat, false, Vector3(0, rad_to_deg(atan2(b.x - a.x, b.z - a.z)), 0))
	# Plateau with a ramp (installation 2 is up there).
	box(ground, "Plateau", Vector3(22, 2.5, 22), Vector3(34, 1.25, -10), pbr("aged_stone"), true)
	# Lamp posts lead the eye up the ramp to the second hole.
	for p in [Vector3(14.5, 0, -6.4), Vector3(23.6, 2.5, -6.4), Vector3(31.0, 2.5, -6.0)]:
		inst(ground, LIB + "Industrial/lamp_post.tscn", "RampLamp_%d" % int(p.x), p, 180.0)
	# A wide, gentle ramp up to the plateau (installation 2); its landing is kept clear.
	box(ground, "Ramp", Vector3(11.2, 0.5, 6.0), Vector3(17.9, 0.99, -10), path_mat, true, Vector3(0, 0, 14))
	# Crater rim: rock spires all around (the natural edge of the world).
	var rim := node3d(s, "CraterRim")
	for k in range(30):
		var angle := TAU * k / 30.0
		var radius := 58.0 + (k % 3) * 2.0
		var spire := inst(rim, LIB + "Industrial/rock_spire.tscn", "Spire_%02d" % k, Vector3(cos(angle) * radius, 0, sin(angle) * radius), rad_to_deg(angle) * 1.7)
		(spire as Node3D).scale = Vector3(1.6, 1.0 + (k % 4) * 0.25, 1.6)
	# ---- Arrival crater: where the body fell.
	var arrival := node3d(s, "ArrivalCrater", Vector3(-34, 0, 30))
	for k in range(7):
		var angle := deg_to_rad(40.0 + k * 40.0)
		box(arrival, "Rock_%d" % k, Vector3(3.5, 2.5 + (k % 3), 3.0), Vector3(cos(angle) * 8.0, 1.2, sin(angle) * 8.0), dirt, true, Vector3(0, k * 31.0, 8))
	box(arrival, "FallenRubble", Vector3(4, 1.2, 3), Vector3(-1, 0.6, 2), dirt, true, Vector3(0, 25, 6))
	spot(arrival, "LightFromAbove", Vector3(0, 40, 0), Vector3(0, 0, 0), Color(0.8, 0.85, 1.0), 8.0, 50.0, 9.0, true)
	particles(arrival, "FallingDust", Vector3(0, 12, 0), Color(0.8, 0.8, 0.85, 0.25), 30, 0.4, 20.0, 6.0, 0.12)
	var spawn := inst(arrival, LIB + "World/spawn_point.tscn", "Spawn_Arrival", Vector3(1, 0.2, -1), -45.0)
	spawn.set("spawn_id", "arrival")
	spawn.set("arrival_message", "Un mundo entero bajo la tierra. A lo lejos, una torre respira. En algún lugar esperan los fragmentos de la estrella.")
	# ---- Secondary crater 1: the first installation.
	var c1 := node3d(s, "Crater_Installation1", Vector3(-36, 0, -14))
	for k in range(8):
		var angle := deg_to_rad(110.0 + k * 34.0)
		box(c1, "Rock_%d" % k, Vector3(3.2, 3.0 + (k % 2) * 2, 3.2), Vector3(cos(angle) * 10.0, 1.5, sin(angle) * 10.0), dirt, true, Vector3(0, k * 47.0, -6))
	var e1 := inst(c1, LIB + "World/descent_hole.tscn", "Entrance_1", Vector3(-1, 0, -1), 0.0)
	e1.set("target_sequence", "installation_1")
	e1.set("return_spawn_id", "installation_1")
	e1.set("guarded_fragment", "installation_1")
	e1.set("prompt_text", "E   Descender a la primera instalación")
	var sp1 := inst(c1, LIB + "World/spawn_point.tscn", "Spawn_Installation1", Vector3(4, 0.2, 3.5), -135.0)
	sp1.set("spawn_id", "installation_1")
	sp1.set("arrival_message", "Sales de la instalación. El fragmento late contra la tela.")
	inst(c1, LIB + "Industrial/water_tank.tscn", "WaterTank", Vector3(7, 0, -6), 0.0)
	# ---- Secondary crater 2: the second installation, on the plateau.
	var c2 := node3d(s, "Crater_Installation2", Vector3(36, 2.5, -10))
	for k in range(6):
		var angle := deg_to_rad(-70.0 + k * 34.0)
		box(c2, "Rock_%d" % k, Vector3(3.2, 3.0 + (k % 2) * 2, 3.2), Vector3(cos(angle) * 9.5, 1.5, sin(angle) * 9.5), dirt, true, Vector3(0, k * 41.0, 5))
	var e2 := inst(c2, LIB + "World/descent_hole.tscn", "Entrance_2", Vector3(1, 0, -1), 0.0)
	e2.set("target_sequence", "installation_2")
	e2.set("return_spawn_id", "installation_2")
	e2.set("guarded_fragment", "installation_2")
	e2.set("prompt_text", "E   Descender a la segunda instalación")
	var sp2 := inst(c2, LIB + "World/spawn_point.tscn", "Spawn_Installation2", Vector3(-5, 0.2, -0.5), 90.0)
	sp2.set("spawn_id", "installation_2")
	sp2.set("arrival_message", "Sales de la instalación. Algo en la torre ha notado tu luz.")
	inst(c2, LIB + "Vehicles/abandoned_truck.tscn", "Truck", Vector3(5.5, 0, 5.5), 20.0)
	# ---- The central construction: the Extraction Core. Visible from everywhere.
	var core := node3d(s, "ExtractionCore", Vector3(0, 0, -40))
	var concrete := pbr("damaged_concrete")
	var rust := pbr("rusted_metal")
	box(core, "Base", Vector3(26, 12, 20), Vector3(0, 6, 0), concrete, true)
	cyl(core, "Tower", 5.0, 7.5, 46.0, Vector3(0, 35, -2), rust)
	cyl(core, "SoulRing", 9.0, 9.0, 1.6, Vector3(0, 26, -2), glow(Color(0.55, 0.85, 0.75), 1.2))
	cyl(core, "SoulRingUpper", 7.0, 7.0, 1.0, Vector3(0, 40, -2), glow(Color(0.55, 0.85, 0.75), 0.9))
	cyl(core, "Crown", 3.0, 6.0, 6.0, Vector3(0, 61, -2), rust)
	for k in range(4):
		var side := -1.0 if k % 2 == 0 else 1.0
		inst(core, LIB + "Industrial/smokestack.tscn", "Stack_%d" % k, Vector3(side * (10 + (k / 2) * 5), 12, -6 + (k / 2) * 4), 0.0)
	for k in range(6):
		var angle := deg_to_rad(200.0 + k * 28.0)
		cyl(core, "FeedPipe_%d" % k, 0.7, 0.7, 30.0, Vector3(cos(angle) * 18.0, 2.0, sin(angle) * 18.0 + 6.0), rust, Vector3(90, 0, rad_to_deg(angle) + 90.0))
	omni(core, "SoulGlow", Vector3(0, 26, 8), Color(0.55, 0.9, 0.8), 6.0, 45.0)
	omni(core, "RedBeacon", Vector3(0, 65, -2), Color(1.0, 0.15, 0.08), 8.0, 80.0)
	inst(core, LIB + "World/core_gate.tscn", "CoreGate", Vector3(0, 0, 10.6), 0.0)
	# ---- The shanty village: where the factory workers once lived.
	var village := node3d(s, "Village", Vector3(4, 0, 26))
	for item in [[Vector3(-8, 0, -2), 20.0], [Vector3(0, 0, 4), -10.0], [Vector3(9, 0, 0), -35.0], [Vector3(2, 0, -8), 170.0]]:
		inst(village, LIB + "Industrial/shack.tscn", "Shack_%d_%d" % [int(item[0].x), int(item[0].z)], item[0], item[1])
	inst(village, LIB + "Industrial/lamp_post.tscn", "LampPost_A", Vector3(-3, 0, -4), 0.0)
	inst(village, LIB + "Industrial/lamp_post.tscn", "LampPost_B", Vector3(5, 0, -3), 180.0)
	inst(village, LIB + "Hiding/boiler_hideout.tscn", "Hideout_Village", Vector3(-4, 0, 6), 0.0)
	inst(village, LIB + "Hiding/locker.tscn", "Locker_Village", Vector3(5.4, 0, 2.2), 0.0)
	# ---- Vehicles, carts, lamps and hiding places along the paths.
	var props := node3d(s, "Props")
	inst(props, LIB + "Vehicles/abandoned_truck.tscn", "Truck_A", Vector3(-14, 0, 6), 30.0)
	inst(props, LIB + "Vehicles/abandoned_truck.tscn", "Truck_B", Vector3(18, 0, 14), -70.0)
	for x in [-26.0, -18.0, -10.0, -2.0, 6.0, 14.0]:
		box(props, "Rail_%d" % int(x), Vector3(8, 0.08, 0.12), Vector3(x, 0.04, -4.4), pbr("rusted_metal"))
		box(props, "RailB_%d" % int(x), Vector3(8, 0.08, 0.12), Vector3(x, 0.04, -5.6), pbr("rusted_metal"))
	inst(props, LIB + "Vehicles/mine_cart.tscn", "Cart_A", Vector3(-12, 0, -5), 90.0)
	inst(props, LIB + "Vehicles/mine_cart.tscn", "Cart_B", Vector3(9, 0, -5), 90.0)
	for item in [[Vector3(-20, 0, 18), 0.0], [Vector3(-12, 0, -12), 0.0], [Vector3(10, 0, -2), 0.0], [Vector3(-2, 0, -18), 0.0], [Vector3(-26, 0, 2), 0.0]]:
		inst(props, LIB + "Industrial/lamp_post.tscn", "Lamp_%d_%d" % [int(item[0].x), int(item[0].z)], item[0], item[1])
	inst(props, LIB + "Hiding/locker.tscn", "Locker_Path_A", Vector3(-15.5, 0, 9), 120.0)
	inst(props, LIB + "Hiding/boiler_hideout.tscn", "Hideout_Center", Vector3(4, 0, 6), 90.0)
	inst(props, LIB + "Hiding/locker.tscn", "Locker_Path_B", Vector3(-26, 0, -9), 90.0)
	inst(props, LIB + "Hiding/locker.tscn", "Locker_Path_C", Vector3(15, 0, -6.5), -90.0)
	inst(props, LIB + "Hiding/boiler_hideout.tscn", "Hideout_Core", Vector3(-8, 0, -24), 0.0)
	inst(props, LIB + "Industrial/water_tank.tscn", "Tank_Center", Vector3(-6, 0, 12), 0.0)
	# ---- The Extractor's patrol.
	var patrol := node3d(s, "PatrolRoute")
	var points := []
	for p in [Vector3(-18, 0, 4), Vector3(-6, 0, 16), Vector3(10, 0, 10), Vector3(16, 0, -2), Vector3(4, 0, -16), Vector3(-14, 0, -10)]:
		points.append(marker(patrol, "Waypoint_%d" % points.size(), p))
	var m := monster(s, "Extractor", Vector3(-18, 0, 4), 0.0, {"walk_speed": 3.0, "investigate_speed": 3.8, "chase_speed": 4.0, "waypoint_pause": 1.8, "scan_degrees": 48.0, "scan_period": 3.6, "hearing_range": 26.0, "lose_sight_time": 2.6,
		"vision_range": 14.0, "vision_angle": 75.0, "search_time": 6.0, "eye_height": 5.6, "bounds": Rect2(-52.0, -52.0, 104.0, 104.0)})
	m.set("patrol_points", paths(m, points))
	hint(s, "hide", Vector3(-15.5, 0, 10.5), "hint_hide", "E para esconderte. La máquina patrulla estos caminos.", "hide", 3.0)
	return s

# =============================================================================================
# SEQUENCE 4 — First installation: the original demo rooms
# =============================================================================================
func _s4_installation_1() -> Node:
	var s := begin(Node3D.new(), "Installation1", MAIN_SCRIPT)
	s.set("show_start_screen", false)
	s.set("fragment_id", "installation_1")
	s.set("fragment_return_spawn", "installation_1")
	var rooms := node3d(s, "Rooms")
	for level in [["res://scenes/rooms/level_01.tscn", "01_The_Awakening"], ["res://scenes/rooms/level_02.tscn", "02_The_Manipulation_of_Light"],
			["res://scenes/rooms/level_03.tscn", "03_The_Meeting_of_Two_Lights"], ["res://scenes/rooms/level_04.tscn", "04_The_Fragment"]]:
		inst(rooms, level[0], level[1]).set("camera_mode", "FRONT")
	# Smoke guards the doorways between rooms: wait for the green light.
	var smoke := node3d(s, "Smoke")
	smoke_vent(smoke, "Doorway1Vent", Vector3(5.5, 0, -9.0), 4.4, 1.6, 2.6)
	smoke_vent(smoke, "Doorway2Vent", Vector3(5.5, 0, -33.0), 4.4, 2.0, 2.4, 1.0)
	var hints := node3d(s, "Hints")
	hint(hints, "lantern", Vector3(-1, 0, 8.5), "hint_light", "E junto a la linterna para encenderla", "interact", 2.4)
	hint(hints, "release", Vector3(0, 0, 5.5), "hint_release", "Q para soltar la sombra sobre la pared iluminada. Q otra vez vuelve al cuerpo.", "shadow_switch", 3.0)
	hint(hints, "rotate", Vector3(-2.5, 0, -21.5), "hint_light", "E gira la linterna hacia otra pared. También puedes empujarla.", "interact", 2.4)
	hint(hints, "route", Vector3(0, 0, -46), "hint_release", "Las tuberías del fondo rompen la silueta: suéltala en la pared izquierda y cruza la esquina.", "", 4.0)
	look(s)
	return s

# =============================================================================================
# SEQUENCE 5 — Second installation: intermittent light
# =============================================================================================
func _s5_installation_2() -> Node:
	var s := begin(Node3D.new(), "Installation2", MAIN_SCRIPT)
	s.set("show_start_screen", false)
	s.set("fragment_id", "installation_2")
	s.set("fragment_return_spawn", "installation_2")
	var rooms := node3d(s, "Rooms")
	var wall := pbr("weathered_blue_plaster")
	# ---- Room 1: the breathing lantern.
	var r1 := room(rooms, "01_The_Breathing_Lamp", 0.0, {"first": true, "wall_mat": wall,
		"enter_message": "Un depósito de vehículos. Las lámparas que quedan parpadean como si respiraran."})
	var d1 := door(r1)
	lantern(r1, "BreathingLantern", Vector3(0, 0.05, 3), {"facing": "BACK", "lit": true, "interaction": 0, "light_size": 10.0, "blink_on_time": 4.0, "blink_off_time": 2.0})
	crate(r1, "StepCrate", Vector3(0.0, 0, -7.5))
	crate(r1, "TallCrate", Vector3(2.2, 0, -7.5), true)
	pillar_lever(r1, "Lever_1", Vector3(3.0, 0, -6.0), true, [d1])
	inst(r1, LIB + "Vehicles/abandoned_truck.tscn", "Truck", Vector3(-6.5, 0, 6.0), 90.0)
	room_light(r1, "Fill", Vector3(-5, 7, 4), COLD, 0.6, 12.0)
	hint(r1, "release", Vector3(-3, 0, -4), "hint_release", "Q para soltar la sombra sobre la pared iluminada", "shadow_switch", 3.5)
	hint(r1, "blink", Vector3(-3, 0, -5.5), "hint_blink", "Esta luz respira. Si se apaga, la sombra vuelve al cuerpo: espera a que se encienda y date prisa.", "", 4.0)
	# ---- Room 2: two rhythms that meet in a corner.
	var r2 := room(rooms, "02_Two_Rhythms", -24.0, {"wall_mat": wall, "spawn": Vector3(5.5, 0.08, 8.5),
		"enter_message": "Dos lámparas, dos ritmos. Solo a veces se encienden a la vez."})
	var d2 := door(r2)
	var lamp_a := lantern(r2, "LeftLantern", Vector3(-6, 0.05, -6), {"facing": "LEFT", "lit": true, "interaction": 0, "light_size": 8.0,
		"blink_on_time": 3.0, "blink_off_time": 3.0, "mechanism_mode": "STEADY"})
	lantern(r2, "BackLantern", Vector3(-6, 0.05, -3), {"facing": "BACK", "lit": true, "interaction": 0, "light_size": 8.0,
		"blink_on_time": 3.0, "blink_off_time": 3.0, "blink_offset": 1.5})
	pillar_lever(r2, "Lever_2", Vector3(-4.5, 0, -6.6), false, [d2])
	plate(r2, "PowerPlate", Vector3(2, 0, -2), [lamp_a])
	crate(r2, "Crate", Vector3(5, 0, 2))
	inst(r2, LIB + "Vehicles/mine_cart.tscn", "Cart", Vector3(7.5, 0, -6), 0.0)
	room_light(r2, "Fill", Vector3(4, 7, 4), COLD, 0.6, 12.0)
	hint(r2, "power", Vector3(2, 0, -0.5), "hint_plate", "Esta placa alimenta la lámpara izquierda: con peso encima, deja de parpadear.", "", 3.0)
	# ---- Room 3: smoke and eyes. A blinking lamp, a smoke curtain and the machine's red windows:
	# the body waits where the red light is not, the shadow stops the smoke in a lit moment.
	var r3 := room(rooms, "03_Smoke_And_Eyes", -48.0, {"wall_mat": wall, "spawn": Vector3(5.5, 0.08, 8.5), "camera_mode": "FRONT",
		"enter_message": "Humo delante de la salida. Y en las ventanas del fondo, algo rojo que mira."})
	var curtain: Array = []
	for k in range(3):
		curtain.append(smoke_vent(r3, "CurtainVent_%d" % k, Vector3(2.85 + k * 2.65, 0, -7.0), 2.65, 0.0, 0.0, 0.0,
			{"mechanism_mode": "PAUSE", "pause_time": 6.0, "death_message": "El humo no se detiene solo. La palanca de la sombra lo corta un momento."}))
	machine_row(r3, "Barrier", -7.0, [[1.5, 9.5]])
	lantern(r3, "BlinkingLamp", Vector3(-5, 0.05, 2), {"facing": "BACK", "lit": true, "interaction": 0, "light_size": 7.0,
		"blink_on_time": 3.5, "blink_off_time": 2.0})
	var lever3 := pillar_lever(r3, "SmokeLever", Vector3(-6.0, 0, -5.6), false, curtain)
	lever3.set("one_shot", false)
	lever3.set("activation_message", "El humo se corta. ¡Ahora, con el cuerpo!")
	red_windows(r3, "RedWindows", [
		[Vector3(-4.5, 6.5, -9.7), Vector3(-4.5, 0, -6.0)],
		[Vector3(0.0, 6.5, -9.7), Vector3(0.0, 0, -2.5)],
		[Vector3(5.5, 6.5, -9.7), Vector3(5.0, 0, -4.4)]],
		{"radius": 2.0, "window_time": 3.0, "gap_time": 0.7, "on_detect": "CATCH", "exposure_time": 0.9})
	inst(r3, LIB + "Vehicles/mine_cart.tscn", "LampCart", Vector3(-5, 0, 3.6), 0.0)
	inst(r3, LIB + "Vehicles/abandoned_truck.tscn", "Truck", Vector3(-6.5, 0, 7.0), 90.0)
	room_light(r3, "Fill", Vector3(3, 7, 4), COLD, 0.9, 12.0)
	hint(r3, "red_light", Vector3(2.0, 0, 3.0), "hint_noise", "La luz roja es la mirada de la máquina. No te quedes dentro de su círculo.", "", 3.5)
	# ---- Room 4: the second fragment.
	var r4 := room(rooms, "04_The_Second_Fragment", -72.0, {"wall_mat": wall, "spawn": Vector3(5.5, 0.08, 8.5), "divider": false,
		"connector": false, "back_segments": [[-10.0, 10.0]], "lintels": [],
		"enter_message": "En el centro del depósito, algo brilla sobre un pedestal."})
	inst(r4, LIB + "Props/stone_plinth.tscn", "Plinth", Vector3(0, 0, -3))
	inst(r4, LIB + "Props/star_fragment.tscn", "StarFragment", Vector3(0, 1.4, -3))
	room_light(r4, "FragmentLight", Vector3(0, 5, -1), Color(1.0, 0.85, 0.6), 1.8, 10.0)
	inst(r4, LIB + "Vehicles/abandoned_truck.tscn", "Truck", Vector3(-6, 0, -5), 20.0)
	inst(r4, LIB + "Vehicles/mine_cart.tscn", "Cart", Vector3(6.5, 0, -6), 10.0)
	dress_room(r1, {"entrance_x": 99.0})
	vignette(r1, "machine", Vector3(7.3, 0, 6.6), -90.0)
	dress_room(r2)
	vignette(r2, "workshop", Vector3(8.0, 0, 7.2), -90.0)
	vignette(r2, "storage", Vector3(-7.6, 0, 7.6), 90.0)
	dress_room(r3)
	vignette(r3, "boiler", Vector3(8.2, 0, 6.6))
	dress_room(r4, {"side_pipes": true})
	vignette(r4, "storage", Vector3(7.6, 0, 5.2), -90.0)
	look(s, "res://materials/environment/interior_environment.tres")
	return s

# =============================================================================================
# SEQUENCE 6 — The Extraction Core: the final boss
# =============================================================================================
func _s6_extraction_core() -> Node:
	var s := begin(Node3D.new(), "ExtractionCore", MAIN_SCRIPT)
	s.set("show_start_screen", false)
	var rooms := node3d(s, "Rooms")
	var wall := pbr("damaged_concrete")
	var rust := pbr("rusted_metal")
	# ---- Phase 1: the antechamber. The machine watches from behind a grate.
	var r1 := room(rooms, "01_Antechamber", 0.0, {"first": true, "wall_mat": wall,
		"back_segments": [[-10.0, -8.0], [-2.0, 3.5], [7.5, 10.0]], "lintels": [[-8.0, -2.0], [3.5, 7.5]]})
	var bars := node3d(r1, "BreachBars")
	bars.set_meta("keep_in_shadow_view", true)
	for k in range(15): box(bars, "Bar_%d" % k, Vector3(0.12, 7.0, 0.12), Vector3(-7.8 + k * 0.4, 3.5, -10.2), rust)
	var bar_block := solid(bars, "BarsCollision", Vector3(6.0, 7.0, 0.4), Vector3(-5.0, 3.5, -10.2))
	bar_block.collision_layer = 2
	box(r1, "PitFloor", Vector3(8, 0.5, 8), Vector3(-5, -0.25, -14.5), col(Color(0.08, 0.08, 0.09)))
	omni(r1, "PitEmber", Vector3(-5, 3, -15), Color(1.0, 0.2, 0.08), 3.0, 9.0)
	# The machine is presented behind the grate (it watches and roars); its red windows are the
	# real danger here: three openings take turns lighting the floor.
	monster(r1, "Extractor_Phase1", Vector3(-5, 0, -15), 0.0, {"sweep_degrees": 25.0, "sweep_period": 6.0,
		"vision_range": 0.5, "show_vision": false, "bounds": Rect2(-6.0, -16.0, 2.0, 2.0)})
	var d1 := door(r1)
	var lamp1 := lantern(r1, "Lantern", Vector3(2.5, 0.05, -1.0), {"facing": "RIGHT", "lit": false, "interaction": 1, "light_size": 9.0})
	crate(r1, "SmallCrate", Vector3(8.2, 0, -3.5)).set("pushable", false)
	crate(r1, "TallCrate", Vector3(8.2, 0, -0.6), true).set("pushable", false)
	pillar_lever(r1, "Lever_1", Vector3(6.5, 0, 0.6), true, [d1])
	red_windows(r1, "RedWindows", [
		[Vector3(1.5, 7.0, -9.7), Vector3(5.6, 0, -0.6)],
		[Vector3(-1.5, 7.0, -9.7), Vector3(1.0, 0, 4.2)],
		[Vector3(4.5, 7.0, -9.7), Vector3(8.6, 0, -5.4)]],
		{"radius": 2.0, "window_time": 2.6, "gap_time": 0.7, "on_detect": "CATCH", "exposure_time": 0.9})
	inst(r1, LIB + "Industrial/kit_machine_press.tscn", "CoverMachine", Vector3(-2.5, 0, 2.5), 0.0)
	inst(r1, LIB + "Industrial/kit_boiler_tank.tscn", "CoverBoiler", Vector3(-6, 0, 3), 0.0)
	box(r1, "CoverPillar", Vector3(1.2, 9, 1.2), Vector3(-3.5, 4.5, -4), wall, true)
	room_light(r1, "Fill", Vector3(3, 7, 6), Color(0.7, 0.75, 0.85), 1.1, 14.0)
	hint(r1, "red_light", Vector3(0.5, 0, 6.0), "hint_noise", "La luz roja es la mirada de la máquina. Avanza cuando su círculo esté lejos.", "", 3.5)
	# ---- Phase 2: the pump hall. It walks among the pipes and keeps cutting the power.
	var cz2 := -24.0
	var r2 := room(rooms, "02_PumpHall", cz2, {"wall_mat": wall, "spawn": Vector3(5.5, 0.08, 8.5)})
	var d2 := door(r2)
	d2.set("required_inputs", 2)
	cyl(r2, "CentralPump", 1.8, 1.8, 6.0, Vector3(0, 3, 0), rust, Vector3.ZERO, true)
	for k in range(4): cyl(r2, "PumpPipe_%d" % k, 0.3, 0.3, 4.0, Vector3(cos(k * PI / 2) * 2.4, 1.0, sin(k * PI / 2) * 2.4), rust, Vector3(0, -k * 90.0, 90))
	var route := []
	for p in [Vector3(-5, 0, -4), Vector3(5, 0, -4), Vector3(5, 0, 5), Vector3(-5, 0, 5)]:
		route.append(marker(r2, "Waypoint_%d" % route.size(), p))
	var m2 := monster(r2, "Extractor_Phase2", Vector3(-5, 0, -4), 90.0, {"walk_speed": 1.8, "chase_speed": 3.2, "vision_range": 10.0,
		"search_time": 5.0, "bounds": Rect2(-9.0, cz2 - 9.0, 18.0, 18.0)})
	m2.set("patrol_points", paths(m2, route))
	var lamp_p := lantern(r2, "LeftLantern", Vector3(-3.0, 0.05, -1), {"facing": "LEFT", "lit": true, "interaction": 0, "light_size": 7.0,
		"blink_on_time": 4.0, "blink_off_time": 2.0})
	var lamp_q := lantern(r2, "RightLantern", Vector3(3.0, 0.05, 1), {"facing": "RIGHT", "lit": false, "interaction": 0, "light_size": 7.0})
	pillar_lever(r2, "Lever_2A", Vector3(-6.5, 0, 0.5), false, [d2])
	pillar_lever(r2, "Lever_2B", Vector3(6.5, 0, 2.5), false, [d2])
	plate(r2, "PowerPlate", Vector3(3, 0, -6), [lamp_q])
	crate(r2, "Crate", Vector3(-2, 0, -7))
	# A red searchlight sweeps the middle of the hall: caught in it, the machine comes running.
	var sweep := with_script(Node3D.new(), "res://scripts/library/sombra_red_light.gd") as Node3D
	sweep.position = Vector3(0, 8.6, -9.4)
	add(r2, sweep, "RedSweep")
	sweep.set("pattern", "SWEEP")
	sweep.set("sweep_from", Vector3(-7.5, -8.6, 10.6))
	sweep.set("sweep_to", Vector3(7.5, -8.6, 10.6))
	sweep.set("sweep_period", 8.0)
	sweep.set("radius", 2.3)
	sweep.set("monster", sweep.get_path_to(m2))
	cyl(sweep, "Housing", 0.3, 0.45, 0.7, Vector3.ZERO, rust, Vector3(70, 0, 0))
	var sweep_lamp := SpotLight3D.new()
	sweep_lamp.light_color = Color(1.0, 0.08, 0.05)
	sweep_lamp.light_energy = 10.0
	sweep_lamp.light_volumetric_fog_energy = 3.0
	add(sweep, sweep_lamp, "Lamp")
	smoke_vent(r2, "PumpVent", Vector3(-6.5, 0, 3.5), 2.4, 1.8, 2.8)
	inst(r2, LIB + "Hiding/locker.tscn", "Locker_A", Vector3(-9.3, 0, 6.0), 90.0)
	inst(r2, LIB + "Hiding/locker.tscn", "Locker_B", Vector3(9.3, 0, -5.0), -90.0)
	room_light(r2, "Fill", Vector3(0, 8, 6), Color(0.7, 0.75, 0.85), 1.0, 14.0)
	# ---- Phase 3: the extraction gallery. A breather, then the machine breaks in: zig-zag through
	# smoke vents (each row has one way through), hide in a locker to make it search, and let the
	# shadow pause the smoke curtain at the exit from a lever on the far side of the room.
	var cz3 := -48.0
	var r3 := room(rooms, "03_ExtractionGallery", cz3, {"wall_mat": wall, "spawn": Vector3(5.5, 0.08, 8.5),
		"enter_message": "Una galería de extracción. Algo golpea la pared del fondo."})
	var curtain3: Array = []
	for k in range(3):
		curtain3.append(smoke_vent(r3, "ExitCurtain_%d" % k, Vector3(2.85 + k * 2.65, 0, -7.0), 2.65, 0.0, 0.0, 0.0,
			{"mechanism_mode": "PAUSE", "pause_time": 6.0, "death_message": "La cortina de humo no se abre sola: la sombra puede pararla."}))
	machine_row(r3, "ExitBarrier", -7.0, [[1.5, 9.5]], 2.0)
	machine_row(r3, "RowA", 4.0, [[4.2, 7.8]], 2.0)
	smoke_vent(r3, "RowAVent", Vector3(6.0, 0, 4.0), 3.6, 1.4, 1.8)
	machine_row(r3, "RowB", -1.0, [[-6.8, -3.2]], 2.0)
	smoke_vent(r3, "RowBVent", Vector3(-5.0, 0, -1.0), 3.6, 1.4, 1.8, 0.9)
	lantern(r3, "GalleryLantern", Vector3(-3.5, 0.05, -3.0), {"facing": "BACK", "lit": true, "interaction": 0, "light_size": 7.0})
	var lever3 := pillar_lever(r3, "CurtainLever", Vector3(-2.2, 0, -6.5), false, curtain3)
	lever3.set("one_shot", false)
	lever3.set("activation_message", "El humo se detiene. ¡Vuelve al cuerpo y corre!")
	inst(r3, LIB + "Hiding/locker.tscn", "Locker_A", Vector3(-9.3, 0, 1.6), 90.0)
	inst(r3, LIB + "Hiding/locker.tscn", "Locker_B", Vector3(9.3, 0, -4.0), -90.0)
	var m3 := monster(r3, "Extractor_Phase3", Vector3(-7.0, 0, 8.5), 90.0, {"chase_speed": 2.7, "investigate_speed": 2.7,
		"always_hunt": true, "vision_range": 30.0, "search_time": 3.5, "bounds": Rect2(-9.0, cz3 - 9.5, 18.0, 19.0)})
	# Its chase route threads the gaps of the machine rows (RowA x 6, RowB x -5, the exit lane), so
	# when a row stands between it and the body it runs round through the opening, never into it.
	var chase3 := []
	for p in [Vector3(-6.5, 0, 7.0), Vector3(6.0, 0, 7.0), Vector3(6.0, 0, 4.0), Vector3(6.0, 0, 1.5), Vector3(-5.0, 0, 1.5),
			Vector3(-5.0, 0, -1.0), Vector3(-5.0, 0, -4.5), Vector3(0.0, 0, -5.0), Vector3(5.0, 0, -5.5)]:
		chase3.append(marker(r3, "ChaseRoute_%d" % chase3.size(), p))
	m3.set("chase_route", paths(m3, chase3))
	room_light(r3, "RedAlarm", Vector3(0, 8, 0), Color(1.0, 0.2, 0.1), 1.6, 16.0)
	# ---- Phase 4: the core. Place the star.
	var cz4 := -72.0
	var r4 := room(rooms, "04_TheCore", cz4, {"wall_mat": wall, "spawn": Vector3(5.5, 0.08, 8.5), "divider": false, "backstop": true,
		"is_final_room": true, "next_sequence": "ending", "exit_message": "Atraviesas la luz."})
	var exit_door := door(r4)
	box(r4, "CoreDais", Vector3(6, 1.5, 3), Vector3(0, 0.75, -8.3), wall, true)
	# Chained to its core, the machine looks through three red windows that take turns: the body
	# waits where the light is not while the shadow works, then crosses to the socket.
	var core_monster := monster(r4, "Extractor_Core", Vector3(0, 1.5, -8.3), 0.0, {"sweep_degrees": 35.0, "sweep_period": 6.0,
		"vision_range": 0.5, "show_vision": false, "bounds": Rect2(-1.0, cz4 - 9.3, 2.0, 2.0)})
	var core_eyes := red_windows(r4, "RedWindows", [
		[Vector3(-6.0, 7.0, -9.7), Vector3(-8.0, 0, 7.2)],
		[Vector3(-2.0, 7.0, -9.7), Vector3(-3.0, 0, 3.6)],
		[Vector3(2.0, 7.0, -9.7), Vector3(0.6, 0, 3.4)]],
		{"radius": 2.0, "window_time": 2.8, "gap_time": 0.8, "on_detect": "CATCH", "exposure_time": 0.9})
	(core_monster as Node3D).scale = Vector3.ONE * 1.25
	cyl(r4, "CorePipeL", 0.6, 0.6, 10, Vector3(-4, 5, -8.8), rust)
	cyl(r4, "CorePipeR", 0.6, 0.6, 10, Vector3(4, 5, -8.8), rust)
	var flood := omni(r4, "CoreFlood", Vector3(0, 4, -4), Color(1.0, 0.95, 0.8), 0.0, 24.0)
	flood.visible = false
	# The socket in a low cage; a gate opens when the shadow pulls the lever.
	box(r4, "CageBack", Vector3(4.4, 2.4, 0.3), Vector3(0, 1.2, -2.2), rust, true)
	box(r4, "CageLeft", Vector3(0.3, 2.4, 4.4), Vector3(-2.2, 1.2, 0), rust, true)
	box(r4, "CageRight", Vector3(0.3, 2.4, 4.4), Vector3(2.2, 1.2, 0), rust, true)
	var cage_gate := inst(r4, LIB + "Gates/railing_gate.tscn", "CageGate", Vector3(0, 0, 2.2))
	var socket := inst(r4, LIB + "World/star_socket.tscn", "StarSocket", Vector3(0, 0, 0))
	socket.set("requires_open", socket.get_path_to(cage_gate))
	lantern(r4, "CoreLantern", Vector3(-2.5, 0.05, 4), {"facing": "LEFT", "lit": true, "interaction": 0, "light_size": 9.0})
	crate(r4, "StepCrate", Vector3(-7.8, 0, 6.0))
	crate(r4, "TallCrate", Vector3(-7.8, 0, 3.4), true)
	pillar_lever(r4, "Lever_Core", Vector3(-6.0, 0, 2.0), true, [cage_gate])
	for p in [Vector3(4, 0, 3), Vector3(-3.5, 0, 6.5), Vector3(6.5, 0, -3)]:
		box(r4, "CoverPillar_%d_%d" % [int(p.x), int(p.z)], Vector3(1.2, 2.6, 1.2), p + Vector3(0, 1.3, 0), rust, true)
	inst(r4, LIB + "Vehicles/abandoned_truck.tscn", "EntryCoverTruck", Vector3(5, 0, 6.3), 90.0)
	var portal := inst(r4, LIB + "World/light_portal.tscn", "Portal", Vector3(5.5, 0, -11.5))
	room_light(r4, "SoulLight", Vector3(0, 6, -6), Color(0.55, 0.85, 0.75), 2.6, 16.0)
	room_light(r4, "Fill", Vector3(0, 8, 5), Color(0.7, 0.75, 0.85), 1.4, 16.0)
	dress_room(r1, {"entrance_x": 99.0})
	vignette(r1, "machine", Vector3(-7.3, 0, 7.4), 90.0)
	# The vault crack falls beside the pump (not on it) so the hall has a cold pool to cross.
	dress_room(r2, {"shaft": Vector3(-4.5, 9.7, 3.5)})
	vignette(r2, "boiler", Vector3(8.2, 0, -7.0))
	var walk := inst(r2, LIB + "Industrial/kit_catwalk.tscn", "Catwalk", Vector3(-4.0, 3.0, -8.6))
	dress_room(r3, {"lamps": [Vector3(0, 9.8, 4.0)]})
	inst(r3, LIB + "Industrial/kit_control_cabinet.tscn", "Cabinet", Vector3(8.6, 0, 5.0), -90.0)
	dress_room(r4, {"lamps": [Vector3(-5.0, 9.8, 5.0)]})
	vignette(r4, "machine", Vector3(-7.3, 0, -4.2), 90.0)
	vignette(r4, "boiler", Vector3(7.8, 0, -4.0))
	# ---- The director.
	var director := add(s, with_script(Node.new(), "res://scripts/boss/boss_director.gd"), "BossDirector")
	director.set("p1_lanterns", paths(director, [lamp1]))
	director.set("p2_lanterns", paths(director, [lamp_p, lamp_q]))
	director.set("p3_monster", director.get_path_to(m3))
	director.set("socket", director.get_path_to(socket))
	director.set("core_monster", director.get_path_to(core_monster))
	director.set("core_light", director.get_path_to(flood))
	director.set("exit_gate", director.get_path_to(exit_door))
	director.set("portal", director.get_path_to(portal))
	director.set("p4_red_lights", paths(director, [core_eyes]))
	look(s, "res://materials/environment/interior_environment.tres")
	return s
