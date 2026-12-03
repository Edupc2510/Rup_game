extends "res://tools/iteration_final/final_base.gd"
## Final iteration — the Star Gate hall, the six NPC placeholders and the sewer of the easter egg.
##  Cave (s2c_discovery_cave.tscn, room 2):
##   - the side entrance on the left wall moves 2 m toward the front (it was too close to the Star
##     Gate): wall pieces, lintel, the whole adit ("Entrada") and its entry marker;
##   - CaveExit: the plain dark slot of the way out becomes a cave mouth: irregular rock jambs and
##     lintel biting into its straight edges, fallen rubble, and beyond it a cold, misty depth.
##   - NPC 2 and NPC 3 at the Star Gate.
##  Hub: NPC 1 at the cave exit (sitting on the rail remains), the SewerOutlet set piece and NPC 6.
##  Installation 2, room 1: NPC 4 by the entrance.  Boss, room 1: NPC 5 in a corner by the entrance.
##   Godot --headless --path . --script res://tools/iteration_final/build_cave_npcs_final.gd

const CAVE := "res://scenes/sequences/s2c_discovery_cave.tscn"
const HUB := "res://scenes/sequences/s3_underground_hub.tscn"
const I2 := "res://scenes/sequences/s5_installation_2.tscn"
const BOSS := "res://scenes/sequences/s6_extraction_core.tscn"
const ROCK_A := "res://scenes/library/Rocks/giant_rock_a.tscn"
const ROCK_B := "res://scenes/library/Rocks/giant_rock_b.tscn"
const RUBBLE := "res://scenes/library/Rocks/rubble_stone.tscn"
const SMOKE := "res://assets/third_party/brackeys_vfx/smoke_05_a.png"
const SHIFT := 2.0

func _initialize() -> void:
	_cave()
	_hub()
	_one_npc(I2, "Rooms/01_LaLamparaQueRespira", "res://scenes/npcs/npc_04_electrician.tscn", "NPC_04_Electrician", Vector3(1.2, 0, -1.2), 200.0)
	_one_npc(BOSS, "Rooms/01_LaAntesala", "res://scenes/npcs/npc_05_what_remains.tscn", "NPC_05_WhatRemains", Vector3(1.4, 0, 0.9), 210.0)
	quit()

func _cave() -> void:
	var root := open(CAVE)
	var room := root.get_node("Rooms/02_LaPuertaDeLaEstrella") as Node3D
	if not room.has_meta("side_door_moved"):
		# Left wall: [-10, -6.2] wall, [-6.2, -3.8] opening, [-3.8, 10] wall  ->  opening 2 m forward.
		_resize_z(room, "LeftReceiver_0", -10.0, -6.2 + SHIFT)
		_resize_z(room, "LeftReceiver_1", -3.8 + SHIFT, 10.0)
		for n in ["LeftLintel", "LeftLintelCollision", "Entrada", "Entry_from_antes"]:
			var node := room.get_node_or_null(n) as Node3D
			if node: node.position.z += SHIFT
		room.set_meta("side_door_moved", true)
	# The way out: a cave mouth instead of a black slot (opening x 7..9.6, y 0..7, wall at z -10.25).
	var exit := group(room, "CaveExit")
	inst(ROCK_B, exit, "JambLeft", xform(Vector3(6.55, -0.3, -10.45), 15.0, Vector3(0.75, 2.4, 0.7), 0.0, -4.0))
	inst(ROCK_B, exit, "JambRight", xform(Vector3(10.05, -0.4, -10.4), 200.0, Vector3(0.8, 2.6, 0.75), 0.0, 5.0))
	inst(ROCK_A, exit, "Lintel", xform(Vector3(8.2, 6.1, -10.55), 80.0, Vector3(0.75, 0.55, 0.7), 8.0, 170.0))
	inst(ROCK_B, exit, "LintelDrip", xform(Vector3(8.9, 7.2, -10.5), 30.0, Vector3(0.35, 0.7, 0.35), 180.0))
	inst(ROCK_A, exit, "Collapse", xform(Vector3(10.6, -0.6, -9.6), 140.0, Vector3(0.6, 0.45, 0.55)))
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for i in range(9):
		var side := -1.0 if i % 2 == 0 else 1.0
		var x := 8.3 + side * rng.randf_range(0.85, 1.6)
		var s := rng.randf_range(3.0, 6.5)
		inst(RUBBLE, exit, "Rubble_%d" % i, xform(Vector3(x, 0.0, -10.1 + rng.randf_range(-0.9, 0.7)), rng.randf_range(0, 360), Vector3(s, s, s)))
	# Beyond the mouth: cold mist and depth, not a black void.
	var far := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(9.0, 9.0)
	far.mesh = quad
	var mat := StandardMaterial3D.new()
	mat.resource_name = "CaveExitDepth"
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.16, 0.2, 0.28)
	far.material_override = mat
	far.position = Vector3(8.3, 4.0, -14.0)
	add(exit, far, "DepthBackdrop")
	var mist_mat := StandardMaterial3D.new()
	mist_mat.resource_name = "CaveExitMist"
	mist_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mist_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mist_mat.albedo_texture = load(SMOKE)
	mist_mat.albedo_color = Color(0.6, 0.66, 0.78, 0.45)
	for i in range(3):
		var mist := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(5.0 + i, 3.0)
		mist.mesh = q
		mist.material_override = mist_mat
		mist.position = Vector3(8.3 + (i - 1) * 0.6, 1.0 + i * 1.6, -13.4 + i * 0.5)
		add(exit, mist, "Mist_%d" % i)
	var cold := OmniLight3D.new()
	cold.light_color = Color(0.55, 0.65, 0.85)
	cold.light_energy = 1.4
	cold.omni_range = 6.0
	cold.position = Vector3(8.3, 3.0, -12.4)
	add(exit, cold, "ColdSpill")
	# The two NPCs of the Star Gate: one each side of the steps, in front of the plush figures.
	clear(room, "NPC_02_GateKeeper")
	clear(room, "NPC_03_StoneListener")
	inst("res://scenes/npcs/npc_02_gate_keeper.tscn", room, "NPC_02_GateKeeper", xform(Vector3(-5.6, 0, -6.6), 25.0))
	inst("res://scenes/npcs/npc_03_stone_listener.tscn", room, "NPC_03_StoneListener", xform(Vector3(2.6, 0, -6.4), -25.0))
	save()

