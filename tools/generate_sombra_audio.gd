extends SceneTree
## Offline generator for SOMBRA's original sound set. Run once from the project folder:
##   Godot --headless --path . --script res://tools/generate_sombra_audio.gd
## It writes 44.1 kHz mono WAV files to res://assets/audio/. Every sound is synthesised from
## filtered noise, envelopes and inharmonic metal partials, tuned for a quiet, abandoned world.
## Replace any file with a recorded sound of the same name to swap it.

const SR := 44100
const OUT := "res://assets/audio/"
var rng := RandomNumberGenerator.new()

func _initialize() -> void:
	rng.seed = 20261105
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_save("ambience_loop", _ambience(45.0), 0.5, true)
	for i in range(4): _save("footstep_%d" % i, _footstep(i), 0.85)
	_save("shadow_enter", _sweep(1.4, 260.0, 1900.0, true), 0.8)
	_save("shadow_exit", _sweep(0.9, 1700.0, 300.0, false), 0.7)
	_save("shadow_recall", _recall(), 0.8)
	_save("shadow_move_loop", _whisper_loop(2.0), 0.6, true)
	_save("shadow_jump", _sweep(0.35, 500.0, 1600.0, true), 0.6)
	_save("shadow_land", _soft_thump(0.3, 260.0, 58.0), 0.7)
	_save("crate_scrape_loop", _scrape_loop(1.6), 0.8, true)
	_save("lantern_on", _lantern_on(), 0.85)
	_save("lantern_off", _lantern_off(), 0.7)
	_save("lantern_rotate", _creak(0.75, 380.0, true), 0.75)
	_save("lever_pull", _lever(), 0.9)
	_save("gate_open", _gate(2.6, 1.0), 0.9)
	_save("door_open", _gate(2.9, 0.78), 0.9)
	_save("room_transition", _swell(2.6, 41.0, 0.0), 0.7)
	_save("title_start", _swell(2.4, 55.0, 880.0), 0.6)
	# Chapter three and the ending (appended last so the sounds above stay identical).
	_save("plate_press", _plate(true), 0.85)
	_save("plate_release", _plate(false), 0.6)
	_save("column_grind", _grind(2.1), 0.9)
	_save("star_hum_loop", _star_hum(6.0), 0.55, true)
	_save("star_collect", _star_collect(), 0.8)
	print("SOMBRA audio generated in ", OUT)
	quit(0)

# ---------- building blocks ----------
func _n() -> float: return rng.randf_range(-1.0, 1.0)
func _lp_coef(fc: float) -> float: return 1.0 - exp(-TAU * fc / SR)

class Biquad:
	var b0 := 0.0; var b1 := 0.0; var b2 := 0.0; var a1 := 0.0; var a2 := 0.0
	var x1 := 0.0; var x2 := 0.0; var y1 := 0.0; var y2 := 0.0
	func bandpass(fc: float, q: float, sr: float) -> void:
		var w := TAU * fc / sr
		var alpha := sin(w) / (2.0 * q)
		var a0 := 1.0 + alpha
		b0 = alpha / a0; b1 = 0.0; b2 = -alpha / a0
		a1 = -2.0 * cos(w) / a0; a2 = (1.0 - alpha) / a0
	func process(x: float) -> float:
		var y := b0 * x + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
		x2 = x1; x1 = x; y2 = y1; y1 = y
		return y

func _env(t: float, attack: float, decay: float) -> float:
	if t < attack: return t / attack
	return exp(-(t - attack) / decay)

func _blank(seconds: float) -> PackedFloat32Array:
	var a := PackedFloat32Array()
	a.resize(int(seconds * SR))
	return a

func _mix_into(dst: PackedFloat32Array, src: PackedFloat32Array, at_seconds: float, gain: float) -> void:
	var start := int(at_seconds * SR)
	for i in range(src.size()):
		if start + i < dst.size(): dst[start + i] += src[i] * gain

func _echoes(a: PackedFloat32Array, delays: Array, gains: Array) -> PackedFloat32Array:
	var out := a.duplicate()
	for k in range(delays.size()):
		var d := int(float(delays[k]) * SR)
		for i in range(d, out.size()): out[i] += a[i - d] * float(gains[k])
	return out

