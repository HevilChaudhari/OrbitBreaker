extends Node
## Persistent meta-progression. Run-only data (wave, XP, cores collected) lives in
## CombatArena and is banked here when the run ends.
##
## Autoload name: GameState. SaveManager reads/writes this via to_dict()/from_dict().
## Hangar upgrade levels are stored in the properties named by MetaUpgradeData.id,
## and all upgrade numbers come from the .tres files in res://data/meta/.

signal tech_cores_changed(total: int)
signal gems_changed(total: int)
signal upgrades_changed

const HULL_UPGRADE: MetaUpgradeData = preload("res://data/meta/hull_level.tres")
const DAMAGE_UPGRADE: MetaUpgradeData = preload("res://data/meta/damage_level.tres")
const CORE_BONUS_UPGRADE: MetaUpgradeData = preload("res://data/meta/core_bonus_level.tres")
const MAGNET_UPGRADE: MetaUpgradeData = preload("res://data/meta/magnet_level.tres")

## Display order in the Hangar.
const META_UPGRADES: Array[MetaUpgradeData] = [
	HULL_UPGRADE,
	DAMAGE_UPGRADE,
	CORE_BONUS_UPGRADE,
	MAGNET_UPGRADE,
]

## The five campaign sectors in unlock order. Add a sector by adding its .tres here
## (sector_id must be its 1-based position).
const CAMPAIGN_SECTORS: Array[SectorData] = [
	preload("res://resources/sectors/sector_1_neon_nebula.tres"),
	preload("res://resources/sectors/sector_2_asteroid_belt.tres"),
	preload("res://resources/sectors/sector_3_red_void.tres"),
	preload("res://resources/sectors/sector_4_cryo_rift.tres"),
	preload("res://resources/sectors/sector_5_singularity.tres"),
]
## The weekly Solar Flare Rush event sector (sector_id 0, not part of the campaign).
const SECTOR_SOLAR_FLARE: SectorData = preload("res://resources/sectors/event_solar_flare.tres")

## Permanent buffs found in Tech Crates.
const BLUEPRINTS: Array[BlueprintData] = [
	preload("res://data/blueprints/armor_plating.tres"),
	preload("res://data/blueprints/weapon_calibration.tres"),
	preload("res://data/blueprints/salvage_algorithm.tres"),
	preload("res://data/blueprints/magnet_coil.tres"),
]

## Event runs (Solar Flare Rush) cost one energy; it refills daily or for Gems.
const EVENT_ENERGY_MAX := 3

var tech_cores: int = 0
var gems: int = 0
# 0 = never purchased. (Saves from version 1 stored these 1-based; from_dict migrates.)
var hull_level: int = 0
var damage_level: int = 0
var core_bonus_level: int = 0
var magnet_level: int = 0
## Sector the Hangar has selected (1-based id) and whether it launches in Endless Mode.
var current_sector: int = 1
var play_endless: bool = false
## Clearing sector N unlocks sector N+1 and Endless Mode for sector N.
var highest_unlocked_sector: int = 1
var endless_unlocked_sectors: Array[int] = []
## Best wave reached in Endless Mode, per sector id (String keys so it saves as JSON).
var best_endless_waves: Dictionary = {}


# --- Retention data (rules live in RetentionManager) ---
## "YYYY-MM-DD" of the last 7-day-streak claim, and which streak day (1-7) it was.
var last_login_date: String = ""
var login_streak_day: int = 0
## Today's three missions: [{"id": String, "progress": int, "claimed": bool}].
var missions_date: String = ""
var missions: Array[Dictionary] = []
## Weekly event window index, and per-event state keyed by id String:
## {"progress": int, "claimed": bool, "best_wave": int, "completed": bool}.
var event_window: int = -1
var event_progress: Dictionary = {}
var event_energy: int = EVENT_ENERGY_MAX
var event_energy_date: String = ""
## Blueprint id String -> stacks owned.
var blueprints: Dictionary = {}

# --- Run continuity ---
## Snapshot of an unfinished run, written when the app is paused (see CombatArena).
var saved_run: Dictionary = {}
## Not saved: set by the menus to start the next run in a particular way.
var resume_requested: bool = false
var active_event: EventData = null


func add_tech_cores(amount: int) -> void:
	if amount == 0:
		return
	tech_cores = maxi(0, tech_cores + amount)
	tech_cores_changed.emit(tech_cores)


func add_gems(amount: int) -> void:
	if amount == 0:
		return
	gems = maxi(0, gems + amount)
	gems_changed.emit(gems)


