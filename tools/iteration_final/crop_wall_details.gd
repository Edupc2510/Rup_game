extends SceneTree
## Final iteration: the upper part of the shadow tutorial's "Detalles" drawings (hanging cables,
## chains, broken beams) as wall decorations for the 3D levels: art/wall_details/wall_detail_N.png
## (top 38 %, half resolution). Used by SombraWallInk.
##   Godot --headless --path . --script res://tools/iteration_final/crop_wall_details.gd
func _initialize() -> void:
	for i in range(7):
		var src := Image.load_from_file(ProjectSettings.globalize_path("res://art/tutorial/details_%d.png" % i))
		var top := src.get_region(Rect2i(0, 0, src.get_width(), int(src.get_height() * 0.38)))
		top.resize(top.get_width() / 2, top.get_height() / 2, Image.INTERPOLATE_LANCZOS)
		top.save_png(ProjectSettings.globalize_path("res://art/wall_details/wall_detail_%d.png" % i))
	print("cropped")
	quit()
