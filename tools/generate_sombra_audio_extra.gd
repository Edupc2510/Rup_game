extends "res://tools/generate_sombra_audio.gd"
## Extra sounds for the full game (monster, stealth, hub, finale). Reuses the synthesis blocks of
## generate_sombra_audio.gd without regenerating (or altering) the original set or the music.
##   Godot --headless --path . --script res://tools/generate_sombra_audio_extra.gd
## Replace any file in assets/audio/ with a recording of the same name to swap it.

func _initialize() -> void:
	rng.seed = 20261123
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_save("monster_step", _monster_step(), 0.95)
	_save("monster_growl", _monster_growl(), 0.9)
	_save("monster_alert", _monster_alert(), 0.9)
	_save("chase_loop", _chase_loop(4.0), 0.8, true)
	_save("death_sting", _death_sting(), 0.9)
	_save("hide_in", _creak(0.55, 290.0, true), 0.7)
	_save("hide_out", _creak(0.45, 340.0, true), 0.65)
	_save("steam_hiss", _hiss(1.4), 0.6)
	_save("wind_loop", _wind_loop(10.0), 0.5, true)
	_save("metal_creak", _creak(2.4, 110.0, false), 0.7)
	_save("fall_whoosh", _sweep(2.6, 1700.0, 110.0, false), 0.85)
	_save("star_combine", _star_collect(), 0.85)
	_save("portal_open", _swell(4.5, 48.0, 1250.0), 0.85)
	_save("machine_loop", _machine_loop(6.0), 0.55, true)
	print("SOMBRA extra audio generated in ", OUT)
	quit(0)

func _monster_step() -> PackedFloat32Array:
	var out := _soft_thump(1.0, 140.0, 31.0)
	_mix_into(out, _metal(0.9, [83.0, 141.0, 233.0, 377.0], 0.22), 0.02, 0.35)
	return _echoes(out, [0.11, 0.23], [0.25, 0.12])

func _monster_growl() -> PackedFloat32Array:
	var out := _creak(2.6, 64.0, false)
	_mix_into(out, _grind(2.4), 0.1, 0.55)
	return _echoes(out, [0.19, 0.41], [0.3, 0.15])

func _monster_alert() -> PackedFloat32Array:
	var out := _sweep(1.1, 700.0, 2300.0, true)
	_mix_into(out, _metal(1.3, [523.0, 811.0, 1277.0, 1931.0], 0.4), 0.05, 0.6)
	return _echoes(out, [0.15], [0.3])

func _chase_loop(seconds: float) -> PackedFloat32Array:
	var out := _blank(seconds)
	var beat := 0.0
	while beat < seconds - 0.4:
		_mix_into(out, _soft_thump(0.45, 180.0, 46.0), beat, 0.9)
		_mix_into(out, _soft_thump(0.35, 150.0, 40.0), beat + 0.22, 0.55)
		beat += 0.5
	var lp := 0.0
	var c := _lp_coef(320.0)
	for i in range(out.size()):
		var t := float(i) / SR
		lp += (_n() - lp) * c
		out[i] += lp * 0.35 * (0.6 + 0.4 * sin(TAU * t / seconds * 4.0))
	return out

func _death_sting() -> PackedFloat32Array:
	var out := _swell(2.2, 36.0, 0.0)
	_mix_into(out, _metal(1.8, [97.0, 151.0, 263.0, 431.0], 0.6), 0.0, 0.7)
	return out

func _hiss(seconds: float) -> PackedFloat32Array:
	var out := _blank(seconds)
	var hp := 0.0
	for i in range(out.size()):
		var t := float(i) / SR
		var x := _n()
		hp += (x - hp) * _lp_coef(1800.0)
		out[i] = (x - hp) * _env(t, 0.05, seconds * 0.45)
	return out

func _wind_loop(seconds: float) -> PackedFloat32Array:
	var out := _blank(seconds)
	var lp := 0.0
	for i in range(out.size()):
		var t := float(i) / SR
		var gust := 0.55 + 0.45 * sin(TAU * t / seconds * 2.0) * sin(TAU * t / seconds * 3.0 + 1.3)
		lp += (_n() - lp) * _lp_coef(220.0 + 260.0 * gust)
		out[i] = lp * gust
	return out

func _machine_loop(seconds: float) -> PackedFloat32Array:
	var out := _blank(seconds)
	var lp := 0.0
	for i in range(out.size()):
		var t := float(i) / SR
		lp += (_n() - lp) * _lp_coef(140.0)
		var hum := sin(TAU * 49.0 * t) * 0.25 + sin(TAU * 98.0 * t) * 0.1
		var pulse := 0.7 + 0.3 * sin(TAU * t * 1.5)
		out[i] = (lp * 0.8 + hum) * pulse
	var clank := 0.4
	while clank < seconds - 0.6:
		_mix_into(out, _metal(0.5, [211.0, 347.0, 559.0], 0.12), clank, 0.18)
		clank += 1.5
	return out
