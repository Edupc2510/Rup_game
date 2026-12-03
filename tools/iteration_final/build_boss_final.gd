extends "res://tools/iteration_final/final_base.gd"
## Final iteration — the final chase moves to the room before the portal (s6_extraction_core.tscn):
##  - Rooms/04_TheCore/ChaseGas: rows of gas vents (smoke_vent), off until the core
##    overloads: then they blow without pause and turn the room into a zigzag run (out of the cage, down the right
##    side, left behind the cage, round the end of the gas, right along the dais to the exit);
##  - FinalChase: the giant follows the same zigzag (route markers), no burst-in in the portal room
##    (teleport_room = 0), the chase ends when the body reaches room 5: the exit door closes behind it
##    (seal_door) and the giant stays behind; the pulsing red lights move into the core room;
##  - no screen vignette (removed from final_chase.gd).
##   Godot --headless --path . --script res://tools/iteration_final/build_boss_final.gd

const BOSS := "res://scenes/sequences/s6_extraction_core.tscn"
const GAS_VENT := "res://scenes/library/Hazards/smoke_vent.tscn"
## Chase route in the core room's local coordinates (the room is at z = -72).
const ROUTE := [Vector3(-8, 0, 8.5), Vector3(-1, 0, 4.6), Vector3(3.4, 0, 2.6), Vector3(3.4, 0, -3.6),
	Vector3(-1.3, 0, -3.6), Vector3(-1.3, 0, -5.8), Vector3(4.6, 0, -5.8), Vector3(5.5, 0, -8.8)]

func _initialize() -> void:
	var root := open(BOSS)
	var core := root.get_node("Rooms/04_TheCore") as Node3D
	var chase := root.get_node("FinalChase") as Node3D
	# Gas vents (silent until the chase).
	var spikes := group(core, "ChaseGas")
	var paths: Array[NodePath] = []
	var i := 0
	for x in [1.0, 3.0, 5.0, 7.0, 9.0]:
		# Flattened to the old spike rows' footprint (2 × 0.6 m): the zigzag corridors stay as wide.
		var s := inst(GAS_VENT, spikes, "Row_%d" % i, xform(Vector3(x, 0, -4.8), 0.0, Vector3(1, 1, 0.3)))
		s.set("enabled", false)
		s.set("active_time", 0.0)
		s.set("inactive_time", 0.0)
		paths.append(chase.get_path_to(s))
		i += 1
	chase.set("rising_hazards", paths)
	# Route: rebuild the markers inside the core room.
	for c in chase.get_children():
		if String(c.name).begins_with("Route_") or c.name == "BurstIn":
			chase.remove_child(c)
			c.free()
	var route: Array[NodePath] = []
	for k in range(ROUTE.size()):
		var m := Marker3D.new()
		m.position = core.position + ROUTE[k]
		add(chase, m, "Route_%d" % k)
		route.append(NodePath("Route_%d" % k))
	chase.set("route", route)
	chase.set("teleport_room", 0)
	chase.set("teleport_to", NodePath(""))
	chase.set("restart_points", [NodePath("Restart_Core")] as Array[NodePath])
	chase.set("safe_room", 5)
	chase.set("seal_door", chase.get_path_to(core.get_node("ExitDoor")))
	# The pulsing red lights belong to the chase room now.
	var portal_room := root.get_node("Rooms/05_ElPortal")
	var lights: Array[NodePath] = []
	for pair in [["ChaseRed_L", Vector3(-7.5, 4.0, -6.5)], ["ChaseRed_R", Vector3(8.0, 4.0, 1.5)]]:
		var l := portal_room.get_node_or_null(pair[0]) as Node3D
		if l == null: l = core.get_node_or_null(pair[0]) as Node3D
		if l == null: continue
		if l.get_parent() != core:
			l.get_parent().remove_child(l)
			core.add_child(l)
			l.owner = root
		l.position = pair[1]
		lights.append(chase.get_path_to(l))
	chase.set("red_lights", lights)
	save()
	quit()
