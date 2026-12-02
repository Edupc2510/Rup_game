extends "res://tools/build_levels.gd"
## Iteration 9 (authoring): «Antes de la puerta», built from references/Level Design (drawing 1 +
## Level Design.docx). It is the first room of the discovery cave: this tool REPLACES room
## 01 of scenes/sequences/s2c_discovery_cave.tscn (the room before the Star Gate) and keeps
## everything else of that scene. Edit the result by hand in Godot afterwards.
##   Godot --headless --path . --script res://tools/iteration9/build_antes_de_la_puerta.gd
##
## The room is a wide, shallow rock corridor seen from the front (camera FRONT). Wall 1 is the
## back wall; its lit area (the grey zone of the drawing) is the projectable surface used.
## Elements, named after the letters of the drawing:
##   PiedraA      fixed stone close to the camera; turns see-through when it hides the body.
##   ColganteB    plank on chains; plate C lowers it to the height that bridges stones A and D.
##   PlacaC       pressure plate: lowers ColganteB while the body stands on it.
##   PiedraD      fixed stone (tall block + lower step on its right) with the lever on top.
##   Palanca      shadow lever on PiedraD: switches smoke E off and smoke F on; again: F off, E on.
##   Pinchos      spikes that exist only in the shadow world, on wall 1 between stones A and D.
##   HumoE        horizontal smoke jet across the corridor between plate C and stone D (starts ON).
##   HumoF        horizontal smoke jet closing the right end, in front of the exit (starts OFF).
##   Salida       opening in the RIGHT wall, behind smoke F: on to the Star Gate cavern.
## Solution: Q left of stone A (the shadow waits there) -> body onto plate C (B comes down) -> Q ->
## shadow: A -> B -> D -> lever (E off, F on) -> body crosses E -> Q right of D -> shadow climbs
## D's step -> lever (F off, E on) -> body through the right opening.

const CAVE_SCENE := "res://scenes/sequences/s2c_discovery_cave.tscn"
const OLD_ROOM := "01_LaSombra"
const ROOM_NAME := "01_AntesDeLaPuerta"
const CAVE := "res://scenes/library/Cave/"
const WARM := Color(1.0, 0.66, 0.34)
const CAVE_COLD := Color(0.5, 0.6, 0.76)
## Depth of the walkable corridor: from the back wall (z = -10) to this line.
const FRONT_Z := -2.6
## Depth at which the puzzle pieces stand (between the lantern and wall 1).
const PIECE_Z := -6.5
## The exit opening in the right wall (room-local z range) and its height.
const DOOR_Z := Vector2(-7.6, -5.2)
const DOOR_H := 3.2

func _initialize() -> void:
	_parse_args()
	var packed := load(CAVE_SCENE) as PackedScene
	var cave := packed.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	scene_owner = cave
	var rooms := cave.get_node("Rooms")
	for old in [OLD_ROOM, ROOM_NAME]:
		var node := rooms.get_node_or_null(old)
		if node: node.free()
	var r := _level(rooms)
	rooms.move_child(r, 0)
	# Where the body comes out in the Star Gate cavern: a mine opening in its left wall.
	var cavern := rooms.get_node("02_LaPuertaDeLaEstrella") as Node3D
	var old_entry := cavern.get_node_or_null("Entry_from_antes")
	if old_entry: old_entry.free()
	var entry := _cavern_left_entrance(cavern)
	r.set("exit_to", r.get_path_to(entry))
	var out := PackedScene.new()
	var err := out.pack(cave)
	if err != OK: push_error("Could not pack the cave (%d)" % err)
	else:
		ResourceSaver.save(out, CAVE_SCENE)
		_write_steady_smoke()
		print("  rebuilt room 1 of ", CAVE_SCENE)
	cave.free()
	quit(0)

