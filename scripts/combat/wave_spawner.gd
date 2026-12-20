class_name WaveSpawner
extends Node
## Spawns enemies just outside the screen edges, wave after wave, as described by a SectorData:
## which catalog enemies it allows (by name, with per-wave caps), a boss every few waves, the
## HP/speed/spawn-rate multipliers and its hazard (meteor storm or gravity well). A wave ends when every spawned enemy has left the tree (killed,
## blocked or crashed), including meteor fragments created mid-wave.
## Driven from _process as a small state machine so pausing/freeing the scene is safe.
##
## Spawn pacing (shared by all sectors):
##   spawn rate    = base * spawn_rate_growth ^ (wave - 1)   (interval shrinks to a floor)
##   spawns/wave   = first_wave_size + wave_size_growth * (wave - 1)

signal wave_started(wave: int)
signal wave_cleared(wave: int)
signal enemy_spawned(enemy: Enemy)
signal boss_spawned(boss: SectorBoss)
## The last wave of a finite sector was cleared.
signal sector_cleared

enum State { IDLE, INTERMISSION, SPAWNING, CLEARING }

@export var sector: SectorData
## Every enemy type the game has; a sector enables some of them by name (enabled_enemies).
@export var enemy_catalog: Array[EnemySpawnData] = []
@export var first_wave_size: int = 6
@export var wave_size_growth: int = 3
@export var max_wave_size: int = 80
@export var spawn_interval: float = 0.8
@export var min_spawn_interval: float = 0.15
@export var spawn_rate_growth: float = 1.08
@export var start_delay: float = 1.5
@export var wave_pause: float = 2.5
@export var spawn_margin: float = 80.0
## On boss waves the escort is this fraction of a normal wave.
@export var boss_escort_fraction: float = 0.5

var wave: int = 0

var _state: State = State.IDLE
var _timer: float = 0.0
var _to_spawn: int = 0
var _alive: int = 0
var _target: Station
var _container: Node
var _spawned_this_wave: Dictionary = {}
var _resume_state: State = State.INTERMISSION
var _storm_timer: float = 0.0


## `container` receives the enemies (so they render above the station).
## `first_wave` lets a saved run pick up where it left off.
func start(target: Station, container: Node, p_sector: SectorData = null, first_wave: int = 1) -> void:
	if p_sector != null:
		sector = p_sector
	assert(sector != null, "WaveSpawner needs a SectorData")
	_target = target
	_container = container
	_storm_timer = sector.storm_interval
	if not [SectorData.HAZARD_NONE, SectorData.HAZARD_METEOR_STORM, SectorData.HAZARD_GRAVITY_PULL].has(sector.hazard_type):
		push_warning("WaveSpawner: unknown hazard_type \"%s\" in sector %d" % [sector.hazard_type, sector.sector_id])
	wave = maxi(0, first_wave - 1)
	_state = State.INTERMISSION
	_timer = start_delay


## Freezes spawning (game over). resume() continues from the same point.
func stop() -> void:
	if _state != State.IDLE:
		_resume_state = _state
	_state = State.IDLE


## Continues after stop() (the revive). Gives the player a short breather first.
func resume(breather: float = 1.5) -> void:
	if _state != State.IDLE:
		return
	_state = _resume_state
	if _state == State.INTERMISSION:
		_timer = maxf(_timer, breather)


## The wave a saved run should restart at: a wave in progress is replayed from its start,
## and between waves the next one begins.
func resume_wave(boss_already_beaten: bool = false) -> int:
	var in_progress: bool = _state == State.SPAWNING or _state == State.CLEARING
	if _state == State.IDLE:
		in_progress = _resume_state == State.SPAWNING or _resume_state == State.CLEARING
	if in_progress and not boss_already_beaten:
		return maxi(1, wave)
	return wave + 1


func health_scale_for(wave_number: int) -> float:
	return sector.health_scale_for(wave_number)


func speed_scale_for(wave_number: int) -> float:
	return sector.speed_scale_for(wave_number)


## Seconds between spawns in `wave_number`.
func interval_for(wave_number: int) -> float:
	return maxf(min_spawn_interval, spawn_interval / pow(spawn_rate_growth, float(wave_number - 1)) / sector.spawn_rate_mult)


func spawn_count_for(wave_number: int) -> int:
	return mini(first_wave_size + wave_size_growth * (wave_number - 1), max_wave_size)


func _process(delta: float) -> void:
	match _state:
		State.INTERMISSION:
			_timer -= delta
			if _timer <= 0.0:
				_begin_wave()
		State.SPAWNING:
			_tick_storm(delta)
			_timer -= delta
			while _timer <= 0.0 and _to_spawn > 0:
				_spawn_from_table()
				_to_spawn -= 1
				_timer += interval_for(wave)
			if _to_spawn <= 0:
				_state = State.CLEARING
		State.CLEARING:
			if _alive <= 0:
				wave_cleared.emit(wave)
				if not sector.is_endless() and wave >= sector.total_waves:
					_state = State.IDLE
					sector_cleared.emit()
				else:
					_state = State.INTERMISSION
					_timer = wave_pause / sector.spawn_rate_mult


