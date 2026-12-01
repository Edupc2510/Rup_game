extends "res://tools/builder_base.gd"
## Iteration 7 (authoring): new pieces for the open world, the cave and the boss.
##   Godot --headless --path . --script res://tools/iteration7/build_world_pieces.gd [-- --force]
##  - scenes/library/Cave/cave_mouth.tscn : the cave's entrance in the open world, a natural
##    mouth of piled rock with a dark tunnel, a faint warm glow deep inside (the Star Gate) and the
##    entrance trigger (SombraSequenceDoor "Entrance", auto-enter).
const CAVE := "res://scenes/library/Cave/"
const SLAB := "res://assets/models/cave/meshes/rock_slab.res"
const BOULDER := "res://assets/models/cave/meshes/boulder.res"
const STONE := "res://materials/pbr/cave_stone.tres"

func _initialize() -> void:
	_parse_args()
	build(CAVE + "cave_mouth.tscn", _cave_mouth)
	build(LIB + "World/escape_portal.tscn", _escape_portal)
	build(LIB + "Characters/soul_npc.tscn", _soul_npc)
	print("World pieces done.")
	quit(0)

## A rock of the given size (metres), centred at `pos`, with a matching box collider.
func _rock(parent: Node, n: String, mesh_path: String, size: Vector3, pos: Vector3, rot: Vector3, collide: bool = true) -> void:
	var mesh: Mesh = load(mesh_path)
	var aabb := mesh.get_aabb()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = load(STONE)
	var f := Vector3(size.x / aabb.size.x, size.y / aabb.size.y, size.z / aabb.size.z)
	var basis := Basis.from_euler(rot * PI / 180.0)
	mi.transform = Transform3D(basis * Basis.from_scale(f), pos - basis * ((aabb.position + aabb.size * 0.5) * f))
	add(parent, mi, n)
	if collide:
		solid(parent, n + "Collision", size * 0.9, pos, rot)

## Origin: the threshold of the mouth on the floor; the tunnel goes in along -Z, the open world is +Z.
func _cave_mouth() -> Node:
	var m := begin(Node3D.new(), "CaveMouth")
	var rocks := node3d(m, "Rocks")
	# Jambs, a heavy lintel stone and the hill around them.
	_rock(rocks, "JambL", SLAB, Vector3(4.2, 9.0, 5.0), Vector3(-4.6, 4.2, -1.0), Vector3(0, 8, 4))
	_rock(rocks, "JambR", SLAB, Vector3(4.6, 8.4, 5.2), Vector3(4.8, 3.9, -1.2), Vector3(0, -10, -5))
	_rock(rocks, "Lintel", SLAB, Vector3(12.5, 4.2, 5.6), Vector3(0.2, 9.4, -1.6), Vector3(0, 0, 3))
	_rock(rocks, "ShoulderL", SLAB, Vector3(7.0, 11.0, 7.0), Vector3(-9.6, 5.0, -2.5), Vector3(0, 25, 6))
	_rock(rocks, "ShoulderR", SLAB, Vector3(7.5, 10.0, 7.0), Vector3(10.0, 4.6, -2.8), Vector3(0, -22, -4))
	_rock(rocks, "Crown", SLAB, Vector3(16.0, 6.0, 9.0), Vector3(0.0, 13.0, -4.0), Vector3(8, 0, -2))
	_rock(rocks, "Fallen_0", BOULDER, Vector3(2.6, 1.6, 2.2), Vector3(-3.9, 0.7, 2.4), Vector3(0, 30, 0))
	_rock(rocks, "Fallen_1", BOULDER, Vector3(1.6, 1.0, 1.4), Vector3(4.4, 0.45, 2.8), Vector3(0, -60, 0))
	_rock(rocks, "Fallen_2", BOULDER, Vector3(1.0, 0.7, 1.0), Vector3(3.0, 0.3, 4.2), Vector3(0, 10, 0), false)
	# The tunnel: dark rock walls swallowing the light, a floor going in.
	var tunnel := node3d(m, "Tunnel")
	box(tunnel, "TunnelFloor", Vector3(5.6, 0.4, 9.0), Vector3(0, -0.2, -5.0), load(STONE), true)
	var dark := col(Color(0.008, 0.008, 0.01), 1.0)
	box(tunnel, "TunnelBack", Vector3(7.0, 8.0, 0.6), Vector3(0, 4.0, -9.6), dark, true)
	box(tunnel, "TunnelWallL", Vector3(0.6, 8.0, 9.0), Vector3(-3.0, 4.0, -5.0), dark, true)
	box(tunnel, "TunnelWallR", Vector3(0.6, 8.0, 9.0), Vector3(3.0, 4.0, -5.0), dark, true)
	box(tunnel, "TunnelRoof", Vector3(7.0, 0.6, 9.0), Vector3(0, 7.2, -5.0), dark)
	# Deep inside, the warm glow of the Star Gate; at the threshold, cold mist rolling out.
	var glow := omni(tunnel, "StarGlowDeep", Vector3(0, 2.2, -7.5), Color(1.0, 0.66, 0.34), 5.0, 10.0)
	glow.light_volumetric_fog_energy = 3.0
	omni(m, "ThresholdCold", Vector3(0, 3.5, 2.5), Color(0.55, 0.65, 0.8), 0.8, 9.0)
	var mist := FogVolume.new()
	mist.shape = RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
	mist.size = Vector3(10, 2.4, 8)
	mist.position = Vector3(0, 0.6, 0.5)
	var fm := FogMaterial.new()
	fm.density = 0.12
	fm.albedo = Color(0.6, 0.66, 0.75)
	fm.height_falloff = 0.8
	mist.material = fm
	add(m, mist, "MouthMist")
	# Walking into the dark takes the body to the cavern of the Star Gate (from its crevice).
	var trigger := with_script(Node3D.new(), "res://scripts/library/sombra_sequence_door.gd") as Node3D
	trigger.position = Vector3(0, 0, -5.0)
	trigger.set("target_sequence", "discovery")
	trigger.set("return_spawn_id", "cave")
	trigger.set("entry_point", "from_hub")
	trigger.set("auto_enter", true)
	trigger.set("radius", 2.0)
	trigger.set("prompt_text", "")
	add(m, trigger, "Entrance")
	return m

