extends Node

const SAMPLE_RATE := 22050
const POOL_SIZE := 12

var _sounds: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_player: int = 0
var muted: bool = false


func _ready() -> void:
	for i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_players.append(p)
	_generate_all_sounds()


func play(sfx_name: String, volume_db: float = 0.0, pitch_variance: float = 0.05) -> void:
	if muted:
		return
	if not _sounds.has(sfx_name):
		return
	var p := _players[_next_player]
	_next_player = (_next_player + 1) % POOL_SIZE
	p.stream = _sounds[sfx_name]
	p.volume_db = volume_db
	p.pitch_scale = 1.0 + randf_range(-pitch_variance, pitch_variance) if pitch_variance > 0.0 else 1.0
	p.play()


func _generate_all_sounds() -> void:
	_sounds["ui_click"] = _make_tone_sweep(0.06, 680.0, 980.0, 0.35, "square")
	_sounds["ui_back"] = _make_tone_sweep(0.07, 520.0, 320.0, 0.3, "triangle")
	_sounds["dash"] = _make_whoosh(0.16, 950.0, 260.0, 0.45, 0.45)
	_sounds["attack_light"] = _make_whoosh(0.11, 620.0, 190.0, 0.4, 0.55)
	_sounds["attack_heavy"] = _make_whoosh(0.18, 420.0, 110.0, 0.55, 0.5)
	_sounds["hit_light"] = _make_impact(0.11, 210.0, 65.0, 0.65)
	_sounds["hit_heavy"] = _make_impact(0.22, 150.0, 38.0, 0.85)
	_sounds["blue_cast"] = _make_tone_sweep(0.35, 180.0, 420.0, 0.45, "sine")
	_sounds["blue_tick"] = _make_tone_sweep(0.12, 340.0, 160.0, 0.32, "sine")
	_sounds["red_charge"] = _make_tone_sweep(0.45, 220.0, 660.0, 0.42, "saw")
	_sounds["red_launch"] = _make_whoosh(0.24, 1200.0, 240.0, 0.6, 0.4)
	_sounds["red_explode"] = _make_explosion(0.42, 0.85)
	_sounds["purple_charge"] = _make_harmonic_charge(0.55, 0.45)
	_sounds["purple_merge"] = _make_impact(0.28, 320.0, 55.0, 0.8)
	_sounds["purple_launch"] = _make_explosion(0.58, 0.9)
	_sounds["round_start"] = _make_chime([440.0, 554.37, 659.25], 0.36, 0.45)
	_sounds["ko"] = _make_explosion(0.48, 0.8)
	_sounds["victory"] = _make_chime([523.25, 659.25, 783.99, 1046.5], 0.55, 0.45)
	_sounds["defeat"] = _make_chime([392.0, 349.23, 311.13, 261.63], 0.55, 0.42)


func _build_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in range(samples.size()):
		var s := clampf(samples[i], -1.0, 1.0)
		var v := int(round(s * 32767.0))
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	wav.data = data
	return wav


func _make_tone_sweep(duration: float, f_start: float, f_end: float, amp: float, wave: String) -> AudioStreamWAV:
	var count := int(duration * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var freq := lerpf(f_start, f_end, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env := sin(minf(t * 10.0, 1.0) * PI * 0.5) * (1.0 - t)
		var val := 0.0
		match wave:
			"square":
				val = 1.0 if sin(phase) >= 0.0 else -1.0
			"triangle":
				val = (2.0 / PI) * asin(sin(phase))
			"saw":
				val = 2.0 * (fposmod(phase / TAU, 1.0)) - 1.0
			_:
				val = sin(phase)
		samples[i] = val * env * amp
	return _build_wav(samples)


func _make_whoosh(duration: float, f_start: float, f_end: float, amp: float, noise_mix: float) -> AudioStreamWAV:
	var count := int(duration * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase := 0.0
	var lp := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var freq := lerpf(f_start, f_end, t * t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env := sin(minf(t * 6.0, 1.0) * PI * 0.5) * pow(1.0 - t, 1.4)
		var raw_noise := randf_range(-1.0, 1.0)
		lp = lerpf(lp, raw_noise, 0.25)
		var tone := sin(phase)
		samples[i] = (tone * (1.0 - noise_mix) + lp * noise_mix) * env * amp
	return _build_wav(samples)


func _make_impact(duration: float, f_start: float, f_end: float, amp: float) -> AudioStreamWAV:
	var count := int(duration * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var freq := lerpf(f_start, f_end, sqrt(t))
		phase += TAU * freq / float(SAMPLE_RATE)
		var env := pow(1.0 - t, 2.2)
		var snap := randf_range(-1.0, 1.0) * maxf(0.0, 1.0 - t * 6.0)
		samples[i] = (sin(phase) * 0.72 + snap * 0.55) * env * amp
	return _build_wav(samples)


func _make_explosion(duration: float, amp: float) -> AudioStreamWAV:
	var count := int(duration * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase := 0.0
	var lp := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var freq := lerpf(115.0, 28.0, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env := pow(1.0 - t, 1.6)
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.14)
		samples[i] = (sin(phase) * 0.55 + lp * 0.75) * env * amp
	return _build_wav(samples)


func _make_harmonic_charge(duration: float, amp: float) -> AudioStreamWAV:
	var count := int(duration * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var p1 := 0.0
	var p2 := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var f1 := lerpf(190.0, 440.0, t)
		var f2 := lerpf(285.0, 660.0, t)
		p1 += TAU * f1 / float(SAMPLE_RATE)
		p2 += TAU * f2 / float(SAMPLE_RATE)
		var env := sin(t * PI)
		samples[i] = (sin(p1) * 0.55 + sin(p2) * 0.45) * env * amp
	return _build_wav(samples)


func _make_chime(freqs: Array, duration: float, amp: float) -> AudioStreamWAV:
	var count := int(duration * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var step := count / maxi(1, freqs.size())
	var phase := 0.0
	for i in range(count):
		var idx := mini(i / maxi(1, step), freqs.size() - 1)
		var local_t := float(i - idx * step) / float(maxi(1, step))
		var freq: float = float(freqs[idx])
		phase += TAU * freq / float(SAMPLE_RATE)
		var env := sin(minf(local_t * 8.0, 1.0) * PI * 0.5) * (1.0 - local_t * 0.65)
		samples[i] = (sin(phase) * 0.7 + sin(phase * 2.0) * 0.3) * env * amp
	return _build_wav(samples)
