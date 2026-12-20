class_name CombatArena
extends Node2D
## Composition root for a run. Owns run-only state (XP, cores collected) and wires the
## signals between station, ring, controller, spawner, weapons, effects, audio and UI; the
## parts don't know each other.

const ENEMY_PROJECTILE_SCENE: PackedScene = preload("res://scenes/entities/enemy_projectile.tscn")
const ENERGY_SHARD_SCENE: PackedScene = preload("res://scenes/entities/energy_shard.tscn")
const EMP_SHOCKWAVE_SCENE: PackedScene = preload("res://scenes/effects/emp_shockwave.tscn")

const DRAFT_CHOICES := 3
const MAX_SHIELD_ARC_DEGREES := 300.0
## Hull restored when the pool is exhausted and a level-up has nothing left to offer.
const FALLBACK_REPAIR := 25.0

@export_group("Progress")
@export var xp_per_shard: int = 10
@export var first_level_xp: int = 50
## Each level-up raises the next threshold by this factor.
@export var level_xp_growth: float = 1.25
## Tech Cores awarded for clearing a wave, so even a short run pays something.
@export var wave_clear_core_bonus: int = 2
@export var base_magnet_range: float = 380.0
## Vertical position of the station as a fraction of the screen height.
@export_range(0.2, 0.6) var station_height_ratio: float = 0.4

@export_group("Boss rewards")
## Shards in the cluster a defeated boss drops: base + per_boss * (boss number - 1).
@export var boss_cluster_base: int = 8
@export var boss_cluster_per_boss: int = 3
@export var boss_shard_xp: int = 15

@export_group("Screen shake (trauma 0..1)")
@export var shake_station_hit: float = 0.3
## Extra trauma per point of station damage.
@export var shake_per_damage: float = 0.01
@export var shake_emp: float = 0.7
@export var shake_boss_hit: float = 0.1
@export var shake_boss_death: float = 1.0

## EMP charge granted each time the shield stops a boss beam tick.
@export var beam_block_charge: float = 2.0

@export_group("Game over offers")
## The revive offers appear from this wave on.
@export var revive_min_wave: int = 5
## Gems for a revive. A rewarded ad gives one free revive per run; Gems can be used repeatedly.
@export var revive_gem_cost: int = 20
@export var max_gem_revives: int = 3
@export_range(0.1, 1.0) var revive_hull_fraction: float = 0.5

var sector: SectorData

var _run_tech_cores: int = 0
var _xp: int = 0
var _xp_to_next: int = 50
var _level: int = 1
var _game_over: bool = false
var _victory: bool = false
var _drafting: bool = false
var _base_shield_arc: float = 110.0
var _magnet_range: float = 380.0
var _bosses_defeated: int = 0
var _last_boss_shake_msec: int = 0
var _boss_wave_done: int = -1
var _ad_revive_used: bool = false
var _gem_revives: int = 0
var _ad_doubled: bool = false
## Placement of the rewarded ad we are waiting on (empty = none).
var _pending_ad: StringName = &""

@onready var station: Station = $Station
@onready var ring: OrbitalRing = $OrbitalRing
@onready var controller: OrbitalController = $OrbitalController
@onready var spawner: WaveSpawner = $WaveSpawner
@onready var weapons: WeaponManager = $WeaponManager
@onready var entities: Node2D = $Entities
@onready var backdrop: SectorBackdrop = $Backdrop/SectorBackdrop
@onready var camera: ShakeCamera = $Camera
@onready var vfx: Vfx = $Vfx
@onready var floating_text: FloatingText = $FloatingText
@onready var hud: Hud = $HUD
@onready var draft: UpgradeDraft = $UpgradeDraft


