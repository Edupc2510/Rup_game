extends SceneTree
## Final iteration (authoring helpers): open a scene for editing, add nodes that are saved with it
## (owner set), save. Every builder of tools/iteration_final/ is re-runnable: it removes what it added
## before (by node name) and adds it again. Edit the results by hand in Godot afterwards.

var scene_root: Node
var scene_path := ""

func open(path: String) -> Node:
	scene_path = path
	scene_root = (load(path) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	return scene_root

func save() -> void:
	var out := PackedScene.new()
	var err := out.pack(scene_root)
	if err != OK:
		printerr("pack failed: ", err)
		return
	ResourceSaver.save(out, scene_path)
	print("saved ", scene_path)

## Removes `name` under `parent` if it exists (re-runs replace instead of duplicating).
func clear(parent: Node, name: String) -> void:
	var old := parent.get_node_or_null(name)
	if old:
		parent.remove_child(old)
		old.free()

func own(node: Node) -> void:
	node.owner = scene_root
	for c in node.get_children():
		if c.owner == null or c.owner == node: pass
	# Only the node itself: children of instanced scenes keep their own owner.

## Adds `node` under `parent` with `name`, owned by the scene.
func add(parent: Node, node: Node, name: String) -> Node:
	node.name = name
	parent.add_child(node)
	node.owner = scene_root
	return node

func group(parent: Node, name: String, at := Vector3.ZERO) -> Node3D:
	clear(parent, name)
	var n := Node3D.new()
	n.position = at
	return add(parent, n, name) as Node3D

## Instances a library scene under `parent`.
func inst(path: String, parent: Node, name: String, xf := Transform3D.IDENTITY) -> Node3D:
	var n := (load(path) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	n.transform = xf
	return add(parent, n, name) as Node3D

func xform(pos: Vector3, yaw_deg := 0.0, scale := Vector3.ONE, pitch_deg := 0.0, roll_deg := 0.0) -> Transform3D:
	var b := Basis.from_euler(Vector3(deg_to_rad(pitch_deg), deg_to_rad(yaw_deg), deg_to_rad(roll_deg))).scaled_local(scale)
	return Transform3D(b, pos)
