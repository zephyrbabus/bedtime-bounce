extends Node
## Procedural synth audio: cozy chimes, boings and a looping music-box lullaby.

const RATE := 22050

var streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var music_player: AudioStreamPlayer
## Headless runs (CI / automated checks) have no audio output; skipping playback there
## avoids audio-server playbacks still being alive when the engine quits abruptly.
var _silent := DisplayServer.get_name() == "headless"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 10:
		var p := AudioStreamPlayer.new()
		p.volume_db = -6.0
		add_child(p)
		_players.append(p)
	# note: [freq_start, freq_end, start_time, length, volume, wave]
	streams["jump"] = _render([[420.0, 760.0, 0.0, 0.16, 0.5, "tri"]], 0.2)
	streams["double"] = _render([[620.0, 1100.0, 0.0, 0.14, 0.4, "tri"], [930.0, 1500.0, 0.05, 0.14, 0.25, "sine"]], 0.22)
	streams["land"] = _render([[180.0, 90.0, 0.0, 0.09, 0.45, "sine"]], 0.12)
	streams["dash"] = _render([[300.0, 900.0, 0.0, 0.18, 0.25, "noise"], [500.0, 1000.0, 0.0, 0.15, 0.2, "sine"]], 0.22)
	streams["bounce"] = _render([[160.0, 620.0, 0.0, 0.35, 0.6, "sine"], [320.0, 1240.0, 0.0, 0.3, 0.2, "tri"]], 0.4)
	streams["star"] = _render([[1318.5, 1318.5, 0.0, 0.25, 0.35, "bell"], [1760.0, 1760.0, 0.07, 0.35, 0.3, "bell"]], 0.45)
	streams["sheep"] = _render([
		[523.3, 523.3, 0.0, 0.6, 0.3, "bell"], [659.3, 659.3, 0.1, 0.6, 0.3, "bell"],
		[784.0, 784.0, 0.2, 0.6, 0.3, "bell"], [1046.5, 1046.5, 0.3, 0.8, 0.3, "bell"]], 1.1)
	streams["hurt"] = _render([[520.0, 180.0, 0.0, 0.3, 0.4, "square"], [530.0, 190.0, 0.0, 0.3, 0.2, "square"]], 0.35)
	streams["ring"] = _render([[1900.0, 1900.0, 0.0, 0.5, 0.15, "square_trem"]], 0.5)
	streams["stomp"] = _render([[300.0, 120.0, 0.0, 0.15, 0.5, "sine"], [900.0, 1400.0, 0.05, 0.2, 0.2, "tri"]], 0.3)
	streams["locked"] = _render([[330.0, 330.0, 0.0, 0.2, 0.3, "tri"], [262.0, 262.0, 0.18, 0.3, 0.3, "tri"]], 0.5)
	streams["portal"] = _render([
		[392.0, 392.0, 0.0, 1.0, 0.25, "bell"], [523.3, 523.3, 0.15, 1.0, 0.25, "bell"],
		[659.3, 659.3, 0.3, 1.0, 0.25, "bell"], [784.0, 784.0, 0.45, 1.2, 0.25, "bell"],
		[1046.5, 1046.5, 0.6, 1.5, 0.25, "bell"]], 2.2)
	streams["win"] = _render([
		[523.3, 523.3, 0.0, 0.5, 0.3, "bell"], [659.3, 659.3, 0.2, 0.5, 0.3, "bell"],
		[784.0, 784.0, 0.4, 0.5, 0.3, "bell"], [1046.5, 1046.5, 0.6, 1.4, 0.3, "bell"],
		[784.0, 784.0, 0.6, 1.4, 0.2, "bell"], [659.3, 659.3, 0.6, 1.4, 0.2, "bell"]], 2.4)
	streams["click"] = _render([[900.0, 700.0, 0.0, 0.05, 0.3, "tri"]], 0.08)
	streams["splash"] = _render([[900.0, 200.0, 0.0, 0.4, 0.4, "noise"], [420.0, 140.0, 0.0, 0.3, 0.25, "sine"]], 0.45)
	streams["respawn"] = _render([[1400.0, 300.0, 0.0, 0.35, 0.14, "noise"], [523.3, 1046.5, 0.05, 0.3, 0.25, "sine"],
		[1568.0, 1568.0, 0.22, 0.4, 0.2, "bell"]], 0.65)
	streams["checkpoint"] = _render([[784.0, 784.0, 0.0, 0.5, 0.28, "bell"], [987.8, 987.8, 0.08, 0.5, 0.28, "bell"],
		[1174.7, 1174.7, 0.16, 0.7, 0.28, "bell"]], 0.9)
	# --- UI: soft music-box ticks and chimes
	streams["hover"] = _render([[1568.0, 1568.0, 0.0, 0.12, 0.22, "bell"]], 0.16)
	streams["confirm"] = _render([[784.0, 784.0, 0.0, 0.3, 0.3, "bell"], [1174.7, 1174.7, 0.06, 0.4, 0.3, "bell"]], 0.5)
	streams["back"] = _render([[1046.5, 1046.5, 0.0, 0.25, 0.25, "bell"], [784.0, 784.0, 0.06, 0.3, 0.25, "bell"]], 0.4)
	streams["whoosh"] = _render([[200.0, 1400.0, 0.0, 0.5, 0.16, "noise"], [300.0, 900.0, 0.0, 0.45, 0.1, "sine"]], 0.55)
	streams["pop"] = _render([[500.0, 1300.0, 0.0, 0.09, 0.4, "sine"], [1318.5, 1318.5, 0.05, 0.25, 0.18, "bell"]], 0.32)
	streams["tick"] = _render([[2093.0, 2093.0, 0.0, 0.06, 0.2, "bell"]], 0.08)
	streams["toast"] = _render([[1046.5, 1046.5, 0.0, 0.3, 0.2, "bell"], [1318.5, 1318.5, 0.08, 0.3, 0.2, "bell"],
		[1568.0, 1568.0, 0.16, 0.4, 0.2, "bell"]], 0.6)
	streams["rank"] = _render([[1568.0, 1568.0, 0.0, 0.5, 0.3, "bell"], [2093.0, 2093.0, 0.04, 0.6, 0.22, "bell"]], 0.7)
	_start_music()