func _level(rooms: Node) -> Node3D:
	var stone := pbr("cave_stone")
	var r := room(rooms, ROOM_NAME, 0.0, {"first": true, "connector": false, "wall_mat": stone,
		"spawn": Vector3(-8.4, 0.08, -6.0),
		"enter_message": "Un túnel de roca. Más adelante, una luz vieja sobre la piedra.",
		# Wall 1: pieces of different heights at its ends (a broken skyline, outside the lit area so
		# no seam crosses the light). Every piece is flush with the wall plane.
		"back_segments": [[-10.0, -4.2], [-4.2, 7.0], [7.0, 10.0]], "lintels": []})
	r.set("exit_side", "RIGHT")
	_shape_room(r, stone)
	_right_wall_with_exit(r, stone)
	var pieces := node3d(r, "Puzzle")
	var b := _colgante_b(pieces)
	_piedra_a(pieces)
	var placa := plate(pieces, "PlacaC", Vector3(0.15, 0, -6.0), [b])
	placa.set("plate_size", Vector2(1.3, 1.3))
	_pinchos(pieces)
	# Horizontal smoke: jets from pipes in wall 1 that cross the whole corridor toward the camera.
	var humo_e := _smoke_jet(pieces, "HumoE", 1.45, 1.0, "DISABLE")
	var humo_f := _smoke_jet(pieces, "HumoF", 8.9, 2.0, "ENABLE")
	_piedra_d(pieces)
	var lever := inst(pieces, LIB + "Levers/pillar_lever.tscn", "Palanca", Vector3(2.6, 3.2, PIECE_Z))
	lever.set("targets", paths(lever, humo_e + humo_f))
	lever.set("one_shot", false)
	lever.set("projected", true)
	lever.set("activation_message", "La palanca cruje. Un humo se apaga y otro despierta.")
	# The light of wall 1: an old lantern far in front, out of the camera's view (the drawing only
	# shows its grey square on the wall). Lit for good; nothing toggles it.
	lantern(r, "LinternaPared1", Vector3(1.0, 0.05, 6.0), {"facing": "BACK", "lit": true, "interaction": 0, "light_size": 11.0})
	hint(r, "release", Vector3(-6.5, 0, -6.0), "hint_release",
		"Esa sombra eres tú. Q la suelta sobre la roca iluminada; Q otra vez vuelve al cuerpo.", "shadow_switch", 3.4)
	_ceiling(r)
	_light(r)
	return r

# ---------------------------------------------------------------------------------------------
## Corridor shell: a shallow walkable floor with a broken front edge, irregular side walls of rock,
## a low dark vault. Wall 1 (back) stays flat where the light falls.
func _shape_room(r: Node3D, stone: Material) -> void:
	for n in ["CeilingCrossBeam_0", "CeilingCrossBeam_1", "CeilingCrossBeam_2", "CeilingCrossBeam_3", "CeilingCrossBeam_4", "BackCornice", "FrontCameraBoundary", "RoomFloor"]:
		var node := r.get_node_or_null(n)
		if node: node.free()
	(r.get_node("LowVaultCeiling") as MeshInstance3D).material_override = col(Color(0.05, 0.05, 0.055))
	var ground := node3d(r, "Ground")
	# Wall 1 is not one flat block: its pieces end at different heights (a broken top edge).
	for piece in [["BackReceiver_0", 8.6], ["BackReceiver_2", 9.4]]:
		var h: float = piece[1]
		var mesh := r.get_node(piece[0]) as MeshInstance3D
		(mesh.mesh as BoxMesh).size.y = h
		mesh.position.y = h * 0.5
		var body := r.get_node(piece[0] + "Collision") as StaticBody3D
		body.position.y = h * 0.5
		((body.get_node("Shape") as CollisionShape3D).shape as BoxShape3D).size.y = h
	# Walkable corridor floor (top at y = 0).
	box(ground, "CorridorFloor", Vector3(20.5, 0.75, 7.8), Vector3(0, -0.375, -6.3), pbr("aged_stone"), true)
	# In front of it the floor has caved in: broken slabs lower down, seen by the camera.
	var slabs := [[-7.5, 0.9, 3.6, -0.55, 4.0], [-2.0, 1.4, 5.0, -0.8, -6.0], [3.8, 1.0, 4.2, -0.6, 7.0], [8.4, 1.6, 3.4, -0.9, -3.0]]
	for k in range(slabs.size()):
		var sl: Array = slabs[k]
		box(ground, "BrokenSlab_%d" % k, Vector3(sl[2], 0.5, 2.2), Vector3(sl[0], sl[3], -1.1 + sl[1] * 0.4), pbr("aged_stone"), false, Vector3(sl[4], fmod(k * 23.0, 17.0) - 8.0, sl[4] * 0.6))
	box(ground, "CavedInDepth", Vector3(20.5, 0.4, 13.0), Vector3(0, -2.2, 3.6), col(Color(0.03, 0.03, 0.035)))
	# Invisible edge of the walkable corridor (the drop in front), plus rubble that marks it.
	solid(ground, "FrontEdge", Vector3(20.5, 4.0, 0.3), Vector3(0, 2.0, FRONT_Z))
	var rubble := node3d(ground, "EdgeRubble")
	for k in range(4):
		var boulder := inst(rubble, CAVE + "cave_boulders.tscn", "EdgeBoulders_%d" % k, Vector3(-8.0 + k * 5.4, -0.15, FRONT_Z + 0.6), 37.0 * k + 15.0) as Node3D
		boulder.scale = Vector3(0.8, 0.35, 0.5)
	# Floor detail on the walkable part: low cracked slabs, never higher than a step.
	box(ground, "RaisedSlab_0", Vector3(2.4, 0.08, 1.6), Vector3(-6.0, 0.04, -8.4), pbr("aged_stone"), false, Vector3(0, 12, 0))
	box(ground, "RaisedSlab_1", Vector3(1.8, 0.06, 1.2), Vector3(5.6, 0.03, -4.0), pbr("aged_stone"), false, Vector3(0, -20, 0))
	# Rock in front of the side walls and in the corners: the corridor is not a box. Nothing of it
	# stands on wall 1's lit area.
	var rock := node3d(r, "Rock")
	inst(rock, CAVE + "cave_rock_wall.tscn", "LeftWallRock", Vector3(-10.5, 0, -6.0), 90.0)
	inst(rock, CAVE + "cave_rock_wall.tscn", "LeftCornerRock", Vector3(-8.9, 0, -10.6), 10.0)
	inst(rock, CAVE + "cave_rock_wall.tscn", "RightWallRock", Vector3(10.7, 0, 1.5), -90.0)
	(inst(rock, CAVE + "cave_rock_wall.tscn", "RightExitJamb", Vector3(10.7, 0, -9.4), -70.0) as Node3D).scale = Vector3(0.35, 1.0, 0.5)
	# Above the broken skyline of wall 1: the rock continues into darkness.
	for k in range(4):
		var high := inst(rock, CAVE + "cave_rock_wall.tscn", "HighRock_%d" % k, Vector3(-8.0 + k * 5.5, 8.4 + (k % 2) * 0.8, -11.6), (k * 29) % 21 - 10.0) as Node3D
		high.scale = Vector3(0.8, 0.6, 0.6)
	(inst(rock, CAVE + "cave_stalagmite.tscn", "Stalagmite_Left", Vector3(-9.0, 0, -4.0), 20.0) as Node3D).scale = Vector3(1.1, 1.3, 1.1)