## The way out: a monumental ring of dark stone on a dais, a gold inner ring with runes, a vortex
## of warm light (shaders/portal_vortex.gdshader), two obelisks, a shaft of light toward the
## viewer and motes rising. Origin: centre of the dais on the floor; it faces +Z.
func _escape_portal() -> Node:
	var p := begin(Node3D.new(), "EscapePortal", "res://scripts/fx/escape_portal.gd")
	var stone := pbr("aged_stone")
	var gold := glow(Color(1.0, 0.74, 0.38), 3.0)
	var pale := glow(Color(0.75, 0.9, 1.0), 2.2)
	# Dais: three wide steps (a ramp collider so the body can climb).
	for i in range(3):
		cyl(p, "Dais_%d" % i, 7.6 - i * 1.2, 7.8 - i * 1.2, 0.25, Vector3(0, 0.125 + i * 0.25, 0), stone, Vector3.ZERO, false, 48)
	# 6 m long, rising from the floor (z = 10) to the top of the dais (y 0.75 at z = 4).
	solid(p, "DaisRamp", Vector3(16, 0.4, 6.1), Vector3(0, 0.175, 7.0), Vector3(7.1, 0, 0))
	solid(p, "DaisTop", Vector3(11, 0.75, 9), Vector3(0, 0.375, -0.5))
	# The ring, standing.
	var cy := 6.2
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 4.6
	torus.outer_radius = 5.6
	torus.rings = 64
	torus.ring_segments = 16
	ring.mesh = torus
	ring.material_override = stone
	ring.position = Vector3(0, cy, -0.6)
	ring.rotation_degrees = Vector3(90, 0, 0)
	add(p, ring, "Ring")
	var inner := MeshInstance3D.new()
	var t2 := TorusMesh.new()
	t2.inner_radius = 4.45
	t2.outer_radius = 4.62
	t2.rings = 64
	inner.mesh = t2
	inner.material_override = gold
	inner.position = Vector3(0, cy, -0.4)
	inner.rotation_degrees = Vector3(90, 0, 0)
	add(p, inner, "GoldRing")
	for k in range(16):
		var a := TAU * k / 16.0
		box(p, "Rune_%02d" % k, Vector3(0.28, 0.55, 0.12), Vector3(cos(a) * 5.1, cy + sin(a) * 5.1, 0.05), pale, false, Vector3(0, 0, rad_to_deg(a) + 90.0))
	# The ring's foot and its two great obelisks.
	box(p, "Plinth", Vector3(3.6, 1.2, 2.0), Vector3(0, 1.35, -0.6), stone, true)
	for side in [-1, 1]:
		var x: float = side * 8.2
		box(p, "Obelisk_%d" % (side + 1), Vector3(1.3, 10.5, 1.3), Vector3(x, 5.25 + 0.75, -0.8), stone, true)
		box(p, "ObeliskCap_%d" % (side + 1), Vector3(1.7, 0.5, 1.7), Vector3(x, 11.25 + 0.75, -0.8), stone)
		box(p, "ObeliskGlow_%d" % (side + 1), Vector3(0.12, 8.5, 0.08), Vector3(x, 5.5 + 0.75, -0.12), gold)
	# The heart of light.
	var heart := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(9.2, 9.2)
	heart.mesh = quad
	var vm := ShaderMaterial.new()
	vm.shader = load("res://shaders/portal_vortex.gdshader")
	heart.material_override = vm
	heart.position = Vector3(0, cy, -0.5)
	heart.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add(p, heart, "Heart")
	var key := omni(p, "PortalLight", Vector3(0, cy, 1.5), Color(1.0, 0.86, 0.66), 4.5, 24.0, true)
	key.light_volumetric_fog_energy = 1.6
	var shaft := spot(p, "LightShaft", Vector3(0, cy, -0.3), Vector3(0, 1.0, 16.0), Color(1.0, 0.9, 0.74), 3.0, 28.0, 30.0)
	shaft.light_volumetric_fog_energy = 2.5
	omni(p, "DaisGlow", Vector3(0, 1.4, 3.5), Color(1.0, 0.7, 0.4), 2.0, 9.0)
	particles(p, "Motes", Vector3(0, 0.8, 0), Color(1.0, 0.85, 0.6), 120, 0.6, 80.0, 7.0, 0.07)
	return p

## Placeholder soul (an NPC waiting for the portal): a pale, ghostly plush. Replace "Figure" (or
## the whole node) with the real character; nothing else depends on it.
func _soul_npc() -> Node:
	var n := begin(Node3D.new(), "SoulNPC")
	var sprite := Sprite3D.new()
	sprite.texture = load("res://assets/characters/plush/hilo.png")
	sprite.pixel_size = 0.00267
	sprite.offset = Vector2(0, 236)
	sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sprite.shaded = false
	sprite.transparent = true
	sprite.modulate = Color(0.72, 0.88, 1.0, 0.72)
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add(n, sprite, "Figure")
	omni(n, "Aura", Vector3(0, 0.9, 0.3), Color(0.6, 0.85, 1.0), 0.5, 2.2)
	return n
