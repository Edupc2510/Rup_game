@tool
class_name SombraSoulShroud
extends Node3D
## The Extractor's darkness (child "Shroud" of scenes/library/Enemy/extractor.tscn). Visual only:
## gameplay (patrol, vision, catching) stays in SombraMonster.
##  - Masses ("Mass*" meshes, shaders/shroud_mass.gdshader): the boiling dark body that dominates.
##  - "DarkSmoke", "GroundMist": billowing black smoke and the mist it drags on the floor.
##  - "Souls": pale lights circling inside it (the souls it has taken).
##  - "DreadFog" (FogVolume): dark volumetric fog around it, seen from far in foggy places.
##  - "DreadAura" (FogVolume): grows thicker as the player approaches — the warning that you are
##    walking into its reach (density between `aura_density_far` and `aura_density_near`).
## The mechanical skeleton of the parent is darkened (`skeleton_material`) so that only fragments
## of iron show through the smoke; the red eye and its searchlight are left untouched.

## Player distance (m) at which the aura starts to thicken, and where it is at its densest.
@export var aura_far := 42.0
@export var aura_near := 14.0
@export var aura_density_far := 0.0
@export var aura_density_near := 0.14
## Darkens the parent's metal so the smoke dominates (empty: leave the metal as it is).
@export var skeleton_material: Material
## The red sensor (the parent's "Eye"): size and glow so it reads through the smoke.
@export var eye_scale := 1.7
@export var eye_glow := 6.0
## The souls inside it: voices heard around the mass (3D, louder the closer you are).
@export var voices := "res://assets/audio/external/ghost_moan.mp3"
@export var voices_db := -6.0
@export var voices_reach := 45.0
## 0..1: how present the creature is (cinematics fade it in/out). 1 = fully there.
@export_range(0.0, 1.0, 0.01) var presence := 1.0:
	set(value):
		presence = value
		_apply_presence()

## 0..1 for the game (vignette, music): how close the player is to its reach.
var proximity := 0.0
var _aura_material: FogMaterial

func _ready() -> void:
	if Engine.is_editor_hint(): return
	add_to_group("sombra_shroud")
	var aura := get_node_or_null("DreadAura") as FogVolume
	if aura and aura.material:
		_aura_material = (aura.material as FogMaterial).duplicate()
		aura.material = _aura_material
	if skeleton_material: _darken(get_parent())
	_start_voices()
	_apply_presence()
	# The red sensor must read through the smoke: bigger, brighter, with its own halo in the fog.
	var eye := get_parent().find_child("Eye", true, false) as MeshInstance3D
	if eye:
		eye.scale = Vector3.ONE * eye_scale
		var mat := eye.material_override as StandardMaterial3D
		if mat:
			mat = mat.duplicate()
			mat.emission_energy_multiplier = eye_glow
			eye.material_override = mat
		var halo := OmniLight3D.new()
		halo.name = "EyeHalo"
		halo.light_color = Color(1.0, 0.08, 0.04)
		halo.light_energy = 2.5
		halo.omni_range = 2.2
		halo.light_volumetric_fog_energy = 4.0
		halo.position = Vector3(0, 0, 0.4)
		eye.add_child(halo)

func _darken(node: Node) -> void:
	for child in node.get_children():
		if child == self: continue
		var mesh := child as MeshInstance3D
		if mesh and not (String(child.name) in ["Eye", "SoulDrum"]):
			mesh.material_override = skeleton_material
		_darken(child)

func _process(delta: float) -> void:
	if Engine.is_editor_hint(): return
	var player := get_tree().get_first_node_in_group("sombra_player") as Node3D
	var target := 0.0
	if player and is_visible_in_tree():
		var d := player.global_position.distance_to(global_position)
		target = smoothstep(aura_far, aura_near, d) * presence
	proximity = lerpf(proximity, target, minf(1.0, delta * 2.0))
	if _aura_material:
		_aura_material.density = lerpf(aura_density_far, aura_density_near, proximity)

func _apply_presence() -> void:
	if not is_inside_tree(): return
	for child in get_children():
		if child is GPUParticles3D:
			(child as GPUParticles3D).amount_ratio = presence
		elif child is FogVolume and child.name == "DreadFog":
			(child as FogVolume).visible = presence > 0.02
		elif child is MeshInstance3D:
			(child as MeshInstance3D).transparency = 1.0 - presence

func _start_voices() -> void:
	if voices == "" or not ResourceLoader.exists(voices): return
	var p := AudioStreamPlayer3D.new()
	p.name = "SoulVoices"
	p.stream = load(voices)
	p.volume_db = voices_db
	p.max_distance = voices_reach
	p.unit_size = 12.0
	p.pitch_scale = 0.72
	p.position = Vector3(0, 4.5, 0)
	p.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	add_child(p)
	p.play()
