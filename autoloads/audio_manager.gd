extends Node

const SAMPLE_RATE: int = 22050
const SETTINGS_PATH: String = "user://audio_settings.json"
const SFX_POOL_SIZE: int = 12

signal volume_changed(bus_name: String, linear_value: float)

var _sfx_cache: Dictionary = {}
var _music_cache: Dictionary = {}
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_index: int = 0
var _music_player_a: AudioStreamPlayer
var _music_player_b: AudioStreamPlayer
var _active_music_player: AudioStreamPlayer
var _current_track: String = ""
var _music_tween: Tween

var music_volume: float = 0.75
var sfx_volume: float = 0.85

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_audio_buses()
	_load_settings()
	_setup_players()
	_generate_sfx_library()
	_generate_music_library()
	apply_volumes()

func _exit_tree() -> void:
	if _music_tween and _music_tween.is_valid():
		_music_tween.kill()
	_music_tween = null
	for p: AudioStreamPlayer in [_music_player_a, _music_player_b]:
		if is_instance_valid(p):
			p.stop()
			p.stream = null
	for p: AudioStreamPlayer in _sfx_players:
		if is_instance_valid(p):
			p.stop()
			p.stream = null
	_sfx_players.clear()
	_music_cache.clear()
	_sfx_cache.clear()

func _ensure_audio_buses() -> void:
	if AudioServer.get_bus_index("Music") == -1:
		var idx: int = AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, "Music")
		AudioServer.set_bus_send(idx, "Master")

	if AudioServer.get_bus_index("SFX") == -1:
		var idx: int = AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, "SFX")
		AudioServer.set_bus_send(idx, "Master")

func _setup_players() -> void:
	_music_player_a = AudioStreamPlayer.new()
	_music_player_a.name = "MusicPlayerA"
	_music_player_a.bus = "Music"
	_music_player_a.volume_db = -80.0
	add_child(_music_player_a)

	_music_player_b = AudioStreamPlayer.new()
	_music_player_b.name = "MusicPlayerB"
	_music_player_b.bus = "Music"
	_music_player_b.volume_db = -80.0
	add_child(_music_player_b)

	_active_music_player = _music_player_a

	for i: int in range(SFX_POOL_SIZE):
		var player := AudioStreamPlayer.new()
		player.name = "SFXPlayer_%d" % i
		player.bus = "SFX"
		add_child(player)
		_sfx_players.append(player)

func set_music_volume(linear_val: float) -> void:
	music_volume = clampf(linear_val, 0.0, 1.0)
	apply_volumes()
	_save_settings()
	volume_changed.emit("Music", music_volume)

func set_sfx_volume(linear_val: float) -> void:
	sfx_volume = clampf(linear_val, 0.0, 1.0)
	apply_volumes()
	_save_settings()
	volume_changed.emit("SFX", sfx_volume)

func get_music_volume() -> float:
	return music_volume

func get_sfx_volume() -> float:
	return sfx_volume

func apply_volumes() -> void:
	var music_idx: int = AudioServer.get_bus_index("Music")
	if music_idx != -1:
		AudioServer.set_bus_mute(music_idx, music_volume <= 0.001)
		AudioServer.set_bus_volume_db(music_idx, linear_to_db(maxf(music_volume, 0.001)))

	var sfx_idx: int = AudioServer.get_bus_index("SFX")
	if sfx_idx != -1:
		AudioServer.set_bus_mute(sfx_idx, sfx_volume <= 0.001)
		AudioServer.set_bus_volume_db(sfx_idx, linear_to_db(maxf(sfx_volume, 0.001)))

func _save_settings() -> void:
	var file: FileAccess = FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify({
			"music_volume": music_volume,
			"sfx_volume": sfx_volume
		}))
		file.close()

func _load_settings() -> void:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return
	var file: FileAccess = FileAccess.open(SETTINGS_PATH, FileAccess.READ)
	if not file:
		return
	var json := JSON.new()
	if json.parse(file.get_as_text()) == OK and typeof(json.data) == TYPE_DICTIONARY:
		var data: Dictionary = json.data
		music_volume = clampf(float(data.get("music_volume", 0.75)), 0.0, 1.0)
		sfx_volume = clampf(float(data.get("sfx_volume", 0.85)), 0.0, 1.0)
	file.close()

