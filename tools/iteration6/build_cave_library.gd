extends "res://tools/builder_base.gd"
## Iteration 6 (authoring): library pieces of the discovery cave, in scenes/library/Cave/.
##   Godot --headless --path . --script res://tools/iteration6/build_cave_library.gd [-- --force]
## Models come from tools/blender/build_cave_kit.py (assets/models/cave/); the plush siblings
## from tools/sprite2d/render_plush_siblings.ps1 (assets/characters/plush/).
const CAVE := "res://scenes/library/Cave/"
const MODELS := "res://assets/models/cave/"

func _initialize() -> void:
	_parse_args()
	build(CAVE + "star_gate.tscn", _star_gate)
	build(CAVE + "cave_rock_wall.tscn", func() -> Node: return _rock("CaveRockWall", "cave_rock_wall", [[Vector3(7.6, 9.8, 2.6), Vector3(0, 4.9, 0)]]))
	build(CAVE + "cave_stalagmite.tscn", func() -> Node: return _rock("CaveStalagmite", "cave_stalagmite", [[Vector3(1.2, 4.0, 1.2), Vector3(0, 2.0, 0)]]))
	build(CAVE + "cave_boulders.tscn", func() -> Node: return _rock("CaveBoulders", "cave_boulders", [[Vector3(2.6, 1.6, 2.0), Vector3(0, 0.8, 0)], [Vector3(1.6, 1.1, 1.4), Vector3(1.8, 0.55, -0.6)]]))
	build(CAVE + "plush_hilo.tscn", func() -> Node: return _plush("PlushHilo", "hilo"))
	build(CAVE + "plush_retal.tscn", func() -> Node: return _plush("PlushRetal", "retal"))
	print("Cave library done.")
	quit(0)

## The monument. Origin: centre of the bottom step's front edge line, on the floor.
func _star_gate() -> Node:
	var s := begin(Node3D.new(), "StarGate", "res://scripts/library/model_skin.gd")
	var model := (load(MODELS + "star_gate.glb") as PackedScene).instantiate()
	add(s, model, "Model")
	# Collisions: steps, pillars, the sealed leaves (the gate cannot be crossed).
	# The worn steps are a gentle ramp for the body (it cannot climb real steps).
	solid(s, "StepsRamp", Vector3(14.0, 0.4, 4.6), Vector3(0, 0.28, 1.2), Vector3(12, 0, 0))
	solid(s, "LeavesCollision", Vector3(9.2, 11.0, 1.2), Vector3(0, 6.5, -0.4))
	for side in [-1, 1]:
		solid(s, "PillarCollision_%d" % (side + 1), Vector3(2.4, 10.0, 2.2), Vector3(side * 5.6, 5.0, -0.2))
	# The star's own light: warm, low, the only warm source in the cave.
	var star_light := omni(s, "StarGlow", Vector3(0, 6.6, 1.6), Color(1.0, 0.72, 0.38), 2.6, 9.0, true)
	star_light.light_volumetric_fog_energy = 1.5
	omni(s, "StepGlow", Vector3(0, 1.6, 2.4), Color(1.0, 0.6, 0.3), 0.6, 5.0)
	return s

## A rock piece: the faceted model plus box colliders ([size, centre] each).
func _rock(node_name: String, model_name: String, boxes: Array) -> Node:
	var r := begin(Node3D.new(), node_name, "res://scripts/library/model_skin.gd")
	add(r, (load(MODELS + model_name + ".glb") as PackedScene).instantiate(), "Model")
	var i := 0
	for b in boxes:
		solid(r, "Collision_%d" % i, b[0], b[1])
		i += 1
	return r

## A plush sibling of the protagonist: a lit 2D drawing standing on the floor (feet at the origin),
## turned toward the camera around Y like the protagonist. No animation, no dialogue (yet).
func _plush(node_name: String, variant: String) -> Node:
	var p := begin(Node3D.new(), node_name)
	var sprite := Sprite3D.new()
	sprite.texture = load("res://assets/characters/plush/%s.png" % variant)
	sprite.pixel_size = 0.00267
	sprite.offset = Vector2(0, 236)
	sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sprite.shaded = true
	sprite.double_sided = true
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add(p, sprite, "Drawing")
	solid(p, "Collision", Vector3(0.7, 1.3, 0.5), Vector3(0, 0.65, 0))
	return p