func _begin_wave() -> void:
	wave += 1
	_spawned_this_wave.clear()
	_to_spawn = spawn_count_for(wave)
	_timer = 0.0
	_state = State.SPAWNING
	wave_started.emit(wave)
	if sector.is_boss_wave(wave):
		_to_spawn = maxi(3, roundi(float(_to_spawn) * boss_escort_fraction))
		_spawn_boss()


func _spawn_boss() -> void:
	var boss := sector.boss_scene.instantiate() as SectorBoss
	boss.setup(_target, health_scale_for(wave), speed_scale_for(wave))
	if sector.boss_name != "":
		boss.display_name = sector.boss_name.to_upper()
	_container.add_child(boss)
	var screen: Rect2 = get_viewport().get_visible_rect()
	boss.global_position = Vector2(screen.get_center().x, screen.position.y - 160.0)
	_register(boss)
	boss_spawned.emit(boss)


func _spawn_from_table() -> void:
	var entry: EnemySpawnData = _pick_entry()
	if entry == null:
		return
	_spawned_this_wave[entry] = int(_spawned_this_wave.get(entry, 0)) + 1
	var enemy := entry.scene.instantiate() as Enemy
	_setup_enemy(enemy, health_scale_for(wave), speed_scale_for(wave))
	_container.add_child(enemy)
	enemy.global_position = _random_edge_position()
	_register(enemy)


## Weighted pick among rows that are unlocked this wave and under their per-wave cap.
func _pick_entry() -> EnemySpawnData:
	var eligible: Array[EnemySpawnData] = []
	var total_weight: float = 0.0
	for entry: EnemySpawnData in enemy_catalog:
		if not sector.enabled_enemies.has(entry.enemy_name) or wave < entry.min_wave:
			continue
		var cap: int = entry.cap_for(sector.is_endless())
		if cap > 0 and int(_spawned_this_wave.get(entry, 0)) >= cap:
			continue
		eligible.append(entry)
		total_weight += entry.weight
	if eligible.is_empty():
		return null
	var roll: float = randf() * total_weight
	for entry: EnemySpawnData in eligible:
		roll -= entry.weight
		if roll <= 0.0:
			return entry
	return eligible[eligible.size() - 1]


## Hands an enemy its scaling and the sector hazard that affects it. Call before add_child.
func _setup_enemy(enemy: Enemy, p_health_scale: float, p_speed_scale: float) -> void:
	enemy.setup(_target, p_health_scale, p_speed_scale)
	if sector.has_hazard(SectorData.HAZARD_GRAVITY_PULL):
		enemy.set_gravity(sector.gravity_strength, sector.gravity_range)


## Meteor storm: while a wave is still spawning, rocks also fall in from above on their own clock.
func _tick_storm(delta: float) -> void:
	if not sector.has_hazard(SectorData.HAZARD_METEOR_STORM):
		return
	_storm_timer -= delta
	if _storm_timer > 0.0:
		return
	_storm_timer = sector.storm_interval / sector.spawn_rate_mult
	var meteor: EnemySpawnData = _find_entry("MeteorChunk")
	if meteor == null:
		return
	var rock := meteor.scene.instantiate() as Enemy
	_setup_enemy(rock, health_scale_for(wave), speed_scale_for(wave))
	_container.add_child(rock)
	var rect: Rect2 = get_viewport().get_visible_rect().grow(spawn_margin)
	rock.global_position = Vector2(randf_range(rect.position.x, rect.end.x), rect.position.y)
	_register(rock)


func _find_entry(enemy_name: String) -> EnemySpawnData:
	for entry: EnemySpawnData in enemy_catalog:
		if entry.enemy_name == enemy_name:
			return entry
	return null


## Counts the enemy toward the wave and announces it.
func _register(enemy: Enemy) -> void:
	_alive += 1
	enemy.tree_exiting.connect(_on_enemy_gone, CONNECT_ONE_SHOT)
	var meteor := enemy as MeteorChunk
	if meteor != null:
		meteor.split_requested.connect(_on_meteor_split)
	enemy_spawned.emit(enemy)


func _on_enemy_gone() -> void:
	_alive = maxi(0, _alive - 1)


func _on_meteor_split(chunk: MeteorChunk, count: int) -> void:
	var scene := load(chunk.scene_file_path) as PackedScene
	var origin: Vector2 = chunk.global_position
	for i: int in count:
		var fragment := scene.instantiate() as MeteorChunk
		_setup_enemy(fragment, chunk.health_scale, chunk.speed_scale)
		fragment.make_fragment()
		_container.add_child(fragment)
		var angle: float = TAU * (float(i) / float(count)) + randf() * 0.6
		fragment.global_position = origin + Vector2.from_angle(angle) * 36.0
		_register(fragment)


func _random_edge_position() -> Vector2:
	var rect: Rect2 = get_viewport().get_visible_rect().grow(spawn_margin)
	match randi() % 4:
		0:
			return Vector2(randf_range(rect.position.x, rect.end.x), rect.position.y)
		1:
			return Vector2(randf_range(rect.position.x, rect.end.x), rect.end.y)
		2:
			return Vector2(rect.position.x, randf_range(rect.position.y, rect.end.y))
		_:
			return Vector2(rect.end.x, randf_range(rect.position.y, rect.end.y))