func play_sfx(sfx_name: String, pitch_jitter: float = 0.06, volume_offset_db: float = 0.0) -> void:
	if _sfx_players.is_empty():
		return
	var stream: AudioStream = _sfx_cache.get(sfx_name, null) as AudioStream
	if stream == null:
		return

	var player: AudioStreamPlayer = _sfx_players[_sfx_index]
	_sfx_index = (_sfx_index + 1) % _sfx_players.size()
	player.stream = stream
	player.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	player.volume_db = volume_offset_db
	player.play()

func play_music(track_name: String, fade_time: float = 0.8) -> void:
	if track_name == _current_track and _active_music_player and _active_music_player.playing:
		return

	var stream: AudioStream = _music_cache.get(track_name, null) as AudioStream
	if stream == null:
		return

	_current_track = track_name
	var old_player: AudioStreamPlayer = _active_music_player
	var new_player: AudioStreamPlayer = _music_player_b if _active_music_player == _music_player_a else _music_player_a
	_active_music_player = new_player

	new_player.stream = stream
	new_player.volume_db = -40.0
	new_player.play()

	if _music_tween and _music_tween.is_valid():
		_music_tween.kill()

	_music_tween = create_tween().set_parallel(true).set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_music_tween.tween_property(new_player, "volume_db", -6.0, fade_time)
	if old_player and old_player.playing:
		_music_tween.tween_property(old_player, "volume_db", -45.0, fade_time)
		_music_tween.chain().tween_callback(old_player.stop)

func stop_music(fade_time: float = 0.5) -> void:
	_current_track = ""
	if _music_tween and _music_tween.is_valid():
		_music_tween.kill()
	_music_tween = create_tween().set_parallel(true).set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	if _music_player_a and _music_player_a.playing:
		_music_tween.tween_property(_music_player_a, "volume_db", -45.0, fade_time)
	if _music_player_b and _music_player_b.playing:
		_music_tween.tween_property(_music_player_b, "volume_db", -45.0, fade_time)
	_music_tween.chain().tween_callback(func() -> void:
		if _music_player_a:
			_music_player_a.stop()
		if _music_player_b:
			_music_player_b.stop()
	)

