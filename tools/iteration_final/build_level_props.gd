extends "res://tools/iteration_final/final_base.gd"
## Final iteration 2 — level polish with the new Poly Haven assets (CC0, see
## assets/third_party/polyhaven/CREDITS.md). Per room of the 3D levels, under "Dressing":
##   - Corner_N (installations only; the caves keep their rock): in the very corners (±9.2 m, off every walkable line: solid floor, nothing within 0.45 m, at least 2.2 m from
##     any puzzle piece: box, lever, lantern, hazard, hiding spot, door), a small cluster that tells
##     what the place was: a propane tank, a rusted wheel rim on the floor;
##   - Sconce_N: a dim industrial wall sconce on each side wall no lantern lights (warm, no shadows,
##     it never touches the projection: the shadow logic only reads SombraLantern);
##   - Panel_N: a patch of corrugated iron or broken brick on those same unlit walls, below 2.2 m
##     (material variety, no collision).
## Re-runnable (replaces "Dressing"). Everything is a normal node: move or delete it in the editor.
##   Godot --headless --path . --script res://tools/iteration_final/build_level_props.gd

const SCENES := ["res://scenes/sequences/s2_body_tutorial.tscn", "res://scenes/sequences/s2c_discovery_cave.tscn", "res://scenes/sequences/s4_installation_1.tscn", "res://scenes/sequences/s5_installation_2.tscn"]
const TANK := "res://scenes/library/Props/propane_tank.tscn"
const RIM := "res://scenes/library/Props/rusted_wheel_rim.tscn"
const SCONCE := "res://scenes/library/Static_Lanterns/industrial_wall_sconce.tscn"
const PANELS := ["res://materials/pbr/corrugated_iron.tres", "res://materials/pbr/broken_brick_wall.tres"]
const CAVE_PANEL := "res://materials/pbr/cliff_rock.tres"

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	for path in SCENES:
		var root := open(path)
		get_root().add_child(root)
		for i in range(4): await physics_frame
		var space: PhysicsDirectSpaceState3D = (root as Node3D).get_world_3d().direct_space_state
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(path) + 7
		var p_str: String = path
		var cave: bool = p_str.contains("cave") or p_str.contains("body_tutorial")
		#("cave") or path.contains("body_tutorial")
		for room in root.get_node("Rooms").get_children():
			if not room is SombraRoom: continue
			var r := room as Node3D
			clear(r, "Dressing")
			var dressing := Node3D.new()
			add(r, dressing, "Dressing")
			var avoid := _puzzle_points(r)
			var lit_walls := {}
			for l in r.find_children("*", "", true, false):
				if l is SombraLantern: lit_walls[(l as SombraLantern).facing] = true
			# Corners.
			var corners := 0
			for c in [Vector3(-9.2, 0, -9.2), Vector3(9.2, 0, -9.2), Vector3(-9.2, 0, 9.0), Vector3(9.2, 0, 9.0)]:
				if corners >= 2 or cave: break
				var spot: Variant = _free_floor(space, r, c, avoid)
				if spot == null: continue
				var p: Vector3 = spot
				inst(TANK, dressing, "Corner_%d_Tank" % corners, xform(p, rng.randf_range(0, 360)))
				if rng.randf() < 0.7:
					inst(TANK, dressing, "Corner_%d_Tank2" % corners, xform(p + Vector3(0, 0, signf(-c.z) * 0.42), rng.randf_range(0, 360), Vector3.ONE * 0.9))
				inst(RIM, dressing, "Corner_%d_Rim" % corners, xform(p + Vector3(signf(-c.x) * 0.45, 0, 0.0), rng.randf_range(0, 360)))
				corners += 1
			# Unlit side walls: a sconce and a material patch.
			var k := 0
			for side in ["LEFT", "RIGHT"]:
				if lit_walls.has(side): continue
				var dir := -1.0 if side == "LEFT" else 1.0
				for z in [-4.5, 3.5]:
					var from := r.global_transform * Vector3(0, 2.6, z)
					var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + r.global_basis.x * dir * 12.0, 1))
					if hit.is_empty() or absf((hit.normal as Vector3).y) > 0.2: continue
					var local := r.global_transform.affine_inverse() * (hit.position as Vector3)
					var n := (r.global_basis.inverse() * (hit.normal as Vector3)).normalized()
					var basis := Basis.looking_at(-n, Vector3.UP, true)
					if z < 0.0 and not cave:
						var s := inst(SCONCE, dressing, "Sconce_%d" % k, Transform3D(basis, local + n * 0.01))
						s.position.y = 2.6
					var panel := MeshInstance3D.new()
					var b := BoxMesh.new()
					b.size = Vector3(rng.randf_range(1.6, 2.6), rng.randf_range(1.2, 1.9), 0.04)
					panel.mesh = b
					panel.material_override = load(CAVE_PANEL if cave else PANELS[k % PANELS.size()])
					panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					panel.transform = Transform3D(basis.rotated(n, rng.randf_range(-0.04, 0.04)), local + n * 0.03)
					panel.position.y = b.size.y * 0.5 + rng.randf_range(0.0, 0.35)
					add(dressing, panel, "Panel_%d" % k)
					k += 1
			print("  ", path.get_file(), " ", room.name, ": ", corners, " corners, ", k, " wall pieces")
		get_root().remove_child(root)
		save()
	quit()

## Local positions (room space) of every puzzle piece, to keep the dressing away from them.
func _puzzle_points(room: Node3D) -> Array:
	var out := []
	for n in room.find_children("*", "", true, false):
		if not n is Node3D: continue
		var s: String = (n.get_script() as Script).resource_path if n.get_script() else ""
		if s.contains("movable_box") or s.contains("lever") or s.contains("lantern") or s.contains("hazard") or s.contains("hiding") or s.contains("door") or s.contains("gate") or s.contains("npc") or s.contains("pressure") or s.contains("star"):
			out.append(room.global_transform.affine_inverse() * (n as Node3D).global_position)
	return out

func _free_floor(space: PhysicsDirectSpaceState3D, room: Node3D, local: Vector3, avoid: Array) -> Variant:
	for a in avoid:
		var d: Vector3 = a - local
		d.y = 0.0
		if d.length() < 2.2: return null
	var world := room.global_transform * local
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(world + Vector3.UP * 1.5, world + Vector3.DOWN * 1.5, 1))
	if hit.is_empty() or absf((hit.position as Vector3).y - room.global_position.y) > 0.4: return null
	var q := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.45
	q.shape = sphere
	q.transform = Transform3D(Basis.IDENTITY, (hit.position as Vector3) + Vector3.UP * 0.6)
	if not space.intersect_shape(q, 4).is_empty(): return null
	return room.global_transform.affine_inverse() * (hit.position as Vector3)
