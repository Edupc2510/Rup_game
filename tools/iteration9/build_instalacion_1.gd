extends "res://tools/iteration9/build_antes_de_la_puerta.gd"
## Iteration 9 (authoring): Installation 1 rebuilt from references/Level Design (drawing 2 +
## Level Design.docx). REPLACES rooms 01-03 of scenes/sequences/s4_installation_1.tscn with three
## rooms built as ordinary nodes (edit them by hand in Godot afterwards); room 04 (the fragment) is
## kept. Rooms are joined by openings: crossing one, the body walks on from the next room's
## entrance (SombraRoom.exit_side / exit_to).
##   Godot --headless --path . --script res://tools/iteration9/build_instalacion_1.gd
##
## Room 1 «La reja»       the old first room (level_01: the «ambience» reference, its door at the
##                        back right) with the drawing's pieces: wall 1 (back). Crate a fixed, crate b
##                        tall and movable, shadow spikes, the lever on a tower behind the grate.
## Room 2 «Dos palancas»  walls 1 (left) and 2 (back). Crates a, b movable; a lever on a plank hanging
##                        from a chain (wall 1) and one on a tower (wall 2): BOTH open the barred
##                        door. ONE lantern that turns, on a rock island in a horseshoe chasm, reached
##                        by a narrow rock path. Smokes c, d (steady until a crate plugs them) and e
##                        (cycles) at the back, before the door.
## Room 3 «El abismo»     walls 1, 2, 3. Wall 2 always lit (its light is not seen). Two pushable
##                        lanterns that take turns (the right one starts lit). Rocks a (walls 1-2)
##                        and b (walls 2-3) fixed; crates c, d movable, f fixed. Plate e swings a
##                        hanging platform on wall 2 (it goes back when the plate is released).
##                        Spikes on wall 3. The lever lowers a bridge over the chasm.

const I1_SCENE := "res://scenes/sequences/s4_installation_1.tscn"
const OLD_ROOMS := ["01_The_Awakening", "02_The_Manipulation_of_Light", "03_The_Meeting_of_Two_Lights"]
const NEW_ROOMS := ["01_LaReja", "02_DosPalancas", "03_ElAbismo"]
const STALE := ["Smoke", "Hints/Hint_rotate", "Hints/Hint_route"]
const INDUSTRIAL := Color(0.55, 0.62, 0.75)

