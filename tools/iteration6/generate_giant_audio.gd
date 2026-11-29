extends "res://tools/generate_sombra_audio_extra.gd"
## Iteration 6 (authoring): the open-world monster's steps. Writes, without touching other sounds:
##   assets/audio/giant_stomp.wav  — one footfall of a machine many metres tall: a sub-bass blow
##                                   that drops in pitch, an iron clank, crushed gravel, cave echo.
##   assets/audio/giant_servo.wav  — the hydraulics between steps: a hiss and a dragging motor.
##   Godot --headless --path . --script res://tools/iteration6/generate_giant_audio.gd

func _initialize() -> void:
	rng.seed = 20261129
	_save("giant_stomp", _giant_stomp(), 0.97)
	_save("giant_servo", _giant_servo(), 0.75)
	print("giant audio done")
	quit(0)

func _giant_stomp() -> PackedFloat32Array:
	var seconds := 2.4
	var out := _blank(seconds)
	var phase := 0.0
	var lp := 0.0
	var c := _lp_coef(95.0)
	for i in range(out.size()):
		var t := float(i) / SR
		# Sub-bass blow: 52 Hz falling to 24 Hz, long tail (felt more than heard).
		phase += TAU * lerpf(52.0, 24.0, minf(1.0, t / 0.6)) / SR
		lp += c * (_n() - lp)
		out[i] = sin(phase) * _env(t, 0.006, 0.42) * 1.2 + lp * 3.0 * _env(t, 0.003, 0.12)
	# The iron of the foot: low, inharmonic partials.
	_mix_into(out, _metal(1.6, [61.0, 97.0, 158.0, 233.0, 311.0, 467.0], 0.5), 0.005, 0.45)
	# Gravel crushed under it: a short bright noise burst.
	var grit := _blank(0.35)
	var hp := 0.0
	for i in range(grit.size()):
		var t := float(i) / SR
		var n := _n()
		hp = n - hp * 0.6
		grit[i] = hp * _env(t, 0.002, 0.05) * 0.5
	_mix_into(out, grit, 0.01, 0.6)
	# The underground answers: wide, late echoes.
	return _echoes(out, [0.16, 0.34, 0.61], [0.32, 0.18, 0.08])

func _giant_servo() -> PackedFloat32Array:
	var seconds := 1.1
	var out := _blank(seconds)
	var phase := 0.0
	for i in range(out.size()):
		var t := float(i) / SR
		var p := t / seconds
		phase += TAU * lerpf(150.0, 105.0, p) / SR
		var shape := sin(PI * pow(p, 0.6))
		out[i] = (sin(phase) + 0.4 * sin(phase * 2.03)) * shape * 0.35
	_mix_into(out, _hiss(0.8), 0.25, 0.5)
	return _echoes(out, [0.2], [0.2])
