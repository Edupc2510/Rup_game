extends "res://tools/iteration_final/final_base.gd"
## Final iteration — harder, but readable, timing in Installation 2, room 1 («La lámpara que
## respira»): a row of floor spikes in front of the exit door on an INVERTED power line (they rise
## while the lamp is dark). The vents blow while it is lit. So: cross the vents in the dark, wait in
## the safe pocket between vents and spikes, cross the spikes when the lamp lights up again.
##   Godot --headless --path . --script res://tools/iteration_final/build_inst2_spikes.gd

const I2 := "res://scenes/sequences/s5_installation_2.tscn"
const SPIKES := "res://scenes/library/Hazards/floor_spikes.tscn"

func _initialize() -> void:
	var root := open(I2)
	var puzzle := root.get_node("Rooms/01_LaLamparaQueRespira/Puzzle") as Node3D
	var paths: Array[NodePath] = []
	for i in range(2):
		var name := "Pinchos_Salida_%d" % i
		clear(puzzle, name)
		var s := inst(SPIKES, puzzle, name, xform(Vector3(8.6, 0, -7.4 + i * 2.0), 90.0))
		s.set("warning_time", 0.8)
		paths.append(NodePath("../" + name))
	clear(puzzle, "CorrienteSalida")
	var line := Node.new()
	line.set_script(load("res://scripts/library/sombra_power_line.gd"))
	add(puzzle, line, "CorrienteSalida")
	line.set("lamp", NodePath("../Linterna"))
	line.set("vents", paths)
	line.set("mode", "WHILE_DARK")
	save()
	quit()
