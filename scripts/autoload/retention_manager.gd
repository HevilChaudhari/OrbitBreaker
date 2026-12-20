extends Node
## The rules of the retention loop: 7-day login streak, 3 daily missions, weekly event cards,
## Tech Crates and the Gem exchange. The *data* lives in GameState (so it saves with
## everything else) and the numbers live in the .tres files under res://data/; this file only
## decides what happens. UI listens to `changed` and never edits GameState directly.
##
## Combat reports what happened through report() / report_max() with stat names:
##   drones_destroyed, meteors_destroyed, snipers_destroyed, bosses_defeated,
##   snipers_blocked, shots_blocked, wave_reached (max), cores_collected, emp_used.
## Progress is only held in memory until the next save (run end, app pause, any claim).

## Something a screen shows may have changed (progress, claims, energy, rollover).
signal changed

const LOGIN_REWARDS: LoginRewardSchedule = preload("res://data/login/login_rewards.tres")
const CRATE_STANDARD: CrateData = preload("res://data/crates/standard_crate.tres")
const CRATE_EPIC: CrateData = preload("res://data/crates/epic_crate.tres")

const MISSION_POOL: Array[MissionData] = [
	preload("res://data/missions/destroy_drones.tres"),
	preload("res://data/missions/block_snipers.tres"),
	preload("res://data/missions/reach_wave.tres"),
	preload("res://data/missions/destroy_meteors.tres"),
	preload("res://data/missions/collect_cores.tres"),
	preload("res://data/missions/defeat_guardian.tres"),
	preload("res://data/missions/use_emp.tres"),
	preload("res://data/missions/block_shots.tres"),
]

## Rotating events. One RUN and one COUNTER event are shown; adding more entries of a kind
## rotates them weekly.
const EVENT_POOL: Array[EventData] = [
	preload("res://data/events/solar_flare_rush.tres"),
	preload("res://data/events/boss_bounty.tres"),
]

const MISSIONS_PER_DAY := 3
const EVENT_WINDOW_DAYS := 7

@export_group("Gem exchange")
@export var core_pack_gem_cost: int = 100
@export var core_pack_cores: int = 2500
@export var event_refill_gem_cost: int = 20

## "YYYY-MM-DD" to pretend it is another day (tests / QA). Empty = the real date.
var date_override: String = ""


func _ready() -> void:
	SaveManager.loaded.connect(func(_ok: bool) -> void: refresh())
	refresh()


# --- Dates and rollover -----------------------------------------------------------------

func today_string() -> String:
	return date_override if date_override != "" else Time.get_date_string_from_system()


## Days since 1970-01-01 for a "YYYY-MM-DD" string, or -1 if it can't be read.
func day_number(date: String) -> int:
	var parts: PackedStringArray = date.split("-")
	if parts.size() != 3:
		return -1
	var unix: int = Time.get_unix_time_from_datetime_dict({
		"year": int(parts[0]), "month": int(parts[1]), "day": int(parts[2]),
		"hour": 0, "minute": 0, "second": 0,
	})
	@warning_ignore("integer_division")
	return unix / 86400


func today_number() -> int:
	return day_number(today_string())


## Weeks start on Monday (1970-01-01 was a Thursday).
func current_event_window() -> int:
	@warning_ignore("integer_division")
	return (today_number() + 3) / EVENT_WINDOW_DAYS


## Whole days left in the current event window, counting today (1 = ends tonight).
func event_days_left() -> int:
	return EVENT_WINDOW_DAYS - ((today_number() + 3) % EVENT_WINDOW_DAYS)


## Seconds until the next local midnight (the missions reset). Real clock only.
func seconds_until_reset() -> int:
	var now: Dictionary = Time.get_time_dict_from_system()
	return 86400 - (int(now["hour"]) * 3600 + int(now["minute"]) * 60 + int(now["second"]))


## Applies the daily and weekly resets. Safe to call any time; the UI calls it on open.
func refresh() -> void:
	var today: String = today_string()
	if GameState.missions_date != today or GameState.missions.size() != MISSIONS_PER_DAY:
		_roll_missions(today)
	if GameState.event_energy_date != today:
		GameState.event_energy_date = today
		GameState.event_energy = GameState.EVENT_ENERGY_MAX
	var window: int = current_event_window()
	if GameState.event_window != window:
		GameState.event_window = window
		GameState.event_progress = {}
	changed.emit()


# --- 7-day login streak -----------------------------------------------------------------

## The streak day (1-7) that can be claimed right now, or 0 if today's was already claimed.
## Miss a day and the streak starts over at Day 1; after Day 7 it wraps to Day 1.
func login_reward_day() -> int:
	var last: String = GameState.last_login_date
	var today: String = today_string()
	if last == today:
		return 0
	if last != "":
		var gap: int = today_number() - day_number(last)
		if gap < 0:
			return 0 # clock set backwards: don't hand out a second reward
		if gap == 1 and GameState.login_streak_day > 0:
			return GameState.login_streak_day % LOGIN_REWARDS.day_count() + 1
	return 1


