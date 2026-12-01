extends "res://tools/build_levels.gd"
## Iteration 6 (authoring): SEQUENCE 2c — the discovery cave, between the body tutorial and the
## open world. Writes scenes/sequences/s2c_discovery_cave.tscn (an ordinary, editable scene run by
## scripts/main.gd like the other room sequences). Never overwrites it unless -- --force.
##   Godot --headless --path . --script res://tools/iteration6/build_discovery_cave.gd [-- --force]
##
## Room 1 «La sombra»: a rock tunnel lit by one old lantern that flickers. Walking across its beam
##   the player sees the body's own shadow on the rock wall, following every step and vanishing
##   when the light dies. One shadow-only lever opens the way: the switch body <-> shadow, once.
## Room 2 «La Puerta de la Estrella»: a tall cavern with the monumental Star Gate (sealed, three
##   rays burning, two sockets dark) and the two plush siblings at its sides. The way out is a
##   crevice on the right, where cold air and light from the open world come in.
const CAVE_LIB := "res://scenes/library/Cave/"
const STONE := Color(0.3, 0.29, 0.27)
const WARM := Color(1.0, 0.66, 0.34)
const COLD_OUT := Color(0.52, 0.64, 0.82)

func _initialize() -> void:
	_parse_args()
	build(SEQ + "s2c_discovery_cave.tscn", _discovery_cave)
	print("Discovery cave done.")
	quit(0)

func _discovery_cave() -> Node:
	var s := begin(Node3D.new(), "DiscoveryCave", MAIN_SCRIPT)
	s.set("show_start_screen", false)
	var rooms := node3d(s, "Rooms")
	var stone := pbr("aged_stone")
	_tunnel(rooms, stone)
	_star_cavern(rooms, stone)
	look(s, "res://materials/environment/cave_environment.tres")
	return s

## Turns a SombraRoom shell into rock: no industrial beams, a rough stone vault.
func _make_cave(r: Node3D, keep_ceiling: bool) -> void:
	for n in ["CeilingCrossBeam_0", "CeilingCrossBeam_1", "CeilingCrossBeam_2", "CeilingCrossBeam_3", "CeilingCrossBeam_4", "BackCornice"]:
		var node := r.get_node_or_null(n)
		if node: node.free()
	var vault := r.get_node("LowVaultCeiling") as MeshInstance3D
	if keep_ceiling: vault.material_override = col(Color(0.05, 0.05, 0.055))
	else: vault.free()

# ---------------------------------------------------------------------------------------------
func _tunnel(rooms: Node3D, stone: Material) -> void:
	var r := room(rooms, "01_LaSombra", 0.0, {"first": true, "wall_mat": stone, "spawn": Vector3(-7.5, 0.08, 7.5),
		"enter_message": "Un túnel de roca. Más adelante, una luz vieja parpadea."})
	r.set("front_camera_height", 4.6)
	_make_cave(r, true)
	var exit_door := door(r)
	# The flickering lantern: behind the path, so the body walks between it and the rock wall.
	var lamp := lantern(r, "FlickerLantern", Vector3(-1.0, 0.05, 6.2), {"facing": "BACK", "lit": true, "interaction": 0,
		"light_size": 11.0, "blink_on_time": 3.4, "blink_off_time": 1.1, "warning_time": 0.9})
	# A shadow-only lever, low, inside the beam: the body cannot pull it; its shadow can.
	var lever := pillar_lever(r, "ShadowLever", Vector3(-3.2, 0, -6.6), false, [exit_door])
	lever.set("activation_message", "La reja de piedra cede. Q: vuelve al cuerpo y sigue.")
	hint(r, "release", Vector3(-3.5, 0, -2.5), "hint_release",
		"Esa sombra eres tú. Q la suelta sobre la roca iluminada; Q otra vez vuelve al cuerpo.", "shadow_switch", 3.4)
	# Rock dressing: broken walls, stalagmites and a fallen block; nothing on the lit receiver.
	var dressing := node3d(r, "Rock")
	inst(dressing, CAVE_LIB + "cave_rock_wall.tscn", "LeftWallRock", Vector3(-10.6, 0, 3.0), 90.0)
	inst(dressing, CAVE_LIB + "cave_rock_wall.tscn", "RightWallRock", Vector3(10.6, 0, 1.0), -90.0)
	inst(dressing, CAVE_LIB + "cave_rock_wall.tscn", "RightWallRockFar", Vector3(10.8, 0, -6.5), -80.0)
	inst(dressing, CAVE_LIB + "cave_stalagmite.tscn", "Stalagmite_0", Vector3(-8.6, 0, -8.4))
	inst(dressing, CAVE_LIB + "cave_stalagmite.tscn", "Stalagmite_1", Vector3(8.8, 0, 8.6), 40.0)
	inst(dressing, CAVE_LIB + "cave_boulders.tscn", "Boulders_0", Vector3(8.2, 0, 4.8), 120.0)
	inst(dressing, CAVE_LIB + "cave_boulders.tscn", "Boulders_1", Vector3(-8.6, 0, -2.6), 30.0)
	for k in range(4):
		var hang := inst(dressing, CAVE_LIB + "cave_stalagmite.tscn", "Stalactite_%d" % k, Vector3(-7.5 + k * 5.0, 10.2, -2.0 + (k % 2) * 6.0))
		(hang as Node3D).rotation_degrees = Vector3(180, k * 47.0, 0)
		(hang as Node3D).scale = Vector3.ONE * (0.6 + 0.15 * k)
	# Light: cold seep from a crack above the exit; the lantern does the rest.
	var crack := spot(r, "CeilingCrack", Vector3(5.5, 10.0, -7.5), Vector3(5.5, 0, -8.5), COLD_OUT, 3.0, 13.0, 18.0, true)
	crack.light_volumetric_fog_energy = 2.5
	omni(r, "TunnelFill", Vector3(0, 6.5, 4.0), Color(0.45, 0.55, 0.7), 1.6, 20.0)
	omni(r, "EntranceSeep", Vector3(-7.0, 4.0, 6.0), Color(0.5, 0.6, 0.75), 1.1, 9.0)
	omni(r, "LanternBounce", Vector3(-1.0, 1.2, 3.0), WARM, 0.8, 7.0)

