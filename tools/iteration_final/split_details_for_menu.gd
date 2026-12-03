extends SceneTree
## Main menu v2: each "Detalles" drawing of the shadow tutorial split in two — the ceiling (hanging
## structures, cables, chains: top 42 %) and the ground (rubble, gears: bottom 50 %) — saved as
## separate layers in art/menu/ (ceiling_N.png, ground_N.png). The menu recolours them by shader.
##   Godot --headless --path . --script res://tools/iteration_final/split_details_for_menu.gd
func _initialize() -> void:
	for i in range(7):
		var src := Image.load_from_file(ProjectSettings.globalize_path("res://art/tutorial/details_%d.png" % i))
		var w := src.get_width()
		var h := src.get_height()
		if i == 0: print("corner alpha ", src.get_pixel(w / 2, h / 2).a, " size ", w, "x", h)
		var top := src.get_region(Rect2i(0, 0, w, int(h * 0.42)))
		var bottom := src.get_region(Rect2i(0, int(h * 0.5), w, h - int(h * 0.5)))
		top.save_png(ProjectSettings.globalize_path("res://art/menu/ceiling_%d.png" % i))
		bottom.save_png(ProjectSettings.globalize_path("res://art/menu/ground_%d.png" % i))
	print("split")
	quit()
