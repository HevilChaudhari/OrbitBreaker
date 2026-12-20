class_name SectorData
extends Resource
## One sector, fully described by data. Sectors 1-5 live in res://resources/sectors/; a new
## sector is just another .tres (plus an entry in GameState.CAMPAIGN_SECTORS). WaveSpawner,
## CombatArena and the Hangar read everything from here; nothing is hard-coded per sector.
##
## Special sectors that aren't part of the campaign (the Solar Flare event) use sector_id 0.
## Endless Mode is not a separate resource: as_endless() makes a run copy of a sector that
## keeps its theme, roster and multipliers but never ends and scales without limit.

const HAZARD_NONE := "none"
const HAZARD_METEOR_STORM := "meteor_storm"
const HAZARD_GRAVITY_PULL := "gravity_pull"

## 1-5 for the campaign (the order they unlock in); 0 for event-only sectors.
@export var sector_id: int = 1
@export var sector_name: String = ""
@export_multiline var description: String = ""
## Waves to clear for victory. Ignored in endless runs.
@export var total_waves: int = 20

@export_group("Theme")
## Arena background colour.
@export var bg_color: Color = Color(0.02, 0.03, 0.07)
## Ring, shield, backdrop glow and HUD highlight colour.
@export var accent_color: Color = Color(0.0, 0.9, 1.0)

@export_group("Difficulty multipliers")
@export var enemy_hp_mult: float = 1.0
@export var enemy_speed_mult: float = 1.0
## Spawns come this many times faster, and so do the pauses between waves.
@export var spawn_rate_mult: float = 1.0
## Every Tech Core earned in a run (shards, wave bonuses, victory bonus) is multiplied by this.
@export var tech_core_mult: float = 1.0

@export_group("Enemies and boss")
## Which enemies may spawn, by EnemySpawnData.enemy_name (e.g. "SwarmDrone", "LeechMine").
@export var enabled_enemies: Array[String] = []
@export var boss_name: String = "Sector Guardian"
## A boss replaces the normal opener every N waves (0 = never).
@export var boss_every: int = 5
@export var boss_scene: PackedScene

@export_group("Hazard")
## "none", "meteor_storm" or "gravity_pull".
@export var hazard_type: String = HAZARD_NONE
## gravity_pull: extra enemy speed at the station, as a multiple of normal (2 = up to 3x speed).
@export var gravity_strength: float = 2.0
## gravity_pull: the pull starts this far from the station and ramps up as enemies get closer.
@export var gravity_range: float = 800.0
## meteor_storm: seconds between extra meteors falling from the top of the screen.
@export var storm_interval: float = 2.5

@export_group("Scaling")
## Enemy HP grows by this factor each wave (geometric), on top of enemy_hp_mult.
@export var health_growth: float = 1.13
@export var speed_growth_per_wave: float = 0.03
@export var max_speed_scale: float = 1.8

@export_group("Rewards")
## Chance that a dropped shard is a Tech Core shard.
@export_range(0.0, 1.0) var core_chance: float = 0.25
@export var victory_core_bonus: int = 25

@export_group("Endless scaling")
@export var endless_health_growth: float = 1.15
@export var endless_speed_growth_per_wave: float = 0.04
@export var endless_max_speed_scale: float = 12.0
@export var endless_core_chance_growth_per_wave: float = 0.015
@export_range(0.0, 1.0) var endless_core_chance_cap: float = 0.9
## Endless core shards are worth 1 + wave / step Tech Cores (before tech_core_mult).
@export var endless_core_value_step: int = 10

## Runtime flag set by as_endless(); never saved in the .tres.
var endless_mode: bool = false


## A copy of this sector that runs forever. The original resource is untouched.
func as_endless() -> SectorData:
	var copy: SectorData = duplicate() as SectorData
	copy.endless_mode = true
	return copy


func is_endless() -> bool:
	return endless_mode


## Waves needed to win, or 0 when the run is endless (the HUD then shows a plain counter).
func waves_to_clear() -> int:
	return 0 if endless_mode else total_waves


## "SECTOR 3"; event sectors (id 0) use their name.
func get_short_name() -> String:
	return "SECTOR %d" % sector_id if sector_id > 0 else sector_name.to_upper()


## Text for launch buttons: "SECTOR 3" or "SECTOR 3  ENDLESS".
func launch_label() -> String:
	return get_short_name() + ("  ENDLESS" if endless_mode else "")


## "2.2x" for the Hangar cards.
func core_mult_text() -> String:
	return "%sx" % String.num(tech_core_mult, 1)


## Bosses appear on every `boss_every`-th wave, in endless runs too.
func is_boss_wave(wave: int) -> bool:
	return boss_every > 0 and boss_scene != null and wave % boss_every == 0


func health_scale_for(wave: int) -> float:
	var growth: float = endless_health_growth if endless_mode else health_growth
	return enemy_hp_mult * pow(growth, float(wave - 1))


func speed_scale_for(wave: int) -> float:
	var ramp: float
	if endless_mode:
		ramp = minf(endless_max_speed_scale, 1.0 + endless_speed_growth_per_wave * float(wave - 1))
	else:
		ramp = minf(max_speed_scale, 1.0 + speed_growth_per_wave * float(wave - 1))
	return enemy_speed_mult * ramp


func core_chance_for(wave: int) -> float:
	if endless_mode:
		return minf(endless_core_chance_cap, core_chance + endless_core_chance_growth_per_wave * float(wave - 1))
	return core_chance


@warning_ignore("integer_division")
func core_value_for(wave: int) -> int:
	if endless_mode and endless_core_value_step > 0:
		return 1 + wave / endless_core_value_step
	return 1


func has_hazard(hazard: String) -> bool:
	return hazard_type == hazard
