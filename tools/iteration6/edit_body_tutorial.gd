extends SceneTree
## Iteration 6 (authoring, run once): shortens the body tutorial and replaces the storeroom
## monster with the red surveillance from behind the back wall. Edits the saved scene, so the
## result stays editable in Godot.
##   Godot --headless --path . --script res://tools/iteration6/edit_body_tutorial.gd
const PATH := "res://scenes/sequences/s2_body_tutorial.tscn"

func _initialize() -> void:
	var packed: PackedScene = load(PATH)
	var scene_root := packed.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	var room_a := scene_root.get_node("Rooms/A_LitCave")
	var room_c := scene_root.get_node("Rooms/C_ExtractorStore")
	# Room A: the first smoke vent repeated room B's lesson.
	for n in ["FirstVent", "Hint_smoke"]: _remove(room_a, n)
	# Room C: no monster, no second crate puzzle, no smoke; a watcher behind the wall instead.
	for n in ["Extractor", "LairPoint", "Crate", "Plate", "StoreVent", "Hint_noise"]: _remove(room_c, n)
	room_c.set("enter_message", "Una abertura en el muro brilla en rojo. Algo vigila desde el otro lado: cruza cuando la luz no te alcance.")
	room_c.set("exit_message", "Más allá del almacén, un túnel de roca baja hacia la oscuridad.")
	room_c.set("next_sequence", "discovery")
	(room_c.get_node("ExitDoor")).set("start_open", true)
	var ember := room_c.get_node("LairEmber") as OmniLight3D
	ember.light_color = Color(1.0, 0.1, 0.05)
	ember.light_energy = 2.2
	ember.omni_range = 7.0
	# The watcher: a red searchlight deep in the opening sweeps the middle of the store.
	var watch: Node3D = (load("res://scenes/library/Hazards/red_searchlight.tscn") as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	watch.name = "Surveillance"
	room_c.add_child(watch)
	watch.owner = scene_root
	watch.position = Vector3(-5.0, 5.2, -13.2)
	watch.set("pattern", "SWEEP")
	watch.set("on_detect", "CATCH")
	watch.set("radius", 2.4)
	watch.set("exposure_time", 0.9)
	watch.set("sweep_from", Vector3(13.5, -5.2, 12.0))   # right side of the store (local to the light)
	watch.set("sweep_to", Vector3(-3.5, -5.2, 12.0))     # left side
	watch.set("sweep_period", 7.5)
	watch.set("sweep_hold", 1.0)
	# The glow of whatever looks through: a red-lit pane at the back of the opening.
	var glow := MeshInstance3D.new()
	glow.name = "WatcherGlow"
	var quad := QuadMesh.new()
	quad.size = Vector2(6.5, 6.0)
	glow.mesh = quad
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.9, 0.06, 0.03)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.08, 0.04)
	mat.emission_energy_multiplier = 1.6
	glow.material_override = mat
	glow.position = Vector3(-5.0, 4.0, -18.0)
	room_c.add_child(glow)
	glow.owner = scene_root
	var out := PackedScene.new()
	var err := out.pack(scene_root)
	print("pack ", err)
	print("save ", ResourceSaver.save(out, PATH))
	quit()

func _remove(parent: Node, n: String) -> void:
	var node := parent.get_node_or_null(n)
	if node == null:
		print("missing ", n)
		return
	parent.remove_child(node)
	node.free()
	print("removed ", parent.name, "/", n)