func _initialize() -> void:
	_parse_args()
	var scene := (load(I1_SCENE) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	scene_owner = scene
	var rooms := scene.get_node("Rooms")
	for n in OLD_ROOMS + NEW_ROOMS:
		var old := rooms.get_node_or_null(n)
		if old: old.free()
	for n in STALE:
		var old := scene.get_node_or_null(n)
		if old: old.free()
	var r1 := _room_1(rooms)
	var r2 := _room_2(rooms)
	var r3 := _room_3(rooms)
	rooms.move_child(r1, 0)
	rooms.move_child(r2, 1)
	rooms.move_child(r3, 2)
	# Doors are congruent: out through the back of room 1, in through the front of room 2 (a real
	# corridor); out on the right of rooms 2 and 3, in on the left of rooms 3 and 4.
	var r4 := _room_4(rooms)
	r2.set("exit_to", r2.get_path_to(r3.get_node("Entrada/Entry")))
	r3.set("exit_to", r3.get_path_to(r4.get_node("Entrada/Entry")))
	var out := PackedScene.new()
	var err := out.pack(scene)
	if err != OK: push_error("Could not pack Installation 1 (%d)" % err)
	else:
		ResourceSaver.save(out, I1_SCENE)
		_write_steady_vents(I1_SCENE, ["HumoC", "HumoD"])
		# The left lantern starts dark and E switches it (the movable lantern scene is lit and turns).
		_write_props(I1_SCENE, "LinternaIzquierda", ["lit = false", "interaction = 1"])
		print("  rebuilt rooms 1-3 of ", I1_SCENE)
	scene.free()
	quit(0)

# =============================================================================================
# Shared pieces
# =============================================================================================
## A room shell for the installation: walls of the usual plaster, the back wall closed (with a
## broken top outside the light), no connector toward the next room (rooms join by openings).
func _shell(rooms: Node, room_name: String, cz: float, o: Dictionary) -> Node3D:
	var opts := {"connector": o.get("connector", false), "back_segments": o.get("back", [[-10.0, -6.0], [-6.0, 6.5], [6.5, 10.0]]),
		"lintels": o.get("lintels", []), "spawn": o.get("spawn", Vector3(0, 0.08, 7.0)), "first": o.get("first", false),
		"wall_mat": pbr("weathered_blue_plaster")}
	for key in ["enter_message", "release_on_left", "release_on_back", "release_on_right"]:
		if o.has(key): opts[key] = o[key]
	var r := room(rooms, room_name, cz, opts)
	# A broken top edge on the outer pieces of the back wall (never inside the light).
	for piece in o.get("broken_tops", [["BackReceiver_0", 8.8], ["BackReceiver_2", 9.3]]):
		var mesh := r.get_node_or_null(piece[0]) as MeshInstance3D
		if mesh == null: continue
		var h: float = piece[1]
		(mesh.mesh as BoxMesh).size.y = h
		mesh.position.y = h * 0.5
		var body := r.get_node(piece[0] + "Collision") as StaticBody3D
		body.position.y = h * 0.5
		((body.get_node("Shape") as CollisionShape3D).shape as BoxShape3D).size.y = h
	if not o.get("first", false): _front_boundary(r, o.get("front_gap", Vector2.ZERO))
	return r

## The invisible edge in front of a room (the camera side), with a gap where a corridor comes in.
func _front_boundary(r: Node3D, gap: Vector2) -> void:
	for n in ["FrontBoundary", "FrontBoundary_A", "FrontBoundary_B"]:
		var old := r.get_node_or_null(n)
		if old: old.free()
	if gap == Vector2.ZERO:
		solid(r, "FrontBoundary", Vector3(20.5, 10.0, 0.3), Vector3(0, 5.0, 10.35))
		return
	solid(r, "FrontBoundary_A", Vector3(gap.x + 10.25, 10.0, 0.3), Vector3((gap.x - 10.25) * 0.5, 5.0, 10.35))
	solid(r, "FrontBoundary_B", Vector3(10.25 - gap.y, 10.0, 0.3), Vector3((gap.y + 10.25) * 0.5, 5.0, 10.35))

## A fixed crate that only casts its shadow (the library crate with pushable off).
func _crate(parent: Node, crate_name: String, pos: Vector3, tall: bool, movable: bool) -> Node3D:
	var c := crate(parent, crate_name, pos, tall) as Node3D
	c.set("pushable", movable)
	if tall:
		# Tall crates near the camera turn see-through when they hide the body.
		var see := with_script(Node3D.new(), "res://scripts/library/sombra_see_through.gd")
		add(c, see, "SeeThrough")
		see.set("affect_parent", true)
	return c

## Spikes on a receiver wall, only in the shadow world (see SombraHazard.shadow_teeth).
func _wall_spikes(parent: Node, spikes_name: String, pos: Vector3, width: float, wall: String) -> Node3D:
	var s := with_script(Node3D.new(), "res://scripts/library/sombra_hazard.gd") as Node3D
	s.position = pos
	add(parent, s, spikes_name)
	s.set("size", Vector3(width, 0.7, 1.0) if wall == "BACK" else Vector3(1.0, 0.7, width))
	s.set("affects_body", false)
	s.set("affects_shadow", true)
	s.set("shadow_teeth", maxi(2, int(round(width / 0.35))))
	s.set("show_danger_zone", false)
	return s

## The library smoke vent, steady or cyclic, plugged by crates or not.
func _vent(parent: Node, vent_name: String, pos: Vector3, size: Vector3, steady: bool, pluggable: bool) -> Node3D:
	var v := inst(parent, LIB + "Hazards/smoke_vent.tscn", vent_name, pos) as Node3D
	v.set("size", size)
	v.set("blockable_by_crates", pluggable)
	if steady:
		v.set("active_time", 0.0)
		v.set("inactive_time", 0.0)
	v.set("death_message", "El humo quema la tela. Vuelves a intentarlo.")
	return v

## Steady vents keep the script defaults (0 s), which Godot would not save over the vent scene's
## cycle: written into the saved scene explicitly, as for the cave smoke.
func _write_steady_vents(path: String, prefixes: Array) -> void:
	var lines := FileAccess.get_file_as_string(path).split("\n")
	var out := PackedStringArray()
	for line in lines:
		out.append(line)
		for prefix in prefixes:
			if line.begins_with("[node name=\"%s" % prefix) and line.contains("instance="):
				out.append("active_time = 0.0")
				out.append("inactive_time = 0.0")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("\n".join(out))
	file.close()

## Writes `props` into the saved node `node_name`: values equal to the script default would not be
## saved over the instanced scene's own.
func _write_props(path: String, node_name: String, props: Array) -> void:
	var lines := FileAccess.get_file_as_string(path).split("
")
	var out := PackedStringArray()
	for line in lines:
		out.append(line)
		if line.begins_with("[node name=\"%s\"" % node_name):
			for p in props: out.append(p)
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("
".join(out))
	file.close()

## An invisible barrier at the edge of a chasm (the rock rim shows it), from a to b on the floor.
func _rim(parent: Node, rim_name: String, a: Vector3, b: Vector3) -> void:
	var mid := (a + b) * 0.5
	var size := Vector3(maxf(absf(b.x - a.x), 0.3), 1.2, maxf(absf(b.z - a.z), 0.3))
	solid(parent, rim_name, size, Vector3(mid.x, 0.6, mid.z))
	var n := int(maxf(size.x, size.z) / 1.6) + 1
	for k in range(n):
		var p := a.lerp(b, (k + 0.5) / n)
		_rock_model(parent, "cave_boulders", "%s_Rock_%d" % [rim_name, k], Vector3(p.x, -0.35, p.z), k * 61.0, Vector3(0.42, 0.4, 0.42))

## A chasm: no floor in `rect` (x0, z0, x1, z1); a black depth far below.
func _chasm_depth(parent: Node, rect: Rect2) -> void:
	box(parent, "ChasmDepth", Vector3(rect.size.x, 0.4, rect.size.y), Vector3(rect.get_center().x, -6.0, rect.get_center().y), col(Color(0.01, 0.01, 0.012)))

## Floor slabs (top at y = 0) covering the given rects of the room; replaces the stone floor.
func _floor(r: Node3D, rects: Array) -> void:
	var f := r.get_node_or_null("RoomFloor")
	if f: f.free()
	var g := node3d(r, "Floor")
	for k in range(rects.size()):
		var rc: Rect2 = rects[k]
		box(g, "Slab_%d" % k, Vector3(rc.size.x, 0.75, rc.size.y), Vector3(rc.get_center().x, -0.375, rc.get_center().y), pbr("stained_concrete_floor"), true)

## The look of the first room (scenes/rooms/level_01.tscn, the «ambience» reference): weathered blue
## plaster, dark wood posts at the corners, grime low on the walls, a few dead pipes up high, and
## the light: dark inside, cold light pouring in through the way out, one cold shaft from a crack in
## the ceiling. The lanterns are the only warm light. `exit_at` is the exit door's centre on the
## floor (room-local) and `out` the direction from it to the outside.
func _dress(r: Node3D, seed: int, exit_at: Vector3, out: Vector3) -> void:
	var g := node3d(r, "Dressing")
	var metal := pbr("rusted_metal")
	var wood := pbr("dark_wood_frame")
	cyl(g, "PipeLeft", 0.14, 0.14, 19.0, Vector3(-9.6, 8.7, 0), metal, Vector3(90, 0, 0))
	cyl(g, "PipeRight", 0.16, 0.16, 19.0, Vector3(9.6, 9.0, 0), metal, Vector3(90, 0, 0))
	inst(g, LIB + "Props/hanging_dead_bulb.tscn", "DeadBulb", Vector3(2.0 - seed * 3.0, 10.0, 2.0 + seed))
	for corner in [Vector3(-9.8, 5, 9.72), Vector3(9.8, 5, 9.72), Vector3(-9.72, 5, -9.75), Vector3(9.72, 5, -9.75)]:
		box(g, "CornerPost_%s%s" % ["Front" if corner.z > 0 else "Back", "Left" if corner.x < 0 else "Right"], Vector3(0.42, 10, 0.5), corner, wood)
	var grime := [["GrimeBack", Vector3(0, 0.8, -10), Vector3(90, 0, 0)], ["GrimeLeft", Vector3(-10, 0.8, 0), Vector3(90, 0, -90)],
		["GrimeRight", Vector3(10, 0.8, 0), Vector3(90, 0, 90)]]
	for item in grime:
		var d := inst(g, LIB + "Environment/wall_grime_decal.tscn", item[0], item[1]) as Node3D
		d.rotation_degrees = item[2]
	# Cold light through the way out (as through the first room's door).
	var light := spot(g, "DoorwayLight", exit_at + out * 2.8 + Vector3(0, 2.7, 0), exit_at - out * 9.0 + Vector3(0, 0, 1.5), Color(0.78, 0.86, 1.0), 16.0, 22.0, 42.0, true)
	light.light_volumetric_fog_energy = 0.55
	light.light_specular = 0.3
	light.shadow_blur = 1.4
	light.spot_attenuation = 0.55
	light.spot_angle_attenuation = 1.3
	light.shadow_caster_mask = 4294443007
	var glow := omni(g, "DoorwayGlow", exit_at + out * 2.0 + Vector3(0, 2.2, 0), Color(0.8, 0.87, 1.0), 4.5, 5.5)
	glow.light_volumetric_fog_energy = 0.3
	# A shaft of cold light from a crack in the ceiling (away from the lit walls' middle).
	var crack_at := Vector3(-7.2 + seed * 5.0, 9.9, 7.4 - seed * 2.0)
	var crack := spot(g, "CeilingCrackLight", crack_at, crack_at + Vector3(2.5, -9.9, -3.0), Color(0.7, 0.8, 1.0), 24.0, 13.0, 24.0, true)
	crack.light_volumetric_fog_energy = 1.4
	crack.light_specular = 0.25
	crack.shadow_blur = 1.2
	crack.spot_attenuation = 0.4
	crack.spot_angle_attenuation = 2.2
	crack.shadow_caster_mask = 4294443007

## A marker inside a side opening group (where the body walks in).
func _entry(group: Node3D, pos: Vector3, yaw: float) -> Marker3D:
	var m := marker(group, "Entry", pos)
	m.rotation_degrees.y = yaw
	return m

# =============================================================================================
# Room 1 — La reja
# =============================================================================================
func _room_1(rooms: Node) -> Node3D:
	# The room as it was (scenes/rooms/level_01.tscn: the «ambience» reference), made part of this
	# scene so the drawing's pieces can go in: its walls, door at the back right, light and props.
	var r := (load("res://scenes/rooms/level_01.tscn") as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	r.name = "01_LaReja"
	rooms.add_child(r)
	r.owner = scene_owner
	r.scene_file_path = ""
	for c in r.get_children(): _own(c)
	r.set("camera_mode", "FRONT")
	r.set("spawn_offset", Vector3(2.5, 0.08, 8.0))
	r.set("enter_message", "La primera sala de la instalación. Una reja corta el paso hacia el fondo.")
	# Its old lantern and lever make way for the drawing's.
	for n in ["FirstLantern", "LeverMachine_1", "ShadowLever_1"]:
		var old := r.get_node_or_null(n)
		if old: old.free()
	var p := node3d(r, "Puzzle")
	# The grate across the room: it rises when the lever is pulled (the drawing's arrows).
	var reja := r.get_node("ImpassableIronGrate") as Node3D
	r.remove_child(reja)
	p.add_child(reja)
	reja.name = "Reja"
	reja.owner = scene_owner
	reja.position = Vector3(0, 0, -3.0)
	(r.get_node("GrateThreshold") as Node3D).position.z = -3.0
	(r.get_node("SetDressing/SpinningWheel") as Node3D).position = Vector3(8.2, 0, -6.4)
	_crate(p, "CajaA", Vector3(-4.0, 0, 1.5), false, false)
	_crate(p, "CajaB", Vector3(-0.3, 0, 1.5), true, true)
	_wall_spikes(p, "Pinchos", Vector3(1.1, 0, -9.6), 1.0, "BACK")
	# The lever on its tower behind the grate, left of the door (the drawing's barred opening).
	var lever := pillar_lever(p, "Palanca", Vector3(2.0, 0, -6.5), true, [reja])
	lever.set("activation_message", "Algo rechina tras la reja. La reja sube.")
	lantern(r, "Linterna", Vector3(-1.5, 0.05, 9.0), {"facing": "BACK", "lit": false, "interaction": 1, "light_size": 12.0})
	return r

# =============================================================================================
# Room 2 — Dos palancas
# =============================================================================================
## Floor plan (room-local x, z; the camera at +z):
##   front strip z 2.5..10 (in from room 1 at the front right, x 3.6..7.6), left side x -10..-4, back
##   strip z -10..-3.5 (the door on the right wall at its end), wide enough to push both crates and
##   to walk past them once they plug the smokes. The chasm takes the rest; in it, a
##   rock island with the lantern, joined to the front strip by a narrow path of rock: chasm all
##   round the island, a horseshoe open only where the path is.
const ISLAND := Rect2(-1.8, -2.3, 3.0, 2.8)
const ISLAND_PATH := Rect2(-0.95, 0.5, 1.3, 2.0)
const CHASM := Rect2(-4.0, -3.5, 14.0, 6.0)

func _room_2(rooms: Node) -> Node3D:
	var r := _shell(rooms, "02_DosPalancas", -24.0, {"back": [[-10.0, 10.0]], "front_gap": Vector2(3.6, 7.6),
		"broken_tops": [], "spawn": Vector3(5.6, 0.08, 8.2),
		"enter_message": "Una sola linterna, en una isla de roca. El suelo se hunde a su alrededor."})
	r.set("exit_side", "RIGHT")
	_floor(r, [Rect2(-10.0, CHASM.end.y, 20.0, 10.0 - CHASM.end.y), Rect2(-10.0, -10.0, CHASM.position.x + 10.0, CHASM.end.y + 10.0),
		Rect2(CHASM.position.x, -10.0, 10.0 - CHASM.position.x, CHASM.position.y + 10.0)])
	var chasm := node3d(r, "Abismo")
	_chasm_depth(chasm, CHASM)
	var c0 := CHASM.position
	var c1 := CHASM.end
	_rim(chasm, "Rim_West", Vector3(c0.x, 0, c0.y), Vector3(c0.x, 0, c1.y))
	_rim(chasm, "Rim_Back", Vector3(c0.x, 0, c0.y), Vector3(10.0, 0, c0.y))
	_rim(chasm, "Rim_Front_A", Vector3(c0.x, 0, c1.y), Vector3(ISLAND_PATH.position.x, 0, c1.y))
	_rim(chasm, "Rim_Front_B", Vector3(ISLAND_PATH.end.x, 0, c1.y), Vector3(10.0, 0, c1.y))
	_island(chasm)
	var p := node3d(r, "Puzzle")
	# The only lantern, on the island: E turns it (left wall -> back wall -> right wall).
	lantern(p, "LinternaGiratoria", Vector3(ISLAND.get_center().x, 0.05, ISLAND.position.y + 0.3),
		{"facing": "LEFT", "lit": true, "interaction": 2, "light_size": 19.0})
	_crate(p, "CajaA", Vector3(-6.0, 0, 6.0), false, true)
	_crate(p, "CajaB", Vector3(-8.0, 0, 1.5), true, true)
	# The barred door on the right wall at the back; both levers must be pulled to open it.
	var door := _barred_gate(r, "Puerta", -6.0)
	var plank := _hanging_plank(p, "TablaColgante", Vector3(-8.0, 4.4, -8.6))
	var lever_1 := inst(p, LIB + "Levers/pillar_lever.tscn", "PalancaColgante", Vector3(-8.0, 4.4, -8.6))
	lever_1.set("projected", true)
	lever_1.set("projected_wall", "LEFT")
	plank.set("cast_on_wall", "LEFT")
	lever_1.set("targets", paths(lever_1, [door]))
	lever_1.set("activation_message", "La palanca colgada cede. Falta otra.")
	plank.set_meta("lever", "PalancaColgante")
	var lever_2 := pillar_lever(p, "PalancaTorre", Vector3(0.8, 0, -9.4), true, [door])
	lever_2.set("projected_wall", "BACK")
	lever_2.set("activation_message", "La palanca de la torre cede.")
	# The smokes at the back, across the strip that leads to the door: c and d burn until a crate
	# stands on them, e comes and goes. c is plugged first (pushed from the left); then the other
	# crate rolls behind it, along the lane by the back wall, onto d. The body walks past in front.
	_vent(p, "HumoC", Vector3(4.2, 0, -5.8), Vector3(1.8, 3.0, 7.0), true, true)
	_vent(p, "HumoD", Vector3(6.2, 0, -7.7), Vector3(1.8, 3.0, 7.0), true, true)
	_vent(p, "HumoE", Vector3(8.2, 0, -6.0), Vector3(1.8, 3.0, 7.0), false, false)
	# In through the front right (from room 1's door at its back right), out through the barred door.
	_side_opening(r, "RIGHT", Vector2(-7.4, -4.6), 3.2, pbr("weathered_blue_plaster"), "Salida", "plaster", 0)
	_dress(r, 1, Vector3(10.2, 0, -6.0), Vector3.RIGHT)
	return r

## The rock island and the narrow rock path to it: rock pillars rising from the chasm, invisible
## edges so nobody walks off them.
func _island(chasm: Node3D) -> void:
	var g := node3d(chasm, "Isla")
	var rock := pbr("cave_stone")
	for item in [["Isla", ISLAND], ["Camino", ISLAND_PATH]]:
		var rc: Rect2 = item[1]
		box(g, item[0], Vector3(rc.size.x, 6.0, rc.size.y), Vector3(rc.get_center().x, -3.0, rc.get_center().y), rock, true)
	var i0 := ISLAND.position
	var i1 := ISLAND.end
	var p0 := ISLAND_PATH.position.x
	var p1 := ISLAND_PATH.end.x
	var edges := [[Vector3(i0.x, 0, i0.y), Vector3(i0.x, 0, i1.y)], [Vector3(i1.x, 0, i0.y), Vector3(i1.x, 0, i1.y)],
		[Vector3(i0.x, 0, i0.y), Vector3(i1.x, 0, i0.y)], [Vector3(i0.x, 0, i1.y), Vector3(p0, 0, i1.y)],
		[Vector3(p1, 0, i1.y), Vector3(i1.x, 0, i1.y)], [Vector3(p0, 0, i1.y), Vector3(p0, 0, CHASM.end.y)], [Vector3(p1, 0, i1.y), Vector3(p1, 0, CHASM.end.y)]]
	for k in range(edges.size()):
		var a: Vector3 = edges[k][0]
		var b: Vector3 = edges[k][1]
		var mid := (a + b) * 0.5
		solid(g, "Edge_%d" % k, Vector3(maxf(absf(b.x - a.x), 0.2), 1.2, maxf(absf(b.z - a.z), 0.2)), Vector3(mid.x, 0.6, mid.z))
	# Rough rock round the island's sides, below its top.
	var rocks := [Vector3(i0.x, -0.9, i0.y + 0.8), Vector3(i1.x, -1.1, i0.y + 1.6), Vector3(i0.x + 1.6, -1.0, i0.y),
		Vector3(i1.x, -0.8, i1.y - 0.4), Vector3(i0.x, -1.2, i1.y - 0.6), Vector3(p0, -1.7, 1.6), Vector3(p1, -1.8, 1.0)]
	for k in range(rocks.size()):
		_rock_model(g, "cave_boulders", "Rock_%d" % k, rocks[k], k * 53.0, Vector3(0.5, 0.55, 0.5))
	# A few loose stones on top, at the island's edge (out of the way).
	_rock_model(g, "cave_boulders", "Stone_A", Vector3(i0.x + 0.35, 0.0, i0.y + 0.35), 20.0, Vector3(0.14, 0.1, 0.14))
	_rock_model(g, "cave_boulders", "Stone_B", Vector3(i1.x - 0.3, 0.0, i0.y + 0.5), 110.0, Vector3(0.1, 0.08, 0.12))

## A barred door in the right wall between z0..z0+2.8 (room-local), opened by two inputs.
func _barred_gate(r: Node3D, gate_name: String, z_center: float) -> Node3D:
	var gate := with_script(StaticBody3D.new(), "res://scripts/library/sombra_gate.gd") as StaticBody3D
	gate.position = Vector3(9.95, 0, z_center)
	gate.rotation_degrees.y = 90.0
	add(r, gate, gate_name)
	gate.set("required_inputs", 2)
	gate.set("open_offset", Vector3(0, 3.4, 0))
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.9, 3.2, 0.3)
	shape_node.shape = shape
	shape_node.position = Vector3(0, 1.6, 0)
	add(gate, shape_node, "Shape")
	var bars := inst(gate, LIB + "Gates/barred_door.tscn", "Bars", Vector3(0, 1.6, 0)) as Node3D
	bars.scale = Vector3(0.85, 0.5, 1.0)
	return gate

## A plank hanging from the ceiling on two chains; its silhouette is solid (a lever stands on it).
func _hanging_plank(parent: Node3D, plank_name: String, top: Vector3) -> Node3D:
	var b := _caster(parent, plank_name, top - Vector3(0, 0.25, 0), Vector3(1.0, 0.25, 1.6))
	box(b, "Plank", Vector3(1.0, 0.25, 1.6), Vector3(0, 0.125, 0), pbr("worn_planks"))
	for side in [-1, 1]:
		var chain := node3d(b, "Chain_%s" % ("A" if side < 0 else "B"), Vector3(0, 0.25, side * 0.65))
		for k in range(12):
			cyl(chain, "Link_%d" % k, 0.05, 0.05, 0.42, Vector3(0, 0.25 + k * 0.5, 0), pbr("rusted_metal"), Vector3(0, k * 90.0, 0), false, 8)
	return b

# =============================================================================================
# Room 3 — El abismo
# =============================================================================================
func _room_3(rooms: Node) -> Node3D:
	var r := _shell(rooms, "03_ElAbismo", -48.0, {"back": [[-10.0, 10.0]],
		"broken_tops": [], "spawn": Vector3(-8.4, 0.08, 6.2),
		"enter_message": "Un abismo parte la sala. Al otro lado, la salida."})
	r.set("exit_side", "RIGHT")
	_floor(r, [Rect2(-10.0, -10.0, 8.4, 20.0), Rect2(1.6, -10.0, 8.4, 20.0)])
	var chasm := node3d(r, "Abismo")
	_chasm_depth(chasm, Rect2(-1.6, -10.0, 3.2, 20.0))
	# Rims on both sides, open where the bridge lands (closed by invisible gates until it does).
	_rim(chasm, "Rim_West_Back", Vector3(-1.6, 0, -10.0), Vector3(-1.6, 0, 5.0))
	_rim(chasm, "Rim_West_Front", Vector3(-1.6, 0, 7.4), Vector3(-1.6, 0, 10.0))
	_rim(chasm, "Rim_East_Back", Vector3(1.6, 0, -10.0), Vector3(1.6, 0, 5.0))
	_rim(chasm, "Rim_East_Front", Vector3(1.6, 0, 7.4), Vector3(1.6, 0, 10.0))
	var p := node3d(r, "Puzzle")
	var bridge := _bridge(p)
	var gap_w := _gap_gate(p, "BordeOeste", -1.6)
	var gap_e := _gap_gate(p, "BordeEste", 1.6)
	# Wall 2 is always lit, by a light nobody sees (down in the chasm, at the front).
	lantern(chasm, "LuzPared2", Vector3(0.0, -1.6, 8.5), {"facing": "BACK", "lit": true, "interaction": 0, "light_size": 20.0, "beam_opacity": 0.0})
	# The two pushable lanterns that take turns: the right one starts lit.
	var left_lamp := inst(p, LIB + "Movable_Lanterns/movable_lantern.tscn", "LinternaIzquierda", Vector3(-3.4, 0.05, 2.0), 0.0,
		{"facing": "LEFT", "lit": false, "interaction": 1, "light_size": 12.0})
	var right_lamp := inst(p, LIB + "Movable_Lanterns/movable_lantern.tscn", "LinternaDerecha", Vector3(3.4, 0.05, -4.0), 0.0,
		{"facing": "RIGHT", "lit": true, "interaction": 0, "light_size": 12.0})
	var turns := with_script(Node.new(), "res://scripts/library/sombra_light_inverter.gd")
	add(p, turns, "LinternasAlternas")
	turns.set("source", turns.get_path_to(left_lamp))
	turns.set("targets", paths(turns, [right_lamp]))
	# Rock a at the corner of walls 1 and 2, rock b at the corner of walls 2 and 3 (fixed).
	_corner_rock(p, "PiedraA", Vector3(-8.75, 0, -8.75), Vector3(2.5, 4.0, 2.5))
	_corner_rock(p, "PiedraB", Vector3(8.75, 0, -8.75), Vector3(2.5, 4.0, 2.5))
	_crate(p, "CajaC", Vector3(-7.2, 0, 1.0), false, true)
	_crate(p, "CajaD", Vector3(-5.0, 0, 3.4), true, true)
	_crate(p, "CajaF", Vector3(7.6, 0, -5.6), true, false).set("cast_on_wall", "RIGHT")
	# Plate e swings the hanging platform across wall 2 (back to its start when released).
	var platform := _swing_platform(p, "PlataformaColgante", Vector3(-6.2, 3.85, -8.0), Vector3(11.0, 0, 0))
	platform.set("cast_on_wall", "BACK")
	plate(p, "PlacaE", Vector3(-6.0, 0, 7.2), [platform])
	_wall_spikes(p, "Pinchos_1", Vector3(9.6, 0, -7.0), 1.0, "RIGHT")
	_wall_spikes(p, "Pinchos_2", Vector3(9.6, 0, -4.2), 1.0, "RIGHT")
	var lever := pillar_lever(p, "Palanca", Vector3(7.8, 0, -3.3), true, [bridge, gap_w, gap_e])
	lever.set("projected_wall", "RIGHT")
	lever.set("activation_message", "Al otro lado, algo cede: un puente baja sobre el abismo.")
	# In on the left (from room 2's right door), out on the right (to the fragment room's left).
	var entrance := _side_opening(r, "LEFT", Vector2(5.0, 7.4), 3.2, pbr("weathered_blue_plaster"), "Entrada", "plaster", 1)
	_entry(entrance, Vector3(-8.4, 0.08, 6.2), -90.0)
	_side_opening(r, "RIGHT", Vector2(5.0, 7.4), 3.2, pbr("weathered_blue_plaster"), "Salida", "plaster", 2)
	_dress(r, 2, Vector3(10.2, 0, 6.2), Vector3.RIGHT)
	return r

## A fixed rock against two walls: a box caster (its silhouette lands on both walls) under rock.
func _corner_rock(parent: Node3D, rock_name: String, foot: Vector3, size: Vector3) -> Node3D:
	var c := _caster(parent, rock_name, foot, size)
	_rock_model(c, "cave_boulders", "Rock", Vector3.ZERO, 35.0, Vector3(size.x / 2.9, size.y / 1.55, size.z / 2.6))
	return c

func _swing_platform(parent: Node3D, plat_name: String, center: Vector3, travel: Vector3) -> Node3D:
	var b := with_script(StaticBody3D.new(), "res://scripts/library/sombra_swing_platform.gd") as StaticBody3D
	b.position = center
	add(parent, b, plat_name)
	b.set("travel", travel)
	b.set("trip_time", 4.0)
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.6, 0.3, 1.2)
	shape_node.shape = shape
	add(b, shape_node, "Shape")
	box(b, "Plank", Vector3(1.6, 0.3, 1.2), Vector3.ZERO, pbr("worn_planks"))
	for side in [-1, 1]:
		var chain := node3d(b, "Chain_%s" % ("A" if side < 0 else "B"), Vector3(side * 0.62, 0.15, 0))
		for k in range(13):
			cyl(chain, "Link_%d" % k, 0.05, 0.05, 0.42, Vector3(0, 0.25 + k * 0.5, 0), pbr("rusted_metal"), Vector3(0, k * 90.0, 0), false, 8)
	return b

## The bridge: up against the vault until the lever lowers it across the chasm.
func _bridge(parent: Node3D) -> Node3D:
	var b := with_script(StaticBody3D.new(), "res://scripts/library/sombra_lift_column.gd") as StaticBody3D
	b.position = Vector3(0, 6.0, 6.2)
	add(parent, b, "Puente")
	b.set("active_offset", Vector3(0, -6.15, 0))
	b.set("move_duration", 2.2)
	b.set("casts_wall_shadow", false)
	b.set("move_message", "")
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.8, 0.3, 2.4)
	shape_node.shape = shape
	add(b, shape_node, "Shape")
	box(b, "Deck", Vector3(3.8, 0.3, 2.4), Vector3.ZERO, pbr("worn_planks"))
	for k in range(5):
		box(b, "Beam_%d" % k, Vector3(0.18, 0.2, 2.5), Vector3(-1.6 + k * 0.8, -0.2, 0), pbr("rusted_metal"))
	for side in [-1, 1]:
		var chain := node3d(b, "Chain_%s" % ("A" if side < 0 else "B"), Vector3(side * 1.7, 0.15, 0))
		for k in range(10):
			cyl(chain, "Link_%d" % k, 0.05, 0.05, 0.42, Vector3(0, 0.25 + k * 0.5, 0), pbr("rusted_metal"), Vector3(0, k * 90.0, 0), false, 8)
	return b

## An invisible gate closing a chasm rim where the bridge lands; the lever opens it with the bridge.
func _gap_gate(parent: Node3D, gate_name: String, x: float) -> Node3D:
	var g := with_script(StaticBody3D.new(), "res://scripts/library/sombra_gate.gd") as StaticBody3D
	g.position = Vector3(x, 0, 6.2)
	add(parent, g, gate_name)
	g.set("open_offset", Vector3(0, -3.0, 0))
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.3, 1.2, 2.4)
	shape_node.shape = shape
	shape_node.position = Vector3(0, 0.6, 0)
	add(g, shape_node, "Shape")
	return g

