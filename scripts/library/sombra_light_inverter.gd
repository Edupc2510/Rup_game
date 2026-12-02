class_name SombraLightInverter
extends Node
## Lanterns that take turns: while `source` is lit, every lantern in `targets` is dark, and while
## `source` is dark they are lit. Light the source (E next to it) and the others go out; put it
## out and they light again. Place it anywhere in the room; it only watches `source`.

@export var source: NodePath
@export var targets: Array[NodePath] = []

var _last := -1

func _process(_delta: float) -> void:
	var lamp := get_node_or_null(source) as SombraLantern
	if lamp == null: return
	var state := 1 if lamp.lit else 0
	if state == _last: return
	_last = state
	for path in targets:
		var other := get_node_or_null(path) as SombraLantern
		if other and other.lit == lamp.lit: other.lit = not lamp.lit