func _ready() -> void:
	randomize()
	var snapshot: Dictionary = _claim_saved_run()
	sector = _pick_sector(snapshot)
	_layout()
	get_viewport().size_changed.connect(_layout)

	station.configure(GameState.get_max_hull())
	_xp_to_next = first_level_xp
	_base_shield_arc = ring.shield_arc_degrees

	weapons.setup(ring, station, entities)
	weapons.set_damage_multiplier(GameState.get_damage_multiplier())
	_connect_signals()
	weapons.grant_starting_weapons()
	var first_wave: int = 1
	if not snapshot.is_empty():
		first_wave = _restore_run_state(snapshot)
	_apply_stats()

	_apply_sector_theme()
	_refresh_hud()
	spawner.start(station, entities, sector, first_wave)
	if snapshot.is_empty():
		var title: String = sector.sector_name.to_upper() if GameState.active_event != null else "%s\n%s" % [sector.launch_label(), sector.sector_name.to_upper()]
		hud.show_banner(title, sector.accent_color.lightened(0.2))
	else:
		hud.show_banner("RUN RESUMED", Color(0.3, 1.0, 0.8))
		if bool(snapshot.get("pending_draft", false)):
			_open_draft.call_deferred()


## The sector for this run: the saved run's own sector when resuming, else the Hangar selection.
func _pick_sector(snapshot: Dictionary) -> SectorData:
	if snapshot.is_empty() or GameState.active_event != null:
		return GameState.get_selected_sector()
	var saved: SectorData = GameState.find_sector(int(snapshot.get("sector_id", GameState.current_sector)))
	if saved == null:
		return GameState.get_selected_sector()
	return saved.as_endless() if bool(snapshot.get("endless", false)) else saved


## Applies the sector's colours: background, glow, ring and shield, and the HUD highlight.
func _apply_sector_theme() -> void:
	backdrop.apply(sector, station.position)
	ring.set_accent(sector.accent_color)
	hud.set_accent(sector.accent_color)


## Decides how this run starts. Returns the saved run to restore when the player chose Resume;
## otherwise any interrupted run left in the save is paid out (its cores are never lost).
func _claim_saved_run() -> Dictionary:
	var resume: bool = GameState.resume_requested and GameState.has_resumable_run()
	GameState.resume_requested = false
	if resume:
		var snapshot: Dictionary = GameState.saved_run.duplicate(true)
		GameState.active_event = RetentionManager.find_event(StringName(str(snapshot.get("event", ""))))
		return snapshot
	if GameState.has_saved_run():
		GameState.bank_saved_run()
		SaveManager.save_game()
	return {}


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"emp"):
		controller.trigger_emp()


## Backgrounding the app (phone call) or closing the window stores the run so it can be resumed.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_run_state()
	if what == NOTIFICATION_APPLICATION_PAUSED:
		# Coming back from a phone call should not drop the player into a live battle.
		_on_pause_requested()


func _connect_signals() -> void:
	station.hull_changed.connect(hud.set_hull)
	station.damaged.connect(_on_station_damaged)
	station.destroyed.connect(_on_station_destroyed)

	ring.projectile_blocked.connect(controller.add_charge)
	ring.blocked_at.connect(_on_shield_blocked)
	ring.shot_blocked.connect(_on_shot_blocked)

	controller.bind_dial(hud.dial)
	controller.emp_charge_changed.connect(hud.set_emp)
	controller.emp_triggered.connect(_on_emp_triggered)
	hud.emp_requested.connect(controller.trigger_emp)
	hud.pause_requested.connect(_on_pause_requested)
	hud.resume_requested.connect(_on_resume_requested)
	hud.restart_requested.connect(_on_restart_requested)
	hud.hangar_requested.connect(_on_hangar_requested)
	hud.revive_ad_requested.connect(_on_revive_ad_requested)
	hud.revive_gems_requested.connect(_on_revive_gems_requested)
	hud.double_cores_requested.connect(_on_double_cores_requested)

	spawner.wave_started.connect(_on_wave_started)
	spawner.wave_cleared.connect(_on_wave_cleared)
	spawner.enemy_spawned.connect(_on_enemy_spawned)
	spawner.boss_spawned.connect(_on_boss_spawned)
	spawner.sector_cleared.connect(_on_sector_cleared)

	weapons.stats_changed.connect(_apply_stats)
	weapons.weapon_added.connect(_on_weapon_added)
	draft.card_selected.connect(_on_card_selected)
	draft.reroll_requested.connect(_on_reroll_requested)

	MonetizationManager.rewarded_ad_completed.connect(_on_ad_completed)
	MonetizationManager.ad_failed.connect(_on_ad_failed)


