@tool
class_name SombraModelSkin
extends Node3D
## Dresses an imported model (GLB from Blender or any source) with the project's materials by
## material NAME: every surface whose material is called like a key of `materials` gets that
## material. Replace the model child freely; keep the names (rust, dark_metal, concrete,
## glow_red, glass) or add your own keys here. Works in the editor too.

@export var materials: Dictionary = {
	"rust": preload("res://materials/pbr/rusted_metal.tres"),
	"concrete": preload("res://materials/pbr/damaged_concrete.tres"),
}
## Tint for names not in `materials` but known (dark_metal, glass, glow_red), generated once.
@export var dark_metal_color := Color(0.08, 0.08, 0.09)
@export var glow_color := Color(1.0, 0.12, 0.06)

static var _generated: Dictionary = {}

func _ready() -> void:
	apply()

func apply() -> void:
	for node in find_children("*", "MeshInstance3D", true, false):
		var mesh_node := node as MeshInstance3D
		if mesh_node.mesh == null: continue
		for i in range(mesh_node.mesh.get_surface_count()):
			var source := mesh_node.mesh.surface_get_material(i)
			if source == null: continue
			var key := source.resource_name.to_lower().get_slice(".", 0)
			var target: Material = materials.get(key, _builtin(key))
			if target: mesh_node.set_surface_override_material(i, target)

func _builtin(key: String) -> Material:
	if _generated.has(key): return _generated[key]
	var m: StandardMaterial3D
	match key:
		"dark_metal":
			m = StandardMaterial3D.new()
			m.albedo_color = dark_metal_color
			m.metallic = 0.8
			m.roughness = 0.55
		"glass":
			m = StandardMaterial3D.new()
			m.albedo_color = Color(0.02, 0.025, 0.03)
			m.metallic = 0.3
			m.roughness = 0.1
		"glow_red":
			m = StandardMaterial3D.new()
			m.albedo_color = glow_color
			m.emission_enabled = true
			m.emission = glow_color
			m.emission_energy_multiplier = 2.5
		"stone":
			# Cave rock (assets/models/cave): the project's aged stone, triplanar so any rock fits.
			var stone := (load("res://materials/pbr/aged_stone.tres") as BaseMaterial3D).duplicate() as BaseMaterial3D
			stone.uv1_triplanar = true
			stone.uv1_scale = Vector3(0.35, 0.35, 0.35)
			_generated[key] = stone
			return stone
		"wood":
			# Old railway sleepers and planks (assets/models/wasteland).
			var wood := (load("res://materials/pbr/worn_planks.tres") as BaseMaterial3D).duplicate() as BaseMaterial3D
			wood.uv1_triplanar = true
			wood.uv1_scale = Vector3(0.6, 0.6, 0.6)
			wood.albedo_color = wood.albedo_color * Color(0.7, 0.66, 0.62)
			_generated[key] = wood
			return wood
		"glow_star":
			# The Star Gate's burning rays: warm, the only warm light of the cave.
			m = StandardMaterial3D.new()
			m.albedo_color = Color(1.0, 0.8, 0.5)
			m.emission_enabled = true
			m.emission = Color(1.0, 0.7, 0.32)
			m.emission_energy_multiplier = 3.2
		"glow_star_dim":
			# Empty sockets of the missing fragments: a faint ember.
			m = StandardMaterial3D.new()
			m.albedo_color = Color(0.1, 0.07, 0.05)
			m.emission_enabled = true
			m.emission = Color(0.5, 0.2, 0.06)
			m.emission_energy_multiplier = 0.45
		_:
			return null
	_generated[key] = m
	return m
