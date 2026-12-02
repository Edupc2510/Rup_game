extends "res://tools/iteration9/build_instalacion_1.gd"
## Iteration 9 (authoring): the body tutorial rebuilt from references/Level Design («Level Design
## 2.pdf», drawn on the planta template, and «Level Design 2.docx»). The level now reads LEFT TO
## RIGHT: every room is entered on its left and left on its right. REPLACES rooms A and B of
## scenes/sequences/s2_body_tutorial.tscn and reworks room C (the store); edit the result by hand
## in Godot afterwards. No shadow in this tutorial (shadow_allowed = false everywhere).
##   Godot --headless --path . --script res://tools/iteration9/build_tutorial_cuerpo.gd
##
## Room 1 «La caída»     a diagonal strip of cave floor between chasms (irregular cliff edges). The
##                       body starts lying at E and gets up. Smokes a, b, c (steady horizontal jets)
##                       cross the strip in turn, each leaving a gap at one end: a slalom. Smokes
##                       d, e, f (cyclic) cross it completely, firing one after the other: learn the
##                       wave, then cross. Exit in the right wall.
## Room 2 «El laberinto» a maze of low, irregular rock walls (the drawing's strokes). Crates a, c, e
##                       pushed onto plates b, d, f switch off smokes h, i, j (vertical vents); crate
##                       g plugs smoke k. Crates are drawn 1 m wide, so they are the library crate at
##                       0.6 scale (1.08 m). Exit on the right.
## Room 3 «El almacén»   the old store without the red room at the back: now entered on the left
##                       and left on the right. Three eyes of the monster (old robotic cameras
##                       hanging from the ceiling) sweep the way across with red light.

const BT_SCENE := "res://scenes/sequences/s2_body_tutorial.tscn"
const BT_OLD := ["A_LitCave", "B_SmokeConduits"]
const BT_NEW := ["01_LaCaida", "02_ElLaberinto"]
const STORE_NAMES := ["C_ExtractorStore", "03_ElAlmacen"]
## Room 1: the direction the smoke curtains run across the strip (from the drawing).
const CURTAIN_DIR := Vector2(0.6, 0.8)
## Room 2: crates as drawn (1 m squares): the library crate scaled.
const SMALL_CRATE := 0.6
const MAZE_WALL := 0.6
const MAZE_HEIGHT := 1.5