func _refresh_hud() -> void:
	hud.set_hull(station.hull, station.max_hull)
	hud.set_wave(maxi(1, spawner.wave), sector.waves_to_clear())
	hud.set_tech_cores(_run_tech_cores)
	hud.set_xp(_xp, _xp_to_next, _level)
	hud.set_emp(controller.emp_charge, controller.emp_max_charge)


## Keeps the station centred horizontally on any aspect ratio.
func _layout() -> void:
	var screen: Vector2 = get_viewport_rect().size
	var center := Vector2(screen.x * 0.5, screen.y * station_height_ratio)
	station.position = center
	ring.position = center
	backdrop.set_center(center)


## Pushes passive upgrades and Hangar bonuses out to the things they affect.
func _apply_stats() -> void:
	ring.shield_arc_degrees = minf(MAX_SHIELD_ARC_DEGREES, _base_shield_arc + weapons.get_stat(&"shield_arc"))
	ring.rebuild_geometry()
	controller.rotation_multiplier = 1.0 + weapons.get_stat(&"rotation_speed")
	_magnet_range = base_magnet_range + GameState.get_magnet_bonus() + weapons.get_stat(&"magnet_range")
	get_tree().call_group(&"shards", &"set_magnet_range", _magnet_range)


func _shake(amount: float) -> void:
	camera.add_trauma(amount)


# --- Waves and enemies ------------------------------------------------------------------

func _on_wave_started(wave: int) -> void:
	hud.set_wave(wave, sector.waves_to_clear())
	RetentionManager.report_max(&"wave_reached", wave)
	if sector.is_boss_wave(wave):
		hud.show_banner("WARNING\n%s" % sector.boss_name.to_upper())
		AudioManager.play(&"warning")
		HapticsManager.play(&"medium")


func _on_wave_cleared(_wave: int) -> void:
	_add_run_cores(wave_clear_core_bonus)


func _on_enemy_spawned(enemy: Enemy) -> void:
	enemy.died.connect(_on_enemy_died)
	enemy.hit_station.connect(_on_enemy_hit_station)
	enemy.shot_fired.connect(_on_enemy_shot_fired)
	enemy.damaged.connect(_on_enemy_damaged.bind(enemy))
	var mine := enemy as LeechMine
	if mine != null:
		mine.detonated.connect(_on_mine_detonated)
	var sniper := enemy as SniperPod
	if sniper != null:
		sniper.aim_started.connect(AudioManager.play.bind(&"warning", -6.0))


## A leech mine reached the station: big blast, heavy shake. (Its damage arrives via hit_station.)
func _on_mine_detonated(at: Vector2) -> void:
	vfx.explosion(at, Color(1.0, 0.3, 0.2), 90.0)
	vfx.emp_blast(at, Color(1.0, 0.3, 0.2))
	AudioManager.play(&"hurt", 2.0)
	HapticsManager.play(&"heavy")
	_shake(shake_station_hit)


func _on_boss_spawned(boss: SectorBoss) -> void:
	hud.show_boss(boss.display_name, boss.health, boss.max_hp)
	boss.health_changed.connect(_on_boss_health_changed)
	boss.beam_blocked.connect(_on_boss_beam_blocked)
	boss.attack_telegraphed.connect(func(_kind: StringName) -> void: AudioManager.play(&"warning"))


func _on_enemy_died(enemy: Enemy) -> void:
	vfx.explosion(enemy.global_position, enemy.vfx_color, enemy.hit_radius)
	AudioManager.play(&"pop")
	var boss := enemy as SectorBoss
	if boss != null:
		_on_boss_defeated(boss)
		return
	if enemy is SwarmDrone:
		RetentionManager.report(&"drones_destroyed")
	elif enemy is MeteorChunk:
		RetentionManager.report(&"meteors_destroyed")
	elif enemy is SniperPod:
		RetentionManager.report(&"snipers_destroyed")
	_spawn_shard(enemy.global_position, xp_per_shard, _roll_core_value(), 60.0, 160.0)


