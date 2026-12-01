extends SceneTree
## Iteration 7 (authoring, run once): the cave is back in the open world.
##  - The cave mouth (scenes/library/Cave/cave_mouth.tscn) opens in the rock under the Extraction
##    Core tower, where the giant door was; the old door ("CoreGate") is gone: the only monumental
##    door is the Star Gate inside the cave. The core's concrete base becomes rock.
##  - Leaving the cave you appear at its mouth ("Spawn_Cave"), the open world's new starting point.
##  - The old railway now starts at the cave and splits: west to the first crater, east to the
##    ramp and the second crater, south to the shacks.
##  - The Extractor wanders a winding, irregular route, a little faster.
##   Godot --headless --path . --script res://tools/iteration7/edit_hub.gd
const PATH := "res://scenes/sequences/s3_underground_hub.tscn"
const W := "res://scenes/library/Wasteland/"
var scene_root: Node

func _initialize() -> void:
	scene_root = (load(PATH) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	var core := scene_root.get_node("ExtractionCore")
	# 1) No second giant door.
	var gate := core.get_node_or_null("CoreGate")
	if gate:
		core.remove_child(gate)
		gate.free()
	# 2) The core stands on rock; the cave tunnel goes into it.
	var base := core.get_node("Base") as MeshInstance3D
	var slab: Mesh = load("res://assets/models/cave/meshes/rock_slab.res")
	var size := Vector3(28, 13, 21)
	var aabb := slab.get_aabb()
	var f := Vector3(size.x / aabb.size.x, size.y / aabb.size.y, size.z / aabb.size.z)
	base.mesh = slab
	base.material_override = load("res://materials/pbr/cave_stone.tres")
	base.transform = Transform3D(Basis.from_scale(f), Vector3(0, 6, 0) - (aabb.position + aabb.size * 0.5) * f)
	# Its collision moves back so the tunnel fits; two blocks close the sides of the hill.
	var base_col := core.get_node("BaseCollision") as StaticBody3D
	base_col.position = Vector3(0, 6, -5)
	(base_col.get_node("Shape") as CollisionShape3D).shape = _box(Vector3(26, 12, 10))
	for side in [-1, 1]:
		var block := StaticBody3D.new()
		block.name = "HillSide_%s" % ("L" if side < 0 else "R")
		block.position = Vector3(side * 8.4, 6, 5.0)
		core.add_child(block)
		block.owner = scene_root
		var shape := CollisionShape3D.new()
		shape.name = "Shape"
		shape.shape = _box(Vector3(10.0, 12, 10))
		block.add_child(shape)
		shape.owner = scene_root
	var mouth := (load("res://scenes/library/Cave/cave_mouth.tscn") as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	mouth.name = "CaveMouth"
	scene_root.add_child(mouth)
	mouth.owner = scene_root
	mouth.position = Vector3(0, 0, -29.4)
	# 3) Where the cave lets you out.
	var spawn := (load("res://scenes/library/World/spawn_point.tscn") as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	spawn.name = "Spawn_Cave"
	scene_root.add_child(spawn)
	spawn.owner = scene_root
	spawn.position = Vector3(0, 0.2, -23.5)
	spawn.rotation_degrees.y = 180.0
	spawn.set("spawn_id", "cave")
	spawn.set("arrival_message", "Fuera de la cueva, la niebla cubre un mundo entero. Restos de una vía se pierden en ella.")
	# 4) The railway, from the cave outward.
	var old := scene_root.get_node_or_null("RailwayRemains")
	if old:
		scene_root.remove_child(old)
		old.free()
	var rail := _node(scene_root, "RailwayRemains")
	var west := _node(rail, "ToFirstCrater")
	_piece(west, "rail_track", "Track_0", Vector3(-4.0, -0.04, -25.0), Vector3(-11.0, 0, -22.0), 0.0)
	_piece(west, "rail_sleepers", "Sleepers_0", Vector3(-12.5, 0, -21.2), Vector3(-18.0, 0, -17.5), 4.0)
	_piece(west, "rail_broken", "Broken_0", Vector3(-19.2, -0.03, -16.6), Vector3(-24.0, 0, -12.6), -3.0)
	_piece(west, "rail_sleepers", "Sleepers_1", Vector3(-24.6, 0, -12.2), Vector3(-27.6, 0, -11.2), 6.0)
	_piece(west, "buffer_stop", "BufferStop", Vector3(-27.8, -0.05, -11.6), Vector3(-36.0, 0, -14.0), 0.0)
	_piece(west, "wagon_wreck", "Wagon", Vector3(-15.5, -0.15, -26.0), Vector3(-20.0, 0, -30.0), 0.0)
	var east := _node(rail, "ToSecondCrater")
	_piece(east, "rail_track", "Track_0", Vector3(4.0, -0.04, -25.0), Vector3(10.0, 0, -21.0), 0.0)
	_piece(east, "rail_sleepers", "Sleepers_0", Vector3(10.6, 0, -20.0), Vector3(11.6, 0, -15.0), -4.0)
	_piece(east, "rail_broken", "Broken_0", Vector3(11.7, -0.03, -14.2), Vector3(12.4, 0, -10.5), 5.0)
	_piece(east, "wagon_wreck", "Wagon", Vector3(16.2, -0.15, -18.5), Vector3(20.0, 0, -22.0), 0.0)
	_piece(east, "rail_track", "Track_Plateau", Vector3(23.6, 2.46, -7.0), Vector3(29.6, 2.5, -7.0), 0.0)
	_piece(east, "buffer_stop", "BufferStop", Vector3(29.6, 2.45, -7.0), Vector3(36.0, 2.5, -7.0), 0.0)
	var south := _node(rail, "ToTheShacks")
	_piece(south, "rail_sleepers", "Sleepers_0", Vector3(-1.5, 0, -16.0), Vector3(-4.0, 0, -9.0), -5.0)
	_piece(south, "rail_track", "Track_0", Vector3(-5.0, -0.04, -4.0), Vector3(-7.0, 0, 3.0), 3.0)
	_piece(south, "rail_broken", "Broken_0", Vector3(-7.4, -0.03, 6.5), Vector3(-6.0, 0, 13.0), -4.0)
	# 5) The Extractor wanders: a winding, irregular loop that keeps changing direction.
	var route := scene_root.get_node("PatrolRoute")
	for c in route.get_children():
		route.remove_child(c)
		c.free()
	var points := [Vector3(-20, 0, 4), Vector3(-13, 0, 13), Vector3(-4, 0, 10), Vector3(1, 0, 15), Vector3(12, 0, 9),
		Vector3(19, 0, 1), Vector3(13, 0, -4), Vector3(4, 0, -9), Vector3(-3, 0, -2), Vector3(-10, 0, -10),
		Vector3(-19, 0, -6), Vector3(-25, 0, 1), Vector3(-17, 0, 9), Vector3(-6, 0, 4), Vector3(6, 0, 2),
		Vector3(2, 0, -14), Vector3(-12, 0, -16), Vector3(-22, 0, -4)]
	var paths: Array[NodePath] = []
	var monster := scene_root.get_node("Extractor")
	for i in range(points.size()):
		var marker := Marker3D.new()
		marker.name = "Waypoint_%02d" % i
		marker.position = points[i]
		route.add_child(marker)
		marker.owner = scene_root
		paths.append(monster.get_path_to(marker))
	monster.set("patrol_points", paths)
	monster.set("walk_speed", 3.3)
	monster.set("investigate_speed", 3.9)
	monster.set("waypoint_pause", 0.9)
	monster.set("turn_speed", 1.9)
	(monster as Node3D).position = points[0]
	var out := PackedScene.new()
	print("pack ", out.pack(scene_root))
	print("save ", ResourceSaver.save(out, PATH))
	quit()

func _box(size: Vector3) -> BoxShape3D:
	var b := BoxShape3D.new()
	b.size = size
	return b

func _node(parent: Node, n: String) -> Node3D:
	var node := Node3D.new()
	node.name = n
	parent.add_child(node)
	node.owner = scene_root
	return node

func _piece(parent: Node, model: String, n: String, at: Vector3, toward: Vector3, drift: float) -> void:
	var node := (load(W + model + ".tscn") as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	node.name = n
	parent.add_child(node)
	node.owner = scene_root
	node.position = at
	var d := Vector3(toward.x - at.x, 0, toward.z - at.z).normalized()
	node.rotation_degrees.y = rad_to_deg(atan2(-d.x, -d.z)) + drift
