extends "res://tools/build_levels.gd"
## Iteration 7 (authoring, run once): the Extraction Core with ONE monster.
##  - Rooms 1 and 2: the Extractor is no longer there. Its red windows / sweep keep watching; it is
##    felt through SombraPresence nodes (footfalls behind the walls, its shadow crossing the window
##    light, dark fog breathing in, a red glint).
##  - Room 3: its one great appearance (BossDirector phase 3): it rises at the end of the gallery,
##    looks around and sinks back.
##  - Room 4: the core. Placing the star opens the exit and wakes it: the final chase.
##  - Room 5 (new): the escape portal, monumental, with the souls waiting around it.
##   Godot --headless --path . --script res://tools/iteration7/edit_boss.gd
const PATH := "res://scenes/sequences/s6_extraction_core.tscn"
const SLAB := "res://assets/models/cave/meshes/rock_slab.res"

func _initialize() -> void:
	var s := (load(PATH) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	scene_owner = s
	var rooms := s.get_node("Rooms")
	var r1 := rooms.get_node("01_Antechamber") as Node3D
	var r2 := rooms.get_node("02_PumpHall") as Node3D
	var r3 := rooms.get_node("03_ExtractionGallery") as Node3D
	var r4 := rooms.get_node("04_TheCore") as Node3D
	for path in ["01_Antechamber/Extractor_Phase1", "02_PumpHall/Extractor_Phase2", "04_TheCore/Portal"]:
		var n := rooms.get_node_or_null(path)
		if n:
			n.get_parent().remove_child(n)
			n.free()
	# Room 3: where it is seen.
	var m3 := r3.get_node("Extractor_Phase3") as Node3D
	m3.transform = Transform3D(Basis.from_scale(Vector3.ONE * 1.3), Vector3(-4.5, 0, -6.6))
	m3.set("always_hunt", false)
	r3.set("enter_message", "Una galería de extracción. Algo golpea la pared del fondo.")
	# Room 4: no longer the end; its giant sleeps in the pit until the star wakes it.
	r4.set("is_final_room", false)
	r4.set("next_sequence", "")
	r4.set("exit_message", "")
	var core := r4.get_node("Extractor_Core") as Node3D
	core.transform = Transform3D(Basis.from_scale(Vector3.ONE * 2.0), Vector3(0, 0, 8.0))
	core.set("vision_range", 14.0)
	core.set("show_vision", true)
	# Presence in the rooms it no longer enters.
	_presence(r1, "Presence", 1, Vector3(0, 6.0, -9.0), Vector3(-8, 0, 0), Vector3(16, 0, 0))
	_presence(r2, "Presence", 2, Vector3(0, 7.0, -8.6), Vector3(8, 0, 0), Vector3(-16, 0, 0))
	_presence(r4, "Presence", 4, Vector3(0, 6.0, -9.0), Vector3(-8, 0, 0), Vector3(16, 0, 0))
	# Room 5: the escape portal.
	var r5 := room(rooms, "05_ElPortal", -96.0, {"wall_mat": pbr("damaged_concrete"), "spawn": Vector3(5.5, 0.08, 8.5),
		"back_segments": [], "lintels": [], "divider": false, "connector": false, "shadow_allowed": false,
		"no_shadow_message": "Aquí solo hay una salida: la luz.",
		"enter_message": "Ahí está. La salida."})
	for n in ["LowVaultCeiling", "CeilingCrossBeam_0", "CeilingCrossBeam_1", "CeilingCrossBeam_2", "CeilingCrossBeam_3", "CeilingCrossBeam_4", "BackCornice"]:
		var c := r5.get_node_or_null(n)
		if c: c.free()
	r5.set("front_camera_close", false)
	r5.set("front_camera_height", 6.0)
	r5.set("front_camera_distance", 12.0)
	r5.set("front_camera_follow", 0.5)
	r5.set("front_camera_look_height", 4.6)
	var portal := inst(r5, LIB + "World/escape_portal.tscn", "EscapePortal", Vector3(0, 0, -4.0))
	# The cavern beyond: dark rock rising out of sight, a cold breath of light from very far away.
	var back := node3d(r5, "Backdrop")
	for k in range(5):
		_rock(back, "Rock_%d" % k, Vector3(10.0, 22.0, 6.0), Vector3(-16.0 + k * 8.0, 9.0, -13.0 - (k % 2) * 2.0), Vector3(0, (k * 23) % 30 - 15.0, 0))
	box(back, "Void", Vector3(60, 40, 0.5), Vector3(0, 15, -18.0), col(Color(0.005, 0.006, 0.01)))
	var far := spot(back, "FarLight", Vector3(0, 24, -16), Vector3(0, 0, -4), Color(0.55, 0.65, 0.85), 3.0, 40.0, 25.0)
	far.light_volumetric_fog_energy = 2.0
	# The souls waiting for the light (placeholders: replace freely).
	var souls := node3d(r5, "Souls")
	var spots := [Vector3(-8.6, 0, -1.0), Vector3(-6.8, 0, 2.6), Vector3(-4.4, 0, 4.6), Vector3(4.4, 0, 4.6),
		Vector3(6.8, 0, 2.6), Vector3(8.6, 0, -1.0), Vector3(-9.2, 0, -5.5), Vector3(9.2, 0, -5.5)]
	for i in range(spots.size()):
		inst(souls, LIB + "Characters/soul_npc.tscn", "Soul_%d" % i, spots[i])
	# Red that comes with it.
	var redl := omni(r5, "ChaseRed_L", Vector3(-9.0, 4.0, 6.0), Color(1.0, 0.06, 0.03), 3.0, 16.0)
	var redr := omni(r5, "ChaseRed_R", Vector3(9.0, 4.0, 6.0), Color(1.0, 0.06, 0.03), 3.0, 16.0)
	# The final chase: route from the front of the core (where it rises behind the body) to the
	# exit, then from the left wall of the portal room (where it bursts in) to the portal.
	var chase := with_script(Node3D.new(), "res://scripts/boss/final_chase.gd") as Node3D
	add(s, chase, "FinalChase")
	var pts := [Vector3(-2, 0, -63), Vector3(2, 0, -70), Vector3(5.5, 0, -77), Vector3(5.5, 0, -82),
		Vector3(-6.5, 0, -89), Vector3(-3, 0, -93), Vector3(0, 0, -97)]
	var markers: Array = []
	for i in range(pts.size()):
		markers.append(marker(chase, "Route_%d" % i, pts[i]))
	var burst := marker(chase, "BurstIn", Vector3(-12.5, 0, -88.0))
	chase.set("monster", chase.get_path_to(core))
	chase.set("route", paths(chase, markers))
	chase.set("teleport_to", chase.get_path_to(burst))
	chase.set("teleport_route_index", 4)
	chase.set("red_lights", paths(chase, [redl, redr]))
	chase.set("portal", chase.get_path_to(portal))
	# The director: one monster, new lines, the new portal and the chase.
	var d := s.get_node("BossDirector")
	d.set("portal", d.get_path_to(portal))
	d.set("final_chase", d.get_path_to(chase))
	d.set("p1_intro", "Algo enorme respira al otro lado del muro. Sus ventanas rojas barren la sala: que no te vean.")
	d.set("p1_surge_message", "Algo ahoga la luz. Aprovecha cuando vuelve.")
	d.set("p2_intro", "La sala de bombas. Sus pasos retumban detrás de las paredes.")
	d.set("p3_intro", "La pared tiembla. Desde la oscuridad, algo inmenso se asoma.")
	d.set("finale_message", "La estrella arde en el núcleo. Todo tiembla.")
	var out := PackedScene.new()
	print("pack ", out.pack(s))
	print("save ", ResourceSaver.save(out, PATH))
	quit()

## A SombraPresence outside `r`'s back wall, with a shadows-only giant sliding across the window
## light, a dark fog bank along the back and a red glint.
func _presence(r: Node3D, n: String, room_index: int, at: Vector3, shadow_from: Vector3, travel: Vector3) -> void:
	var p := with_script(Node3D.new(), "res://scripts/fx/sombra_presence.gd") as Node3D
	p.position = at
	add(r, p, n)
	p.set("room", room_index)
	var caster := node3d(p, "ShadowCaster", shadow_from)
	var dark := col(Color(0, 0, 0))
	for part in [["Core", Vector3(0, 0.5, 0), Vector3(2.4, 2.8, 0.8)], ["Hood", Vector3(0.3, 3.0, 0), Vector3(1.4, 1.2, 0.7)],
			["Arm", Vector3(2.6, -0.4, 0), Vector3(0.4, 2.6, 0.4)], ["Tendril", Vector3(-2.4, -1.0, 0), Vector3(0.3, 2.2, 0.3)]]:
		var mesh := ball(caster, part[0], 1.0, part[1], dark, part[2])
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	var fog := FogVolume.new()
	fog.size = Vector3(20, 5, 5)
	fog.position = Vector3(0, -at.y + 2.0, 2.5)
	var fm := FogMaterial.new()
	fm.density = 0.0
	fm.albedo = Color(0.01, 0.01, 0.015)
	fm.edge_fade = 0.5
	fog.material = fm
	add(p, fog, "DarkFog")
	var glint := omni(p, "Glint", Vector3(0, 1.0, -1.2), Color(1.0, 0.07, 0.03), 4.0, 9.0)
	glint.light_volumetric_fog_energy = 3.0
	p.set("shadow_caster", p.get_path_to(caster))
	p.set("shadow_travel", travel)
	p.set("fog", p.get_path_to(fog))
	p.set("glint", p.get_path_to(glint))

func _rock(parent: Node, n: String, size: Vector3, pos: Vector3, rot: Vector3) -> void:
	var mesh: Mesh = load(SLAB)
	var aabb := mesh.get_aabb()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = load("res://materials/pbr/cave_stone.tres")
	var f := Vector3(size.x / aabb.size.x, size.y / aabb.size.y, size.z / aabb.size.z)
	var basis := Basis.from_euler(rot * PI / 180.0)
	mi.transform = Transform3D(basis * Basis.from_scale(f), pos - basis * ((aabb.position + aabb.size * 0.5) * f))
	add(parent, mi, n)
