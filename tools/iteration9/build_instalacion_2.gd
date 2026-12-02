extends "res://tools/iteration9/build_tutorial_cuerpo.gd"
## Iteration 9 (authoring): Installation 2, «La corriente», rebuilt around blinking lights and
## timing. REPLACES rooms 01-03 of scenes/sequences/s5_installation_2.tscn; room 04 (the second
## fragment) is kept and gets a door on its left. The level reads LEFT TO RIGHT. Edit the result
## by hand in Godot afterwards.
##   Godot --headless --path . --script res://tools/iteration9/build_instalacion_2.gd
##
## The rule of the installation: lamps and smoke vents share the power line (SombraPowerLine).
## While a lamp is lit its vents blow; while it is dark they rest. The shadow works in the light;
## when the light dies the shadow falls back into the body, and the body crosses in the dark.
##
## Room 1 «La lámpara que respira»  one breathing lamp. The body pushes the tall crate next to the
##        fixed one; in one lit breath the shadow climbs both and pulls the lever (the barred door
##        opens). The light dies, the vents in front of the door rest: the body goes through.
##        The floor has caved in at the front right (irregular edges, a drop into the level below).
## Room 2 «El relevo»  three lamps light the back wall in turn, a wave from left to right. The body
##        pushes the middle lamp against its stop (its light closes the gaps) and a crate over the
##        spikes; the shadow runs with the wave to the lever. The vents by the door share the last
##        lamp's current. A chasm along the front.
## Room 3 «El apagón»  two walls. The left lamp breathes unless someone stands on the plate (then it
##        stays lit); the back lamp breathes on its own. Crates against the left wall; a plank at the
##        corner. The shadow climbs, waits at the corner for the back lamp, crosses and pulls the
##        lever on the hanging plank. The door vents are wired the other way round (they blow in the
##        dark). The floor of the middle has fallen in: a ring of floor round a pit.

const I2_SCENE := "res://scenes/sequences/s5_installation_2.tscn"
const I2_OLD := ["01_The_Breathing_Lamp", "02_Two_Rhythms", "03_Smoke_And_Eyes"]
const I2_NEW := ["01_LaLamparaQueRespira", "02_ElRelevo", "03_ElApagon"]
const I2_FRAGMENT := "04_The_Second_Fragment"
const PLASTER := "weathered_blue_plaster"
const COLD_DOOR := Color(0.78, 0.86, 1.0)
const DEEP_GLOW := Color(0.32, 0.4, 0.55)
## The glow down in the drops (cold here; the boss level makes it red).
var drop_glow := DEEP_GLOW
var drop_energy := 0.9

