class_name SfxSynth
extends Node

const SAMPLE_RATE: int = 22050

var muted: bool = false
var _clips: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_player: int = 0


func _ready() -> void:
	for i in 8:
		var p := AudioStreamPlayer.new()
		p.volume_db = -8.0
		add_child(p)
		_players.append(p)

	_clips["hit"] = _make_tone(240.0, 140.0, 0.08, 0.35, "sine")
	_clips["parry"] = _make_tone(520.0, 880.0, 0.14, 0.45, "tri")
	_clips["crit"] = _make_tone(720.0, 1240.0, 0.13, 0.42, "square")
	_clips["shatter"] = _make_noise_burst(0.14, 0.42)
	_clips["explosion"] = _make_tone(140.0, 42.0, 0.24, 0.55, "noise")
	_clips["loot"] = _make_arpeggio(PackedFloat32Array([587.0, 880.0]), 0.09, 0.36)
	_clips["equip"] = _make_tone(420.0, 620.0, 0.07, 0.34, "tri")
	_clips["dash"] = _make_noise_burst(0.10, 0.25)
	_clips["hurt"] = _make_tone(180.0, 85.0, 0.18, 0.48, "square")
	_clips["victory"] = _make_arpeggio(PackedFloat32Array([523.0, 659.0, 784.0]), 0.11, 0.40)


func play(sfx_name: String, pitch_jitter: float = 0.07) -> void:
	if muted or not _clips.has(sfx_name) or _players.is_empty():
		return
	var player: AudioStreamPlayer = _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	player.stream = _clips[sfx_name] as AudioStreamWAV
	player.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
	player.play()


func _make_tone(f0: float, f1: float, dur: float, amp: float, mode: String) -> AudioStreamWAV:
	var count: int = int(dur * float(SAMPLE_RATE))
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase: float = 0.0
	for i in count:
		var t: float = float(i) / float(maxi(1, count))
		var freq: float = lerpf(f0, f1, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env: float = (1.0 - t) * (1.0 - t)
		var s: float = 0.0
		if mode == "sine":
			s = sin(phase)
		elif mode == "tri":
			s = 2.0 * absf(2.0 * (phase / TAU - floor(phase / TAU + 0.5))) - 1.0
		elif mode == "square":
			s = 0.55 if sin(phase) >= 0.0 else -0.55
		else:
			s = sin(phase) * 0.6 + randf_range(-0.5, 0.5)
		var sample_i: int = clampi(int(s * env * amp * 32767.0), -32767, 32767)
		data.encode_s16(i * 2, sample_i)
	return _wrap_wav(data)


func _make_noise_burst(dur: float, amp: float) -> AudioStreamWAV:
	var count: int = int(dur * float(SAMPLE_RATE))
	var data := PackedByteArray()
	data.resize(count * 2)
	var last: float = 0.0
	for i in count:
		var t: float = float(i) / float(maxi(1, count))
		var env: float = (1.0 - t)
		last = lerpf(last, randf_range(-1.0, 1.0), 0.45)
		var sample_i: int = clampi(int(last * env * amp * 32767.0), -32767, 32767)
		data.encode_s16(i * 2, sample_i)
	return _wrap_wav(data)


func _make_arpeggio(freqs: PackedFloat32Array, note_dur: float, amp: float) -> AudioStreamWAV:
	var note_samples: int = int(note_dur * float(SAMPLE_RATE))
	var total: int = note_samples * freqs.size()
	var data := PackedByteArray()
	data.resize(total * 2)
	for n_idx in freqs.size():
		var freq: float = freqs[n_idx]
		var phase: float = 0.0
		for i in note_samples:
			var t: float = float(i) / float(maxi(1, note_samples))
			phase += TAU * freq / float(SAMPLE_RATE)
			var env: float = (1.0 - t * 0.85)
			var s: float = sin(phase)
			var sample_i: int = clampi(int(s * env * amp * 32767.0), -32767, 32767)
			data.encode_s16((n_idx * note_samples + i) * 2, sample_i)
	return _wrap_wav(data)


func _wrap_wav(pcm_data: PackedByteArray) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = pcm_data
	return wav
