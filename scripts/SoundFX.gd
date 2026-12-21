extends Node

# Procedural 16-bit WAV audio synthesizer — zero external assets, instant WebGL2 compatibility!

const MIX_RATE: int = 22050
const POOL_SIZE: int = 14

var muted: bool = false
var master_volume: float = 0.72
var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_player: int = 0

func _ready() -> void:
	for i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_build_sounds()

func set_volume(vol: float) -> void:
	master_volume = clampf(vol, 0.0, 1.0)

func toggle_mute() -> bool:
	muted = not muted
	return muted

func play(sound_name: String, pitch: float = 1.0, gain_db: float = 0.0) -> void:
	if muted or master_volume <= 0.01:
		return
	if not _streams.has(sound_name):
		return
	var p: AudioStreamPlayer = _players[_next_player]
	_next_player = (_next_player + 1) % POOL_SIZE
	p.stream = _streams[sound_name]
	p.pitch_scale = clampf(pitch, 0.4, 2.5)
	p.volume_db = linear_to_db(master_volume) + gain_db
	p.play()

func _build_sounds() -> void:
	_streams["grab"] = _make_sweep(0.08, 170.0, 310.0, 0.35, "sine", 0.08)
	_streams["toss"] = _make_sweep(0.14, 340.0, 130.0, 0.25, "noise_mix", 0.35)
	_streams["smelt"] = _make_sweep(0.24, 150.0, 62.0, 0.42, "noise_mix", 0.55)
	_streams["coin"] = _make_notes([987.77, 1318.51], 0.055, 0.28, "sine")
	_streams["vacuum_tick"] = _make_sweep(0.06, 220.0, 460.0, 0.16, "noise_mix", 0.45)
	_streams["usb_found"] = _make_notes([659.25, 880.0, 1318.51], 0.075, 0.32, "triangle")
	_streams["plug_in"] = _make_notes([440.0, 660.0], 0.05, 0.28, "square")
	_streams["scan_dud"] = _make_notes([330.0, 293.66, 233.08], 0.11, 0.24, "triangle")
	_streams["scan_wallet"] = _make_notes([523.25, 659.25, 783.99, 1046.5], 0.075, 0.32, "sine")
	_streams["scan_virus"] = _make_notes([190.0, 140.0, 190.0, 120.0], 0.08, 0.30, "square")
	_streams["scan_clue"] = _make_notes([440.0, 554.37, 659.25, 880.0], 0.10, 0.32, "triangle")
	_streams["mixtape"] = _make_notes([330.0, 330.0, 440.0, 392.0, 330.0, 293.66, 330.0, 493.88, 440.0], 0.11, 0.24, "square")
	_streams["radar_ping"] = _make_sweep(0.07, 1150.0, 1080.0, 0.20, "sine", 0.0)
	_streams["magnet_pulse"] = _make_sweep(0.32, 95.0, 480.0, 0.34, "triangle", 0.15)
	_streams["buy"] = _make_notes([587.33, 880.0, 1174.66], 0.065, 0.30, "triangle")
	_streams["reject"] = _make_notes([260.0, 180.0, 420.0], 0.08, 0.36, "square")
	_streams["victory"] = _make_notes([523.25, 659.25, 783.99, 1046.5, 1318.51, 1567.98], 0.12, 0.38, "triangle")

func _make_sweep(duration: float, f0: float, f1: float, amp: float, mode: String, noise_amt: float) -> AudioStreamWAV:
	var count: int = int(duration * float(MIX_RATE))
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(maxi(1, count - 1))
		var freq: float = lerpf(f0, f1, t)
		phase += TAU * freq / float(MIX_RATE)
		var env: float = sin(minf(1.0, t * 8.0) * PI * 0.5) * pow(1.0 - t, 1.4)
		var s: float = 0.0
		match mode:
			"triangle":
				s = asin(sin(phase)) * (2.0 / PI)
			"square":
				s = 1.0 if sin(phase) >= 0.0 else -1.0
			_:
				s = sin(phase)
		if noise_amt > 0.0:
			s = lerpf(s, randf_range(-1.0, 1.0), noise_amt)
		var sample_i: int = clampi(int(s * env * amp * 32767.0), -32768, 32767)
		data[i * 2] = sample_i & 0xFF
		data[i * 2 + 1] = (sample_i >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.data = data
	return wav

func _make_notes(freqs: Array, note_len: float, amp: float, wave: String) -> AudioStreamWAV:
	var per_note: int = int(note_len * float(MIX_RATE))
	var total: int = per_note * freqs.size()
	var data := PackedByteArray()
	data.resize(total * 2)
	var idx: int = 0
	for f_raw in freqs:
		var freq: float = float(f_raw)
		var phase: float = 0.0
		for i in range(per_note):
			var t: float = float(i) / float(maxi(1, per_note - 1))
			phase += TAU * freq / float(MIX_RATE)
			var env: float = minf(1.0, t * 14.0) * pow(1.0 - t, 0.9)
			var s: float = 0.0
			match wave:
				"square":
					s = 0.65 if sin(phase) >= 0.0 else -0.65
				"triangle":
					s = asin(sin(phase)) * (2.0 / PI)
				_:
					s = sin(phase)
			var sample_i: int = clampi(int(s * env * amp * 32767.0), -32768, 32767)
			data[idx * 2] = sample_i & 0xFF
			data[idx * 2 + 1] = (sample_i >> 8) & 0xFF
			idx += 1
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.data = data
	return wav