## Linear 0..1 volumes, driven by the Settings menu.
var sfx_volume := 1.0
var music_volume := 0.8


func set_volumes(sfx: float, music: float) -> void:
	sfx_volume = clampf(sfx, 0.0, 1.0)
	music_volume = clampf(music, 0.0, 1.0)
	if music_player:
		music_player.volume_db = -10.0 + linear_to_db(maxf(music_volume, 0.0001))


func play(sname: String, pitch_jitter: float = 0.0, volume_db: float = -6.0) -> void:
	if _silent or not streams.has(sname) or sfx_volume <= 0.001:
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = streams[sname]
	p.volume_db = volume_db + linear_to_db(sfx_volume)
	p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	p.play()


func _osc(wave: String, phase: float, t: float) -> float:
	match wave:
		"sine":
			return sin(TAU * phase)
		"tri":
			return 1.0 - 4.0 * absf(fposmod(phase, 1.0) - 0.5)
		"square":
			return 0.6 if fposmod(phase, 1.0) < 0.5 else -0.6
		"square_trem":
			var s := 0.6 if fposmod(phase, 1.0) < 0.5 else -0.6
			return s * (1.0 if fposmod(t * 24.0, 1.0) < 0.5 else 0.0)
		"noise":
			return randf_range(-1.0, 1.0) * 0.5 + sin(TAU * phase) * 0.5
		"bell":
			return sin(TAU * phase) + 0.35 * sin(TAU * phase * 2.0) * exp(-t * 6.0) + 0.15 * sin(TAU * phase * 3.01) * exp(-t * 9.0)
	return 0.0


func _render(notes: Array, total: float, loop := false) -> AudioStreamWAV:
	var n := int(total * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	for note in notes:
		var f0: float = note[0]
		var f1: float = note[1]
		var st := int(float(note[2]) * RATE)
		var ln := int(float(note[3]) * RATE)
		var vol: float = note[4]
		var wave: String = note[5]
		var phase := 0.0
		for i in ln:
			var idx := st + i
			if idx >= n:
				if loop:
					idx -= n
				else:
					break
			var t := float(i) / RATE
			var k := float(i) / ln
			var f := lerpf(f0, f1, k)
			phase += f / RATE
			var env := minf(t / 0.006, 1.0) * pow(1.0 - k, 2.0)
			if wave == "bell" or wave == "pad":
				env = minf(t / 0.004, 1.0) * exp(-t * 3.5) * (1.0 - k)
			if wave == "pad":
				env = sin(PI * k) * 0.8
				buf[idx] += vol * env * (sin(TAU * phase) + 0.3 * sin(TAU * phase * 2.0))
				continue
			buf[idx] += vol * env * _osc(wave, phase, t)
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		var s := clampi(int(tanh(buf[i]) * 30000.0), -32768, 32767)
		bytes.encode_s16(i * 2, s)
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = n
	return w


func _start_music() -> void:
	# Original gentle lullaby in F major, 3/4 time, music-box timbre.
	var beat := 0.62
	var melody := [
		[72, 2], [69, 1], [70, 2], [67, 1], [69, 2], [65, 1], [67, 3],
		[69, 2], [70, 1], [72, 2], [74, 1], [72, 2], [70, 1], [69, 3],
		[72, 2], [69, 1], [70, 2], [67, 1], [69, 2], [65, 1], [64, 3],
		[67, 2], [69, 1], [67, 2], [64, 1], [65, 6],
	]
	var chords := [[53, 57, 60], [48, 52, 55], [53, 57, 60], [48, 52, 55],
		[46, 50, 53], [53, 57, 60], [48, 52, 55], [53, 57, 60]]
	var notes: Array = []
	var t := 0.0
	for m in melody:
		var f := 440.0 * pow(2.0, (float(m[0]) - 69.0) / 12.0)
		notes.append([f, f, t, 2.2, 0.22, "bell"])
		t += float(m[1]) * beat
	var total := t
	var bar := 3.0 * beat
	for i in chords.size():
		for k in 3:
			var note: int = chords[i][k]
			var f := 440.0 * pow(2.0, (float(note) - 69.0) / 12.0)
			# arpeggiated soft accompaniment
			notes.append([f, f, i * bar * 1.0 + k * beat, 1.6, 0.1, "bell"])
		var root := 440.0 * pow(2.0, (float(chords[i][0]) - 12.0 - 69.0) / 12.0)
		notes.append([root, root, i * bar, bar * 1.05, 0.08, "pad"])
	music_player = AudioStreamPlayer.new()
	music_player.stream = _render(notes, total, true)
	music_player.volume_db = -10.0 + linear_to_db(maxf(music_volume, 0.0001))
	add_child(music_player)
	if not _silent:
		music_player.play()


func _exit_tree() -> void:
	# Stop and release all playbacks so nothing leaks when the game quits.
	for p in _players:
		p.stop()
		p.stream = null
	if music_player:
		music_player.stop()
		music_player.stream = null
	streams.clear()
