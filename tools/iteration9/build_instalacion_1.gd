extends "res://tools/iteration9/build_antes_de_la_puerta.gd"
## Iteration 9 (authoring): Installation 1 rebuilt from references/Level Design (drawing 2 +
## Level Design.docx). REPLACES rooms 01-03 of scenes/sequences/s4_installation_1.tscn with three
## rooms built as ordinary nodes (edit them by hand in Godot afterwards); room 04 (the fragment) is
## kept. Rooms are joined by openings: crossing one, the body walks on from the next room's
## entrance (SombraRoom.exit_side / exit_to).
##   Godot --headless --path . --script res://tools/iteration9/build_instalacion_1.gd
##
## Room 1 «La reja»       wall 1 (back). Crate a fixed, crate b tall and movable, shadow spikes, the
##                        lever on a tower behind the grate: it lifts the grate (la reja).
## Room 2 «Dos palancas»  walls 1 (left) and 2 (back). Crates a, b movable; a lever on a plank hanging
##                        from a chain (wall 1) and one on a tower (wall 2): BOTH open the barred
##                        door. A chasm in the floor (the lanterns stand on a rock in it). Smokes c
##                        and d steady until a crate plugs them (each against a wall), e cycles.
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
		"lintels": o.get("lintels", []), "spawn": o.get("spawn", Vector3(0, 0.08, 7.0)), "first": o.get("first", false)}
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

## Light industrial dressing: pipes along the walls high up, a hanging dead bulb, a fallen girder.
func _dress(r: Node3D, seed: int) -> void:
	var g := node3d(r, "Dressing")
	var metal := pbr("rusted_metal")
	cyl(g, "PipeLeft", 0.14, 0.14, 19.0, Vector3(-9.6, 8.7, 0), metal, Vector3(90, 0, 0))
	cyl(g, "PipeLeft_2", 0.09, 0.09, 19.0, Vector3(-9.6, 8.25, 0), metal, Vector3(90, 0, 0))
	cyl(g, "PipeRight", 0.16, 0.16, 19.0, Vector3(9.6, 9.0, 0), metal, Vector3(90, 0, 0))
	box(g, "FallenGirder", Vector3(7.5, 0.35, 0.3), Vector3(-6.5 + seed * 2.0, 9.3, 4.0), metal, false, Vector3(0, 20 + seed * 9, -12))
	inst(g, LIB + "Props/hanging_dead_bulb.tscn", "DeadBulb", Vector3(2.0 - seed * 3.0, 9.2, 2.0))
	omni(g, "RoomFill", Vector3(0, 7.5, 4.0), INDUSTRIAL, 0.9, 22.0)

## The way from a room's back wall (between x0 and x1) to the front of the next room in the chain:
## a 4 m concrete corridor with a steel frame at each end and a lamp. The body walks through it
## (no jump cut): out through the back of one room, in through the front of the next.
func _back_corridor(r: Node3D, x0: float, x1: float, height: float) -> Node3D:
	var g := node3d(r, "Salida")
	var w := x1 - x0
	var mid := (x0 + x1) * 0.5
	var concrete := pbr("damaged_concrete")
	var steel := pbr("rusted_metal")
	box(g, "CorridorFloor", Vector3(w + 1.0, 0.75, 4.2), Vector3(mid, -0.375, -12.0), pbr("stained_concrete_floor"), true)
	box(g, "CorridorWall_A", Vector3(0.5, height + 1.0, 4.0), Vector3(x0 - 0.25, (height + 1.0) * 0.5, -12.0), concrete, true)
	box(g, "CorridorWall_B", Vector3(0.5, height + 1.0, 4.0), Vector3(x1 + 0.25, (height + 1.0) * 0.5, -12.0), concrete, true)
	box(g, "CorridorRoof", Vector3(w + 1.0, 0.5, 4.0), Vector3(mid, height + 0.25, -12.0), concrete)
	for k in range(2):
		var z := -10.1 if k == 0 else -13.9
		box(g, "Frame_%d_PostA" % k, Vector3(0.3, height + 0.25, 0.3), Vector3(x0 + 0.15, (height + 0.25) * 0.5, z), steel)
		box(g, "Frame_%d_PostB" % k, Vector3(0.3, height + 0.25, 0.3), Vector3(x1 - 0.15, (height + 0.25) * 0.5, z), steel)
		box(g, "Frame_%d_Header" % k, Vector3(w + 0.8, 0.36, 0.36), Vector3(mid, height + 0.1, z), steel, false, Vector3(0, 0, 2.0 if k == 0 else -1.5))
	cyl(g, "CeilingPipe", 0.1, 0.1, 4.0, Vector3(x0 + 0.35, height - 0.25, -12.0), steel, Vector3(90, 0, 0))
	inst(g, LIB + "Props/hanging_dead_bulb.tscn", "Bulb", Vector3(mid, height - 0.2, -12.0))
	omni(g, "CorridorLight", Vector3(mid, height - 0.6, -12.0), Color(0.9, 0.78, 0.55), 1.4, 6.0)
	return g