func _generate_sfx_library() -> void:
	_sfx_cache["footstep"] = _synth_noise_hit(0.07, 130.0, 60.0, 0.25)
	_sfx_cache["melee_swing"] = _synth_sweep(0.14, 480.0, 140.0, 0.35, true)
	_sfx_cache["melee_hit"] = _synth_noise_hit(0.15, 220.0, 75.0, 0.65)
	_sfx_cache["player_hurt"] = _synth_sweep(0.22, 260.0, 85.0, 0.6, true)
	_sfx_cache["zombie_aggro"] = _synth_growl(0.45, 115.0, 85.0, 0.5)
	_sfx_cache["zombie_attack"] = _synth_growl(0.22, 175.0, 95.0, 0.55)
	_sfx_cache["zombie_death"] = _synth_sweep(0.42, 160.0, 48.0, 0.6, true)
	_sfx_cache["boss_roar"] = _synth_growl(0.85, 92.0, 52.0, 0.8)
	_sfx_cache["minion_spawn"] = _synth_arpeggio([220.0, 311.0, 440.0, 622.0], 0.08, 0.4)
	_sfx_cache["door_open"] = _synth_sweep(0.24, 190.0, 290.0, 0.4, false)
	_sfx_cache["coin_buy"] = _synth_arpeggio([880.0, 1174.66, 1567.98], 0.065, 0.45)
	_sfx_cache["heal"] = _synth_arpeggio([523.25, 659.25, 783.99, 1046.5], 0.08, 0.45)
	_sfx_cache["slam"] = _synth_noise_hit(0.4, 110.0, 36.0, 0.85)
	_sfx_cache["dash"] = _synth_sweep(0.16, 620.0, 220.0, 0.35, true)
	_sfx_cache["stamina_empty"] = _synth_sweep(0.14, 155.0, 95.0, 0.4, false)
	# Звуки огнестрела, разрушения, заражения и интерактивов
	_sfx_cache["gun_pistol"] = _synth_noise_hit(0.16, 520.0, 95.0, 0.78)
	_sfx_cache["gun_shotgun"] = _synth_noise_hit(0.32, 340.0, 48.0, 0.92)
	_sfx_cache["gun_empty"] = _synth_sweep(0.06, 980.0, 620.0, 0.3, false)
	_sfx_cache["gun_reload"] = _synth_arpeggio([320.0, 480.0, 640.0], 0.055, 0.35)
	_sfx_cache["shell_clink"] = _synth_sweep(0.05, 2400.0, 1750.0, 0.16, false)
	_sfx_cache["crate_break"] = _synth_noise_hit(0.24, 240.0, 58.0, 0.7)
	_sfx_cache["glass_break"] = _synth_arpeggio([1850.0, 2400.0, 1420.0, 2900.0], 0.032, 0.36)
	_sfx_cache["spit_shoot"] = _synth_sweep(0.18, 410.0, 140.0, 0.42, true)
	_sfx_cache["antidote_use"] = _synth_arpeggio([440.0, 587.33, 880.0, 1174.66], 0.065, 0.45)
	_sfx_cache["infection_warn"] = _synth_growl(0.34, 155.0, 82.0, 0.45)
	_sfx_cache["dismember"] = _synth_noise_hit(0.22, 320.0, 65.0, 0.72)
	_sfx_cache["radio_signal"] = _synth_arpeggio([740.0, 980.0, 740.0, 1120.0], 0.09, 0.36)
	_sfx_cache["generator_start"] = _synth_sweep(0.75, 55.0, 165.0, 0.55, true)
	_sfx_cache["flashlight_click"] = _synth_sweep(0.04, 1400.0, 900.0, 0.25, false)
	_sfx_cache["flare_throw"] = _synth_noise_hit(0.45, 2200.0, 780.0, 0.48)

	if ResourceLoader.exists("res://assets/audio/zombie_start_scream.mp3"):
		var scream: AudioStream = load("res://assets/audio/zombie_start_scream.mp3") as AudioStream
		if scream:
			_sfx_cache["scream"] = scream

func _generate_music_library() -> void:
	# Спокойный/тревожный эмбиент (общежитие, медпункт)
	_music_cache["calm"] = _synth_music_loop(
		[146.83, 174.61, 220.0, 207.65, 146.83, 174.61, 196.0, 164.81],
		0.55,
		0.22,
		false
	)
	# Напряжённый трек (коридор, столовая)
	_music_cache["tense"] = _synth_music_loop(
		[110.0, 110.0, 130.81, 110.0, 146.83, 138.59, 110.0, 98.0],
		0.32,
		0.28,
		true
	)
	# Динамичный трек (битва с боссом)
	_music_cache["boss"] = _synth_music_loop(
		[82.41, 164.81, 98.0, 196.0, 110.0, 220.0, 92.5, 185.0],
		0.18,
		0.34,
		true
	)
	# Победа
	_music_cache["victory"] = _synth_music_loop(
		[261.63, 329.63, 392.0, 523.25, 392.0, 329.63, 293.66, 392.0],
		0.35,
		0.24,
		false
	)
	# Мрачный низкий эмбиент подвала и электрощитовой
	_music_cache["basement"] = _synth_music_loop(
		[73.42, 77.78, 65.41, 73.42, 69.30, 61.74, 73.42, 58.27],
		0.65,
		0.25,
		true
	)
	# Тревожный ночной уличный эмбиент
	_music_cache["street"] = _synth_music_loop(
		[98.0, 116.54, 130.81, 110.0, 98.0, 87.31, 103.83, 92.50],
		0.48,
		0.24,
		false
	)

func _build_wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var byte_data := PackedByteArray()
	byte_data.resize(samples.size() * 2)
	for i: int in range(samples.size()):
		var clamped: float = clampf(samples[i], -1.0, 1.0)
		byte_data.encode_s16(i * 2, int(clamped * 32767.0))

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = byte_data
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav

