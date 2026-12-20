extends Node
## Phone vibration. Gameplay code asks for a named feel (`HapticsManager.play(&"heavy")`) and
## never touches Input.vibrate_handheld itself, so the settings (on/off, strength) and the
## anti-buzz throttle apply everywhere.
##
## On platforms with no vibration motor (desktop, the editor) the engine call does nothing; the
## `pulsed` signal still fires, which is how the tests and a debug overlay can see it.
##
## Presets are [duration_ms, amplitude 0..1] before the player's strength setting is applied.
## Tweak the feel here only.

## Fired for every vibration that is requested and allowed.
signal pulsed(preset: StringName, duration_ms: int, amplitude: float)

const PRESETS := {
	&"tick": [14, 0.30],      # shield block, UI confirmation
	&"light": [26, 0.40],
	&"medium": [48, 0.60],    # boss warning, revive
	&"heavy": [95, 0.95],     # EMP, mine blast
	&"success": [70, 0.65],   # level up, boss down, sector cleared
	&"failure": [190, 1.00],  # station lost
}

## Two buzzes closer together than this are merged, unless the new one is clearly stronger.
@export var min_interval_msec: int = 45
@export var stronger_by: float = 1.25

var _last_msec: int = -100000
var _last_amplitude: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


## Vibrates with a preset's feel. Returns false if skipped (off, throttled, unknown preset).
func play(preset: StringName) -> bool:
	if not PRESETS.has(preset):
		return false
	var feel: Array = PRESETS[preset]
	return _vibrate(preset, int(feel[0]), float(feel[1]))


## A hit whose strength depends on how bad it was: `intensity` 0 = a graze (light), 1 = brutal (heavy).
func play_scaled(intensity: float) -> bool:
	var t: float = clampf(intensity, 0.0, 1.0)
	var light: Array = PRESETS[&"light"]
	var heavy: Array = PRESETS[&"heavy"]
	return _vibrate(&"scaled", int(lerpf(float(light[0]), float(heavy[0]), t)), lerpf(float(light[1]), float(heavy[1]), t))


func _vibrate(preset: StringName, duration_ms: int, base_amplitude: float) -> bool:
	if not SettingsManager.haptics_enabled:
		return false
	var amplitude: float = clampf(base_amplitude * SettingsManager.haptics_strength, 0.05, 1.0)
	var now: int = Time.get_ticks_msec()
	if now - _last_msec < min_interval_msec and amplitude < _last_amplitude * stronger_by:
		return false
	_last_msec = now
	_last_amplitude = amplitude
	Input.vibrate_handheld(duration_ms, amplitude)
	pulsed.emit(preset, duration_ms, amplitude)
	return true