func _on_enemy_hit_station(_enemy: Enemy, damage: float) -> void:
	station.take_damage(damage)


func _on_enemy_shot_fired(origin: Vector2, direction: Vector2, damage: float, speed: float, kind: StringName) -> void:
	var shot := ENEMY_PROJECTILE_SCENE.instantiate() as EnemyProjectile
	shot.setup(station, direction, damage, speed, kind)
	shot.hit_station.connect(station.take_damage)
	entities.add_child(shot)
	shot.global_position = origin


func _on_enemy_damaged(amount: float, at: Vector2, enemy: Enemy) -> void:
	var color: Color = Color(1.0, 0.85, 0.3) if enemy is SectorBoss else Color.TRANSPARENT
	floating_text.spawn_damage(amount, at, color)


func _on_boss_health_changed(current: float, maximum: float) -> void:
	hud.set_boss_health(current, maximum)
	var now: int = Time.get_ticks_msec()
	if now - _last_boss_shake_msec >= 100:
		_last_boss_shake_msec = now
		_shake(shake_boss_hit)


func _on_boss_beam_blocked(point: Vector2) -> void:
	vfx.shield_sparks(point, (point - ring.global_position).normalized(), Color(1.0, 0.4, 0.5))
	controller.add_charge(beam_block_charge)
	AudioManager.play(&"block", -4.0)


func _on_boss_defeated(boss: SectorBoss) -> void:
	_bosses_defeated += 1
	_boss_wave_done = spawner.wave
	RetentionManager.report(&"bosses_defeated")
	hud.hide_boss()
	hud.show_banner("GUARDIAN DESTROYED", Color(1.0, 0.85, 0.3))
	HapticsManager.play(&"success")
	_shake(shake_boss_death)
	# Its remaining shots would only be unfair after the kill.
	get_tree().call_group(&"enemy_projectiles", &"emp_hit")
	var count: int = boss_cluster_base + boss_cluster_per_boss * (_bosses_defeated - 1)
	var cores: int = sector.core_value_for(spawner.wave)
	for i: int in count:
		_spawn_shard(boss.global_position, boss_shard_xp, cores, 120.0, 420.0)
	for i: int in 3:
		vfx.explosion(boss.global_position + Vector2.from_angle(randf() * TAU) * 60.0, boss.vfx_color, boss.hit_radius)


# --- Shards, XP and the upgrade draft ---------------------------------------------------

## Adds Tech Cores to the run total, applying the sector's multiplier (Solar Flare pays 2x).
## `count_for_missions` is true for real pickups, not flat bonuses.
func _add_run_cores(amount: int, count_for_missions: bool = false) -> void:
	if amount <= 0:
		return
	if count_for_missions:
		RetentionManager.report(&"cores_collected", amount)
	_run_tech_cores += roundi(float(amount) * sector.tech_core_mult)
	hud.set_tech_cores(_run_tech_cores)


## Tech Core value of a normal drop: 0 (plain XP shard) or the sector's core value.
func _roll_core_value() -> int:
	if randf() < sector.core_chance_for(maxi(1, spawner.wave)):
		return sector.core_value_for(maxi(1, spawner.wave))
	return 0


func _spawn_shard(at: Vector2, xp: int, cores: int, burst_min: float, burst_max: float) -> void:
	var shard := ENERGY_SHARD_SCENE.instantiate() as EnergyShard
	var burst: Vector2 = Vector2.from_angle(randf() * TAU) * randf_range(burst_min, burst_max)
	shard.setup(station, xp, cores, burst)
	shard.magnet_range = _magnet_range
	shard.collected.connect(_on_shard_collected)
	entities.add_child(shard)
	shard.global_position = at