# ---------------------------------------------------------------------------------------------
func _star_cavern(rooms: Node3D, stone: Material) -> void:
	var r := room(rooms, "02_LaPuertaDeLaEstrella", -24.0, {"wall_mat": stone, "spawn": Vector3(-6.5, 0.08, 8.5),
		"is_final_room": true, "next_sequence": "hub", "backstop": true, "shadow_allowed": false,
		"no_shadow_message": "Aquí no hay luz que sostenga la sombra.",
		# Exit crevice on the far right of the back wall; the rest of the wall holds the Gate.
		"back_segments": [[-10.0, 7.0], [9.6, 10.0]], "lintels": [[7.0, 9.6]],
		"enter_message": "La Puerta de la Estrella. A la estrella le faltan dos rayos.",
		"exit_message": "Aire frío. Fuera, la niebla cubre un mundo entero."})
	r.set("front_camera_close", false)
	r.set("front_camera_height", 5.2)
	r.set("front_camera_distance", 11.2)
	r.set("front_camera_follow", 0.55)
	r.set("front_camera_look_height", 3.9)
	_make_cave(r, false)
	# The monument, set into the back rock.
	var gate := inst(r, CAVE_LIB + "star_gate.tscn", "StarGate", Vector3(-1.5, 0, -9.35)) as Node3D
	gate.scale = Vector3.ONE * 0.74
	# Rock above and around it: the cavern continues upward into darkness.
	var rock := node3d(r, "Rock")
	for k in range(4):
		var x := -9.0 + k * 4.5
		var slab := inst(rock, CAVE_LIB + "cave_rock_wall.tscn", "HighRock_%d" % k, Vector3(x, 8.6 + (k % 2) * 1.4, -11.4 - (k % 2) * 0.6), (k * 37) % 25 - 12.0) as Node3D
		slab.scale = Vector3(1.0, 1.1, 0.8)
	inst(rock, CAVE_LIB + "cave_rock_wall.tscn", "LeftWallRock", Vector3(-10.7, 0, 2.0), 90.0)
	inst(rock, CAVE_LIB + "cave_rock_wall.tscn", "LeftWallRockHigh", Vector3(-10.9, 7.5, -4.0), 80.0)
	inst(rock, CAVE_LIB + "cave_rock_wall.tscn", "RightWallRock", Vector3(10.7, 0, 3.5), -90.0)
	inst(rock, CAVE_LIB + "cave_rock_wall.tscn", "RightWallRockHigh", Vector3(10.9, 7.5, -3.0), -100.0)
	inst(rock, CAVE_LIB + "cave_stalagmite.tscn", "Stalagmite_0", Vector3(-9.0, 0, 6.5))
	inst(rock, CAVE_LIB + "cave_stalagmite.tscn", "Stalagmite_1", Vector3(5.2, 0, -8.6), 30.0)
	(inst(rock, CAVE_LIB + "cave_stalagmite.tscn", "Stalagmite_2", Vector3(-9.2, 0, -7.6), 70.0) as Node3D).scale = Vector3(1.3, 1.6, 1.3)
	inst(rock, CAVE_LIB + "cave_boulders.tscn", "Boulders_0", Vector3(3.4, 0, 6.8), 200.0)
	inst(rock, CAVE_LIB + "cave_boulders.tscn", "Boulders_1", Vector3(-8.2, 0, 1.6), 80.0)
	# The exit crevice: rock jambs, and the cold of the open world pouring in.
	inst(rock, CAVE_LIB + "cave_stalagmite.tscn", "ExitJamb_L", Vector3(6.7, 0, -9.4), 10.0)
	var outside := spot(r, "OutsideLight", Vector3(8.3, 6.5, -16.0), Vector3(7.0, 0, -6.0), COLD_OUT, 6.0, 18.0, 30.0, true)
	outside.light_volumetric_fog_energy = 3.0
	omni(r, "ExitGlow", Vector3(8.3, 2.0, -11.5), COLD_OUT, 1.6, 6.0)
	# The two plush siblings, one at each side of the Gate, lit by the star.
	inst(r, CAVE_LIB + "plush_hilo.tscn", "Plush_Hilo", Vector3(-6.4, 0.0, -5.0))
	inst(r, CAVE_LIB + "plush_retal.tscn", "Plush_Retal", Vector3(3.4, 0.0, -5.0))
	omni(r, "PlushLight_Hilo", Vector3(-6.0, 2.0, -3.6), WARM, 2.6, 4.5)
	omni(r, "PlushLight_Retal", Vector3(3.0, 2.0, -3.6), WARM, 2.6, 4.5)
	# A shaft from very high falls on the Gate: the cavern's key light.
	var shaft := spot(r, "HighShaft", Vector3(-1.5, 22.0, -2.0), Vector3(-1.5, 6.0, -9.0), Color(0.62, 0.72, 0.9), 9.0, 32.0, 20.0, true)
	shaft.light_volumetric_fog_energy = 2.0
	omni(r, "CavernFill", Vector3(0, 5.0, 6.0), Color(0.4, 0.5, 0.65), 0.9, 20.0)
	# Embers at the foot of the pillars: the monument lit from below, warm against the cold rock.
	omni(r, "PillarEmber_L", Vector3(-5.6, 0.8, -6.6), WARM, 1.6, 6.0)
	omni(r, "PillarEmber_R", Vector3(2.6, 0.8, -6.6), WARM, 1.6, 6.0)
	_return_with_star(r, gate)