## A marker inside a side opening group (where the body walks in).
func _entry(group: Node3D, pos: Vector3, yaw: float) -> Marker3D:
	var m := marker(group, "Entry", pos)
	m.rotation_degrees.y = yaw
	return m

# =============================================================================================
# Room 1 — La reja
# =============================================================================================
func _room_1(rooms: Node) -> Node3D:
	var r := _shell(rooms, "01_LaReja", 0.0, {"first": true, "spawn": Vector3(2.5, 0.08, 8.0),
		# The way out is at the back left (the corridor reaches room 2 at its front left).
		"back": [[-10.0, -9.6], [-7.6, 6.5], [6.5, 10.0]], "lintels": [[-9.6, -7.6]],
		"broken_tops": [["BackReceiver_0", 8.8], ["BackReceiver_2", 9.3]],
		"enter_message": "La primera sala de la instalación. Una reja corta el paso hacia el fondo."})
	r.set("exit_side", "BACK")
	var p := node3d(r, "Puzzle")
	# The grate across the room: it rises when the lever is pulled (the drawing's arrows).
	var reja := inst(p, LIB + "Gates/iron_grate.tscn", "Reja", Vector3(0, 0, -3.0))
	_crate(p, "CajaA", Vector3(-4.0, 0, 1.5), false, false)
	_crate(p, "CajaB", Vector3(-2.0, 0, 1.5), true, true)
	_wall_spikes(p, "Pinchos", Vector3(1.1, 0, -9.6), 1.0, "BACK")
	var lever := pillar_lever(p, "Palanca", Vector3(2.0, 0, -6.5), true, [reja])
	lever.set("activation_message", "Algo rechina tras la reja. La reja sube.")
	lantern(r, "Linterna", Vector3(-1.5, 0.05, 9.0), {"facing": "BACK", "lit": false, "interaction": 1, "light_size": 12.0})
	# The lintel comes down to the corridor's height.
	var lintel := r.get_node("BackLintel_3") as MeshInstance3D
	(lintel.mesh as BoxMesh).size.y = 6.8
	lintel.position.y = 6.6
	var lintel_body := r.get_node("BackLintel_3Collision") as StaticBody3D
	lintel_body.position.y = 6.6
	((lintel_body.get_node("Shape") as CollisionShape3D).shape as BoxShape3D).size.y = 6.8
	_back_corridor(r, -9.6, -7.6, 3.2)
	# The barred window of the drawing, high on wall 1 beside the tower (out of the light).
	var bars := inst(r, LIB + "Gates/barred_door.tscn", "Ventanuco", Vector3(7.2, 5.2, -9.9)) as Node3D
	bars.scale = Vector3(0.5, 0.4, 1.0)
	_dress(r, 0)
	return r