## Stone a: fixed, close to the camera; its silhouette is the first step for the shadow.
func _piedra_a(parent: Node3D) -> void:
	var a := _caster(parent, "PiedraA", Vector3(-1.9, 0, -3.75), Vector3(1.8, 1.5, 1.3))
	var look_node := with_script(Node3D.new(), "res://scripts/library/sombra_see_through.gd")
	add(a, look_node, "SeeThrough")
	_rock_model(look_node, "cave_boulders", "Rock", Vector3.ZERO, 20.0, Vector3(0.62, 0.98, 0.5))

## Stone d: fixed. A tall block (its left face cannot be climbed from the floor) and a lower step
## on its right; the lever sits on top of the tall block.
func _piedra_d(parent: Node3D) -> Node3D:
	var d := node3d(parent, "PiedraD")
	var tall := _caster(d, "PiedraD_Alta", Vector3(2.6, 0, PIECE_Z), Vector3(0.8, 3.2, 1.5))
	var step := _caster(d, "PiedraD_Escalon", Vector3(3.5, 0, PIECE_Z), Vector3(1.0, 1.6, 1.5))
	_rock_model(tall, "cave_boulders", "Rock", Vector3.ZERO, 0.0, Vector3(0.27, 2.02, 0.56))
	_rock_model(step, "cave_boulders", "Rock", Vector3.ZERO, 180.0, Vector3(0.33, 1.01, 0.56))
	return d

## Hanging b: a plank on two chains. Up by default; plate C lowers it by 3 m.
func _colgante_b(parent: Node3D) -> Node:
	var b := with_script(StaticBody3D.new(), "res://scripts/library/sombra_lift_column.gd") as StaticBody3D
	b.position = Vector3(0.75, 5.45, PIECE_Z)
	add(parent, b, "ColganteB")
	b.set("active_offset", Vector3(0, -3.0, 0))
	b.set("move_duration", 1.6)
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.6, 0.3, 1.2)
	shape_node.shape = shape
	add(b, shape_node, "Shape")
	box(b, "Plank", Vector3(1.6, 0.3, 1.2), Vector3.ZERO, pbr("worn_planks"))
	for side in [-1, 1]:
		var chain := node3d(b, "Chain_%s" % ("L" if side < 0 else "R"), Vector3(side * 0.62, 0.15, 0))
		for k in range(16):
			cyl(chain, "Link_%d" % k, 0.05, 0.05, 0.42, Vector3(0, 0.25 + k * 0.5, 0), pbr("rusted_metal"), Vector3(0, k * 90.0, 0), false, 8)
	return b