func _on_shard_collected(xp: int, cores: int) -> void:
	AudioManager.play_pickup()
	_xp += xp
	hud.set_xp(_xp, _xp_to_next, _level)
	_add_run_cores(cores, true)
	_check_level_up()


## Spends a full XP bar on a level and opens the draft. Leftover XP carries over, and the
## next threshold is raised. Re-entered after each pick in case the bar filled twice.
func _check_level_up() -> void:
	if _drafting or _game_over or _xp < _xp_to_next:
		return
	_xp -= _xp_to_next
	_level += 1
	_xp_to_next = ceili(float(_xp_to_next) * level_xp_growth)
	hud.set_xp(_xp, _xp_to_next, _level)
	_open_draft()


func _open_draft() -> void:
	HapticsManager.play(&"success")
	var choices: Array[WeaponData] = weapons.roll_choices(DRAFT_CHOICES)
	if choices.is_empty():
		# Everything is maxed: pay out as hull instead of an empty menu.
		station.repair(FALLBACK_REPAIR)
		_check_level_up()
		return
	_drafting = true
	controller.enabled = false
	get_tree().paused = true
	AudioManager.play(&"level_up")
	draft.show_choices(choices, weapons.levels, _level)


func _on_reroll_requested() -> void:
	if _pending_ad != &"":
		return
	_pending_ad = MonetizationManager.PLACEMENT_REROLL
	draft.set_reroll_busy(true)
	MonetizationManager.show_rewarded(MonetizationManager.PLACEMENT_REROLL)


func _on_card_selected(data: WeaponData) -> void:
	weapons.apply_upgrade(data)
	draft.close()
	_drafting = false
	controller.enabled = true
	get_tree().paused = false
	_check_level_up()


func _on_weapon_added(data: WeaponData, weapon: Weapon) -> void:
	if data.fire_sound != &"":
		weapon.fired.connect(AudioManager.play.bind(data.fire_sound))


# --- Shield, EMP, station damage --------------------------------------------------------

func _on_shield_blocked(point: Vector2, outward: Vector2) -> void:
	vfx.shield_sparks(point, outward)
	AudioManager.play(&"block")
	HapticsManager.play(&"tick")


## Mission stats: enemy shots stopped by the shield (rams don't count).
func _on_shot_blocked(kind: StringName) -> void:
	if kind == &"contact":
		return
	RetentionManager.report(&"shots_blocked")
	if kind == &"sniper":
		RetentionManager.report(&"snipers_blocked")


func _on_emp_triggered() -> void:
	RetentionManager.report(&"emp_used")
	_fire_emp()


## The screen-clearing shockwave, also used for free by the revive.
func _fire_emp() -> void:
	var wave := EMP_SHOCKWAVE_SCENE.instantiate() as EmpShockwave
	add_child(wave)
	wave.global_position = station.global_position
	vfx.emp_blast(station.global_position)
	AudioManager.play(&"emp")
	HapticsManager.play(&"heavy")
	_shake(shake_emp)


func _on_station_damaged(amount: float) -> void:
	_shake(shake_station_hit + amount * shake_per_damage)
	AudioManager.play(&"hurt")
	# A graze is a light tap; losing a fifth of the hull in one hit is a heavy thump.
	HapticsManager.play_scaled(amount / (station.max_hull * 0.2))


# --- Rewarded ads: re-roll, revive, 2x cores --------------------------------------------

func _on_ad_completed(placement: StringName) -> void:
	if placement != _pending_ad:
		return
	_pending_ad = &""
	match placement:
		MonetizationManager.PLACEMENT_REROLL:
			draft.set_reroll_busy(false)
			draft.show_choices(weapons.roll_choices(DRAFT_CHOICES), weapons.levels, _level)
		MonetizationManager.PLACEMENT_REVIVE:
			_ad_revive_used = true
			hud.set_offers_busy(false)
			_revive()
		MonetizationManager.PLACEMENT_DOUBLE_CORES:
			_ad_doubled = true
			hud.set_offers_busy(false)
			_sync_pending_run()
			_refresh_offers()


