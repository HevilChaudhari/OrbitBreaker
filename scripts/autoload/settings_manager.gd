extends Node
## Player preferences: volume and haptics. Kept in its own file (user://settings.json), apart
## from the game save, so wiping progress never resets someone's volume and a settings change
## never has to rewrite the save.
##
## Anything that reacts to settings (AudioManager, HapticsManager, the settings screen) listens
## to `changed` and reads the properties; nothing else writes them. Setters clamp, emit
## `changed` and do NOT write the file: call commit() when the player has finished adjusting
## (slider released, toggle pressed, screen closed). The file is also written when the app is
## backgrounded or closed.

signal changed

const PATH := "user://settings.json"
const VERSION := 1

const DEFAULT_MASTER_VOLUME := 0.8
const DEFAULT_SFX_VOLUME := 1.0
const DEFAULT_HAPTICS_STRENGTH := 0.7
## Below this the strength is pointless; the slider bottoms out here instead of at zero
## (turning vibration off is the toggle's job).
const MIN_HAPTICS_STRENGTH := 0.2

## Linear 0..1. Master scales everything, effects scales only the sound effects.
var master_volume: float = DEFAULT_MASTER_VOLUME
var sfx_volume: float = DEFAULT_SFX_VOLUME
var haptics_enabled: bool = true
## MIN_HAPTICS_STRENGTH..1: scales how hard every vibration is.
var haptics_strength: float = DEFAULT_HAPTICS_STRENGTH

var _dirty: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_settings()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		commit()


func set_master_volume(value: float) -> void:
	_set_float(&"master_volume", clampf(value, 0.0, 1.0))


func set_sfx_volume(value: float) -> void:
	_set_float(&"sfx_volume", clampf(value, 0.0, 1.0))


func set_haptics_enabled(value: bool) -> void:
	if haptics_enabled == value:
		return
	haptics_enabled = value
	_mark_changed()


func set_haptics_strength(value: float) -> void:
	_set_float(&"haptics_strength", clampf(value, MIN_HAPTICS_STRENGTH, 1.0))


func reset_to_defaults() -> void:
	master_volume = DEFAULT_MASTER_VOLUME
	sfx_volume = DEFAULT_SFX_VOLUME
	haptics_enabled = true
	haptics_strength = DEFAULT_HAPTICS_STRENGTH
	_mark_changed()


## Writes the file if anything changed since the last write.
func commit() -> void:
	if not _dirty:
		return
	save_settings()


func save_settings() -> bool:
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	if file == null:
		push_error("SettingsManager: cannot write %s (error %d)" % [PATH, FileAccess.get_open_error()])
		return false
	file.store_string(JSON.stringify(to_dict(), "\t"))
	_dirty = false
	return true


## Reads the file. A missing or damaged file leaves the defaults in place.
func load_settings() -> void:
	if not FileAccess.file_exists(PATH):
		changed.emit()
		return
	var text: String = FileAccess.get_file_as_string(PATH)
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		from_dict(parsed as Dictionary)
	else:
		push_warning("SettingsManager: %s is not valid JSON, using defaults" % PATH)
		reset_to_defaults()
		_dirty = false


func delete_file() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))


func to_dict() -> Dictionary:
	return {
		"version": VERSION,
		"master_volume": master_volume,
		"sfx_volume": sfx_volume,
		"haptics_enabled": haptics_enabled,
		"haptics_strength": haptics_strength,
	}


## Tolerates missing keys and wrong types (hand-edited or older files).
func from_dict(data: Dictionary) -> void:
	master_volume = clampf(_number(data.get("master_volume"), DEFAULT_MASTER_VOLUME), 0.0, 1.0)
	sfx_volume = clampf(_number(data.get("sfx_volume"), DEFAULT_SFX_VOLUME), 0.0, 1.0)
	haptics_enabled = bool(data.get("haptics_enabled", true))
	haptics_strength = clampf(_number(data.get("haptics_strength"), DEFAULT_HAPTICS_STRENGTH), MIN_HAPTICS_STRENGTH, 1.0)
	_dirty = false
	changed.emit()


func _set_float(property: StringName, value: float) -> void:
	if is_equal_approx(float(get(property)), value):
		return
	set(property, value)
	_mark_changed()


func _mark_changed() -> void:
	_dirty = true
	changed.emit()


func _number(value: Variant, fallback: float) -> float:
	if (value is float or value is int) and is_finite(float(value)):
		return float(value)
	return fallback
