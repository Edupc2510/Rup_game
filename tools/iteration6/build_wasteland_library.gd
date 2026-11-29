extends "res://tools/builder_base.gd"
## Iteration 6 (authoring): remains of the old railway for the open world's way-finding, in
## scenes/library/Wasteland/. Models: tools/blender/build_wasteland_kit.py (assets/models/wasteland/).
##   Godot --headless --path . --script res://tools/iteration6/build_wasteland_library.gd [-- --force]
## Every piece: origin on the ground at the start of the track; the track runs along -Z.
const DIR := "res://scenes/library/Wasteland/"
const MODELS := "res://assets/models/wasteland/"

func _initialize() -> void:
	_parse_args()
	build(DIR + "rail_track.tscn", func() -> Node: return _piece("RailTrack", "rail_track", []))
	build(DIR + "rail_broken.tscn", func() -> Node: return _piece("RailBroken", "rail_broken", [[Vector3(0.3, 1.2, 1.2), Vector3(-0.72, 0.6, -4.2)]]))
	build(DIR + "rail_sleepers.tscn", func() -> Node: return _piece("RailSleepers", "rail_sleepers", []))
	build(DIR + "wagon_wreck.tscn", func() -> Node: return _piece("WagonWreck", "wagon_wreck", [[Vector3(2.4, 2.4, 5.4), Vector3(0, 1.2, 0)]]))
	build(DIR + "buffer_stop.tscn", func() -> Node: return _piece("BufferStop", "buffer_stop", [[Vector3(2.3, 1.4, 0.6), Vector3(0, 0.7, -2.2)]]))
	print("Wasteland library done.")
	quit(0)

func _piece(node_name: String, model: String, boxes: Array) -> Node:
	var p := begin(Node3D.new(), node_name, "res://scripts/library/model_skin.gd")
	add(p, (load(MODELS + model + ".glb") as PackedScene).instantiate(), "Model")
	var i := 0
	for b in boxes:
		solid(p, "Collision_%d" % i, b[0], b[1])
		i += 1
	return p