func can_claim_login() -> bool:
	return login_reward_day() > 0


## How many days of the current 7-day cycle are shown as collected.
func login_days_collected() -> int:
	var day: int = login_reward_day()
	return GameState.login_streak_day if day == 0 else day - 1


## Pays today's reward. Returns {} if nothing was claimable, otherwise
## {"day", "cores", "gems", "crate"} where "crate" is a crate result (see open_crate) or {}.
func claim_login() -> Dictionary:
	var day: int = login_reward_day()
	if day == 0:
		return {}
	var cores: int = LOGIN_REWARDS.cores_for(day)
	var gems: int = LOGIN_REWARDS.gems_for(day)
	GameState.add_tech_cores(cores)
	GameState.add_gems(gems)
	GameState.last_login_date = today_string()
	GameState.login_streak_day = day
	var crate_result: Dictionary = {}
	var crate: CrateData = LOGIN_REWARDS.crate_for(day)
	if crate != null:
		crate_result = open_crate(crate, false)
	SaveManager.save_game()
	changed.emit()
	return {"day": day, "cores": cores, "gems": gems, "crate": crate_result}


# --- Daily missions ---------------------------------------------------------------------

func find_mission(id: StringName) -> MissionData:
	for data: MissionData in MISSION_POOL:
		if data.id == id:
			return data
	return null