func _synth_sweep(duration: float, start_freq: float, end_freq: float, amplitude: float, add_noise: bool) -> AudioStreamWAV:
	var count: int = maxi(1, int(duration * SAMPLE_RATE))
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(count)
		var env: float = sin(t * PI) * (1.0 - t * 0.45)
		var freq: float = lerpf(start_freq, end_freq, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var tone: float = sin(phase) * 0.75 + sin(phase * 2.0) * 0.25
		if add_noise:
			tone = tone * 0.65 + randf_range(-0.35, 0.35)
		samples[i] = tone * env * amplitude
	return _build_wav(samples)

func _synth_noise_hit(duration: float, start_freq: float, end_freq: float, amplitude: float) -> AudioStreamWAV:
	var count: int = maxi(1, int(duration * SAMPLE_RATE))
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(count)
		var env: float = pow(1.0 - t, 1.8)
		var freq: float = lerpf(start_freq, end_freq, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var punch: float = sin(phase)
		var grit: float = randf_range(-1.0, 1.0) * (1.0 - t * 0.7)
		samples[i] = (punch * 0.6 + grit * 0.4) * env * amplitude
	return _build_wav(samples)

func _synth_growl(duration: float, base_freq: float, end_freq: float, amplitude: float) -> AudioStreamWAV:
	var count: int = maxi(1, int(duration * SAMPLE_RATE))
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase1: float = 0.0
	var phase2: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(count)
		var env: float = minf(t * 8.0, 1.0) * pow(1.0 - t, 0.7)
		var vibrato: float = sin(t * 28.0) * 8.0
		var freq: float = lerpf(base_freq, end_freq, t) + vibrato
		phase1 += TAU * freq / float(SAMPLE_RATE)
		phase2 += TAU * (freq * 1.49) / float(SAMPLE_RATE)
		var wave: float = tanh((sin(phase1) + 0.55 * sin(phase2) + 0.25 * randf_range(-1.0, 1.0)) * 1.8)
		samples[i] = wave * env * amplitude
	return _build_wav(samples)

func _synth_arpeggio(freqs: Array, step_duration: float, amplitude: float) -> AudioStreamWAV:
	var step_samples: int = maxi(1, int(step_duration * SAMPLE_RATE))
	var total: int = step_samples * freqs.size()
	var samples := PackedFloat32Array()
	samples.resize(total)
	var idx: int = 0
	for freq_val: Variant in freqs:
		var freq: float = float(freq_val)
		var phase: float = 0.0
		for j: int in range(step_samples):
			var t: float = float(j) / float(step_samples)
			var env: float = minf(t * 14.0, 1.0) * pow(1.0 - t, 0.85)
			phase += TAU * freq / float(SAMPLE_RATE)
			samples[idx] = (sin(phase) * 0.8 + sin(phase * 2.0) * 0.2) * env * amplitude
			idx += 1
	return _build_wav(samples)

func _synth_music_loop(notes: Array, step_duration: float, amplitude: float, pulse_bass: bool) -> AudioStreamWAV:
	var step_samples: int = maxi(1, int(step_duration * SAMPLE_RATE))
	var total: int = step_samples * notes.size()
	var samples := PackedFloat32Array()
	samples.resize(total)
	var phase_lead: float = 0.0
	var phase_pad: float = 0.0
	var idx: int = 0
	for n_idx: int in range(notes.size()):
		var freq: float = float(notes[n_idx])
		for j: int in range(step_samples):
			var t: float = float(j) / float(step_samples)
			var env: float = (0.35 + 0.65 * sin(t * PI)) if not pulse_bass else (0.25 + 0.75 * pow(1.0 - t, 0.6))
			phase_lead += TAU * freq / float(SAMPLE_RATE)
			phase_pad += TAU * (freq * 2.0) / float(SAMPLE_RATE)
			var bass: float = sin(phase_lead)
			if pulse_bass:
				bass = tanh(bass * 1.6)
			var pad: float = sin(phase_pad) * 0.35
			samples[idx] = (bass * 0.7 + pad) * env * amplitude
			idx += 1
	return _build_wav(samples, true)