func _initialize() -> void:
	_parse_args()
	var scene := (load(BT_SCENE) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	scene_owner = scene
	var rooms := scene.get_node("Rooms")
	for n in BT_OLD + BT_NEW:
		var old := rooms.get_node_or_null(n)
		if old: old.free()
	var r1 := _caida(rooms)
	var r2 := _laberinto(rooms)
	var r3 := _almacen(rooms)
	rooms.move_child(r1, 0)
	rooms.move_child(r2, 1)
	rooms.move_child(r3, 2)
	r1.set("exit_to", r1.get_path_to(r2.get_node("Entrada/Entry")))
	r2.set("exit_to", r2.get_path_to(r3.get_node("Entrada/Entry")))
	scene.set("start_lying", true)
	var out := PackedScene.new()
	var err := out.pack(scene)
	if err != OK: push_error("Could not pack the body tutorial (%d)" % err)
	else:
		ResourceSaver.save(out, BT_SCENE)
		# Steady smokes keep the script defaults (0 s), which Godot does not save over the scenes'
		# own cycles; the maze vents are steady too.
		for n in ["HumoA_0", "HumoB_0", "HumoC_0", "HumoH", "HumoI", "HumoJ", "HumoK"]:
			_write_props(BT_SCENE, n, ["active_time = 0.0", "inactive_time = 0.0"])
		print("  rebuilt the body tutorial: ", BT_SCENE)
	scene.free()
	quit(0)

# =============================================================================================
# Room 1 — La caída
# =============================================================================================
## The walkable strip (room-local x, z), before the cliff edges are roughened: the start pocket,
## then a diagonal band from the left down to the right wall.
func _on_strip(p: Vector2) -> bool:
	if p.x < -10.0 or p.x > 10.0 or p.y < -10.0 or p.y > 10.0: return false
	var top := 3.0 if p.x < -5.0 else 3.0 - 13.0 / 15.0 * (p.x + 5.0)
	return p.y >= top and p.x + p.y <= 10.0

func _caida(rooms: Node) -> Node3D:
	var stone := pbr("cave_stone")
	var r := room(rooms, "01_LaCaida", 0.0, {"first": true, "connector": false, "wall_mat": stone, "shadow_allowed": false,
		"spawn": Vector3(-8.0, 0.08, 7.6), "back_segments": [[-10.0, 10.0]], "lintels": [],
		"enter_message": "Caíste muy hondo. Al tocar el suelo, la sombra volvió a coserse al cuerpo."})
	r.set("exit_side", "RIGHT")
	_cave_shell(r, [["RIGHT", -5.4, -3.0]], -11.0)
	# The floor: the strip only. Everything else is the chasm.
	var corners := [Vector2(-10, 10), Vector2(-10, 3.0), Vector2(-5, 3.0), Vector2(10, -10), Vector2(10, 0), Vector2(0, 10)]
	# Cliff edges are rough (the ones between B-C, C-D and E-F); walls and the front stay straight.
	var rough := [false, true, true, false, true, false]
	var outline := _rough_outline(corners, rough, 11)
	_floor_polygon(r, "Suelo", outline, pbr("aged_stone"))
	_cliffs(r, outline, corners, rough)
	_chasm(r)
	# Smokes a, b, c: steady jets, each from a pipe at one cliff edge, leaving a gap at the other.
	var n := CURTAIN_DIR
	var pieces := node3d(r, "Humos")
	_jet(pieces, "HumoA", Vector2(-4.6, 2.65) - n * 0.4, n, 5.0, 1.4)
	_jet(pieces, "HumoB", Vector2(2.6, 7.4) + n * 0.4, -n, 6.4, 1.4)
	_jet(pieces, "HumoC", Vector2(-0.085, -1.26) - n * 0.4, n, 6.2, 1.4)
	# Smokes d, e, f: cyclic, wall of rock to wall of rock, firing one after the other (a wave).
	var u := Vector2(n.y, -n.x)
	var base := Vector2(-0.085, -1.26)
	var offsets := {"HumoD": 0.0, "HumoE": 1.0, "HumoF": 2.0}
	var k := 0
	for jet_name in ["HumoD", "HumoE", "HumoF"]:
		var p: Vector2 = base + u * (3.0 + 2.4 * k)
		var span := _span_across(p, n)
		var jet := _jet(pieces, jet_name, p + n * (span.x - 0.5), n, span.y - span.x + 1.0, 1.2)
		jet.set("active_time", 1.5)
		jet.set("inactive_time", 2.5)
		jet.set("cycle_offset", offsets[jet_name])
		k += 1
	_side_opening(r, "RIGHT", Vector2(-5.4, -3.0), DOOR_H, pbr("cave_stone"), "Salida")
	# Light: the shaft from the hole the body fell through, cold cave air, warm pipes.
	var lights := node3d(r, "Luces")
	var fall := spot(lights, "FallShaftLight", Vector3(-8.0, 9.8, 7.6), Vector3(-8.0, 0, 7.4), Color(0.9, 0.92, 1.0), 7.0, 14.0, 26.0, true)
	fall.light_volumetric_fog_energy = 1.6
	omni(lights, "CaveFill", Vector3(0, 6.0, 1.0), CAVE_COLD, 1.3, 24.0)
	omni(lights, "PipeWarmth_1", Vector3(-2.0, 3.0, 4.0), WARM, 1.6, 9.0)
	omni(lights, "PipeWarmth_2", Vector3(5.0, 3.0, -2.5), WARM, 1.8, 10.0)
	var exit_light := spot(lights, "ExitLight", Vector3(13.0, 4.0, -4.2), Vector3(6.0, 0, -3.0), CAVE_COLD, 6.0, 16.0, 30.0, true)
	exit_light.light_volumetric_fog_energy = 1.4
	hint(r, "move", Vector3(-7.6, 0, 5.4), "hint_move", "W A S D para caminar", "move_forward", 3.0)
	hint(r, "smoke", Vector3(-5.4, 0, 8.6), "hint_danger", "El humo quema la tela. Pasa por donde no sopla.", "", 2.6)
	hint(r, "rhythm", Vector3(3.4, 0, 4.4), "hint_blink", "Estos conductos soplan por turnos. Verde: pasa. Ámbar: va a soplar.", "", 2.8)
	return r

## The outline with its cliff edges broken into short, jittered pieces (deterministic).
func _rough_outline(corners: Array, rough: Array, seed: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(corners.size()):
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i + 1) % corners.size()]
		out.append(a)
		if not rough[i]: continue
		var steps := int(ceil(a.distance_to(b) / 1.3))
		var normal := (b - a).normalized().orthogonal()
		for s in range(1, steps):
			var t := float(s) / steps
			var jitter := 0.32 * sin(s * 2.3 + seed + i * 1.7) + 0.12 * sin(s * 5.1 + i)
			out.append(a.lerp(b, t) + normal * jitter)
	return out

