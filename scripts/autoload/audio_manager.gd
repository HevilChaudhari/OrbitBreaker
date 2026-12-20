extends Node
## Placeholder audio. Every sound is synthesized into an AudioStreamWAV at startup, so there
## are no asset files to ship, and played through a small pool of AudioStreamPlayers.
##
## To use real audio later, replace an entry in _sounds with a loaded stream, e.g.
##   _sounds[&"laser"] = preload("res://audio/laser.wav")
## Nothing else needs to change. Callers only know sound names:
##   AudioManager.play(&"pop")           AudioManager.play_pickup()
##
## Sound names: laser, missile, frost, block, pop, emp, level_up, pickup, hurt, warning.

enum Wave { SINE, SQUARE, SAW, TRIANGLE }

const SAMPLE_RATE := 22050
## Sound effects play on their own bus (a child of Master), so the Settings screen can scale
## them separately and music, when it exists, can get a sibling bus.
const SFX_BUS := &"SFX"

@export var muted: bool = false
@export var master_volume_db: float = -4.0
@export_range(1, 32) var pool_size: int = 12

@export_group("Pickup pitch")
## Pickups closer together than this (seconds) keep the combo going.
@export var pickup_combo_window: float = 0.45
## Pitch rise per consecutive pickup, in semitones.
@export var pickup_semitones_per_step: float = 1.0
@export var pickup_max_steps: int = 12

## Minimum seconds between two plays of the same sound, so rapid fire can't stack into noise.
@export var min_intervals: Dictionary = {
	&"laser": 0.05,
	&"block": 0.05,
	&"pop": 0.04,
	&"pickup": 0.03,
	&"missile": 0.1,
	&"hurt": 0.1,
}

var _sounds: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _cursor: int = 0
var _last_played_msec: Dictionary = {}
var _pickup_combo: int = 0
var _last_pickup_msec: int = -100000


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_sfx_bus()
	for i: int in pool_size:
		var player := AudioStreamPlayer.new()
		player.bus = SFX_BUS
		add_child(player)
		_players.append(player)
	_build_sounds()
	SettingsManager.changed.connect(_apply_settings)
	_apply_settings()


## Pushes the player's volume settings onto the buses. 0 mutes the bus outright (-inf dB).
func _apply_settings() -> void:
	_set_bus_volume(&"Master", SettingsManager.master_volume)
	_set_bus_volume(SFX_BUS, SettingsManager.sfx_volume)


func _set_bus_volume(bus_name: StringName, linear: float) -> void:
	var index: int = AudioServer.get_bus_index(bus_name)
	if index < 0:
		return
	AudioServer.set_bus_mute(index, linear <= 0.001)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(linear, 0.001)))


func _ensure_sfx_bus() -> void:
	if AudioServer.get_bus_index(SFX_BUS) >= 0:
		return
	AudioServer.add_bus()
	var index: int = AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, SFX_BUS)
	AudioServer.set_bus_send(index, &"Master")


func has_sound(sound: StringName) -> bool:
	return _sounds.has(sound)


## Plays `sound` on a free player (or steals the next one in the pool). Returns false if skipped.
func play(sound: StringName, volume_db: float = 0.0, pitch: float = 1.0) -> bool:
	if muted or not _sounds.has(sound):
		return false
	var now: int = Time.get_ticks_msec()
	var gap: float = float(min_intervals.get(sound, 0.0))
	if gap > 0.0 and float(now - int(_last_played_msec.get(sound, -100000))) / 1000.0 < gap:
		return false
	_last_played_msec[sound] = now

	var player: AudioStreamPlayer = _free_player()
	player.stream = _sounds[sound]
	player.volume_db = master_volume_db + volume_db
	player.pitch_scale = pitch
	player.play()
	return true


## Energy shard pickup. Each pickup in quick succession plays a semitone higher.
func play_pickup() -> void:
	var now: int = Time.get_ticks_msec()
	if float(now - _last_pickup_msec) / 1000.0 <= pickup_combo_window:
		_pickup_combo = mini(_pickup_combo + 1, pickup_max_steps)
	else:
		_pickup_combo = 0
	_last_pickup_msec = now
	play(&"pickup", 0.0, pickup_pitch())


