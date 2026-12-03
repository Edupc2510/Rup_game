extends "res://tools/iteration_final/final_base.gd"
## Final iteration — the shadow tutorial's hanging drawings (art/wall_details/) on the walls the
## lanterns light, in installations 1 and 2 and the boss: one SombraWallInk per lantern, high in its
## light square (above any jump), faint, revealed only while that light is on.
## Nodes "WallInk_<lantern>" under each room: move, scale, swap the drawing or delete them freely.
##   Godot --headless --path . --script res://tools/iteration_final/build_wall_inks.gd

const SCENES := ["res://scenes/sequences/s4_installation_1.tscn", "res://scenes/sequences/s5_installation_2.tscn", "res://scenes/sequences/s6_extraction_core.tscn"]
const INK := preload("res://scripts/library/sombra_wall_ink.gd")

func _initialize() -> void:
	var k := 0
	for path in SCENES:
		var root := open(path)
		for room in root.get_node("Rooms").get_children():
			if not room is SombraRoom: continue
			for c in room.get_children():
				if String(c.name).begins_with("WallInk_"):
					room.remove_child(c)
					c.free()
			for lamp in room.find_children("*", "", true, false):
				if not lamp is SombraLantern: continue
				var l := lamp as SombraLantern
				var local := (room as Node3D).global_transform.affine_inverse() * l.global_position
				var size := l.light_size
				var ink := MeshInstance3D.new()
				ink.set_script(INK)
				ink.set("drawing", load("res://art/wall_details/wall_detail_%d.png" % (k % 7)))
				ink.set("width", clampf(size * 1.1, 4.0, 12.0))
				ink.set("opacity", 0.45)
				var y := minf(size * 0.86, 8.4)
				match l.facing:
					"LEFT":
						ink.position = Vector3(-9.93, y, local.z)
						ink.rotation.y = PI * 0.5
					"RIGHT":
						ink.position = Vector3(9.93, y, local.z)
						ink.rotation.y = -PI * 0.5
					_:
						ink.position = Vector3(local.x, y, -9.93)
				add(room, ink, "WallInk_%s" % l.name)
				k += 1
		save()
	quit()