## A floor slab of the given outline (room-local x, z), top at y = 0, 3 m thick: its sides are the
## cliffs. A CSGPolygon3D: edit its points in the inspector.
func _floor_polygon(r: Node3D, floor_name: String, outline: PackedVector2Array, material: Material) -> CSGPolygon3D:
	var old := r.get_node_or_null("RoomFloor")
	if old: old.free()
	var f := CSGPolygon3D.new()
	var poly := PackedVector2Array()
	# The polygon lies in the node's XY plane; turned -90° about X, (x, y) lands on (x, -y) of the floor.
	for p in outline: poly.append(Vector2(p.x, -p.y))
	f.polygon = poly
	f.mode = CSGPolygon3D.MODE_DEPTH
	f.depth = 3.0
	f.rotation_degrees.x = -90.0
	f.use_collision = true
	f.material = material
	add(r, f, floor_name)
	return f

## Cliff edges: an invisible rim (the body never falls) and loose rocks along it.
func _cliffs(r: Node3D, outline: PackedVector2Array, corners: Array, rough: Array) -> void:
	var g := node3d(r, "Bordes")
	var k := 0
	for i in range(outline.size()):
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		if not _is_cliff(a, b, corners, rough): continue
		var d := b - a
		var yaw := rad_to_deg(atan2(-d.y, d.x))
		var mid := (a + b) * 0.5
		# Outward = away from the strip.
		var out := d.normalized().orthogonal()
		if _on_strip(mid + out * 0.6): out = -out
		var c := mid + out * 0.18
		solid(g, "Rim_%d" % k, Vector3(d.length() + 0.12, 1.4, 0.3), Vector3(c.x, 0.7, c.y), Vector3(0, yaw, 0))
		var rock := mid + out * 0.25
		_rock_model(g, "cave_boulders", "EdgeRock_%d" % k, Vector3(rock.x, -0.45, rock.y), k * 67.0, Vector3(0.24, 0.32 + 0.1 * (k % 3), 0.22))
		k += 1

func _is_cliff(a: Vector2, b: Vector2, corners: Array, rough: Array) -> bool:
	for i in range(corners.size()):
		if not rough[i]: continue
		var c0: Vector2 = corners[i]
		var c1: Vector2 = corners[(i + 1) % corners.size()]
		var dir := (c1 - c0).normalized()
		var normal := dir.orthogonal()
		var mid := (a + b) * 0.5
		var along := (mid - c0).dot(dir)
		if absf((mid - c0).dot(normal)) < 0.6 and along > -0.1 and along < c0.distance_to(c1) + 0.1: return true
	return false