## Spends Gems if the player has enough. The caller saves.
func spend_gems(amount: int) -> bool:
	if amount < 0 or gems < amount:
		return false
	add_gems(-amount)
	return true


## Tech Cores a run is worth after the Core Salvage bonus.
func preview_core_reward(run_tech_cores: int) -> int:
	return roundi(float(run_tech_cores) * get_core_bonus_multiplier())


## Moves everything earned during a run into permanent storage.
## Returns the Tech Cores actually banked (after bonus).
func bank_run_rewards(run_tech_cores: int, run_gems: int = 0) -> int:
	var banked: int = preview_core_reward(run_tech_cores)
	add_tech_cores(banked)
	add_gems(run_gems)
	return banked


# --- Sectors and Endless Mode --------------------------------------------------------

## The run "Launch" will start right now: the armed event's sector, else the selected campaign
## sector (a fresh endless copy of it if Endless Mode is chosen).
func get_selected_sector() -> SectorData:
	if active_event != null and active_event.sector != null:
		return active_event.sector
	var sector: SectorData = get_sector(current_sector)
	return sector.as_endless() if play_endless else sector


## A campaign sector by id (1-5); falls back to Sector 1 for an unknown id.
func get_sector(id: int) -> SectorData:
	var found: SectorData = find_sector(id)
	return found if found != null else CAMPAIGN_SECTORS[0]


## Campaign sectors by id, plus the Solar Flare event sector (id 0). Null if unknown.
func find_sector(id: int) -> SectorData:
	if id == SECTOR_SOLAR_FLARE.sector_id:
		return SECTOR_SOLAR_FLARE
	for sector: SectorData in CAMPAIGN_SECTORS:
		if sector.sector_id == id:
			return sector
	return null


func is_sector_unlocked(id: int) -> bool:
	return id >= 1 and id <= highest_unlocked_sector


## Endless Mode for a sector unlocks when that sector is cleared.
func is_endless_unlocked(id: int) -> bool:
	return endless_unlocked_sectors.has(id)


## Records a campaign victory: unlocks the next sector and Endless Mode for this one.
## Returns the id of the sector that became newly available, or 0 if none did.
func complete_sector(id: int) -> int:
	if id < 1 or id > CAMPAIGN_SECTORS.size():
		return 0
	if not endless_unlocked_sectors.has(id):
		endless_unlocked_sectors.append(id)
		endless_unlocked_sectors.sort()
	var next_id: int = id + 1
	if next_id <= CAMPAIGN_SECTORS.size() and next_id > highest_unlocked_sector:
		highest_unlocked_sector = next_id
		return next_id
	return 0


func record_endless_wave(sector_id: int, wave: int) -> void:
	var key: String = str(sector_id)
	best_endless_waves[key] = maxi(int(best_endless_waves.get(key, 0)), wave)


func get_best_endless_wave(sector_id: int) -> int:
	return int(best_endless_waves.get(str(sector_id), 0))


# --- Hangar upgrades -----------------------------------------------------------------

func get_upgrade_level(data: MetaUpgradeData) -> int:
	return int(get(data.id))


func get_upgrade_cost(data: MetaUpgradeData) -> int:
	return data.cost_for(get_upgrade_level(data))


func is_upgrade_maxed(data: MetaUpgradeData) -> bool:
	return get_upgrade_level(data) >= data.max_level


func can_purchase(data: MetaUpgradeData) -> bool:
	return not is_upgrade_maxed(data) and tech_cores >= get_upgrade_cost(data)


## Spends Tech Cores and raises the level. The caller is responsible for saving.
func purchase_upgrade(data: MetaUpgradeData) -> bool:
	if not can_purchase(data):
		return false
	var cost: int = get_upgrade_cost(data)
	var level: int = get_upgrade_level(data)
	tech_cores -= cost
	set(data.id, level + 1)
	tech_cores_changed.emit(tech_cores)
	upgrades_changed.emit()
	return true


## Station hull at the start of a run.
func get_max_hull() -> float:
	return HULL_UPGRADE.value_at(hull_level) + blueprint_bonus(&"hull")


## Multiplier applied to all weapon damage.
func get_damage_multiplier() -> float:
	return DAMAGE_UPGRADE.value_at(damage_level) + blueprint_bonus(&"damage")


## 1.0 + bonus, e.g. 1.2 for +20% Tech Cores.
func get_core_bonus_multiplier() -> float:
	return 1.0 + CORE_BONUS_UPGRADE.value_at(core_bonus_level) + blueprint_bonus(&"core_bonus")


