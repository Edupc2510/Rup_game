extends SceneTree
## Iteration 6 (authoring, run once): the open world's rocks were plain boxes. This swaps the
## box mesh of every rock for a faceted rock modeled in Blender (tools/blender/build_cave_kit.py),
## stretched to the box's size: same place, same rotation, same collision, editable afterwards.
##   Godot --headless --path . --script res://tools/iteration6/rockify.gd
## Also writes the shared resources it uses:
##   materials/pbr/cave_stone.tres            (aged stone, triplanar: fits any rock)
##   assets/models/cave/meshes/*.res          (the rock meshes, reusable on any MeshInstance3D)
const STONE := "res://materials/pbr/cave_stone.tres"
const MESHES := "res://assets/models/cave/meshes/"
var stone: Material
var boulder: Mesh
var slab: Mesh

func _initialize() -> void:
	_resources()
	_rockify_scene("res://scenes/sequences/s3_underground_hub.tscn", ["ArrivalCrater", "Crater_Installation1", "Crater_Installation2"])
	_rockify_scene("res://scenes/library/Industrial/rock_spire.tscn", ["Model"])
	quit()

func _resources() -> void:
	if not ResourceLoader.exists(STONE):
		var m := (load("res://materials/pbr/aged_stone.tres") as BaseMaterial3D).duplicate() as BaseMaterial3D
		m.resource_name = "CaveStone"
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3(0.3, 0.3, 0.3)
		m.albedo_color = m.albedo_color * Color(0.78, 0.8, 0.84)
		ResourceSaver.save(m, STONE)
	stone = load(STONE)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MESHES))
	boulder = _extract("res://assets/models/cave/cave_boulders.glb", "BoulderA", "boulder")
	slab = _extract("res://assets/models/cave/cave_rock_wall.glb", "RockWall", "rock_slab")

func _extract(glb: String, node_name: String, out_name: String) -> Mesh:
	var path := MESHES + out_name + ".res"
	if ResourceLoader.exists(path): return load(path)
	var scene := (load(glb) as PackedScene).instantiate()
	var mi := scene.find_child(node_name, true, false) as MeshInstance3D
	var mesh := mi.mesh.duplicate() as Mesh
	scene.free()
	ResourceSaver.save(mesh, path)
	return load(path)

func _rockify_scene(path: String, parents: Array) -> void:
	var scene_root := (load(path) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	var count := 0
	for p in parents:
		var parent := scene_root.get_node_or_null(p)
		if parent == null: continue
		for node in parent.get_children():
			var mi := node as MeshInstance3D
			if mi == null or not (mi.mesh is BoxMesh): continue
			if not (mi.name.begins_with("Rock_") or mi.name == "FallenRubble" or p == "Model"): continue
			var size: Vector3 = (mi.mesh as BoxMesh).size
			var rock: Mesh = slab if size.y > 3.5 or maxf(size.x, size.z) > 5.0 else boulder
			var aabb := rock.get_aabb()
			var f := Vector3(size.x / aabb.size.x, size.y / aabb.size.y, size.z / aabb.size.z) * 1.08
			var rot := mi.transform.basis
			var center := aabb.position + aabb.size * 0.5
			mi.mesh = rock
			mi.transform = Transform3D(rot * Basis.from_scale(f), mi.transform.origin - rot * (center * f))
			mi.material_override = stone
			count += 1
	var out := PackedScene.new()
	out.pack(scene_root)
	ResourceSaver.save(out, path)
	print("rockified ", count, " in ", path)
	scene_root.free()