# =============================================================================================
# Room 4 — the fragment (the old demo room), now entered on its left
# =============================================================================================
## Made part of this scene (once) so it can take a door on its left: its nodes become local and
## are moved so the room node sits at its centre (like the other rooms).
func _room_4(rooms: Node) -> Node3D:
	var r := rooms.get_node("04_The_Fragment") as Node3D
	if r.scene_file_path != "":
		r.scene_file_path = ""
		for c in r.get_children(): _own(c)
	var off: float = r.get("center_offset_z")
	if not is_zero_approx(off):
		for c in r.get_children():
			if c is Node3D: (c as Node3D).position.z -= off
		r.position.z += off
		r.set("center_offset_z", 0.0)
	for n in ["Entry_from_sala3"]:
		var old := r.get_node_or_null(n)
		if old: old.free()
	var wall := r.get_node_or_null("LeftReceiver") as MeshInstance3D
	var wall_mat: Material = wall.material_override if wall else pbr("aged_plaster_wall")
	var entrance := _side_opening(r, "LEFT", Vector2(3.0, 5.4), 3.2, wall_mat, "Entrada", "plaster", 3)
	_entry(entrance, Vector3(-8.4, 0.08, 4.2), -90.0)
	_front_boundary(r, Vector2.ZERO)
	return r

func _own(n: Node) -> void:
	n.owner = scene_owner
	if n.scene_file_path != "": return
	for c in n.get_children(): _own(c)
