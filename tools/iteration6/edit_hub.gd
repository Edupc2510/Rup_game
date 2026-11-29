extends SceneTree
## Iteration 6 (authoring, run once): the open world gets mystery and a giant.
##  - The paved paths and the perfect straight railway that pointed at every crater are hidden
##    (kept in the scene, invisible: turn them back on in the editor if wanted).
##  - "RailwayRemains": fragments of the old line — torn track, lone sleepers, a buffer stop at
##    each crater's lip and two derailed wagons as landmarks — that lead, with gaps, from the
##    arrival to the first crater, and from the middle of the world up to the second one.
##  - "GroundMist": FogVolumes that keep the mist low and thick in the hollows.
##  - The Extractor: far bigger, heavy footfalls (sound + camera tremor), wider senses.
##   Godot --headless --path . --script res://tools/iteration6/edit_hub.gd
const PATH := "res://scenes/sequences/s3_underground_hub.tscn"
const W := "res://scenes/library/Wasteland/"
var scene_root: Node

func _initialize() -> void:
	var packed: PackedScene = load(PATH)
	scene_root = packed.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	# 1) Nothing paved points at the goals any more.
	for n in scene_root.get_node("Ground").get_children():
		if n.name.begins_with("Path_"): (n as Node3D).visible = false
	for n in scene_root.get_node("Props").get_children():
		if n.name.begins_with("Rail_") or n.name.begins_with("RailB_"): (n as Node3D).visible = false
	# 2) The remains of the railway.
	var rail := _node(scene_root, "RailwayRemains")
	var a := _node(rail, "ToFirstCrater")
	_piece(a, "rail_sleepers", "Sleepers_0", Vector3(-30.5, 0, 21.0), Vector3(-32.0, 0, 13.0), 0.0)
	_piece(a, "rail_track", "Track_0", Vector3(-32.2, -0.04, 12.4), Vector3(-33.6, 0, 5.0), 1.5)
	_piece(a, "rail_broken", "Broken_0", Vector3(-34.0, -0.03, 2.6), Vector3(-35.0, 0, -3.0), -2.0)
	_piece(a, "rail_sleepers", "Sleepers_1", Vector3(-35.3, 0, -4.4), Vector3(-36.0, 0, -9.0), 4.0)
	_piece(a, "buffer_stop", "BufferStop", Vector3(-36.0, -0.05, -8.4), Vector3(-37.0, 0, -15.0), 0.0)
	_piece(a, "wagon_wreck", "Wagon", Vector3(-27.6, -0.15, 6.8), Vector3(-26.0, 0, 1.0), 0.0)
	var b := _node(rail, "ToSecondCrater")
	_piece(b, "rail_track", "Track_0", Vector3(-19.0, -0.04, -3.2), Vector3(-11.0, 0, -5.0), 0.0)
	_piece(b, "rail_sleepers", "Sleepers_0", Vector3(-6.5, 0, -5.8), Vector3(1.0, 0, -7.2), 3.0)
	_piece(b, "rail_broken", "Broken_0", Vector3(2.6, -0.03, -7.6), Vector3(9.0, 0, -9.0), -3.0)
	_piece(b, "wagon_wreck", "Wagon", Vector3(11.0, -0.15, -15.6), Vector3(5.0, 0, -19.0), 0.0)
	_piece(b, "rail_track", "Track_Plateau", Vector3(23.6, 2.46, -7.0), Vector3(29.6, 2.5, -7.0), 0.0)
	_piece(b, "buffer_stop", "BufferStop", Vector3(29.6, 2.45, -7.0), Vector3(36.0, 2.5, -7.0), 0.0)
	# 3) Low mist in the hollows (on top of the environment's volumetric fog).
	var mist := _node(scene_root, "GroundMist")
	var k := 0
	for spot in [Vector3(-30, 1.2, 14), Vector3(-36, 1.2, -10), Vector3(0, 1.4, -2), Vector3(-10, 1.2, 22), Vector3(14, 1.2, 4), Vector3(4, 1.4, -26)]:
		var fog := FogVolume.new()
		fog.name = "Mist_%d" % k
		fog.shape = RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
		fog.size = Vector3(26, 3.4, 26)
		var fm := FogMaterial.new()
		fm.density = 0.07
		fm.albedo = Color(0.62, 0.68, 0.76)
		fm.height_falloff = 0.6
		fm.edge_fade = 0.35
		fog.material = fm
		fog.position = spot
		mist.add_child(fog)
		fog.owner = scene_root
		k += 1
	# 4) The giant.
	var m := scene_root.get_node("Extractor") as Node3D
	m.scale = Vector3.ONE * 3.4
	var props := {
		"eye_height": 9.6, "vision_range": 22.0, "vision_angle": 70.0, "sense_radius": 4.2,
		"hearing_range": 34.0, "catch_distance": 3.4, "walk_speed": 2.7, "investigate_speed": 3.5,
		"chase_speed": 4.1, "turn_speed": 1.6, "waypoint_pause": 2.6, "scan_degrees": 55.0, "scan_period": 4.4,
		"step_sound": "giant_stomp", "step_volume_db": 3.0, "step_audible_distance": 75.0,
		"servo_sound": "giant_servo", "stomp_shake": 0.6, "stomp_reach": 34.0, "step_stride": 2.2,
	}
	for key in props: m.set(key, props[key])
	# Its route crosses the open ground, clear of the shacks (it is too big to squeeze between them).
	var route := scene_root.get_node("PatrolRoute")
	for entry in [["Waypoint_0", Vector3(-20, 0, 2)], ["Waypoint_1", Vector3(-8, 0, 15)], ["Waypoint_2", Vector3(12, 0, 8)],
			["Waypoint_3", Vector3(18, 0, -2)], ["Waypoint_4", Vector3(4, 0, -16)], ["Waypoint_5", Vector3(-16, 0, -12)]]:
		(route.get_node(entry[0]) as Node3D).position = entry[1]
	var out := PackedScene.new()
	print("pack ", out.pack(scene_root))
	print("save ", ResourceSaver.save(out, PATH))
	quit()

func _node(parent: Node, n: String) -> Node3D:
	var node := Node3D.new()
	node.name = n
	parent.add_child(node)
	node.owner = scene_root
	return node

## A railway piece at `at`, its track running toward `toward` (plus a few degrees of drift).
func _piece(parent: Node, model: String, n: String, at: Vector3, toward: Vector3, drift: float) -> void:
	var node := (load(W + model + ".tscn") as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	node.name = n
	parent.add_child(node)
	node.owner = scene_root
	node.position = at
	var d := Vector3(toward.x - at.x, 0, toward.z - at.z).normalized()
	node.rotation_degrees.y = rad_to_deg(atan2(-d.x, -d.z)) + drift