func _on_ad_failed(placement: StringName, _reason: String) -> void:
	if placement != _pending_ad:
		return
	_pending_ad = &""
	draft.set_reroll_busy(false)
	hud.set_offers_busy(false)
	_refresh_offers()


func _request_game_over_ad(placement: StringName) -> void:
	if _pending_ad != &"" or not _game_over:
		return
	_pending_ad = placement
	hud.set_offers_busy(true)
	MonetizationManager.show_rewarded(placement)


func _on_revive_ad_requested() -> void:
	if _ad_revive_used or not _can_offer_revive():
		return
	_request_game_over_ad(MonetizationManager.PLACEMENT_REVIVE)


func _on_revive_gems_requested() -> void:
	if _pending_ad != &"" or not _game_over or not _can_offer_revive() or _gem_revives >= max_gem_revives:
		return
	if not GameState.spend_gems(revive_gem_cost):
		return
	_gem_revives += 1
	SaveManager.save_game()
	_revive()


func _on_double_cores_requested() -> void:
	if _ad_doubled or _run_tech_cores <= 0:
		return
	_request_game_over_ad(MonetizationManager.PLACEMENT_DOUBLE_CORES)


func _can_offer_revive() -> bool:
	return _game_over and not _victory and spawner.wave >= revive_min_wave


## Brings the station back at part hull with a short grace period and a free EMP, then carries on.
func _revive() -> void:
	_game_over = false
	_victory = false
	GameState.saved_run = {}
	hud.hide_game_over()
	get_tree().paused = false
	station.revive(revive_hull_fraction)
	controller.enabled = true
	get_tree().call_group(&"enemy_projectiles", &"emp_hit")
	_fire_emp()
	spawner.resume()
	hud.show_banner("SYSTEMS RESTORED", Color(0.3, 1.0, 0.8))


## Tech Cores that will be banked for this run before the Hangar's Core Salvage bonus.
func _final_run_cores() -> int:
	return _run_tech_cores * 2 if _ad_doubled else _run_tech_cores


func _refresh_offers() -> void:
	var offer_revive: bool = _can_offer_revive()
	var gem_cost: int = revive_gem_cost if offer_revive and _gem_revives < max_gem_revives else 0
	hud.update_summary(_run_tech_cores, GameState.preview_core_reward(_final_run_cores()), _ad_doubled)
	hud.set_game_over_offers(
			offer_revive and not _ad_revive_used,
			gem_cost,
			GameState.gems >= gem_cost,
			_run_tech_cores > 0 and not _ad_doubled)


# --- Run end ----------------------------------------------------------------------------

func _on_station_destroyed() -> void:
	if _game_over:
		return
	_end_run(false)


func _on_sector_cleared() -> void:
	if _game_over:
		return
	# Campaign clears unlock the next sector and Endless Mode for this one. Event sectors (id 0)
	# and endless runs don't progress the campaign.
	var note: String = ""
	if sector.sector_id > 0 and not sector.is_endless():
		var unlocked: int = GameState.complete_sector(sector.sector_id)
		note = "SECTOR %d UNLOCKED" % unlocked if unlocked > 0 else "ENDLESS MODE UNLOCKED"
		if unlocked > 0:
			note += "\nENDLESS MODE UNLOCKED FOR SECTOR %d" % sector.sector_id
	_add_run_cores(sector.victory_core_bonus)
	_end_run(true, note)


func _end_run(victory: bool, note: String = "") -> void:
	HapticsManager.play(&"success" if victory else &"failure")
	_game_over = true
	_victory = victory
	controller.enabled = false
	spawner.stop()
	hud.show_game_over(spawner.wave, _run_tech_cores, GameState.preview_core_reward(_run_tech_cores), victory, note)
	_refresh_offers()
	_sync_pending_run()
	# HUD runs in PROCESS_MODE_ALWAYS, so the overlay stays interactive while the world freezes.
	get_tree().paused = true