## Pitch scale the next pickup will use for the current combo.
func pickup_pitch() -> float:
	return pow(2.0, float(_pickup_combo) * pickup_semitones_per_step / 12.0)


func get_pickup_combo() -> int:
	return _pickup_combo


func _free_player() -> AudioStreamPlayer:
	for i: int in _players.size():
		var candidate: AudioStreamPlayer = _players[(_cursor + i) % _players.size()]
		if not candidate.playing:
			_cursor = (_cursor + i + 1) % _players.size()
			return candidate
	var stolen: AudioStreamPlayer = _players[_cursor]
	_cursor = (_cursor + 1) % _players.size()
	return stolen


# --- Synthesis -----------------------------------------------------------------------

func _build_sounds() -> void:
	_sounds[&"laser"] = _to_stream(_synth(0.12, 1600.0, 500.0, Wave.SQUARE, 0.05, 2.0, 0.22))
	_sounds[&"missile"] = _to_stream(_synth(0.3, 280.0, 900.0, Wave.SAW, 0.6, 1.3, 0.22))
	_sounds[&"frost"] = _to_stream(_synth(0.45, 1500.0, 700.0, Wave.SINE, 0.08, 1.5, 0.25))
	_sounds[&"block"] = _to_stream(_synth(0.16, 1500.0, 900.0, Wave.TRIANGLE, 0.55, 3.0, 0.35))
	_sounds[&"pop"] = _to_stream(_synth(0.22, 230.0, 50.0, Wave.SINE, 0.45, 2.0, 0.5))
	_sounds[&"emp"] = _to_stream(_synth(0.9, 60.0, 520.0, Wave.SAW, 0.3, 1.2, 0.45))
	_sounds[&"pickup"] = _to_stream(_synth(0.08, 900.0, 1300.0, Wave.SINE, 0.0, 2.0, 0.3))
	_sounds[&"hurt"] = _to_stream(_synth(0.28, 160.0, 55.0, Wave.SAW, 0.4, 1.5, 0.5))

	var level_up := PackedFloat32Array()
	for note: float in [523.25, 659.25, 783.99]:
		level_up.append_array(_synth(0.1, note, note, Wave.TRIANGLE, 0.0, 1.2, 0.3))
	level_up.append_array(_synth(0.3, 1046.5, 1046.5, Wave.TRIANGLE, 0.0, 1.8, 0.3))
	_sounds[&"level_up"] = _to_stream(level_up)

	var warning := PackedFloat32Array()
	warning.append_array(_synth(0.1, 700.0, 700.0, Wave.SQUARE, 0.0, 0.8, 0.2))
	warning.append_array(_silence(0.06))
	warning.append_array(_synth(0.1, 700.0, 700.0, Wave.SQUARE, 0.0, 0.8, 0.2))
	_sounds[&"warning"] = _to_stream(warning)


## One voice: frequency glides from `from_hz` to `to_hz`, mixed with white noise, under a
## decaying envelope (`decay` > 1 = snappier). Returns samples in -1..1.
func _synth(duration: float, from_hz: float, to_hz: float, wave: Wave, noise: float, decay: float, volume: float) -> PackedFloat32Array:
	var count: int = int(duration * SAMPLE_RATE)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase: float = 0.0
	for i: int in count:
		var progress: float = float(i) / float(count)
		phase += lerpf(from_hz, to_hz, progress) / float(SAMPLE_RATE)
		var tone: float = _waveform(wave, phase)
		var value: float = lerpf(tone, randf_range(-1.0, 1.0), noise)
		var envelope: float = pow(1.0 - progress, decay) * minf(1.0, float(i) / 40.0)
		samples[i] = value * envelope * volume
	return samples


func _waveform(wave: Wave, phase: float) -> float:
	var cycle: float = phase - floorf(phase)
	match wave:
		Wave.SQUARE:
			return 1.0 if cycle < 0.5 else -1.0
		Wave.SAW:
			return 2.0 * cycle - 1.0
		Wave.TRIANGLE:
			return 4.0 * absf(cycle - 0.5) - 1.0
		_:
			return sin(cycle * TAU)


func _silence(duration: float) -> PackedFloat32Array:
	var samples := PackedFloat32Array()
	samples.resize(int(duration * SAMPLE_RATE))
	return samples


func _to_stream(samples: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i: int in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.stereo = false
	stream.data = bytes
	return stream