## The chasm: rock walls going down out of sight, a black depth far below, cold mist.
func _chasm(r: Node3D) -> void:
	var g := node3d(r, "Abismo")
	var stone := pbr("cave_stone")
	box(g, "Depth", Vector3(22.0, 0.4, 22.0), Vector3(0, -12.0, 0), col(Color(0.008, 0.008, 0.01)))
	box(g, "LeftFooting", Vector3(0.5, 12.0, 20.5), Vector3(-10.25, -6.0, 0), stone)
	box(g, "BackFooting", Vector3(20.5, 12.0, 0.5), Vector3(0, -6.0, -10.25), stone)
	box(g, "RightFooting", Vector3(0.5, 12.0, 20.5), Vector3(10.25, -6.0, 0), stone)
	omni(g, "DepthGlow", Vector3(-3.0, -5.0, -4.0), Color(0.25, 0.32, 0.45), 0.8, 12.0)

## Walls of rock, not flat: slabs of cave rock over the receiver walls (look only: the flat walls
## still collide), clear of the openings `gaps` ([side, z_min, z_max]); stalactites, a dark vault.
## `base_y`: where the rock starts (below the floor in a room with a chasm).
func _cave_shell(r: Node3D, gaps: Array = [], base_y: float = -0.5) -> void:
	for n in ["CeilingCrossBeam_0", "CeilingCrossBeam_1", "CeilingCrossBeam_2", "CeilingCrossBeam_3", "CeilingCrossBeam_4", "BackCornice", "Roca", "Techo"]:
		var node := r.get_node_or_null(n)
		if node: node.free()
	(r.get_node("LowVaultCeiling") as MeshInstance3D).material_override = col(Color(0.05, 0.05, 0.055))
	var rock := node3d(r, "Roca")
	var tall := (10.6 - base_y) / 8.78
	var k := 0
	for side in ["LEFT", "BACK", "RIGHT"]:
		for s in range(8):
			var along := -9.0 + s * 2.6
			var blocked := false
			for gap in gaps:
				if gap[0] == side and along > gap[1] - 1.9 and along < gap[2] + 1.9: blocked = true
			if blocked: continue
			var wobble := 0.12 * sin(k * 1.7)
			var pos := Vector3.ZERO
			var yaw := 0.0
			match side:
				"LEFT":
					pos = Vector3(-10.45 - wobble, base_y, along)
					yaw = 90.0
				"BACK":
					pos = Vector3(along, base_y, -10.45 - wobble)
				"RIGHT":
					pos = Vector3(10.45 + wobble, base_y, along)
					yaw = -90.0
			_rock_model(rock, "cave_rock_wall", "%sRock_%d" % [side.capitalize(), s], pos, yaw + 9.0 * sin(k * 2.3) + 180.0 * (k % 2), Vector3(0.34, tall * (0.92 + 0.1 * sin(k * 1.3)), 0.42))
			k += 1
	var top := node3d(r, "Techo")
	for t in range(7):
		var hang := _rock_model(top, "cave_stalagmite", "Stalactite_%d" % t, Vector3(-8.5 + t * 2.9, 10.3, -7.5 + (t % 4) * 4.4), 0.0, Vector3.ONE * (0.6 + 0.15 * (t % 3)))
		hang.rotation_degrees = Vector3(180, t * 47.0, 0)

## Where a line through `p` along `n` leaves the strip on each side: (t_min, t_max).
func _span_across(p: Vector2, n: Vector2) -> Vector2:
	var t0 := 0.0
	while _on_strip(p + n * (t0 - 0.05)) and t0 > -20.0: t0 -= 0.05
	var t1 := 0.0
	while _on_strip(p + n * (t1 + 0.05)) and t1 < 20.0: t1 += 0.05
	return Vector2(t0, t1)

## A horizontal smoke jet across the floor: the library smoke pipe, its pipe at `start` (room-local
## x, z), blowing along `dir` for `length` m, `width` thick. Steady unless a cycle is set after.
## The scene's jet is 6 m long: the node is stretched along its jet to fit.
func _jet(parent: Node3D, jet_name: String, start: Vector2, dir: Vector2, length: float, width: float) -> Node3D:
	var g := node3d(parent, jet_name)
	var center := start + dir * (length * 0.5)
	var v := inst(g, LIB + "Hazards/smoke_pipe.tscn", jet_name + "_0", Vector3(center.x, 0, center.y), rad_to_deg(atan2(-dir.y, dir.x))) as Node3D
	v.scale = Vector3(length / 6.0, 1.0, 1.0)
	v.set("size", Vector3(6.0, 2.4, width))
	v.set("active_time", 0.0)
	v.set("inactive_time", 0.0)
	v.set("blockable_by_crates", false)
	v.set("death_message", "El humo quema la tela. Vuelves a intentarlo.")
	return v

