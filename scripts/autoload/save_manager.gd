extends Node
## Saves and loads GameState to user://save_data.json.
## Must be listed after GameState in the autoload order.

signal saved
signal loaded(success: bool)

const SAVE_PATH := "user://save_data.json"
## v2: Hangar upgrade levels became 0-based; added core_bonus_level and magnet_level.
## v3: login streak, daily missions, events, blueprints and the interrupted-run snapshot.
## v4: five sectors (highest_unlocked_sector, endless_unlocked_sectors, best_endless_waves).
const SAVE_VERSION := 4


func _ready() -> void:
	load_game()


## Backgrounding the app (phone call, home button) may be the last thing we ever get to
## run, so persist whatever is in memory. CombatArena handles the same notifications to add
## its in-progress run to GameState first.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_game()


func save_game() -> bool:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("SaveManager: cannot open %s for writing (error %d)" % [SAVE_PATH, FileAccess.get_open_error()])
		return false
	var payload: Dictionary = GameState.to_dict()
	payload["version"] = SAVE_VERSION
	file.store_string(JSON.stringify(payload, "\t"))
	file.close()
	saved.emit()
	return true


## Returns false (and keeps GameState defaults) if there is no usable save.
func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		loaded.emit(false)
		return false
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		push_error("SaveManager: cannot open %s for reading (error %d)" % [SAVE_PATH, FileAccess.get_open_error()])
		loaded.emit(false)
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if parsed is not Dictionary:
		push_warning("SaveManager: %s is corrupt, ignoring it." % SAVE_PATH)
		loaded.emit(false)
		return false
	GameState.from_dict(parsed as Dictionary)
	# A run that ended on the results screen but was never banked (the app was closed there).
	if GameState.has_finished_run_pending():
		GameState.bank_saved_run()
		save_game()
	loaded.emit(true)
	return true


func delete_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
