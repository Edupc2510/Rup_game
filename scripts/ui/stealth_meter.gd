extends Control
## Detection meter: a small eye at the top of the screen that only appears while a monster is
## alerted (noise or sight). It fills with the monster's threat and turns red when it hunts.
## No permanent HUD: hidden at 0. Restyle it in scenes/ui/stealth_meter.tscn.

var _threat := 0.0
var _shown := 0.0

func _process(delta: float) -> void:
	var target := 0.0
	var chasing := false
	# Monsters (sight and noise) and red detection lights (exposure) feed the same eye.
	for group in ["sombra_monster", "sombra_threat"]:
		for threat in get_tree().get_nodes_in_group(group):
			if threat.has_method("get_threat") and threat.active:
				target = maxf(target, threat.get_threat())
				chasing = chasing or threat.is_chasing()
	_threat = lerpf(_threat, target, minf(1.0, delta * 6.0))
	_shown = lerpf(_shown, 1.0 if _threat > 0.02 else 0.0, minf(1.0, delta * 3.0))
	modulate.a = _shown
	set_meta("chasing", chasing)
	queue_redraw()

func _draw() -> void:
	if _shown < 0.01: return
	var center := Vector2(size.x * 0.5, 46.0)
	var w := 70.0
	var h := 26.0
	var chasing: bool = get_meta("chasing", false)
	var ink := Color(0.92, 0.86, 0.74, 0.85)
	var fill := Color(1.0, 0.2, 0.1, 0.9) if chasing else Color(1.0, 0.62, 0.25, 0.85).lerp(Color(1.0, 0.25, 0.12, 0.9), _threat)
	# Almond eye outline drawn as two arcs; the iris grows with the threat.
	var upper := PackedVector2Array()
	var lower := PackedVector2Array()
	for i in range(25):
		var t := float(i) / 24.0
		var x := lerpf(-w, w, t)
		var y := sin(t * PI) * h
		upper.append(center + Vector2(x, -y))
		lower.append(center + Vector2(x, y))
	draw_polyline(upper, ink, 2.5, true)
	draw_polyline(lower, ink, 2.5, true)
	draw_circle(center, 5.0 + 15.0 * _threat, fill)
	draw_circle(center, 3.0 + 4.0 * _threat, Color(0.02, 0.02, 0.03, 0.95))