# =============================================================================================
# Room 2 — El laberinto
# =============================================================================================
## The drawing's strokes as wall centre lines (room-local x0, z0, x1, z1), read off «Level Design 2.pdf».
const MAZE := [
	["Muro_01", -8.0, -8.5, -4.4, -8.5], ["Muro_02", -4.4, -8.5, -4.4, -6.3], ["Muro_03", -4.4, -6.3, -1.5, -6.3],
	["Muro_04", -1.5, -10.0, -1.5, -4.6], ["Muro_05", -10.0, -6.6, -7.5, -6.6], ["Muro_06", -7.5, -6.6, -7.5, -3.5],
	["Muro_07", -7.5, -3.5, -5.5, -3.5], ["Muro_08", -5.5, -3.5, -5.5, 0.4], ["Muro_09", -8.0, 0.4, -3.2, 0.4],
	["Muro_10", -10.0, -1.5, -8.3, -1.5], ["Muro_11", -2.9, -2.6, 2.8, -2.6], ["Muro_12", 0.5, -7.6, 0.5, 8.3],
	["Muro_13", 0.5, -10.0, 0.5, -9.5], ["Muro_14", 0.5, -7.6, 2.8, -7.6], ["Muro_15", 2.5, -8.5, 2.5, -7.6],
	["Muro_16", 5.5, -10.0, 5.5, -5.4], ["Muro_17", 2.2, -5.4, 5.5, -5.4], ["Muro_18", 7.3, -8.5, 10.0, -8.5],
	["Muro_19", 7.5, -6.4, 7.5, -3.5], ["Muro_20", 5.5, -3.5, 7.5, -3.5], ["Muro_21", 5.5, -3.5, 5.5, -0.6],
	["Muro_22", 2.65, -0.6, 5.5, -0.6], ["Muro_23", 2.65, -0.6, 2.65, 2.5], ["Muro_24", 0.5, 2.5, 2.65, 2.5],
	["Muro_25", 5.2, 2.6, 10.0, 2.6], ["Muro_26", 5.5, 2.6, 5.5, 5.3], ["Muro_27", 4.3, 5.3, 5.5, 5.3],
	["Muro_28", -10.0, 5.3, -7.3, 5.3], ["Muro_29", -5.6, 5.3, 0.5, 5.3], ["Muro_30", -7.45, 5.3, -7.45, 7.3],
	["Muro_31", -5.4, 7.2, -5.4, 10.0], ["Muro_32", -3.55, 5.3, -3.55, 7.6], ["Muro_33", -1.55, 7.1, -1.55, 10.0],
	["Muro_34", 4.4, 8.5, 10.0, 8.5], ["Muro_35", 0.5, 8.3, 2.4, 8.3], ["Muro_36", 2.4, 8.3, 2.4, 10.0],
]

