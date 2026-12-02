@tool
class_name SombraPowerLine
extends Node
## A lantern and smoke vents on the same power line (Installation 2, «La corriente»): the vents
## take the lantern's blink rhythm. WHILE_LIT: they blow while the lantern is lit and rest while it
## is dark (the shadow works in the light, the body crosses in the dark). WHILE_DARK: the reverse.
## The vents keep their own warning (amber) before they blow. Change the lantern's blink times in
## the Inspector: the vents follow them when the scene starts. Place it anywhere in the room.

@export var lamp: NodePath
@export var vents: Array[NodePath] = []
@export_enum("WHILE_LIT", "WHILE_DARK") var mode := "WHILE_LIT"

func _ready() -> void:
	if Engine.is_editor_hint(): return
	sync()

## Copies the lantern's cycle into every vent (both clocks start and restart together).
func sync() -> void:
	var source := get_node_or_null(lamp) as SombraLantern
	if source == null or source.blink_on_time <= 0.0 or source.blink_off_time <= 0.0: return
	for path in vents:
		var vent := get_node_or_null(path) as SombraHazard
		if vent == null: continue
		if mode == "WHILE_LIT":
			vent.active_time = source.blink_on_time
			vent.inactive_time = source.blink_off_time
			vent.cycle_offset = source.blink_offset
		else:
			vent.active_time = source.blink_off_time
			vent.inactive_time = source.blink_on_time
			vent.cycle_offset = source.blink_offset - source.blink_on_time + (source.blink_on_time + source.blink_off_time)
