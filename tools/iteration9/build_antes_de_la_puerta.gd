extends "res://tools/build_levels.gd"
## Iteration 9 (authoring): level-design proof «Antes de la puerta», built from
## references/Level Design (drawing 1.png + Level Design.docx). Writes
## scenes/sequences/ld1_antes_de_la_puerta.tscn: an ordinary scene run by scripts/main.gd, edited
## by hand in Godot afterwards. Never overwrites it unless -- --force.
##   Godot --headless --path . --script res://tools/iteration9/build_antes_de_la_puerta.gd [-- --force]
##
## The room is a wide, shallow rock corridor seen from the front (camera FRONT). Wall 1 is the
## back wall; its lit area (the grey zone of the drawing) is the only projectable surface used.
## Elements, named after the letters of the drawing:
##   PiedraA      fixed stone close to the camera; turns see-through when it hides the body.
##   ColganteB    plank on chains; plate C lowers it to the height that bridges stones A and D.
##   PlacaC       pressure plate: lowers ColganteB while the body stands on it.
##   PiedraD      fixed stone (tall block + lower step on its right) with the lever on top.
##   Palanca      shadow lever on PiedraD: switches smoke E off and smoke F on; again: F off, E on.
##   HumoE        smoke curtain across the corridor between plate C and stone D (starts ON).
##   HumoF        smoke curtain closing the far right corner, in front of the exit (starts OFF).
## Solution: stand on C (B comes down) -> Q -> shadow: A -> B -> D -> lever (E off, F on) ->
## body crosses E -> Q from the right of D -> shadow climbs D's step -> lever (F off) -> exit.

const OUT := "res://scenes/sequences/ld1_antes_de_la_puerta.tscn"
const CAVE := "res://scenes/library/Cave/"
const WARM := Color(1.0, 0.66, 0.34)
const CAVE_COLD := Color(0.5, 0.6, 0.76)
## Depth of the walkable corridor: from the back wall (z = -10) to this line.
const FRONT_Z := -2.6
## Depth at which the puzzle pieces stand (between the lantern and wall 1).
const PIECE_Z := -6.5

func _initialize() -> void:
	_parse_args()
	build(OUT, _level)
	_write_steady_smoke()
	print("Antes de la puerta done.")
	quit(0)

func _level() -> Node:
	var s := begin(Node3D.new(), "AntesDeLaPuerta", MAIN_SCRIPT)
	s.set("show_start_screen", false)
	var rooms := node3d(s, "Rooms")
	var stone := pbr("cave_stone")
	var r := room(rooms, "01_AntesDeLaPuerta", 0.0, {"first": true, "connector": false, "wall_mat": stone,
		"spawn": Vector3(-8.4, 0.08, -6.0),
		# Wall 1: pieces of different heights at its ends (a broken skyline, outside the lit area so no
		# seam crosses the light) and the exit opening on the right,
		# behind smoke F. Every piece is flush with the wall plane, so light and shadow work on all.
		"back_segments": [[-10.0, -4.2], [-4.2, 7.0], [7.0, 7.9], [9.8, 10.0]], "lintels": [[7.9, 9.8]],
		"is_final_room": true, "next_sequence": "discovery",
		"exit_message": "Detrás del humo, el pasillo sigue hacia la puerta."})
	_shape_room(r, stone)
	var pieces := node3d(r, "Puzzle")
	var b := _colgante_b(pieces)
	_piedra_a(pieces)
	var placa := plate(pieces, "PlacaC", Vector3(0.15, 0, -6.0), [b])
	placa.set("plate_size", Vector2(1.3, 1.3))
	var humo_e := _smoke_line(pieces, "HumoE", [[1.45, -9.1], [1.45, -7.3], [1.45, -5.5], [1.45, -3.6]], Vector3(0.8, 3.0, 1.9), "DISABLE")
	var humo_f := _smoke_line(pieces, "HumoF", [[8.1, -9.1], [8.7, -7.4], [9.2, -5.7], [9.4, -3.8]], Vector3(1.8, 3.0, 1.8), "ENABLE")
	_piedra_d(pieces)
	var lever := inst(pieces, LIB + "Levers/pillar_lever.tscn", "Palanca", Vector3(2.6, 3.2, PIECE_Z))
	lever.set("targets", paths(lever, humo_e + humo_f))
	lever.set("one_shot", false)
	lever.set("projected", true)
	lever.set("activation_message", "La palanca cruje. Un humo se apaga y otro despierta.")
	# The light of wall 1: an old lantern far in front, out of the camera's view (the drawing only
	# shows its grey square on the wall). Lit for good; nothing toggles it.
	lantern(r, "LinternaPared1", Vector3(1.4, 0.05, 6.0), {"facing": "BACK", "lit": true, "interaction": 0, "light_size": 10.0})
	_ceiling(r)
	_light(r)
	look(s, "res://materials/environment/cave_environment.tres")
	return s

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
	# The exit: a short passage behind the opening of wall 1, closed by smoke F.
	box(ground, "ExitPassageFloor", Vector3(2.4, 0.75, 4.0), Vector3(8.85, -0.375, -12.0), pbr("aged_stone"), true)
	box(ground, "ExitPassageWall", Vector3(0.5, 6.0, 4.0), Vector3(7.6, 3.0, -12.0), stone, true)
	solid(ground, "ExitPassageEnd", Vector3(3.0, 6.0, 0.3), Vector3(8.85, 3.0, -14.1))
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
	inst(rock, CAVE + "cave_rock_wall.tscn", "RightWallRock", Vector3(10.6, 0, -6.5), -90.0)
	(inst(rock, CAVE + "cave_rock_wall.tscn", "RightExitJamb", Vector3(10.4, 0, -9.2), -60.0) as Node3D).scale = Vector3(0.5, 1.0, 0.6)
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
	var text := FileAccess.get_file_as_string(OUT)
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
	var file := FileAccess.open(OUT, FileAccess.WRITE)
	file.store_string("
".join(cleaned))
	file.close()

## A line of smoke vents that act as one curtain (same mechanism mode). Returns the vents.
func _smoke_line(parent: Node3D, line_name: String, spots: Array, size: Vector3, mode: String) -> Array:
	var group := node3d(parent, line_name)
	var vents: Array = []
	for k in range(spots.size()):
		var v := inst(group, LIB + "Hazards/smoke_vent.tscn", "%s_%d" % [line_name, k], Vector3(spots[k][0], 0, spots[k][1]))
		v.set("size", size)
		v.set("mechanism_mode", mode)
		# Steady smoke: the reference gives these no on/off cycle (only the lever switches them).
		v.set("active_time", 0.0)
		v.set("inactive_time", 0.0)
		# ENABLE: off until the lever turns it on.
		v.set("enabled", mode != "ENABLE")
		v.set("death_message", "El humo quema la tela. Vuelves a intentarlo.")
		vents.append(v)
	return vents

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