## The vent scene cycles (2 s on, 2.5 s off) and is plugged by crates. Smoke E and F are steady and
## no crate plugs them, but those values equal the script defaults, so Godot would not save them
## over the vent scene's: they are written into the saved scene explicitly.
func _write_steady_smoke() -> void:
	var text := FileAccess.get_file_as_string(CAVE_SCENE)
	var lines := text.split("
")
	var out := PackedStringArray()
	for line in lines:
		out.append(line)
		if line.begins_with("[node name=\"Humo") and line.contains("instance="):
			out.append("active_time = 0.0")
			out.append("inactive_time = 0.0")
			out.append("blockable_by_crates = false")
	var cleaned := PackedStringArray()
	var in_vent := false
	for line in out:
		if line.begins_with("[node"): in_vent = line.begins_with("[node name=\"Humo") and line.contains("instance=")
		if in_vent and line == "blockable_by_crates = true": continue
		cleaned.append(line)
	var file := FileAccess.open(CAVE_SCENE, FileAccess.WRITE)
	file.store_string("
".join(cleaned))
	file.close()

## A horizontal smoke jet: a pipe set in wall 1 blows smoke across the whole corridor, toward the
## camera (the library smoke pipe turned so its jet runs along +Z). `width` = its thickness along
## the wall. Steady (no cycle): only the lever switches it. Returns [the hazard].
func _smoke_jet(parent: Node3D, jet_name: String, x: float, width: float, mode: String) -> Array:
	var group := node3d(parent, jet_name)
	var length := FRONT_Z + 10.0
	# The pipe sits 3.3 m behind the node along the jet: put it in wall 1 (z = -10).
	var v := inst(group, LIB + "Hazards/smoke_pipe.tscn", jet_name + "_0", Vector3(x, 0, -10.0 + 3.3), -90.0)
	v.set("size", Vector3(length, 2.4, width))
	v.set("mechanism_mode", mode)
	v.set("enabled", mode != "ENABLE")
	# Steady (written into the saved scene by _write_steady_smoke).
	v.set("active_time", 0.0)
	v.set("inactive_time", 0.0)
	v.set("blockable_by_crates", false)
	v.set("death_message", "El humo quema la tela. Vuelves a intentarlo.")
	# Centre the deadly box on the corridor (from wall 1 to the front edge).
	(v as Node3D).position.z = -10.0 + length * 0.5
	return [v]

## Spikes that exist only in the shadow world: a hazard on wall 1 between stones A and D, drawn
## there as a row of teeth where the light falls. The body is never hurt by them.
func _pinchos(parent: Node3D) -> void:
	var spikes := with_script(Node3D.new(), "res://scripts/library/sombra_hazard.gd") as Node3D
	spikes.position = Vector3(0.6, 0.0, -9.6)
	add(parent, spikes, "Pinchos")
	spikes.set("size", Vector3(3.2, 0.7, 1.0))
	spikes.set("affects_body", false)
	spikes.set("affects_shadow", true)
	spikes.set("shadow_teeth", 9)
	spikes.set("show_danger_zone", false)

## The right wall with the exit opening, a mine adit (see _side_opening).
func _right_wall_with_exit(r: Node3D, stone: Material) -> void:
	_side_opening(r, "RIGHT", DOOR_Z, DOOR_H, stone, "Salida")

## Replaces a room's whole LEFT/RIGHT receiver wall by the same wall with an opening (`z_range`
## room-local, `height` high): two pieces and a lintel, all still receiver surfaces. Through it, a
## mine adit: rough stone with timber sets, closed by rock at its far end (no hole into the void).
## Returns the group node of the opening.
func _side_opening(r: Node3D, side: String, z_range: Vector2, height: float, stone: Material, group_name: String, style: String = "mine", variant: int = 0) -> Node3D:
	var sx := 1.0 if side == "RIGHT" else -1.0
	var base := "RightReceiver" if side == "RIGHT" else "LeftReceiver"
	for n in [base, base + "Collision", base + "_0", base + "_0Collision", base + "_1", base + "_1Collision", base.replace("Receiver", "Lintel"), base.replace("Receiver", "Lintel") + "Collision", group_name]:
		var node := r.get_node_or_null(n)
		if node: node.free()
	var wall_x := sx * 10.25
	var pieces := [[base + "_0", -10.0, z_range.x, 0.0, 10.0], [base + "_1", z_range.y, 10.0, 0.0, 10.0],
		[base.replace("Receiver", "Lintel"), z_range.x, z_range.y, height, 10.0]]
	for p in pieces:
		var depth: float = p[2] - p[1]
		var tall: float = p[4] - p[3]
		var piece := box(r, p[0], Vector3(0.5, tall, depth), Vector3(wall_x, p[3] + tall * 0.5, (p[1] + p[2]) * 0.5), stone, true)
		piece.set_meta("receiver_wall", side)
	var g := node3d(r, group_name)
	if style == "industrial": _industrial_passage(g, sx, z_range, height, variant)
	elif style == "plaster": _plaster_passage(g, sx, z_range, height, variant)
	else: _mine_passage(g, sx, z_range, height, stone)
	return g

## The mine adit behind an opening: rough rock, timber sets, rock and rubble at its end.
func _mine_passage(g: Node3D, sx: float, z_range: Vector2, height: float, stone: Material) -> void:
	var mid := (z_range.x + z_range.y) * 0.5
	var w := z_range.y - z_range.x
	var reach := 5.5
	var cx := sx * (10.5 + reach * 0.5)
	# The adit: floor, rough walls and a low roof, closed by rock where it bends away.
	box(g, "AditFloor", Vector3(reach + 0.6, 0.75, w + 1.0), Vector3(sx * (10.2 + reach * 0.5), -0.375, mid), pbr("aged_stone"), true)
	box(g, "AditWall_A", Vector3(reach, height + 1.0, 0.5), Vector3(cx, (height + 1.0) * 0.5, z_range.x - 0.25), stone, true)
	box(g, "AditWall_B", Vector3(reach, height + 1.0, 0.5), Vector3(cx, (height + 1.0) * 0.5, z_range.y + 0.25), stone, true)
	box(g, "AditRoof", Vector3(reach, 0.6, w + 1.0), Vector3(cx, height + 0.3, mid), stone)
	box(g, "AditEnd", Vector3(0.5, height + 1.0, w + 1.0), Vector3(sx * (10.5 + reach), (height + 1.0) * 0.5, mid), stone, true)
	# Rock over the adit's flat faces and at its end: it reads as dug out of the mountain.
	_rock_model(g, "cave_rock_wall", "AditRock_End", Vector3(sx * (10.2 + reach), 0, mid), -90.0 * sx, Vector3(0.45, 0.42, 0.35))
	_rock_model(g, "cave_boulders", "AditRubble", Vector3(sx * (9.6 + reach), 0, mid + w * 0.25), 40.0, Vector3(0.5, 0.45, 0.5))
	_rock_model(g, "cave_boulders", "AditRubble_2", Vector3(sx * (8.8 + reach), 0, mid - w * 0.3), 160.0, Vector3(0.35, 0.3, 0.4))
	# Timber sets along the adit (the first one frames the opening itself).
	var wood := pbr("worn_planks")
	for k in range(4):
		var x := sx * (10.05 + k * 1.6)
		var lean := (k % 2) * 2.0 - 1.0
		box(g, "Set_%d_PostA" % k, Vector3(0.26, height, 0.26), Vector3(x, height * 0.5, z_range.x + 0.13), wood, false, Vector3(lean * 2.5, 0, -lean * 1.5))
		box(g, "Set_%d_PostB" % k, Vector3(0.26, height, 0.26), Vector3(x, height * 0.5, z_range.y - 0.13), wood, false, Vector3(-lean * 3.0, 0, lean * 1.0))
		box(g, "Set_%d_Cap" % k, Vector3(0.32, 0.3, w + 0.5), Vector3(x, height - 0.05, mid), wood, false, Vector3(lean * 3.5, 0, 0))
	# Broken, irregular edges around the opening on the room side: rocks over the jambs and lintel.
	var face := sx * 9.85
	_rock_model(g, "cave_boulders", "JambRock_A", Vector3(face, 0, z_range.x - 0.55), 25.0, Vector3(0.32, 1.7, 0.42))
	_rock_model(g, "cave_boulders", "JambRock_B", Vector3(face, 0, z_range.y + 0.6), -35.0, Vector3(0.3, 1.45, 0.4))
	_rock_model(g, "cave_boulders", "JambRock_LowB", Vector3(face - sx * 0.1, 0, z_range.y + 1.35), 70.0, Vector3(0.28, 0.6, 0.3))
	_rock_model(g, "cave_boulders", "LintelRock", Vector3(face, height - 0.35, mid - 0.2), 10.0, Vector3(0.32, 0.6, 1.05))
	_rock_model(g, "cave_boulders", "LintelRock_2", Vector3(face, height + 0.15, mid + 0.9), 80.0, Vector3(0.3, 0.45, 0.6))
	_rock_model(g, "cave_stalagmite", "HangingRock", Vector3(face - sx * 0.2, height + 0.4, z_range.x + 0.3), 0.0, Vector3(0.45, 0.35, 0.45)).rotation_degrees = Vector3(180, 30, 0)
	# Cold air and light through the opening: it reads as a way through from the room.
	omni(g, "AditGlow", Vector3(cx, 1.8, mid), CAVE_COLD, 1.6, 6.0)
	omni(g, "DoorwayGlow", Vector3(sx * 9.4, 2.2, mid), CAVE_COLD, 1.8, 4.5)

## An industrial doorway (the installations): a steel portal frame on the room side, a concrete
## corridor with a pipe and a lamp, closed at its far end by a steel door (the facility goes on).
## `variant` changes the details so no two doors look alike: 0 a caged lamp over the frame, 1 a
## damaged frame with fallen concrete and a loose cable, 2 a gate housing over the frame, 3 warning
## stripes on the posts and a dead bulb.
func _industrial_passage(g: Node3D, sx: float, z_range: Vector2, height: float, variant: int) -> void:
	var mid := (z_range.x + z_range.y) * 0.5
	var w := z_range.y - z_range.x
	var reach := 5.5
	var cx := sx * (10.5 + reach * 0.5)
	var concrete := pbr("damaged_concrete")
	var steel := pbr("rusted_metal")
	box(g, "CorridorFloor", Vector3(reach + 0.6, 0.75, w + 1.0), Vector3(sx * (10.2 + reach * 0.5), -0.375, mid), pbr("stained_concrete_floor"), true)
	box(g, "CorridorWall_A", Vector3(reach, height + 1.0, 0.5), Vector3(cx, (height + 1.0) * 0.5, z_range.x - 0.25), concrete, true)
	box(g, "CorridorWall_B", Vector3(reach, height + 1.0, 0.5), Vector3(cx, (height + 1.0) * 0.5, z_range.y + 0.25), concrete, true)
	box(g, "CorridorRoof", Vector3(reach, 0.5, w + 1.0), Vector3(cx, height + 0.25, mid), concrete)
	box(g, "CorridorEnd", Vector3(0.5, height + 1.0, w + 1.0), Vector3(sx * (10.5 + reach), (height + 1.0) * 0.5, mid), concrete, true)
	var far_door := inst(g, LIB + "Gates/sealed_door.tscn", "FarDoor", Vector3(sx * (10.2 + reach), 0, mid), -90.0 * sx) as Node3D
	far_door.scale = Vector3(w / 3.6 * 0.9, height / 4.0, 1.0)
	# The portal on the room side.
	var lean := 4.0 if variant == 1 else 0.0
	box(g, "FramePost_A", Vector3(0.3, height + 0.25, 0.3), Vector3(sx * 9.9, (height + 0.25) * 0.5, z_range.x + 0.15), steel, false, Vector3(0, 0, sx * lean * 0.5))
	box(g, "FramePost_B", Vector3(0.3, height + 0.25, 0.3), Vector3(sx * 9.9, (height + 0.25) * 0.5, z_range.y - 0.15), steel)
	box(g, "FrameHeader", Vector3(0.36, 0.36, w + 0.8), Vector3(sx * 9.9, height + 0.1, mid), steel, false, Vector3(lean, 0, 0))
	for k in range(2):
		var z := z_range.x + 0.15 if k == 0 else z_range.y - 0.15
		box(g, "BasePlate_%d" % k, Vector3(0.5, 0.06, 0.5), Vector3(sx * 9.9, 0.03, z), steel)
	# A pipe that runs along the wall and dives into the corridor.
	cyl(g, "WallPipe", 0.11, 0.11, reach + 1.6, Vector3(sx * (10.0 + reach * 0.5), height + 0.75 - 0.4 * variant, z_range.x + 0.45), steel, Vector3(0, 0, 90))
	if variant == 0:
		inst(g, LIB + "Props/caged_hanging_fixture.tscn", "DoorLamp", Vector3(sx * 9.3, height + 1.1, mid))
		omni(g, "DoorLampGlow", Vector3(sx * 9.2, height + 0.6, mid), Color(1.0, 0.75, 0.45), 1.6, 5.0)
	elif variant == 1:
		box(g, "FallenConcrete", Vector3(0.9, 0.5, 0.7), Vector3(sx * 9.4, 0.25, z_range.y + 0.6), concrete, false, Vector3(12, 30, 8))
		box(g, "FallenConcrete_2", Vector3(0.5, 0.3, 0.5), Vector3(sx * 9.6, 0.15, z_range.y + 1.3), concrete, false, Vector3(-8, 70, 15))
		cyl(g, "LooseCable", 0.025, 0.025, 1.6, Vector3(sx * 9.7, height - 0.7, mid + 0.4), steel, Vector3(14, 0, 9), false, 6)
		omni(g, "DoorGlow", Vector3(sx * 9.3, 2.0, mid), Color(0.55, 0.62, 0.75), 1.3, 4.5)
	elif variant == 2:
		box(g, "GateHousing", Vector3(0.7, 0.9, w + 1.0), Vector3(sx * 9.7, height + 0.65, mid), steel)
		omni(g, "DoorGlow", Vector3(sx * 9.2, 2.2, mid), Color(1.0, 0.7, 0.4), 1.4, 4.5)
	else:
		# Warning stripes painted on the posts, and a dead bulb hanging over the frame.
		var yellow := col(Color(0.75, 0.6, 0.12), 0.8)
		var black := col(Color(0.05, 0.05, 0.05), 0.8)
		for k in range(6):
			for post in [0, 1]:
				var z := z_range.x + 0.15 if post == 0 else z_range.y - 0.15
				box(g, "Stripe_%d_%d" % [post, k], Vector3(0.33, 0.22, 0.33), Vector3(sx * 9.9, 0.25 + k * 0.44, z), yellow if k % 2 == 0 else black)
		inst(g, LIB + "Props/hanging_dead_bulb.tscn", "DeadBulb", Vector3(sx * 9.4, height + 0.9, mid))
		omni(g, "DoorGlow", Vector3(sx * 9.3, 2.0, mid), Color(0.85, 0.8, 0.65), 1.3, 4.5)
	# A lamp halfway down the corridor, so its inside reads.
	omni(g, "CorridorLight", Vector3(cx, height - 0.4, mid), Color(0.85, 0.78, 0.6), 1.2, 6.0)

## A doorway like the first installation room's (scenes/rooms/level_01.tscn): a dark wood frame
## in the plaster wall, a short plaster corridor that turns away at its end, cold light from beyond.
## `variant`: 0 bare, 1 an old barred door left ajar, 2 cardboard boxes piled inside, 3 a dead
## bulb and a fallen board.
func _plaster_passage(g: Node3D, sx: float, z_range: Vector2, height: float, variant: int) -> void:
	var mid := (z_range.x + z_range.y) * 0.5
	var w := z_range.y - z_range.x
	var reach := 4.5
	var cx := sx * (10.5 + reach * 0.5)
	var plaster := pbr("weathered_blue_plaster")
	var wood := pbr("dark_wood_frame")
	box(g, "CorridorFloor", Vector3(reach + 0.6, 0.75, w + 1.0), Vector3(sx * (10.2 + reach * 0.5), -0.375, mid), pbr("stained_concrete_floor"), true)
	box(g, "CorridorWall_A", Vector3(reach, height + 2.0, 0.5), Vector3(cx, (height + 2.0) * 0.5, z_range.x - 0.25), plaster, true)
	box(g, "CorridorWall_B", Vector3(reach, height + 2.0, 0.5), Vector3(cx, (height + 2.0) * 0.5, z_range.y + 0.25), plaster, true)
	box(g, "CorridorRoof", Vector3(reach, 0.5, w + 1.0), Vector3(cx, height + 0.75, mid), plaster)
	box(g, "CorridorEnd", Vector3(0.5, height + 2.0, w + 1.0), Vector3(sx * (10.5 + reach), (height + 2.0) * 0.5, mid), plaster, true)
	# The frame, as the first room's door: two posts and a head of dark wood, a little proud of the wall.
	box(g, "FramePost_A", Vector3(0.32, height + 0.4, 0.36), Vector3(sx * 9.93, (height + 0.4) * 0.5, z_range.x - 0.16), wood)
	box(g, "FramePost_B", Vector3(0.32, height + 0.4, 0.36), Vector3(sx * 9.93, (height + 0.4) * 0.5, z_range.y + 0.16), wood)
	box(g, "FrameHead", Vector3(0.38, 0.36, w + 0.8), Vector3(sx * 9.93, height + 0.22, mid), wood)
	if variant == 1:
		var bars := inst(g, LIB + "Gates/barred_door.tscn", "OldBarredDoor", Vector3(sx * 10.9, height * 0.5, z_range.y - 0.1), sx * 70.0) as Node3D
		bars.scale = Vector3(w / 3.6 * 0.8, height / 6.4, 1.0)
	elif variant == 2:
		for k in range(3):
			inst(g, LIB + "Props/cardboard_box.tscn", "CardboardBox_%d" % k, Vector3(sx * (12.6 + k * 0.5), 0.6 * (k / 2), z_range.y - 0.5 - (k % 2) * 0.6), k * 23.0)
	elif variant == 3:
		inst(g, LIB + "Props/hanging_dead_bulb.tscn", "DeadBulb", Vector3(sx * 11.8, height + 0.5, mid))
		box(g, "FallenBoard", Vector3(0.12, 2.4, 0.3), Vector3(sx * 10.8, 1.1, z_range.x + 0.3), wood, false, Vector3(24, 0, sx * 18))
	# Cold light round the corridor's far end: the way on is lit, the room is dark.
	var far := omni(g, "CorridorGlow", Vector3(sx * (9.6 + reach), height - 0.4, mid), Color(0.8, 0.87, 1.0), 1.8, 5.0)
	far.light_volumetric_fog_energy = 0.3

## The Star Gate cavern (room 2) gets its entrance on the LEFT: the body walks in from the
## «Antes de la puerta» corridor through a mine opening in its left wall, near the Gate. Its front is closed
## (the corridor no longer connects there through the floor).
func _cavern_left_entrance(cavern: Node3D) -> Node3D:
	var stone: Material = (cavern.get_node("LeftReceiver") as MeshInstance3D).material_override if cavern.get_node_or_null("LeftReceiver") else (cavern.get_node("LeftReceiver_0") as MeshInstance3D).material_override
	# Close to the Gate: between the stalagmite at the back and the big rock of the left wall.
	_side_opening(cavern, "LEFT", Vector2(-6.2, -3.8), DOOR_H, stone, "Entrada")
	var old := cavern.get_node_or_null("FrontBoundary")
	if old: old.free()
	solid(cavern, "FrontBoundary", Vector3(20.5, 10.0, 0.3), Vector3(0, 5.0, 10.35))
	var entry := marker(cavern, "Entry_from_antes", Vector3(-8.4, 0.08, -5.0))
	entry.rotation_degrees.y = -90.0
	return entry

## A fixed shadow caster: a box collision the light projects 1:1 as a solid platform on the wall.
func _caster(parent: Node, caster_name: String, foot: Vector3, size: Vector3) -> StaticBody3D:
	var body := with_script(StaticBody3D.new(), "res://scripts/library/sombra_movable_box.gd") as StaticBody3D
	body.position = foot
	add(parent, body, caster_name)
	body.set("pushable", false)
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	shape_node.shape = shape
	shape_node.position = Vector3(0, size.y * 0.5, 0)
	add(body, shape_node, "Shape")
	return body

## Rock look only (the cave model and its skin, without the library scene's own collision):
## under a caster only the caster's box collides and projects.
func _rock_model(parent: Node, kind: String, model_name: String, pos: Vector3, rot_y: float, scale: Vector3) -> Node3D:
	var rock := with_script(Node3D.new(), "res://scripts/library/model_skin.gd") as Node3D
	rock.position = pos
	rock.rotation_degrees.y = rot_y
	rock.scale = scale
	add(parent, rock, model_name)
	inst(rock, "res://assets/models/cave/%s.glb" % kind, "Model")
	return rock

func _ceiling(r: Node3D) -> void:
	var top := node3d(r, "Ceiling")
	for k in range(5):
		var hang := _rock_model(top, "cave_stalagmite", "Stalactite_%d" % k, Vector3(-8.0 + k * 4.2, 10.3, -8.6 + (k % 3) * 1.6), 0.0, Vector3.ONE * (0.55 + 0.12 * (k % 3)))
		hang.rotation_degrees = Vector3(180, k * 53.0, 0)
	# An old mine beam that fell across the vault and hangs at an angle, with a loose chain.
	box(top, "FallenBeam", Vector3(9.0, 0.32, 0.36), Vector3(-5.6, 8.9, -5.0), pbr("worn_planks"), false, Vector3(0, 14, -9))
	box(top, "BeamBrace", Vector3(0.3, 2.2, 0.3), Vector3(-9.3, 8.6, -5.6), pbr("worn_planks"), false, Vector3(0, 0, 8))
	var loose := node3d(top, "LooseChain", Vector3(6.2, 10.2, -7.6))
	for k in range(7):
		cyl(loose, "Link_%d" % k, 0.04, 0.04, 0.34, Vector3(0, -0.2 - k * 0.38, 0), pbr("rusted_metal"), Vector3(0, k * 90.0, 0), false, 8)

func _light(r: Node3D) -> void:
	var lights := node3d(r, "Lights")
	omni(lights, "CorridorFill", Vector3(0, 6.0, -3.0), CAVE_COLD, 1.4, 22.0)
	omni(lights, "EntranceSeep", Vector3(-9.0, 3.0, -5.0), CAVE_COLD, 1.0, 8.0)
	omni(lights, "LanternBounce", Vector3(1.4, 1.6, -4.0), WARM, 0.7, 8.0)
	var exit := spot(lights, "ExitLight", Vector3(8.9, 6.0, -15.0), Vector3(8.9, 0, -8.0), CAVE_COLD, 5.0, 14.0, 26.0, true)
	exit.light_volumetric_fog_energy = 2.0
