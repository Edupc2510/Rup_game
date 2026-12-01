extends "res://tools/builder_base.gd"
## Iteration 7 (authoring): the Extractor's new body of darkness.
##   Godot --headless --path . --script res://tools/iteration7/build_shroud.gd [-- --force]
## Writes scenes/library/Enemy/soul_shroud.tscn (every node editable in the Inspector) and the
## shared resources in materials/fx/. Then add it under scenes/library/Enemy/extractor.tscn
## (tools/iteration7/apply_shroud.gd does it).
const OUT := "res://scenes/library/Enemy/soul_shroud.tscn"
const FX := "res://materials/fx/"

func _initialize() -> void:
	_parse_args()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FX))
	_save_resources()
	build(OUT, _shroud)
	print("Shroud done.")
	quit(0)

func _save_resources() -> void:
	# Soft round puff for every smoke particle.
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.45, Color(1, 1, 1, 0.55))
	var puff := GradientTexture2D.new()
	puff.gradient = g
	puff.fill = GradientTexture2D.FILL_RADIAL
	puff.fill_from = Vector2(0.5, 0.5)
	puff.fill_to = Vector2(0.5, 0.0)
	puff.width = 128
	puff.height = 128
	ResourceSaver.save(puff, FX + "smoke_puff.tres")
	# Mass material.
	var mass := ShaderMaterial.new()
	mass.shader = load("res://shaders/shroud_mass.gdshader")
	ResourceSaver.save(mass, FX + "shroud_mass.tres")
	# The iron skeleton, almost black and rough: only edges catch the light.
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.018, 0.018, 0.022)
	iron.metallic = 0.35
	iron.roughness = 0.85
	iron.rim_enabled = true
	iron.rim = 0.12
	iron.rim_tint = 0.6
	ResourceSaver.save(iron, FX + "shroud_skeleton.tres")

func _smoke_material(color: Color, emissive: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if emissive else BaseMaterial3D.BLEND_MODE_MIX
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = load(FX + "smoke_puff.tres")
	m.albedo_color = color
	m.proximity_fade_enabled = true
	m.proximity_fade_distance = 1.5
	return m

func _emitter(parent: Node, n: String, pos: Vector3, box: Vector3, amount: int, lifetime: float, size: Vector2,
		color: Color, velocity: Vector3, spread: float, emissive: bool = false, orbit: float = 0.0) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.position = pos
	p.amount = amount
	p.lifetime = lifetime
	p.preprocess = lifetime
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-12, -8, -12), Vector3(24, 24, 24))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = box
	pm.direction = velocity.normalized() if velocity.length() > 0.0 else Vector3.UP
	pm.spread = spread
	pm.initial_velocity_min = velocity.length() * 0.5
	pm.initial_velocity_max = velocity.length()
	pm.gravity = Vector3.ZERO
	pm.damping_min = 0.3
	pm.damping_max = 0.8
	pm.scale_min = size.x
	pm.scale_max = size.y
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.angular_velocity_min = -12.0
	pm.angular_velocity_max = 12.0
	if orbit != 0.0:
		pm.orbit_velocity_min = orbit * 0.6
		pm.orbit_velocity_max = orbit
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 1.2
	pm.turbulence_noise_scale = 3.0
	var fade := Gradient.new()
	fade.set_color(0, Color(color.r, color.g, color.b, 0.0))
	fade.add_point(0.2, color)
	fade.add_point(0.7, color)
	fade.set_color(fade.get_point_count() - 1, Color(color.r, color.g, color.b, 0.0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	pm.color_ramp = ramp
	p.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.material = _smoke_material(Color(1, 1, 1, 1), emissive)
	p.draw_pass_1 = quad
	add(parent, p, n)
	return p

func _mass(parent: Node, n: String, pos: Vector3, scale: Vector3, rot: Vector3 = Vector3.ZERO) -> void:
	var m := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = 40
	s.rings = 24
	m.mesh = s
	m.material_override = load(FX + "shroud_mass.tres")
	m.position = pos
	m.scale = scale
	m.rotation_degrees = rot
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add(parent, m, n)

## Local units of the Extractor (scale 1: body centre ~4.3 m up, legs to the floor).
func _shroud() -> Node:
	var s := begin(Node3D.new(), "Shroud", "res://scripts/fx/soul_shroud.gd")
	s.set("skeleton_material", load(FX + "shroud_skeleton.tres"))
	# The hunched dark body: a heavy core, shoulders, a sagging belly and a hood of smoke.
	_mass(s, "MassCore", Vector3(0, 4.2, -0.7), Vector3(2.5, 2.6, 1.8))
	_mass(s, "MassShoulderL", Vector3(-1.9, 5.5, -0.5), Vector3(1.5, 1.3, 1.4), Vector3(0, 0, 25))
	_mass(s, "MassShoulderR", Vector3(2.0, 5.3, -0.4), Vector3(1.6, 1.2, 1.5), Vector3(0, 0, -20))
	_mass(s, "MassHood", Vector3(0, 6.6, -1.0), Vector3(1.9, 1.5, 1.7), Vector3(-25, 0, 0))
	_mass(s, "MassBelly", Vector3(0, 2.8, -0.3), Vector3(1.9, 1.5, 1.6))
	_mass(s, "MassTrail", Vector3(0, 3.6, -1.9), Vector3(1.6, 2.0, 1.4), Vector3(30, 0, 0))
	# Smoke boiling off it, mist on the ground, and the souls inside.
	_emitter(s, "DarkSmoke", Vector3(0, 4.6, 0), Vector3(2.2, 2.4, 1.8), 90, 4.5, Vector2(1.6, 3.4),
		Color(0.01, 0.01, 0.015, 0.85), Vector3(0, 0.7, 0), 50.0)
	_emitter(s, "Tendrils", Vector3(0, 2.4, 0), Vector3(1.8, 0.6, 1.6), 40, 3.0, Vector2(0.6, 1.3),
		Color(0.01, 0.01, 0.015, 0.8), Vector3(0, -1.2, 0), 25.0)
	_emitter(s, "GroundMist", Vector3(0, 0.4, 0), Vector3(3.2, 0.3, 3.2), 50, 5.0, Vector2(2.2, 4.0),
		Color(0.02, 0.022, 0.03, 0.6), Vector3(0, 0.15, 0), 180.0)
	_emitter(s, "Souls", Vector3(0, 4.6, 0), Vector3(1.4, 1.6, 1.2), 26, 3.6, Vector2(0.12, 0.3),
		Color(0.55, 0.78, 0.9, 0.9), Vector3(0, 0.3, 0), 180.0, true, 0.35)
	# Volumetric darkness around it (only shows where the environment has volumetric fog).
	var dread := FogVolume.new()
	dread.shape = RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
	dread.size = Vector3(5.5, 8, 5.5)
	dread.position = Vector3(0, 5, 0)
	var dm := FogMaterial.new()
	dm.density = 0.16
	dm.albedo = Color(0.01, 0.01, 0.015)
	dm.edge_fade = 0.6
	dread.material = dm
	add(s, dread, "DreadFog")
	var aura := FogVolume.new()
	aura.shape = RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
	aura.size = Vector3(8, 4, 8)
	aura.position = Vector3(0, 1.6, 0)
	var am := FogMaterial.new()
	am.density = 0.0
	am.albedo = Color(0.02, 0.02, 0.03)
	am.edge_fade = 0.8
	aura.material = am
	add(s, aura, "DreadAura")
	return s