func _initialize() -> void:
	_parse_args()
	var scene := (load(I2_SCENE) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	scene_owner = scene
	var rooms := scene.get_node("Rooms")
	for n in I2_OLD + I2_NEW:
		var old := rooms.get_node_or_null(n)
		if old: old.free()
	var r1 := _respira(rooms)
	var r2 := _relevo(rooms)
	var r3 := _apagon(rooms)
	rooms.move_child(r1, 0)
	rooms.move_child(r2, 1)
	rooms.move_child(r3, 2)
	var r4 := _fragment_room(rooms)
	r1.set("exit_to", r1.get_path_to(r2.get_node("Entrada/Entry")))
	r2.set("exit_to", r2.get_path_to(r3.get_node("Entrada/Entry")))
	r3.set("exit_to", r3.get_path_to(r4.get_node("Entrada/Entry")))
	var out := PackedScene.new()
	var err := out.pack(scene)
	if err != OK: push_error("Could not pack Installation 2 (%d)" % err)
	else:
		ResourceSaver.save(out, I2_SCENE)
		# The middle lamp of room 2 is the movable lantern turned to the back wall: BACK equals the
		# script default, so Godot would keep the scene's LEFT.
		_write_props(I2_SCENE, "Linterna2", ["facing = \"BACK\""])
		print("  rebuilt rooms 1-3 of ", I2_SCENE)
	scene.free()
	quit(0)

# =============================================================================================
# Shared pieces
# =============================================================================================
## A concrete floor of the given outline (room-local x, z) with broken edges on the `rough` sides
## (index i = the side from corner i to corner i + 1), a drop into the dark below and a rim so
## nobody falls. Returns the outline used.
func _broken_floor(r: Node3D, corners: Array, rough: Array, seed: int) -> PackedVector2Array:
	var outline := _rough_outline(corners, rough, seed)
	_floor_polygon(r, "Suelo", outline, pbr("stained_concrete_floor"))
	var walkable := func(p: Vector2) -> bool: return Geometry2D.is_point_in_polygon(p, outline)
	_broken_edges(r, outline, corners, rough, walkable)
	_drop(r)
	return outline

## A full floor with a hole (the pit) of the given outline: a CSG slab minus the hole. Every side of
## the hole is a broken edge. Edit the hole's points in the Inspector (Suelo/Hueco).
func _floor_with_pit(r: Node3D, hole_corners: Array, seed: int) -> PackedVector2Array:
	var old := r.get_node_or_null("RoomFloor")
	if old: old.free()
	var rough := []
	for i in range(hole_corners.size()): rough.append(true)
	var hole := _rough_outline(hole_corners, rough, seed)
	var combiner := CSGCombiner3D.new()
	combiner.use_collision = true
	add(r, combiner, "Suelo")
	var slab := CSGBox3D.new()
	slab.size = Vector3(20.5, 0.75, 20.5)
	slab.position = Vector3(0, -0.375, 0)
	slab.material = pbr("stained_concrete_floor")
	add(combiner, slab, "Losa")
	var cut := CSGPolygon3D.new()
	var poly := PackedVector2Array()
	for p in hole: poly.append(Vector2(p.x, -p.y))
	cut.polygon = poly
	cut.mode = CSGPolygon3D.MODE_DEPTH
	cut.depth = 2.0
	cut.rotation_degrees.x = -90.0
	cut.position.y = 0.5
	cut.operation = CSGShape3D.OPERATION_SUBTRACTION
	# The faces a subtraction leaves (the broken sides of the hole) take the cutting shape's material.
	cut.material = pbr("damaged_concrete")
	add(combiner, cut, "Hueco")
	var walkable := func(p: Vector2) -> bool: return absf(p.x) < 10.0 and absf(p.y) < 10.0 and not Geometry2D.is_point_in_polygon(p, hole)
	_broken_edges(r, hole, hole_corners, rough, walkable)
	_drop(r)
	return hole

## Broken concrete edges: an invisible rim (the body and the crates never go over) and, along it,
## chunks of slab hanging over the drop and bent rebar.
func _broken_edges(r: Node3D, outline: PackedVector2Array, corners: Array, rough: Array, walkable: Callable) -> void:
	var g := node3d(r, "Bordes")
	var concrete := pbr("damaged_concrete")
	var steel := pbr("rusted_metal")
	var k := 0
	for i in range(outline.size()):
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		if not _is_cliff(a, b, corners, rough): continue
		var d := b - a
		var yaw := rad_to_deg(atan2(-d.y, d.x))
		var mid := (a + b) * 0.5
		var out := d.normalized().orthogonal()
		if walkable.call(mid + out * 0.6): out = -out
		var c := mid + out * 0.18
		solid(g, "Rim_%d" % k, Vector3(d.length() + 0.12, 1.4, 0.3), Vector3(c.x, 0.7, c.y), Vector3(0, yaw, 0))
		# A slab chunk tipped over the edge, every other piece; rebar sticking out of the break.
		if k % 2 == 0:
			var chunk := mid + out * 0.35
			box(g, "Chunk_%d" % k, Vector3(0.9 + 0.3 * (k % 3), 0.22, 0.7), Vector3(chunk.x, -0.28, chunk.y), concrete, false,
				Vector3(14.0 * sin(k * 1.3), yaw + 11.0 * k, -18.0 - 6.0 * (k % 2)))
		var bar := mid + out * 0.12 + d.normalized() * 0.25 * sin(k * 2.1)
		cyl(g, "Rebar_%d" % k, 0.025, 0.025, 0.7 + 0.2 * (k % 3), Vector3(bar.x, -0.18, bar.y), steel,
			Vector3(60.0 + 15.0 * sin(k), yaw + 90.0, 20.0 * cos(k * 0.7)), false, 6)
		k += 1

## The drop under a broken floor: the level below far down, in the dark, a cold glow and old pipes.
## Footings close the walls below the floor so the room never shows the void.
func _drop(r: Node3D) -> void:
	var g := node3d(r, "Abajo")
	var concrete := pbr("damaged_concrete")
	box(g, "Fondo", Vector3(21.0, 0.4, 21.0), Vector3(0, -7.0, 0), col(Color(0.012, 0.013, 0.016)))
	box(g, "LeftFooting", Vector3(0.5, 7.0, 20.5), Vector3(-10.25, -3.5, 0), concrete)
	box(g, "BackFooting", Vector3(20.5, 7.0, 0.5), Vector3(0, -3.5, -10.25), concrete)
	box(g, "RightFooting", Vector3(0.5, 7.0, 20.5), Vector3(10.25, -3.5, 0), concrete)
	for k in range(3):
		cyl(g, "LowerPipe_%d" % k, 0.18, 0.18, 20.0, Vector3(-6.0 + k * 5.5, -4.6 - k * 0.5, 0), pbr("rusted_metal"), Vector3(90, 0, 0))
	omni(g, "DepthGlow", Vector3(2.0, -4.0, 2.0), drop_glow, drop_energy, 12.0)

## A blinking lamp (the library static lantern with its own breath).
func _breathing_lamp(parent: Node, lamp_name: String, pos: Vector3, facing: String, size: float, on: float, off: float, offset: float) -> Node3D:
	var l := lantern(parent, lamp_name, pos, {"facing": facing, "lit": true, "interaction": 0, "light_size": size,
		"blink_on_time": on, "blink_off_time": off, "blink_offset": offset, "warning_time": 0.9}) as Node3D
	return l

## Vents across a lane (one per `zs` entry, centred at x, each `depth` deep along z), steady
## until the power line gives them its lamp's rhythm.
func _lane_vents(parent: Node, prefix: String, x: float, zs: Array, width: float, depth: float) -> Array:
	var result := []
	for k in range(zs.size()):
		var v := inst(parent, LIB + "Hazards/smoke_vent.tscn", "%s_%d" % [prefix, k], Vector3(x, 0, zs[k])) as Node3D
		v.scale = Vector3(width / 1.8, 1.0, depth / 1.8)
		v.set("size", Vector3(1.8, 3.0, 1.8))
		v.set("blockable_by_crates", false)
		v.set("death_message", "El humo sopla cuando la lámpara se enciende. Cruza a oscuras.")
		result.append(v)
	return result

func _power_line(parent: Node, line_name: String, lamp: Node, vents: Array, mode: String) -> Node:
	var line := with_script(Node.new(), "res://scripts/library/sombra_power_line.gd")
	add(parent, line, line_name)
	line.set("lamp", line.get_path_to(lamp))
	line.set("vents", paths(line, vents))
	line.set("mode", mode)
	# A cable from the lamp's floor to the vents: the eye joins them before the hint does.
	return line

## A cable lying on the floor from a to b (room-local), with a junction box at b.
func _floor_cable(parent: Node3D, cable_name: String, a: Vector3, b: Vector3) -> void:
	var g := node3d(parent, cable_name)
	var d := b - a
	var mid := (a + b) * 0.5
	var yaw := rad_to_deg(atan2(-d.z, d.x))
	cyl(g, "Cable", 0.04, 0.04, d.length(), Vector3(mid.x, 0.04, mid.z), col(Color(0.04, 0.04, 0.045), 0.6), Vector3(0, yaw, 90), false, 6)
	box(g, "Junction", Vector3(0.36, 0.3, 0.3), Vector3(b.x, 0.15, b.z), pbr("rusted_metal"))
	ball(g, "Pilot", 0.05, Vector3(b.x, 0.33, b.z), glow(Color(1.0, 0.7, 0.25), 3.0))

# =============================================================================================
# Room 1 — La lámpara que respira
# =============================================================================================
func _respira(rooms: Node) -> Node3D:
	var r := _shell(rooms, "01_LaLamparaQueRespira", 0.0, {"first": true, "back": [[-10.0, 10.0]], "broken_tops": [],
		"spawn": Vector3(-8.0, 0.08, 7.0),
		"enter_message": "Un depósito sin corriente fija. La única lámpara respira: se enciende y se apaga sola."})
	r.set("exit_side", "RIGHT")
	# The floor caved in at the front right: a drop into the level below.
	var corners := [Vector2(-10, 10), Vector2(-10, -10), Vector2(10, -10), Vector2(10, -2.2), Vector2(3.6, -1.9),
		Vector2(0.6, 1.6), Vector2(-1.4, 6.0), Vector2(-2.2, 10)]
	_broken_floor(r, corners, [false, false, false, true, true, true, true, false], 3)
	var p := node3d(r, "Puzzle")
	var lamp := _breathing_lamp(p, "Linterna", Vector3(-3.0, 0.05, 6.0), "BACK", 8.0, 4.0, 3.0, 0.0)
	_crate(p, "CajaFija", Vector3(-4.4, 0, -7.6), false, false)
	_crate(p, "CajaAlta", Vector3(-2.6, 0, 2.5), true, true)
	var door := _barred_gate(r, "Puerta", -6.4)
	door.set("required_inputs", 1)
	var lever := pillar_lever(p, "Palanca", Vector3(-0.5, 0, -7.6), true, [door])
	lever.set("projected_wall", "BACK")
	lever.set("activation_message", "La puerta enrejada sube. La luz no aguanta: vuelve al cuerpo.")
	# The vents before the door share the lamp's current: they blow while it is lit.
	var vents := _lane_vents(p, "Humo", 5.2, [-8.7, -6.1, -3.5], 2.0, 2.6)
	_power_line(p, "Corriente", lamp, vents, "WHILE_LIT")
	_floor_cable(p, "CableCorriente", Vector3(-2.6, 0, 6.6), Vector3(4.0, 0, -8.9))
	_side_opening(r, "RIGHT", Vector2(-7.6, -5.2), 3.2, pbr(PLASTER), "Salida", "plaster", 0)
	_dress(r, 0, Vector3(10.2, 0, -6.4), Vector3.RIGHT)
	hint(r, "release", Vector3(-6.4, 0, -6.0), "hint_release", "Q suelta la sombra sobre la pared iluminada", "shadow_switch", 3.0)
	hint(r, "breath", Vector3(-4.6, 0, 3.6), "hint_blink", "La luz respira. Si se apaga, la sombra vuelve al cuerpo: suéltala justo al encenderse y date prisa.", "", 2.6)
	hint(r, "current", Vector3(2.6, 0, -5.6), "hint_danger", "Los conductos van con la lámpara: mientras brilla, soplan. Cruza a oscuras.", "", 2.6)
	return r

# =============================================================================================
# Room 2 — El relevo
# =============================================================================================
func _relevo(rooms: Node) -> Node3D:
	var r := _shell(rooms, "02_ElRelevo", -24.0, {"back": [[-10.0, 10.0]], "broken_tops": [], "spawn": Vector3(-8.6, 0.08, 6.2),
		"enter_message": "Tres lámparas se pasan la corriente de una a otra, de izquierda a derecha."})
	r.set("exit_side", "RIGHT")
	# A chasm along the front: the floor broke off; only the landing by the door holds.
	var corners := [Vector2(-10, 10), Vector2(-10, -10), Vector2(10, -10), Vector2(10, 0.8), Vector2(4.0, 1.9),
		Vector2(-1.0, 1.2), Vector2(-5.0, 1.6), Vector2(-5.4, 10)]
	_broken_floor(r, corners, [false, false, false, true, true, true, true, false], 7)
	var p := node3d(r, "Puzzle")
	# The wave: each lamp lit 3 s of every 6, the next one 2 s later (1 s together).
	var l1 := _breathing_lamp(p, "Linterna1", Vector3(-6.0, 0.05, -1.0), "BACK", 6.0, 3.0, 3.0, 0.0)
	var l2 := inst(p, LIB + "Movable_Lanterns/movable_lantern.tscn", "Linterna2", Vector3(2.6, 0.05, -1.0), 0.0,
		{"facing": "BACK", "lit": true, "interaction": 0, "light_size": 6.6, "blink_on_time": 3.0, "blink_off_time": 3.0,
		"blink_offset": 4.0, "warning_time": 0.9}) as Node3D
	var l3 := _breathing_lamp(p, "Linterna3", Vector3(6.0, 0.05, -1.0), "BACK", 6.0, 3.0, 3.0, 2.0)
	# The middle lamp's stop: pushed against it, its light touches both neighbours.
	inst(p, LIB + "Environment/iron_bollard.tscn", "Tope", Vector3(-0.53, 0, -1.0))
	_wall_spikes(p, "Pinchos", Vector3(0.0, 0, -9.6), 3.0, "BACK")
	_crate(p, "Caja", Vector3(-3.4, 0, -4.2), false, true)
	var door := _barred_gate(r, "Puerta", -6.4)
	door.set("required_inputs", 1)
	var lever := pillar_lever(p, "Palanca", Vector3(6.8, 0, -8.6), false, [door])
	lever.set("projected_wall", "BACK")
	lever.set("activation_message", "La puerta sube. Los conductos de la salida van con la última lámpara.")
	var vents := _lane_vents(p, "Humo", 8.6, [-8.65, -5.95, -3.25, -0.55], 2.4, 2.7)
	_power_line(p, "Corriente", l3, vents, "WHILE_LIT")
	_floor_cable(p, "CableCorriente", Vector3(6.3, 0, -0.6), Vector3(7.2, 0, 0.2))
	var entrada := _side_opening(r, "LEFT", Vector2(5.0, 7.4), 3.2, pbr(PLASTER), "Entrada", "plaster", 1)
	_entry(entrada, Vector3(-8.6, 0.08, 6.2), -90.0)
	_side_opening(r, "RIGHT", Vector2(-7.6, -5.2), 3.2, pbr(PLASTER), "Salida", "plaster", 3)
	_dress(r, 1, Vector3(10.2, 0, -6.4), Vector3.RIGHT)
	hint(r, "relay", Vector3(-7.2, 0, -2.6), "hint_light", "Las lámparas se relevan. Cuando dos brillan a la vez, la sombra puede pasar de una luz a la otra.", "", 2.6)
	hint(r, "gap", Vector3(2.8, 0, 0.4), "hint_push", "Esta lámpara está torcida: empújala hasta el tope y su luz tocará la de sus vecinas.", "push", 2.2)
	return r

# =============================================================================================
# Room 3 — El apagón
# =============================================================================================
func _apagon(rooms: Node) -> Node3D:
	var r := _shell(rooms, "03_ElApagon", -48.0, {"back": [[-10.0, 10.0]], "broken_tops": [], "spawn": Vector3(-8.6, 0.08, 6.2),
		"enter_message": "El centro de la sala se hundió. Dos lámparas, dos alientos distintos."})
	r.set("exit_side", "RIGHT")
	_floor_with_pit(r, [Vector2(-3.6, 5.0), Vector2(-3.0, -3.8), Vector2(5.2, -4.2), Vector2(5.6, 5.4)], 11)
	var p := node3d(r, "Puzzle")
	# Left wall: breathes unless the plate is held (then it stays lit).
	var left := _breathing_lamp(p, "LinternaIzquierda", Vector3(-3.6, 0.05, -7.6), "LEFT", 14.0, 3.0, 2.5, 0.0)
	left.set("mechanism_mode", "STEADY")
	plate(p, "Placa", Vector3(-8.4, 0, -1.6), [left])
	# Back wall: breathes on its own, out of step.
	var back := _breathing_lamp(p, "LinternaFondo", Vector3(-4.4, 0.05, -2.5), "BACK", 12.0, 2.5, 3.5, 1.5)
	_crate(p, "CajaA", Vector3(-6.2, 0, 3.2), false, true)
	_crate(p, "CajaB", Vector3(-6.2, 0, -0.4), true, true)
	# A plank hanging in the corner: its silhouette lands on both walls (a ledge round the corner).
	var corner := _caster(p, "TablaEsquina", Vector3(-9.0, 4.15, -9.0), Vector3(1.6, 0.25, 1.6))
	_plank_look(corner, Vector3(1.6, 0.25, 1.6), 11)
	# Another plank further along the back wall, with the lever on it.
	var hanging := _caster(p, "TablaColgante", Vector3(-6.4, 4.15, -9.2), Vector3(1.6, 0.25, 1.2))
	hanging.set("cast_on_wall", "BACK")
	_plank_look(hanging, Vector3(1.6, 0.25, 1.2), 11)
	var door := _barred_gate(r, "Puerta", -6.4)
	door.set("required_inputs", 1)
	var lever := inst(p, LIB + "Levers/pillar_lever.tscn", "Palanca", Vector3(-6.4, 4.4, -9.2))
	lever.set("projected", true)
	lever.set("projected_wall", "BACK")
	lever.set("targets", paths(lever, [door]))
	lever.set("activation_message", "La puerta sube. Esos conductos van al revés: soplan a oscuras.")
	# The door vents are wired the other way round: they blow while the back lamp is dark.
	var vents := _lane_vents(p, "Humo", 8.8, [-8.65, -5.95, -3.25], 2.4, 2.7)
	_power_line(p, "CorrienteInvertida", back, vents, "WHILE_DARK")
	_floor_cable(p, "CableInvertido", Vector3(-4.0, 0, -3.2), Vector3(7.4, 0, -9.4))
	var entrada := _side_opening(r, "LEFT", Vector2(5.0, 7.4), 3.2, pbr(PLASTER), "Entrada", "plaster", 3)
	_entry(entrada, Vector3(-8.6, 0.08, 6.2), -90.0)
	_side_opening(r, "RIGHT", Vector2(-7.6, -5.2), 3.2, pbr(PLASTER), "Salida", "plaster", 2)
	_dress(r, 2, Vector3(10.2, 0, -6.4), Vector3.RIGHT)
	hint(r, "plate", Vector3(-7.4, 0, -0.2), "hint_plate", "Mientras alguien pise la placa, la lámpara de la izquierda no se apaga.", "", 2.2)
	hint(r, "inverse", Vector3(6.6, 0, -1.6), "hint_danger", "Estos conductos van al revés: soplan cuando la lámpara del fondo se apaga.", "", 2.4)
	return r

## The look of a hanging plank (boards and two chains up to the vault) on a caster of `size`.
func _plank_look(caster: Node3D, size: Vector3, links: int) -> void:
	box(caster, "Plank", size, Vector3(0, size.y * 0.5, 0), pbr("worn_planks"))
	for side in [-1, 1]:
		var chain := node3d(caster, "Chain_%s" % ("A" if side < 0 else "B"), Vector3(side * size.x * 0.38, size.y, 0))
		for k in range(links):
			cyl(chain, "Link_%d" % k, 0.05, 0.05, 0.42, Vector3(0, 0.25 + k * 0.5, 0), pbr("rusted_metal"), Vector3(0, k * 90.0, 0), false, 8)

# =============================================================================================
# Room 4 — the second fragment, now entered on its left
# =============================================================================================
func _fragment_room(rooms: Node) -> Node3D:
	var r := rooms.get_node(I2_FRAGMENT) as Node3D
	for n in ["Entrada", "FrontBoundary"]:
		var old := r.get_node_or_null(n)
		if old: old.free()
	var entrance := _side_opening(r, "LEFT", Vector2(3.0, 5.4), 3.2, pbr(PLASTER), "Entrada", "plaster", 0)
	_entry(entrance, Vector3(-8.4, 0.08, 4.2), -90.0)
	r.set("spawn_offset", Vector3(-8.4, 0.08, 4.2))
	_front_boundary(r, Vector2.ZERO)
	return r