# ---------- sounds ----------
func _ambience(seconds: float) -> PackedFloat32Array:
	var a := _blank(seconds + 2.0)
	var brown := 0.0
	var lp := 0.0
	var air := Biquad.new()
	air.bandpass(900.0, 0.7, SR)
	var c := _lp_coef(170.0)
	for i in range(a.size()):
		var t := float(i) / SR
		brown = clampf(brown + _n() * 0.02, -1.0, 1.0) * 0.998
		lp += c * (brown - lp)
		var swell := 0.75 + 0.25 * sin(TAU * 0.045 * t) * sin(TAU * 0.013 * t + 1.3)
		var hum := (sin(TAU * 48.0 * t) + sin(TAU * 48.6 * t)) * 0.012
		var draft := air.process(_n()) * 0.05 * (0.5 + 0.5 * sin(TAU * 0.07 * t + 0.6))
		a[i] = lp * 0.9 * swell + hum + draft
	for at in [9.0, 24.5, 37.0]: _mix_into(a, _creak(1.4, rng.randf_range(150.0, 230.0), false), at, 0.22)
	for at in [5.0, 17.5, 30.2, 41.0]: _mix_into(a, _echoes(_drip(), [0.11, 0.23, 0.41], [0.45, 0.25, 0.12]), at, 0.16)
	# Seamless loop: crossfade the 2 s tail into the head.
	var n := int(seconds * SR)
	var fade := int(2.0 * SR)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in range(n):
		out[i] = a[i]
		if i < fade:
			var w := float(i) / fade
			out[i] = a[i] * w + a[n + i] * (1.0 - w)
	return out

func _drip() -> PackedFloat32Array:
	var a := _blank(0.12)
	var phase := 0.0
	for i in range(a.size()):
		var t := float(i) / SR
		phase += TAU * lerpf(1500.0, 850.0, t / 0.12) / SR
		a[i] = sin(phase) * exp(-t / 0.025)
	return a

func _footstep(variant: int) -> PackedFloat32Array:
	var a := _blank(0.24)
	var lp := 0.0
	var c := _lp_coef(900.0 + variant * 140.0)
	var thump_f := 80.0 + variant * 7.0
	for i in range(a.size()):
		var t := float(i) / SR
		lp += c * (_n() - lp)
		var cloth := lp * _env(t, 0.004, 0.045 + variant * 0.006)
		var thump := sin(TAU * thump_f * t) * _env(t, 0.002, 0.035) * 0.8
		var grit := _n() * 0.12 * _env(maxf(0.0, t - 0.01), 0.002, 0.012)
		a[i] = cloth + thump + grit
	return a

func _sweep(seconds: float, f0: float, f1: float, rising: bool) -> PackedFloat32Array:
	var a := _blank(seconds)
	var bp := Biquad.new()
	var sub_phase := 0.0
	for i in range(a.size()):
		var t := float(i) / SR
		var p := t / seconds
		bp.bandpass(lerpf(f0, f1, p * p if rising else sqrt(p)), 1.1, SR)
		var shape := sin(PI * pow(p, 0.7 if rising else 0.4))
		sub_phase += TAU * lerpf(110.0, 52.0, p) / SR
		a[i] = bp.process(_n()) * shape * 1.6 + sin(sub_phase) * shape * 0.25
	return a

func _recall() -> PackedFloat32Array:
	var a := _sweep(0.85, 2200.0, 220.0, false)
	_mix_into(a, _soft_thump(0.3, 200.0, 50.0), 0.7, 0.9)
	return a

func _whisper_loop(seconds: float) -> PackedFloat32Array:
	var n := int(seconds * SR)
	var raw := _blank(seconds + 0.5)
	var bp := Biquad.new()
	bp.bandpass(1300.0, 0.8, SR)
	for i in range(raw.size()):
		var t := float(i) / SR
		raw[i] = bp.process(_n()) * (0.7 + 0.3 * sin(TAU * 3.1 * t) * sin(TAU * 0.9 * t))
	var fade := int(0.5 * SR)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in range(n):
		out[i] = raw[i]
		if i < fade:
			var w := float(i) / fade
			out[i] = raw[i] * w + raw[n + i] * (1.0 - w)
	return out

func _soft_thump(seconds: float, cutoff: float, freq: float) -> PackedFloat32Array:
	var a := _blank(seconds)
	var lp := 0.0
	var c := _lp_coef(cutoff)
	for i in range(a.size()):
		var t := float(i) / SR
		lp += c * (_n() - lp)
		a[i] = lp * 2.2 * _env(t, 0.004, 0.06) + sin(TAU * freq * t) * _env(t, 0.003, 0.07) * 0.7
	return a