## Iteration 7: coming back from the open world (the cave mouth) with the complete star.
func _return_with_star(r: Node3D, gate: Node3D) -> void:
	var entry := marker(r, "Entry_from_hub", Vector3(8.3, 0.08, -7.4))
	entry.rotation_degrees.y = 180.0
	var stand := marker(r, "StandPoint", Vector3(-1.5, 0.08, -4.6))
	var seq := with_script(Node3D.new(), "res://scripts/cave/star_gate_sequence.gd")
	add(r, seq, "StarGateSequence")
	# The Extractor's red light floods in from behind the body (the cave's entrance side).
	var red := spot(r, "ExtractorLight", Vector3(-1.5, 8.5, 10.0), Vector3(-1.5, 3.0, -9.0), Color(1.0, 0.06, 0.03), 22.0, 34.0, 32.0, true)
	red.light_volumetric_fog_energy = 4.0
	var wash := omni(r, "ExtractorWash", Vector3(-1.5, 3.0, 8.0), Color(1.0, 0.08, 0.04), 2.2, 16.0)
	# Its shadow: an invisible, shadows-only bulk between that light and the Gate.
	var caster := node3d(r, "ExtractorShadow", Vector3(-1.5, 0, 6.2))
	var dark := col(Color(0, 0, 0))
	for part in [["Core", Vector3(0, 5.0, 0), Vector3(2.8, 3.0, 1.6)], ["ShoulderL", Vector3(-2.4, 6.4, 0), Vector3(1.6, 1.3, 1.2)],
			["ShoulderR", Vector3(2.5, 6.0, 0), Vector3(1.7, 1.4, 1.2)], ["Hood", Vector3(0.2, 7.8, 0), Vector3(1.8, 1.5, 1.3)],
			["Arm", Vector3(3.6, 4.0, 0.4), Vector3(0.6, 2.6, 0.6)], ["LegL", Vector3(-1.4, 1.6, 0), Vector3(0.55, 1.9, 0.55)],
			["LegR", Vector3(1.5, 1.6, 0), Vector3(0.55, 1.9, 0.55)], ["Tendril", Vector3(-3.4, 3.6, 0), Vector3(0.4, 2.4, 0.4)]]:
		var m := ball(caster, part[0], 1.0, part[1], dark, part[2])
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	# What lies beyond the Gate.
	var beyond_light := omni(r, "BeyondLight", Vector3(-1.5, 4.0, -9.0), Color(1.0, 0.86, 0.62), 7.0, 16.0)
	beyond_light.light_volumetric_fog_energy = 3.0
	var beyond_glow := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(6.4, 7.6)
	beyond_glow.mesh = quad
	beyond_glow.material_override = glow(Color(1.0, 0.86, 0.6), 4.0)
	beyond_glow.position = Vector3(-1.5, 3.8, -9.95)
	add(r, beyond_glow, "BeyondGlow")
	seq.set("gate", seq.get_path_to(gate))
	seq.set("stand_point", seq.get_path_to(stand))
	seq.set("red_lights", paths(seq, [red, wash]))
	seq.set("shadow_caster", seq.get_path_to(caster))
	seq.set("beyond", paths(seq, [beyond_light, beyond_glow]))