func _laberinto(rooms: Node) -> Node3D:
	var stone := pbr("cave_stone")
	var cz := -24.0
	var r := room(rooms, "02_ElLaberinto", cz, {"connector": false, "wall_mat": stone, "shadow_allowed": false,
		"spawn": Vector3(-8.6, 0.08, 8.4), "back_segments": [[-10.0, 10.0]], "lintels": [],
		"enter_message": "Un laberinto de roca. Los conductos cierran el paso."})
	r.set("exit_side", "RIGHT")
	_cave_shell(r, [["LEFT", 7.2, 9.7], ["RIGHT", 3.0, 5.4]])
	_front_boundary(r, Vector2.ZERO)
	var floor := r.get_node_or_null("RoomFloor")
	if floor: floor.free()
	box(r, "Suelo", Vector3(20.5, 0.75, 20.5), Vector3(0, -0.375, 0), pbr("aged_stone"), true)
	var walls := node3d(r, "Muros")
	for k in range(MAZE.size()):
		var w: Array = MAZE[k]
		_maze_wall(walls, w[0], Vector2(w[1], w[2]), Vector2(w[3], w[4]), k)
	var entrada := _side_opening(r, "LEFT", Vector2(7.2, 9.7), DOOR_H, stone, "Entrada")
	_entry(entrada, Vector3(-8.8, 0.08, 8.45), -90.0)
	_side_opening(r, "RIGHT", Vector2(3.0, 5.4), DOOR_H, stone, "Salida")
	var puzzle := node3d(r, "Puzzle")
	# Smokes: steady vertical vents in the gaps (h, i, j switched off by plates; k plugged by crate g).
	var h := _maze_vent(puzzle, "HumoH", Vector3(-6.45, 0, 5.3), Vector2(1.4, 1.0), false)
	var i := _maze_vent(puzzle, "HumoI", Vector3(-0.5, 0, -7.2), Vector2(1.6, 1.0), false)
	var j := _maze_vent(puzzle, "HumoJ", Vector3(6.5, 0, -6.0), Vector2(1.6, 1.0), false)
	_maze_vent(puzzle, "HumoK", Vector3(2.4, 0, 5.3), Vector2(3.4, 1.0), true)
	# Crates and plates (a -> b, c -> d, e -> f, g onto k).
	_small_crate(puzzle, "CajaA", Vector3(0.3, 0, 9.35))
	_small_plate(puzzle, "PlacaB", Vector3(1.5, 0, 9.35), [h])
	_small_crate(puzzle, "CajaC", Vector3(-2.95, 0, -8.4))
	_small_plate(puzzle, "PlacaD", Vector3(-2.95, 0, -7.2), [i])
	_small_crate(puzzle, "CajaE", Vector3(1.575, 0, 0.3))
	_small_plate(puzzle, "PlacaF", Vector3(1.575, 0, 1.6), [j])
	_small_crate(puzzle, "CajaG", Vector3(2.4, 0, 4.3))
	var lights := node3d(r, "Luces")
	omni(lights, "CaveFill", Vector3(0, 7.0, 0), CAVE_COLD, 1.6, 26.0)
	omni(lights, "Warm_1", Vector3(-6.0, 3.0, 7.0), WARM, 1.4, 9.0)
	omni(lights, "Warm_2", Vector3(-3.0, 3.0, -7.5), WARM, 1.4, 9.0)
	omni(lights, "Warm_3", Vector3(3.5, 3.0, -1.5), WARM, 1.4, 9.0)
	omni(lights, "Warm_4", Vector3(3.0, 3.0, 5.0), WARM, 1.4, 9.0)
	hint(r, "push", Vector3(-0.6, 0, 6.4), "hint_push", "Camina contra una caja para empujarla", "push", 2.2)
	hint(r, "plate", Vector3(-6.4, 0, 6.6), "hint_plate", "Una caja sobre la placa apaga un humo mientras siga encima", "", 2.2)
	hint(r, "plug", Vector3(3.8, 0, 3.4), "hint_push", "Una caja encima tapa un conducto de humo", "push", 2.2)
	return r

## A low wall of rock along a drawn stroke: an invisible box and boulders over it (irregular).
func _maze_wall(parent: Node3D, wall_name: String, a: Vector2, b: Vector2, k: int) -> void:
	var g := node3d(parent, wall_name)
	var d := b - a
	var length := d.length() + MAZE_WALL
	var mid := (a + b) * 0.5
	var along_x := absf(d.x) >= absf(d.y)
	var size := Vector3(length, MAZE_HEIGHT, MAZE_WALL) if along_x else Vector3(MAZE_WALL, MAZE_HEIGHT, length)
	solid(g, "Collision", size, Vector3(mid.x, MAZE_HEIGHT * 0.5, mid.y))
	box(g, "Core", size - Vector3(0.12, 0.35, 0.12) * Vector3(1, 1, 1), Vector3(mid.x, (MAZE_HEIGHT - 0.35) * 0.5, mid.y), pbr("cave_stone"))
	var pieces := int(ceil(length / 1.0))
	for s in range(pieces):
		var t := (s + 0.5) / pieces
		var p := (a - d.normalized() * MAZE_WALL * 0.5).lerp(b + d.normalized() * MAZE_WALL * 0.5, t)
		var yaw := (0.0 if along_x else 90.0) + 180.0 * ((s + k) % 2) + 14.0 * sin(s * 1.9 + k)
		var high := 0.78 + 0.16 * sin(s * 2.7 + k * 1.3)
		_rock_model(g, "cave_boulders", "Roca_%d" % s, Vector3(p.x, 0, p.y), yaw, Vector3(1.15 / 3.0, high, (MAZE_WALL + 0.2) / 2.67))