func _scrape_loop(seconds: float) -> PackedFloat32Array:
	var n := int(seconds * SR)
	var raw := _blank(seconds + 0.4)
	var bp := Biquad.new()
	var low := 0.0
	var c := _lp_coef(120.0)
	var grain := 0.0
	for i in range(raw.size()):
		var t := float(i) / SR
		if rng.randf() < 28.0 / SR: grain = rng.randf_range(0.5, 1.0)
		grain *= 0.9993
		bp.bandpass(380.0 + 220.0 * sin(TAU * 0.7 * t), 1.6, SR)
		low += c * (_n() - low)
		raw[i] = bp.process(_n()) * (0.35 + grain) * 1.4 + low * 0.9
	var fade := int(0.4 * SR)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in range(n):
		out[i] = raw[i]
		if i < fade:
			var w := float(i) / fade
			out[i] = raw[i] * w + raw[n + i] * (1.0 - w)
	return out

func _metal(seconds: float, partials: Array, decay: float) -> PackedFloat32Array:
	var a := _blank(seconds)
	for i in range(a.size()):
		var t := float(i) / SR
		var s := 0.0
		for k in range(partials.size()):
			s += sin(TAU * float(partials[k]) * t) * exp(-t / (decay / (1.0 + k * 0.6))) / (1.0 + k)
		a[i] = s * minf(1.0, t / 0.002)
	return a

func _creak(seconds: float, base: float, with_click: bool) -> PackedFloat32Array:
	var a := _blank(seconds)
	var phase := 0.0
	var bp := Biquad.new()
	bp.bandpass(base * 3.0, 2.5, SR)
	for i in range(a.size()):
		var t := float(i) / SR
		var p := t / seconds
		var jitter := 1.0 + 0.06 * sin(TAU * 23.0 * t) + 0.04 * _n()
		phase += TAU * base * (0.85 + 0.3 * p) * jitter / SR
		var saw := fmod(phase / TAU, 1.0) * 2.0 - 1.0
		a[i] = bp.process(saw) * sin(PI * p) * 2.0
	if with_click: _mix_into(a, _metal(0.2, [1900.0, 3100.0, 4700.0], 0.03), seconds - 0.2, 0.5)
	return a

func _lantern_on() -> PackedFloat32Array:
	var a := _blank(1.2)
	var bp := Biquad.new()
	bp.bandpass(3200.0, 1.2, SR)
	for i in range(int(0.09 * SR)):
		a[i] += bp.process(_n()) * 1.4 * sin(PI * float(i) / (0.09 * SR))
	var lp := 0.0
	var c := _lp_coef(320.0)
	for i in range(int(0.08 * SR), a.size()):
		var t := float(i) / SR - 0.08
		lp += c * (_n() - lp)
		a[i] += lp * 3.0 * _env(t, 0.12, 0.35)
		if rng.randf() < 9.0 / SR: _mix_into(a, _metal(0.02, [2600.0], 0.004), float(i) / SR, 0.08)
	return a

func _lantern_off() -> PackedFloat32Array:
	var a := _soft_thump(0.55, 500.0, 70.0)
	_mix_into(a, _metal(0.15, [2400.0, 3700.0], 0.025), 0.05, 0.25)
	return a

func _lever() -> PackedFloat32Array:
	var a := _blank(1.4)
	for k in range(5): _mix_into(a, _metal(0.06, [1800.0 + k * 40.0, 2900.0, 4100.0], 0.012), 0.03 + k * 0.045, 0.45)
	_mix_into(a, _metal(1.1, [182.0, 413.0, 689.0, 1127.0, 1712.0], 0.28), 0.27, 0.9)
	_mix_into(a, _soft_thump(0.4, 180.0, 46.0), 0.27, 1.1)
	return a

func _gate(seconds: float, pitch: float) -> PackedFloat32Array:
	var a := _blank(seconds)
	var low := 0.0
	var c := _lp_coef(200.0 * pitch)
	var bp := Biquad.new()
	bp.bandpass(2100.0 * pitch, 3.0, SR)
	for i in range(a.size()):
		var t := float(i) / SR
		var body := sin(PI * minf(1.0, t / (seconds * 0.85)))
		low += c * (_n() - low)
		var rattle := 0.0
		if rng.randf() < 40.0 / SR: rattle = rng.randf_range(0.6, 1.0)
		a[i] = low * 2.6 * body + bp.process(rattle) * 1.2 * body
	_mix_into(a, _metal(1.0, [130.0 * pitch, 297.0 * pitch, 488.0 * pitch, 811.0 * pitch], 0.35), seconds * 0.82, 0.8)
	return a

