extends "res://tools/iteration_final/final_base.gd"
## Final iteration — the open world (s3_underground_hub.tscn) no longer ends in a black void:
##  - DistantBackdrop/RockFormations: a ring of giant rock formations (Poly Haven rock_face_01/02,
##    CC0) 95–170 m away, some of them pulled up into spires, in several depth planes;
##  - DistantBackdrop/HangingRocks: rock masses hanging from the unseen cavern ceiling;
##  - DistantBackdrop/FogBanks: big soft cards of lighter cold fog between the planes (Brackeys VFX
##    smoke texture, CC0) — the depth layers of the reference;
##  - the environment uses shaders/cavern_sky.gdshader (cold mist, never pure black);
##  - MonsterIntro: where the giant is brought into view the first time the body leaves the cave.
## Everything is ordinary nodes: move, scale or delete them in the editor.
##   Godot --headless --path . --script res://tools/iteration_final/build_hub_final.gd

const HUB := "res://scenes/sequences/s3_underground_hub.tscn"
const ROCK_A := "res://scenes/library/Rocks/giant_rock_a.tscn"
const ROCK_B := "res://scenes/library/Rocks/giant_rock_b.tscn"
const SMOKE := "res://assets/third_party/brackeys_vfx/smoke_05_a.png"

func _initialize() -> void:
	var root := open(HUB)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261202
	var back := group(root, "DistantBackdrop")
	# Ring of formations: three depth planes, the farther the bigger (they read through more fog).
	var rocks := group(back, "RockFormations")
	var k := 0
	for plane in [[96.0, 14, 7.0, 10.0], [128.0, 16, 10.0, 14.0], [165.0, 18, 14.0, 20.0]]:
		var radius: float = plane[0]
		var count: int = plane[1]
		for i in range(count):
			var angle := TAU * (float(i) + rng.randf_range(-0.3, 0.3)) / count
			var r := radius + rng.randf_range(-8.0, 8.0)
			var s := rng.randf_range(plane[2], plane[3])
			var spire := rng.randf() < 0.45
			# Spires: stretched up; masses: wide and low. Partly sunk into the ground.
			var scale := Vector3(s * 0.7, s * rng.randf_range(2.2, 3.6), s * 0.7) if spire else Vector3(s, s * rng.randf_range(0.9, 1.5), s)
			var pos := Vector3(cos(angle) * r, -s * 0.35, sin(angle) * r)
			var path := ROCK_B if (spire or rng.randf() < 0.4) else ROCK_A
			inst(path, rocks, "Formation_%02d" % k, xform(pos, rng.randf_range(0.0, 360.0), scale, rng.randf_range(-6.0, 6.0), rng.randf_range(-6.0, 6.0)))
			k += 1
	# Rock masses hanging from the ceiling far above (upside-down formations).
	var hanging := group(back, "HangingRocks")
	for i in range(14):
		var angle := TAU * (float(i) + rng.randf()) / 14.0
		var r := rng.randf_range(70.0, 150.0)
		var s := rng.randf_range(6.0, 12.0)
		var pos := Vector3(cos(angle) * r, rng.randf_range(62.0, 85.0), sin(angle) * r)
		inst(ROCK_B, hanging, "Hanging_%02d" % i, xform(pos, rng.randf_range(0.0, 360.0), Vector3(s * 0.6, s * rng.randf_range(2.0, 3.2), s * 0.6), 180.0))
	# Lighter fog between the planes: large camera-facing cards, very transparent.
	var fog := group(back, "FogBanks")
	var mat := StandardMaterial3D.new()
	mat.resource_name = "FogBankMaterial"
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	mat.albedo_texture = load(SMOKE)
	mat.albedo_color = Color(0.55, 0.6, 0.72, 0.16)
	mat.disable_receive_shadows = true
	mat.proximity_fade_enabled = true
	mat.proximity_fade_distance = 6.0
	mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	mat.distance_fade_min_distance = 25.0
	mat.distance_fade_max_distance = 55.0
	for i in range(18):
		var angle := TAU * (float(i) + rng.randf()) / 18.0
		var r := rng.randf_range(62.0, 140.0)
		var card := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(rng.randf_range(55.0, 90.0), rng.randf_range(14.0, 24.0))
		card.mesh = quad
		card.material_override = mat
		card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		card.position = Vector3(cos(angle) * r, rng.randf_range(5.0, 16.0), sin(angle) * r)
		add(fog, card, "Fog_%02d" % i)
	# The giant's presentation spot (first arrival): in front of the cave exit, in the crater.
	clear(root, "MonsterIntro")
	var m := Marker3D.new()
	m.position = Vector3(0, 0, 0)
	add(root, m, "MonsterIntro")
	save()
	quit()