## Extra shard magnet range (px) at the start of a run.
func get_magnet_bonus() -> float:
	return MAGNET_UPGRADE.value_at(magnet_level) + blueprint_bonus(&"magnet")


# --- Persistence ---------------------------------------------------------------------

func reset() -> void:
	tech_cores = 0
	gems = 0
	hull_level = 0
	damage_level = 0
	core_bonus_level = 0
	magnet_level = 0
	current_sector = 1
	play_endless = false
	highest_unlocked_sector = 1
	endless_unlocked_sectors = []
	best_endless_waves = {}
	last_login_date = ""
	login_streak_day = 0
	missions_date = ""
	missions = []
	event_window = -1
	event_progress = {}
	event_energy = EVENT_ENERGY_MAX
	event_energy_date = ""
	blueprints = {}
	saved_run = {}
	resume_requested = false
	active_event = null
	tech_cores_changed.emit(tech_cores)
	gems_changed.emit(gems)
	upgrades_changed.emit()


func to_dict() -> Dictionary:
	return {
		"tech_cores": tech_cores,
		"gems": gems,
		"hull_level": hull_level,
		"damage_level": damage_level,
		"core_bonus_level": core_bonus_level,
		"magnet_level": magnet_level,
		"current_sector": current_sector,
		"play_endless": play_endless,
		"highest_unlocked_sector": highest_unlocked_sector,
		"endless_unlocked_sectors": endless_unlocked_sectors,
		"best_endless_waves": best_endless_waves,
		"last_login_date": last_login_date,
		"login_streak_day": login_streak_day,
		"missions_date": missions_date,
		"missions": missions,
		"event_window": event_window,
		"event_progress": event_progress,
		"event_energy": event_energy,
		"event_energy_date": event_energy_date,
		"blueprints": blueprints,
		"saved_run": saved_run,
	}


## Missing keys keep their current value, so old saves survive new fields.
## JSON has no int type, so numbers come back as floats and are cast here.
func from_dict(data: Dictionary) -> void:
	var version: int = int(data.get("version", 1))
	tech_cores = maxi(0, int(data.get("tech_cores", tech_cores)))
	gems = maxi(0, int(data.get("gems", gems)))
	hull_level = maxi(0, int(data.get("hull_level", hull_level)))
	damage_level = maxi(0, int(data.get("damage_level", damage_level)))
	core_bonus_level = maxi(0, int(data.get("core_bonus_level", core_bonus_level)))
	magnet_level = maxi(0, int(data.get("magnet_level", magnet_level)))
	if version < 2:
		# Version 1 counted levels from 1 (1 = no upgrades).
		hull_level = maxi(0, hull_level - 1)
		damage_level = maxi(0, damage_level - 1)
	hull_level = mini(hull_level, HULL_UPGRADE.max_level)
	damage_level = mini(damage_level, DAMAGE_UPGRADE.max_level)
	core_bonus_level = mini(core_bonus_level, CORE_BONUS_UPGRADE.max_level)
	magnet_level = mini(magnet_level, MAGNET_UPGRADE.max_level)
	current_sector = clampi(int(data.get("current_sector", current_sector)), 1, CAMPAIGN_SECTORS.size())
	play_endless = bool(data.get("play_endless", play_endless))
	_load_sector_progress(data)
	_load_retention(data)
	tech_cores_changed.emit(tech_cores)
	gems_changed.emit(gems)
	upgrades_changed.emit()


# --- Blueprints (permanent buffs from Tech Crates) ------------------------------------

func find_blueprint(id: StringName) -> BlueprintData:
	for data: BlueprintData in BLUEPRINTS:
		if data.id == id:
			return data
	return null


func get_blueprint_stacks(data: BlueprintData) -> int:
	return int(blueprints.get(String(data.id), 0))


func is_blueprint_maxed(data: BlueprintData) -> bool:
	return get_blueprint_stacks(data) >= data.max_stacks


## Adds up to `stacks` and returns how many actually fit under the cap.
func add_blueprint(data: BlueprintData, stacks: int = 1) -> int:
	var before: int = get_blueprint_stacks(data)
	var after: int = mini(data.max_stacks, before + stacks)
	blueprints[String(data.id)] = after
	if after != before:
		upgrades_changed.emit()
	return after - before


## Total bonus all blueprints give to `stat` (&"hull", &"damage", &"core_bonus", &"magnet").
func blueprint_bonus(stat: StringName) -> float:
	var total: float = 0.0
	for data: BlueprintData in BLUEPRINTS:
		if data.stat == stat:
			total += data.value_per_stack * float(get_blueprint_stacks(data))
	return total