# =============================================================================================
# Room 2 — Dos palancas
# =============================================================================================
func _room_2(rooms: Node) -> Node3D:
	var r := _shell(rooms, "02_DosPalancas", -24.0, {"back": [[-10.0, 10.0]], "front_gap": Vector2(-9.6, -7.6),
		"broken_tops": [], "spawn": Vector3(-8.4, 0.08, 8.2),
		"enter_message": "Dos palancas, una puerta. El suelo se hunde en el centro."})
	r.set("exit_side", "RIGHT")
	# The floor: the left part and a front strip toward the door; the chasm takes the rest.
	_floor(r, [Rect2(-10.0, -10.0, 7.0, 20.0), Rect2(-3.0, 6.0, 13.0, 4.0), Rect2(-2.2, -7.0, 2.6, 12.0)])
	var chasm := node3d(r, "Abismo")
	_chasm_depth(chasm, Rect2(-3.0, -10.0, 13.0, 16.0))
	_rim(chasm, "Rim_West", Vector3(-3.0, 0, -10.0), Vector3(-3.0, 0, 6.0))
	_rim(chasm, "Rim_Front", Vector3(-3.0, 0, 6.0), Vector3(10.0, 0, 6.0))
	var p := node3d(r, "Puzzle")
	# Both lanterns stand on a rock in the chasm: one lights wall 1 (left), one wall 2 (back), and
	# their squares meet at the corner.
	lantern(p, "LinternaPared1", Vector3(0.3, 0.05, -6.0), {"facing": "LEFT", "lit": true, "interaction": 0, "light_size": 8.0})
	lantern(p, "LinternaPared2", Vector3(-1.5, 0.05, 4.0), {"facing": "BACK", "lit": true, "interaction": 0, "light_size": 17.0})
	_crate(p, "CajaA", Vector3(-5.0, 0, 8.0), false, true)
	_crate(p, "CajaB", Vector3(-5.6, 0, 4.4), true, true)
	# The barred door on the right wall; both levers must be pulled to open it.
	var door := _barred_gate(r, "Puerta", 7.8)
	var plank := _hanging_plank(p, "TablaColgante", Vector3(-8.0, 4.4, -9.0))
	var lever_1 := inst(p, LIB + "Levers/pillar_lever.tscn", "PalancaColgante", Vector3(-8.0, 4.4, -9.0))
	lever_1.set("projected", true)
	lever_1.set("projected_wall", "LEFT")
	plank.set("cast_on_wall", "LEFT")
	lever_1.set("targets", paths(lever_1, [door]))
	lever_1.set("activation_message", "La palanca colgada cede. Falta otra.")
	plank.set_meta("lever", "PalancaColgante")
	var lever_2 := pillar_lever(p, "PalancaTorre", Vector3(-4.6, 0, -1.5), true, [door])
	lever_2.set("projected_wall", "BACK")
	lever_2.set("activation_message", "La palanca de la torre cede.")
	# Smokes: c against the front wall, d against the chasm's rim (a crate plugs each and leaves
	# the other half of the strip free), e cycles on its own.
	_vent(p, "HumoC", Vector3(1.0, 0, 9.0), Vector3(1.8, 3.0, 8.0), true, true)
	_vent(p, "HumoD", Vector3(4.0, 0, 6.9), Vector3(1.8, 3.0, 8.0), true, true)
	_vent(p, "HumoE", Vector3(6.8, 0, 8.0), Vector3(1.8, 3.0, 4.4), false, false)
	box(r, "FrontWall", Vector3(13.0, 1.4, 0.4), Vector3(3.5, 0.7, 10.2), pbr("aged_plaster_wall"), true)
	# In through the front left (the corridor from room 1), out through the barred door on the right.
	_side_opening(r, "RIGHT", Vector2(6.4, 9.2), 3.2, pbr("aged_plaster_wall"), "Salida", "industrial", 2)
	_dress(r, 1)
	return r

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
	var entrance := _side_opening(r, "LEFT", Vector2(5.0, 7.4), 3.2, pbr("aged_plaster_wall"), "Entrada", "industrial", 1)
	_entry(entrance, Vector3(-8.4, 0.08, 6.2), -90.0)
	_side_opening(r, "RIGHT", Vector2(5.0, 7.4), 3.2, pbr("aged_plaster_wall"), "Salida", "industrial", 0)
	_dress(r, 2)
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
	var entrance := _side_opening(r, "LEFT", Vector2(3.0, 5.4), 3.2, wall_mat, "Entrada", "industrial", 3)
	_entry(entrance, Vector3(-8.4, 0.08, 4.2), -90.0)
	_front_boundary(r, Vector2.ZERO)
	return r

func _own(n: Node) -> void:
	n.owner = scene_owner
	if n.scene_file_path != "": return
	for c in n.get_children(): _own(c)
