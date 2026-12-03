extends SceneTree
## Final iteration: the water drop of the 2D tutorial's awakening (assets/audio/water_drip.wav).
## A short "plink": a sine that falls in pitch with a fast decay, a soft second partial and a
## faint splash of noise. Synthesised here (no third-party sound).
##   Godot --headless --path . --script res://tools/iteration_final/generate_drip.gd
func _initialize() -> void:
	var rate := 44100
	var n := int(rate * 0.55)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	var phase2 := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in range(n):
		var t := float(i) / rate
		var f := 1500.0 * exp(-t * 9.0) + 650.0
		phase += TAU * f / rate
		phase2 += TAU * f * 2.7 / rate
		var env := exp(-t * 11.0) * minf(1.0, t * 900.0)
		var splash := rng.randf_range(-1.0, 1.0) * exp(-t * 40.0) * 0.18
		var echo := sin(phase * 0.5) * exp(-maxf(0.0, t - 0.12) * 14.0) * 0.12 * float(t > 0.12)
		var v := (sin(phase) * 0.7 + sin(phase2) * 0.15) * env + splash + echo
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 26000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = rate
	s.stereo = false
	s.data = data
	s.save_to_wav("res://assets/audio/water_drip.wav")
	print("saved water_drip.wav")
	quit()