func _swell(seconds: float, low_freq: float, shimmer: float) -> PackedFloat32Array:
	var a := _blank(seconds)
	var lp := 0.0
	var c := _lp_coef(140.0)
	for i in range(a.size()):
		var t := float(i) / SR
		var p := t / seconds
		var shape := sin(PI * pow(p, 0.6))
		lp += c * (_n() - lp)
		var s := sin(TAU * low_freq * t) * 0.6 + lp * 2.0
		if shimmer > 0.0:
			s += (sin(TAU * shimmer * t) + sin(TAU * (shimmer * 1.007) * t)) * 0.05 * (0.5 + 0.5 * sin(TAU * 5.0 * t))
		a[i] = s * shape
	return a

## Iron floor plate: a dull stone-and-iron clunk, with a click of the catch.
func _plate(down: bool) -> PackedFloat32Array:
	var a := _soft_thump(0.6, 340.0 if down else 520.0, 52.0 if down else 74.0)
	_mix_into(a, _metal(0.45, [211.0, 487.0, 902.0], 0.09), 0.01, 0.35 if down else 0.2)
	_mix_into(a, _metal(0.05, [2300.0, 3400.0], 0.008), 0.05 if down else 0.0, 0.25)
	return a

## Stone column sliding in its iron sleeve: low rumble, gritty scrape, chain ticks, a final knock.
func _grind(seconds: float) -> PackedFloat32Array:
	var a := _blank(seconds + 0.6)
	var low := 0.0
	var c := _lp_coef(90.0)
	var bp := Biquad.new()
	var grit := 0.0
	for i in range(int(seconds * SR)):
		var t := float(i) / SR
		var body := sin(PI * minf(1.0, t / seconds)) * (0.8 + 0.2 * sin(TAU * 3.1 * t))
		low += c * (_n() - low)
		if rng.randf() < 60.0 / SR: grit = rng.randf_range(0.4, 1.0)
		grit *= 0.9990
		bp.bandpass(620.0 + 180.0 * sin(TAU * 0.9 * t), 1.4, SR)
		a[i] = low * 3.4 * body + bp.process(_n()) * (0.25 + grit) * 0.9 * body
		if rng.randf() < 7.0 / SR: _mix_into(a, _metal(0.04, [1700.0, 2600.0], 0.01), t, 0.12)
	_mix_into(a, _soft_thump(0.5, 220.0, 44.0), seconds - 0.05, 1.2)
	return a

## The fragment's hum: a soft, slowly beating chord with air around it. Seamless loop.
func _star_hum(seconds: float) -> PackedFloat32Array:
	var n := int(seconds * SR)
	var out := _blank(seconds)
	var air := Biquad.new()
	air.bandpass(2400.0, 0.9, SR)
	# Partials whose beats repeat exactly over the loop length, so the loop has no seam.
	var notes := [220.0, 329.63, 440.0, 554.37, 659.25]
	for i in range(n):
		var t := float(i) / SR
		var s := 0.0
		for k in range(notes.size()):
			var f: float = round(float(notes[k]) * seconds) / seconds
			var detune: float = (k + 1.0) / seconds
			s += (sin(TAU * f * t) + sin(TAU * (f + detune) * t)) * (0.5 / (1.0 + k * 0.7))
		var swell := 0.75 + 0.25 * sin(TAU * t / seconds)
		out[i] = s * swell * 0.5 + air.process(_n()) * 0.05
	return out

## Picking up the fragment: a rising shimmer that blooms into a bell-like chord.
func _star_collect() -> PackedFloat32Array:
	var a := _swell(3.6, 55.0, 1320.0)
	for i in range(a.size()): a[i] *= 0.6
	var chord := [523.25, 659.25, 783.99, 1046.5, 1318.5]
	for k in range(chord.size()):
		_mix_into(a, _metal(2.6, [float(chord[k]), float(chord[k]) * 2.76, float(chord[k]) * 5.4], 0.9), 1.3 + k * 0.07, 0.32)
	return _echoes(a, [0.21, 0.43], [0.32, 0.16])

# ---------- output ----------
func _save(name: String, samples: PackedFloat32Array, peak: float, loop: bool = false) -> void:
	var max_abs := 0.0001
	for s in samples: max_abs = maxf(max_abs, absf(s))
	var gain := peak / max_abs
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in range(samples.size()):
		bytes.encode_s16(i * 2, int(clampf(samples[i] * gain, -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SR
	stream.stereo = false
	stream.data = bytes
	if loop:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = samples.size()
	stream.save_to_wav(ProjectSettings.globalize_path(OUT + name + ".wav"))