## Resizes a left-wall piece (mesh and its "<name>Collision" box) to span z0..z1 (room space).
func _resize_z(room: Node3D, name: String, z0: float, z1: float) -> void:
	for n in [name, name + "Collision"]:
		var node := room.get_node_or_null(n) as Node3D
		if node == null: continue
		node.position.z = (z0 + z1) * 0.5
		var mi := node as MeshInstance3D
		if mi and mi.mesh is BoxMesh:
			var m := (mi.mesh as BoxMesh).duplicate() as BoxMesh
			m.size.z = z1 - z0
			mi.mesh = m
		for c in node.get_children():
			var cs := c as CollisionShape3D
			if cs and cs.shape is BoxShape3D:
				var b := (cs.shape as BoxShape3D).duplicate() as BoxShape3D
				b.size.z = z1 - z0
				cs.shape = b

func _hub() -> void:
	var root := open(HUB)
	clear(root, "NPC_01_RailWaiter")
	inst("res://scenes/npcs/npc_01_rail_waiter.tscn", root, "NPC_01_RailWaiter", xform(Vector3(2.8, 0.0, -20.2), -141.0))
	# The sewer outlet of the easter egg, at the edge of the shacks.
	var sewer := group(root, "SewerOutlet", Vector3(22.0, 0.0, 26.0))
	sewer.rotation.y = deg_to_rad(-35.0)
	var steel := load("res://materials/pbr/rusty_steel.tres")
	var concrete := load("res://materials/pbr/stained_concrete_wall.tres")
	var pipe := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.0
	cyl.bottom_radius = 1.0
	cyl.height = 3.6
	cyl.radial_segments = 20
	pipe.mesh = cyl
	pipe.material_override = concrete
	pipe.rotation.x = PI * 0.5
	pipe.position = Vector3(0, 0.75, -1.6)
	add(sewer, pipe, "Pipe")
	var mouth := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.84
	disc.bottom_radius = 0.84
	disc.height = 0.05
	mouth.mesh = disc
	var dark := StandardMaterial3D.new()
	dark.resource_name = "SewerDark"
	dark.albedo_color = Color(0.01, 0.012, 0.016)
	mouth.material_override = dark
	mouth.rotation.x = PI * 0.5
	mouth.position = Vector3(0, 0.75, 0.21)
	add(sewer, mouth, "Mouth")
	for i in range(5):
		var bar := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(0.06, 1.6, 0.06)
		bar.mesh = b
		bar.material_override = steel
		bar.position = Vector3(-0.56 + i * 0.28, 0.75, 0.26)
		add(sewer, bar, "GrateBar_%d" % i)
	var puddle := MeshInstance3D.new()
	var p := CylinderMesh.new()
	p.top_radius = 1.4
	p.bottom_radius = 1.4
	p.height = 0.02
	puddle.mesh = p
	var wet := StandardMaterial3D.new()
	wet.resource_name = "SewerWater"
	wet.albedo_color = Color(0.05, 0.07, 0.09)
	wet.roughness = 0.05
	wet.metallic = 0.3
	puddle.material_override = wet
	puddle.scale = Vector3(1.0, 1.0, 0.6)
	puddle.position = Vector3(0, 0.02, 1.1)
	add(sewer, puddle, "Puddle")
	var body := StaticBody3D.new()
	add(sewer, body, "Collision")
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.1, 1.8, 3.6)
	shape.shape = box
	shape.position = Vector3(0, 0.75, -1.6)
	add(body, shape, "Shape")
	inst("res://scenes/npcs/npc_06_pipe_easter_egg.tscn", sewer, "NPC_06_PipeEasterEgg", xform(Vector3(1.6, 0, 0.6), -30.0))
	save()

func _one_npc(path: String, room_path: String, npc: String, name: String, offset: Vector3, yaw: float) -> void:
	var root := open(path)
	var room := root.get_node(room_path) as SombraRoom
	clear(room, name)
	var spawn: Vector3 = room.spawn_offset
	inst(npc, room, name, xform(Vector3(spawn.x, 0, spawn.z) + offset, yaw))
	save()