## The run is over but its cores aren't banked until the player picks Restart or Hangar. Keep
## them in the save as a "finished" run so closing the app on the results screen loses nothing:
## SaveManager pays them out on the next launch.
func _sync_pending_run() -> void:
	GameState.saved_run = {"finished": true, "run_cores": _final_run_cores()}
	SaveManager.save_game()


## Pausing is allowed while the battle is live: not on the results screen, not during the
## upgrade draft (it has its own pause) and not if the tree is already paused.
func _can_pause() -> bool:
	return not _game_over and not _drafting and not get_tree().paused


func _on_pause_requested() -> void:
	if not _can_pause():
		return
	controller.enabled = false   # the dial and EMP read raw input, which ignores pausing
	get_tree().paused = true
	var progress: String = "WAVE %d / %d" % [maxi(1, spawner.wave), sector.total_waves] if not sector.is_endless() else "WAVE %d" % maxi(1, spawner.wave)
	hud.show_pause("%s  -  %s\n%s" % [sector.launch_label(), sector.sector_name.to_upper(), progress],
			"Restarting or quitting ends this run and banks %d Tech Cores." % GameState.preview_core_reward(_final_run_cores()))


func _on_resume_requested() -> void:
	if not hud.is_pause_open():
		return
	hud.hide_pause()
	controller.enabled = true
	get_tree().paused = false


func _on_restart_requested() -> void:
	_bank_run()
	get_tree().reload_current_scene()


func _on_hangar_requested() -> void:
	_bank_run()
	get_tree().change_scene_to_file(ScenePaths.HANGAR)


func _bank_run() -> void:
	GameState.bank_run_rewards(_final_run_cores())
	if sector.is_endless() and sector.sector_id > 0:
		GameState.record_endless_wave(sector.sector_id, spawner.wave)
	if GameState.active_event != null:
		RetentionManager.finish_event_run(spawner.wave, _victory)
	GameState.saved_run = {}
	SaveManager.save_game()
	get_tree().paused = false


# --- Mid-run save and resume ------------------------------------------------------------

## Writes the unfinished run into the save. Enemies in flight aren't stored: a resumed run
## replays the wave it was in (or starts the next one) with everything else as it was.
func save_run_state() -> void:
	if not _game_over and (spawner.wave > 0 or _run_tech_cores > 0):
		GameState.saved_run = capture_run_state()
	SaveManager.save_game()


func capture_run_state() -> Dictionary:
	var levels: Dictionary = {}
	for id: Variant in weapons.levels:
		levels[String(id)] = int(weapons.levels[id])
	var boss_done: bool = spawner.wave > 0 and _boss_wave_done == spawner.wave
	return {
		"sector_id": sector.sector_id,
		"endless": sector.is_endless(),
		"event": String(GameState.active_event.id) if GameState.active_event != null else "",
		"wave": spawner.resume_wave(boss_done),
		"run_cores": _run_tech_cores,
		"xp": _xp,
		"xp_to_next": _xp_to_next,
		"level": _level,
		"hull": station.hull,
		"levels": levels,
		"bosses_defeated": _bosses_defeated,
		"ad_revive_used": _ad_revive_used,
		"gem_revives": _gem_revives,
		"pending_draft": _drafting,
	}


## Puts a captured run back. Returns the wave to start from.
func _restore_run_state(snapshot: Dictionary) -> int:
	_run_tech_cores = int(snapshot.get("run_cores", 0))
	_xp_to_next = maxi(1, int(snapshot.get("xp_to_next", first_level_xp)))
	_xp = int(snapshot.get("xp", 0))
	_level = maxi(1, int(snapshot.get("level", 1)))
	_bosses_defeated = int(snapshot.get("bosses_defeated", 0))
	_ad_revive_used = bool(snapshot.get("ad_revive_used", false))
	_gem_revives = int(snapshot.get("gem_revives", 0))
	var saved_levels: Variant = snapshot.get("levels", {})
	if saved_levels is Dictionary:
		weapons.restore_levels(saved_levels as Dictionary)
	station.set_hull(float(snapshot.get("hull", station.max_hull)))
	return maxi(1, int(snapshot.get("wave", 1)))