# --- Saved (interrupted) run ------------------------------------------------------------

func has_saved_run() -> bool:
	return not saved_run.is_empty()


## A run the player can pick up again (as opposed to a finished one still waiting to be paid out).
func has_resumable_run() -> bool:
	return has_saved_run() and not bool(saved_run.get("finished", false))


func has_finished_run_pending() -> bool:
	return has_saved_run() and bool(saved_run.get("finished", false))


## Pays out the Tech Cores of an abandoned run (the player started a fresh one instead of
## resuming). Returns the cores banked.
func bank_saved_run() -> int:
	var banked: int = bank_run_rewards(int(saved_run.get("run_cores", 0)))
	saved_run = {}
	return banked


## Reads the Phase 4 fields. JSON gives floats for every number and plain Dictionaries and
## Arrays, so everything is cast and sanity-checked here; unknown ids are dropped.
func _load_retention(data: Dictionary) -> void:
	last_login_date = str(data.get("last_login_date", last_login_date))
	login_streak_day = clampi(int(data.get("login_streak_day", login_streak_day)), 0, 7)
	missions_date = str(data.get("missions_date", missions_date))

	var raw_missions: Variant = data.get("missions", null)
	if raw_missions is Array:
		missions = []
		for entry: Variant in raw_missions as Array:
			if entry is Dictionary:
				var mission: Dictionary = entry as Dictionary
				missions.append({
					"id": str(mission.get("id", "")),
					"progress": maxi(0, int(mission.get("progress", 0))),
					"claimed": bool(mission.get("claimed", false)),
				})

	event_window = int(data.get("event_window", event_window))
	var raw_events: Variant = data.get("event_progress", null)
	if raw_events is Dictionary:
		event_progress = {}
		for key: Variant in (raw_events as Dictionary).keys():
			var state: Variant = (raw_events as Dictionary)[key]
			if state is Dictionary:
				var source: Dictionary = state as Dictionary
				event_progress[str(key)] = {
					"progress": maxi(0, int(source.get("progress", 0))),
					"claimed": bool(source.get("claimed", false)),
					"best_wave": maxi(0, int(source.get("best_wave", 0))),
					"completed": bool(source.get("completed", false)),
				}
	event_energy = clampi(int(data.get("event_energy", event_energy)), 0, EVENT_ENERGY_MAX)
	event_energy_date = str(data.get("event_energy_date", event_energy_date))

	var raw_blueprints: Variant = data.get("blueprints", null)
	if raw_blueprints is Dictionary:
		blueprints = {}
		for blueprint: BlueprintData in BLUEPRINTS:
			var stacks: int = int((raw_blueprints as Dictionary).get(String(blueprint.id), 0))
			if stacks > 0:
				blueprints[String(blueprint.id)] = mini(stacks, blueprint.max_stacks)

	var raw_run: Variant = data.get("saved_run", null)
	if raw_run is Dictionary:
		saved_run = (raw_run as Dictionary).duplicate(true)


## Sector progress, with a migration for saves made before there were five sectors
## (a single `endless_unlocked` flag and one `best_endless_wave`).
func _load_sector_progress(data: Dictionary) -> void:
	var count: int = CAMPAIGN_SECTORS.size()
	highest_unlocked_sector = clampi(int(data.get("highest_unlocked_sector", highest_unlocked_sector)), 1, count)
	var raw: Variant = data.get("endless_unlocked_sectors", null)
	if raw is Array:
		endless_unlocked_sectors = []
		for entry: Variant in raw as Array:
			var id: int = int(entry)
			if id >= 1 and id <= count and not endless_unlocked_sectors.has(id):
				endless_unlocked_sectors.append(id)
		endless_unlocked_sectors.sort()
	elif bool(data.get("endless_unlocked", false)):
		# Old save: Sector 1 had been beaten.
		endless_unlocked_sectors = [1]
		highest_unlocked_sector = maxi(highest_unlocked_sector, 2)
	# A cleared sector always unlocks the next one, whatever the file says.
	for id: int in endless_unlocked_sectors:
		highest_unlocked_sector = maxi(highest_unlocked_sector, mini(id + 1, count))

	var raw_best: Variant = data.get("best_endless_waves", null)
	if raw_best is Dictionary:
		best_endless_waves = {}
		for key: Variant in (raw_best as Dictionary).keys():
			var wave: int = int((raw_best as Dictionary)[key])
			if wave > 0:
				best_endless_waves[str(key)] = wave
	elif int(data.get("best_endless_wave", 0)) > 0:
		best_endless_waves = {"1": int(data.get("best_endless_wave", 0))}