## A floor smoke vent sized to its gap (the grate stretched to it). Steady until switched off.
func _maze_vent(parent: Node3D, vent_name: String, pos: Vector3, footprint: Vector2, pluggable: bool) -> Node3D:
	var v := inst(parent, LIB + "Hazards/smoke_vent.tscn", vent_name, pos) as Node3D
	var scale := Vector3(footprint.x / 1.8, 1.0, footprint.y / 1.8)
	v.scale = scale
	v.set("size", Vector3(1.8, 3.0, 1.8))
	v.set("active_time", 0.0)
	v.set("inactive_time", 0.0)
	v.set("blockable_by_crates", pluggable)
	v.set("block_margin", 0.1)
	v.set("death_message", "Este conducto no para nunca. Algo pesado podría taparlo." if pluggable else "El humo quema la tela. Algo tiene que apagarlo.")
	return v

func _small_crate(parent: Node3D, crate_name: String, pos: Vector3) -> Node3D:
	var c := crate(parent, crate_name, pos) as Node3D
	c.scale = Vector3.ONE * SMALL_CRATE
	return c

func _small_plate(parent: Node3D, plate_name: String, pos: Vector3, targets: Array) -> Node3D:
	var p := plate(parent, plate_name, pos, targets) as Node3D
	p.set("plate_size", Vector2(1.0, 1.0))
	p.scale = Vector3(0.75, 1.0, 0.75)
	return p

# =============================================================================================
# Room 3 — El almacén
# =============================================================================================
func _almacen(rooms: Node) -> Node3D:
	var c: Node3D = null
	for n in STORE_NAMES:
		c = rooms.get_node_or_null(n) as Node3D
		if c: break
	c.name = "03_ElAlmacen"
	var wall_mat: Material = null
	for n in ["LeftReceiver", "LeftReceiver_0"]:
		var w := c.get_node_or_null(n) as MeshInstance3D
		if w: wall_mat = w.material_override; break
	# No red room at the back, no door there: the store is crossed from left to right.
	for n in ["LairFloor", "LairWallL", "LairWallR", "LairBack", "LairEmber", "WatcherGlow", "Surveillance", "ExitDoor",
			"ExitConnectorFloor", "ConnectorRailLeft", "ConnectorRailLeftCollision", "ConnectorRailRight", "ConnectorRailRightCollision",
			"ExitBackstop", "BackReceiver_0", "BackReceiver_0Collision", "BackReceiver_1", "BackReceiver_1Collision", "BackReceiver_2",
			"BackReceiver_2Collision", "BackLintel_3", "BackLintel_3Collision", "BackLintel_4", "BackLintel_4Collision", "Ojos"]:
		var node := c.get_node_or_null(n)
		if node: node.free()
	var back := box(c, "BackReceiver_0", Vector3(20.0, 10.0, 0.5), Vector3(0, 5.0, -10.25), wall_mat, true)
	back.set_meta("receiver_wall", "BACK")
	c.set("spawn_offset", Vector3(-8.4, 0.08, 2.3))
	c.set("exit_side", "RIGHT")
	c.set("is_final_room", true)
	c.set("enter_message", "Ojos de metal cuelgan del techo. Algo mira a través de ellos: cruza cuando no te vean.")
	var entrada := _side_opening(c, "LEFT", Vector2(1.1, 3.5), DOOR_H, wall_mat, "Entrada", "industrial", 1)
	_entry(entrada, Vector3(-8.8, 0.08, 2.3), -90.0)
	_side_opening(c, "RIGHT", Vector2(-7.6, -5.2), DOOR_H, wall_mat, "Salida", "industrial", 2)
	# The monster's eyes: three old robotic cameras on the ceiling, each sweeping the floor from the
	# front to the back of the store. They take turns; the gaps between them are safe ground.
	var eyes := node3d(c, "Ojos")
	var specs := [["Ojo_1", -5.5, 6.0, 0.0], ["Ojo_2", 0.5, 7.0, 2.5], ["Ojo_3", 6.0, 5.5, 4.0]]
	for s in specs:
		_eye(eyes, s[0], Vector3(s[1], 4.4, -1.0), s[2], s[3])
	var hint_eyes := c.get_node_or_null("Hint_eyes")
	if hint_eyes: hint_eyes.free()
	hint(c, "eyes", Vector3(-7.2, 0, 2.3), "hint_danger", "Esos ojos son suyos. Si su luz te alcanza, te atrapa: cruza cuando miren a otro lado.", "", 2.6)
	return c

