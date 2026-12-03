extends "res://tools/iteration_final/final_base.gd"
## Final iteration 2 — every abyss is pure black and has broken, irregular edges.
## For each SombraRoom of the 3D levels, the floor is sampled with physics rays (0.5 m grid). Where
## there is no floor (a pit), the room gets:
##   - AbyssVoid: a pure black plane (unshaded, no fog) 4 m below the floor, as wide as the room:
##     looking down never shows other rooms or the inside of the geometry, only infinite depth;
##   - AbyssEdges: along every pit border, rock fragments and broken slab chunks sitting on the solid
##     side and hanging over the drop, so the edge reads natural and broken but stays clearly an
##     edge (they have no collision: the walkable floor does not change).
## Re-runnable (it replaces what it added). Edit or delete the pieces in the editor afterwards.
##   Godot --headless --path . --script res://tools/iteration_final/build_abyss.gd

const SCENES := ["res://scenes/sequences/s2_body_tutorial.tscn", "res://scenes/sequences/s2c_discovery_cave.tscn", "res://scenes/sequences/s4_installation_1.tscn", "res://scenes/sequences/s5_installation_2.tscn", "res://scenes/sequences/s6_extraction_core.tscn"]
const RUBBLE := "res://scenes/library/Rocks/rubble_stone.tscn"
const STEP := 0.5

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var black := StandardMaterial3D.new()
	black.resource_name = "AbyssBlack"
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	black.albedo_color = Color(0, 0, 0)
	black.disable_fog = true
	var chunk_mat := load("res://materials/pbr/damaged_concrete.tres")
	for path in SCENES:
		var root := open(path)
		get_root().add_child(root)
		for i in range(4): await physics_frame
		var space: PhysicsDirectSpaceState3D = (root as Node3D).get_world_3d().direct_space_state
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(path)
		var total := 0
		for room in root.get_node("Rooms").get_children():
			if not room is SombraRoom: continue
			var r := room as Node3D
			clear(r, "AbyssVoid")
			clear(r, "AbyssEdges")
			var solid := {}
			var holes := 0
			for ix in range(-19, 20):
				for iz in range(-19, 20):
					var local := Vector3(ix * STEP, 0, iz * STEP)
					var world := r.global_transform * local
					var q := PhysicsRayQueryParameters3D.create(world + Vector3.UP * 1.2, world + Vector3.DOWN * 1.5, 1)
					var hit: Dictionary = space.intersect_ray(q)
					var has: bool = not hit.is_empty() and (hit.position as Vector3).y > r.global_position.y - 0.6
					solid[Vector2i(ix, iz)] = has
					if not has: holes += 1
			if holes < 6: continue
			var void_mesh := MeshInstance3D.new()
			var plane := PlaneMesh.new()
			plane.size = Vector2(21.0, 21.0)
			void_mesh.mesh = plane
			void_mesh.material_override = black
			void_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			void_mesh.position = Vector3(0, -4.0, 0)
			add(r, void_mesh, "AbyssVoid")
			var edges := Node3D.new()
			add(r, edges, "AbyssEdges")
			var k := 0
			for key in solid:
				if not solid[key]: continue
				var c: Vector2i = key
				# A border cell: solid, with a hole next to it (4-neighbourhood), not at the room's rim.
				if absi(c.x) >= 19 or absi(c.y) >= 19: continue
				var dir := Vector2.ZERO
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					if solid.has(c + d) and not solid[c + d]: dir += Vector2(d)
				if dir == Vector2.ZERO or rng.randf() > 0.42: continue
				dir = dir.normalized()
				var p := Vector3(c.x * STEP, 0.0, c.y * STEP) + Vector3(dir.x, 0, dir.y) * 0.12
				var s := rng.randf_range(3.0, 6.5)
				inst(RUBBLE, edges, "Rock_%d" % k, xform(p + Vector3(0, -0.04, 0), rng.randf_range(0, 360), Vector3(s, s * rng.randf_range(0.6, 1.1), s)))
				if rng.randf() < 0.55:
					# A broken slab chunk hanging over the drop, tilted down (below the walkable top).
					var chunk := MeshInstance3D.new()
					var b := BoxMesh.new()
					b.size = Vector3(rng.randf_range(0.35, 0.8), rng.randf_range(0.2, 0.4), rng.randf_range(0.3, 0.6))
					chunk.mesh = b
					chunk.material_override = chunk_mat
					chunk.position = p + Vector3(dir.x, 0, dir.y) * 0.3 + Vector3(0, -0.32, 0)
					chunk.rotation = Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(0, TAU), rng.randf_range(-0.6, 0.6))
					add(edges, chunk, "Chunk_%d" % k)
				k += 1
			total += k
			print("  ", path.get_file(), " ", room.name, ": ", holes, " pit cells, ", k, " edge pieces")
		get_root().remove_child(root)
		save()
	quit()