## Same three missions all day, and for everyone with the same date: seeded by the day.
func _roll_missions(today: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(today)
	var indices: Array[int] = []
	for i: int in MISSION_POOL.size():
		indices.append(i)
	for i: int in range(indices.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var swap: int = indices[i]
		indices[i] = indices[j]
		indices[j] = swap
	GameState.missions = []
	for i: int in mini(MISSIONS_PER_DAY, indices.size()):
		GameState.missions.append({"id": String(MISSION_POOL[indices[i]].id), "progress": 0, "claimed": false})
	GameState.missions_date = today


func mission_count() -> int:
	return GameState.missions.size()


func mission_data(index: int) -> MissionData:
	return find_mission(StringName(str(GameState.missions[index]["id"])))


func mission_progress(index: int) -> int:
	return int(GameState.missions[index]["progress"])


func is_mission_complete(index: int) -> bool:
	var data: MissionData = mission_data(index)
	return data != null and mission_progress(index) >= data.target


func is_mission_claimed(index: int) -> bool:
	return bool(GameState.missions[index]["claimed"])


func can_claim_mission(index: int) -> bool:
	return index >= 0 and index < mission_count() and is_mission_complete(index) and not is_mission_claimed(index)


func claim_mission(index: int) -> bool:
	if not can_claim_mission(index):
		return false
	var data: MissionData = mission_data(index)
	GameState.add_tech_cores(data.reward_cores)
	GameState.add_gems(data.reward_gems)
	GameState.missions[index]["claimed"] = true
	SaveManager.save_game()
	changed.emit()
	return true


# --- Progress reporting from combat -----------------------------------------------------

## Adds `amount` to every running goal that counts `stat` cumulatively.
func report(stat: StringName, amount: int = 1) -> void:
	if amount <= 0:
		return
	_apply_report(stat, amount, false)


## For "best so far" goals such as the highest wave reached.
func report_max(stat: StringName, value: int) -> void:
	_apply_report(stat, value, true)


func _apply_report(stat: StringName, value: int, as_max: bool) -> void:
	var dirty: bool = false
	for mission: Dictionary in GameState.missions:
		if bool(mission["claimed"]):
			continue
		var data: MissionData = find_mission(StringName(str(mission["id"])))
		if data == null or data.stat != stat or (data.track == MissionData.Track.MAX) != as_max:
			continue
		var before: int = int(mission["progress"])
		var after: int = maxi(before, value) if as_max else before + value
		after = mini(after, data.target)
		if after != before:
			mission["progress"] = after
			dirty = true
	for event: EventData in get_active_events():
		if event.kind != EventData.Kind.COUNTER or event.stat != stat or as_max:
			continue
		var state: Dictionary = _event_state(event)
		if bool(state["claimed"]):
			continue
		var before_progress: int = int(state["progress"])
		var after_progress: int = mini(event.target, before_progress + value)
		if after_progress != before_progress:
			state["progress"] = after_progress
			dirty = true
	if dirty:
		changed.emit()


# --- Events -----------------------------------------------------------------------------

func find_event(id: StringName) -> EventData:
	for event: EventData in EVENT_POOL:
		if event.id == id:
			return event
	return null


## The two cards on show: one RUN event and one COUNTER event, rotating weekly.
func get_active_events() -> Array[EventData]:
	var result: Array[EventData] = []
	for kind: EventData.Kind in [EventData.Kind.RUN, EventData.Kind.COUNTER]:
		var candidates: Array[EventData] = []
		for event: EventData in EVENT_POOL:
			if event.kind == kind:
				candidates.append(event)
		if not candidates.is_empty():
			result.append(candidates[posmod(current_event_window(), candidates.size())])
	return result


func _event_state(event: EventData) -> Dictionary:
	var key: String = String(event.id)
	if not GameState.event_progress.has(key):
		GameState.event_progress[key] = {"progress": 0, "claimed": false, "best_wave": 0, "completed": false}
	return GameState.event_progress[key] as Dictionary


func event_progress(event: EventData) -> int:
	return int(_event_state(event)["progress"])


func event_best_wave(event: EventData) -> int:
	return int(_event_state(event)["best_wave"])


func is_event_completed(event: EventData) -> bool:
	return bool(_event_state(event)["completed"])


func is_event_claimed(event: EventData) -> bool:
	return bool(_event_state(event)["claimed"])


func can_claim_event(event: EventData) -> bool:
	return event.kind == EventData.Kind.COUNTER and not is_event_claimed(event) and event_progress(event) >= event.target


func claim_event(event: EventData) -> bool:
	if not can_claim_event(event):
		return false
	GameState.add_tech_cores(event.reward_cores)
	GameState.add_gems(event.reward_gems)
	_event_state(event)["claimed"] = true
	SaveManager.save_game()
	changed.emit()
	return true


func can_start_event_run(event: EventData) -> bool:
	return event.kind == EventData.Kind.RUN and event.sector != null and GameState.event_energy >= event.energy_cost


## Spends event energy and arms the next run as that event. The caller changes scene.
func start_event_run(event: EventData) -> bool:
	if not can_start_event_run(event):
		return false
	GameState.event_energy -= event.energy_cost
	GameState.active_event = event
	SaveManager.save_game()
	changed.emit()
	return true


## Called when an event run ends or is banked: records the best wave and clears the arming.
func finish_event_run(wave: int, victory: bool) -> void:
	var event: EventData = GameState.active_event
	if event == null:
		return
	var state: Dictionary = _event_state(event)
	state["best_wave"] = maxi(int(state["best_wave"]), wave)
	if victory:
		state["completed"] = true
	GameState.active_event = null
	changed.emit()


func can_refill_event_energy() -> bool:
	return GameState.event_energy < GameState.EVENT_ENERGY_MAX and GameState.gems >= event_refill_gem_cost


func refill_event_energy() -> bool:
	if GameState.event_energy >= GameState.EVENT_ENERGY_MAX or not GameState.spend_gems(event_refill_gem_cost):
		return false
	GameState.event_energy = GameState.EVENT_ENERGY_MAX
	SaveManager.save_game()
	changed.emit()
	return true


# --- Crates and the Gem exchange --------------------------------------------------------

## Rolls and applies one crate. `pay` charges the crate's Gem cost first; the result is {}
## if the player can't afford it. Result: {"crate": CrateData, "type": "cores" | "blueprint",
## "cores": int, "blueprint": BlueprintData, "stacks": int}.
func open_crate(crate: CrateData, pay: bool = true) -> Dictionary:
	if pay and not GameState.spend_gems(crate.gem_cost):
		return {}
	var result: Dictionary = {"crate": crate, "type": "cores", "cores": 0, "blueprint": null, "stacks": 0}
	var open_blueprints: Array[BlueprintData] = []
	for data: BlueprintData in GameState.BLUEPRINTS:
		if not GameState.is_blueprint_maxed(data):
			open_blueprints.append(data)
	var blueprint_weight: float = crate.blueprint_weight if not open_blueprints.is_empty() else 0.0
	var roll: float = randf() * (crate.cores_weight + blueprint_weight)
	if roll < blueprint_weight:
		var picked: BlueprintData = open_blueprints[randi() % open_blueprints.size()]
		result["type"] = "blueprint"
		result["blueprint"] = picked
		result["stacks"] = GameState.add_blueprint(picked, crate.blueprint_stacks)
	else:
		var cores: int = randi_range(crate.cores_min, crate.cores_max)
		result["cores"] = cores
		GameState.add_tech_cores(cores)
	SaveManager.save_game()
	changed.emit()
	return result


func can_buy_core_pack() -> bool:
	return GameState.gems >= core_pack_gem_cost


func buy_core_pack() -> bool:
	if not GameState.spend_gems(core_pack_gem_cost):
		return false
	GameState.add_tech_cores(core_pack_cores)
	SaveManager.save_game()
	changed.emit()
	return true


# --- Notification badges ----------------------------------------------------------------

func claimable_missions() -> int:
	var count: int = 0
	for i: int in mission_count():
		if can_claim_mission(i):
			count += 1
	return count


func claimable_events() -> int:
	var count: int = 0
	for event: EventData in get_active_events():
		if can_claim_event(event):
			count += 1
	return count


## True when the Events & Rewards hub has something waiting for the player.
func has_claimable() -> bool:
	return can_claim_login() or claimable_missions() > 0 or claimable_events() > 0