## One eye: the library red searchlight with the look of an old robotic camera. Its head (Aim)
## turns to the red circle it paints (SombraRedLight); a rod holds it from the ceiling.
func _eye(parent: Node3D, eye_name: String, pos: Vector3, period: float, offset: float) -> Node3D:
	var e := inst(parent, LIB + "Hazards/red_searchlight.tscn", eye_name, pos) as Node3D
	e.set("pattern", "SWEEP")
	e.set("on_detect", "CATCH")
	e.set("radius", 2.0)
	e.set("exposure_time", 0.9)
	e.set("sweep_from", Vector3(0, -pos.y, 8.0))
	e.set("sweep_to", Vector3(0, -pos.y, -7.5))
	e.set("sweep_period", period)
	e.set("sweep_hold", 0.8)
	e.set("sweep_offset", offset)
	for n in ["Housing", "Lens"]:
		(e.get_node(n) as Node3D).visible = false
	var metal := pbr("rusted_metal")
	var dark := col(Color(0.06, 0.06, 0.065), 0.5, 0.6)
	var red := glow(Color(1.0, 0.1, 0.05), 4.0)
	var mount := node3d(e, "Mount")
	var rod := 10.0 - pos.y - 0.35
	cyl(mount, "Rod", 0.05, 0.05, rod, Vector3(0, 0.35 + rod * 0.5, 0), metal)
	box(mount, "CeilingPlate", Vector3(0.6, 0.08, 0.6), Vector3(0, 10.0 - pos.y - 0.04, 0), metal)
	box(mount, "Yoke", Vector3(0.78, 0.08, 0.16), Vector3(0, 0.33, 0), metal)
	box(mount, "YokeArm_L", Vector3(0.06, 0.4, 0.12), Vector3(-0.37, 0.12, 0), metal)
	box(mount, "YokeArm_R", Vector3(0.06, 0.4, 0.12), Vector3(0.37, 0.12, 0), metal)
	cyl(mount, "Cable", 0.025, 0.025, rod * 0.9, Vector3(0.09, 0.35 + rod * 0.45, 0.06), dark, Vector3.ZERO, false, 6)
	var aim := node3d(e, "Aim")
	box(aim, "Body", Vector3(0.5, 0.42, 0.78), Vector3(0, 0, 0.05), metal)
	box(aim, "Hood", Vector3(0.58, 0.06, 0.34), Vector3(0, 0.24, -0.42), metal)
	cyl(aim, "Bezel", 0.2, 0.2, 0.16, Vector3(0, 0, -0.41), dark, Vector3(90, 0, 0))
	ball(aim, "Lens", 0.13, Vector3(0, 0, -0.5), red)
	ball(aim, "Led", 0.03, Vector3(0.19, 0.13, -0.36), red)
	for k in range(3):
		box(aim, "Fin_%d" % k, Vector3(0.52, 0.03, 0.06), Vector3(0, -0.12 + k * 0.1, 0.38), dark)
	cyl(aim, "BackCable", 0.035, 0.035, 0.5, Vector3(0, 0.1, 0.55), dark, Vector3(70, 0, 0), false, 6)
	return e
