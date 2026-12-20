class_name SectorBoss
extends Enemy
## Large multi-HP guardian that parks above the station and alternates two telegraphed attacks:
##   * Laser sweep: a thin red line shows where the beam starts, then a thick beam sweeps across
##     the station. The shield arc can intercept it (OrbitalRing.intercept_ray).
##   * Burst: a fan of shots, with a line for each shot shown beforehand.
## Below `enraged_health_fraction` it attacks faster and fires wider bursts.
## It can't be swatted by the shield or slowed, and the EMP only chips it.

signal attack_telegraphed(kind: StringName)
## A sweep beam is being stopped by the shield at `point` (throttled).
signal beam_blocked(point: Vector2)

enum State { ENTERING, IDLE, SWEEP_AIM, SWEEP, BURST_AIM }

const BEAM_LENGTH := 2600.0
const AIM_LINE_LENGTH := 1500.0
const BEAM_TICK := 0.2

@export var display_name: String = "SECTOR GUARDIAN"
@export var hold_distance: float = 380.0
## Keeps the boss below the top HUD bar.
@export var min_hold_y: float = 400.0
@export var move_speed: float = 220.0
@export var drift_amplitude: float = 150.0
@export var drift_speed: float = 0.6
@export var attack_interval: float = 2.2
@export var enraged_health_fraction: float = 0.5
## Fraction of max HP one EMP shockwave removes.
@export var emp_damage_fraction: float = 0.2

@export_group("Sweep")
@export var sweep_telegraph_time: float = 1.2
@export var sweep_duration: float = 1.8
@export var sweep_arc_degrees: float = 130.0
@export var beam_width: float = 26.0
@export var beam_dps: float = 24.0

@export_group("Burst")
@export var burst_telegraph_time: float = 0.8
@export var burst_count: int = 7
@export var burst_spread_degrees: float = 60.0
@export var burst_damage: float = 7.0
@export var burst_speed: float = 520.0

var _state: State = State.ENTERING
var _state_time: float = 0.0
var _attack_index: int = 0
var _drift_time: float = 0.0
var _hold_point: Vector2 = Vector2.ZERO
var _hold_ready: bool = false
var _sweep_from: float = 0.0
var _sweep_to: float = 0.0
var _beam_angle: float = 0.0
var _beam_tick: float = 0.0
var _burst_angles: Array[float] = []
var _ring: OrbitalRing
var _aim_lines: Array[Line2D] = []
var _beam: Line2D
var _beam_core: Line2D

@onready var _core: Node2D = $Core


func _ready() -> void:
	blockable = false
	gravity_affected = false
	super()
	_ring = get_tree().get_first_node_in_group(&"orbital_ring") as OrbitalRing

	_beam = Line2D.new()
	_beam.width = beam_width
	_beam.default_color = Color(1.0, 0.15, 0.3, 0.75)
	_beam.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_beam.end_cap_mode = Line2D.LINE_CAP_ROUND
	_beam.visible = false
	_beam.set_meta(&"no_tint", true)
	add_child(_beam)
	_beam_core = Line2D.new()
	_beam_core.width = beam_width * 0.3
	_beam_core.default_color = Color(1.0, 0.9, 0.9, 1.0)
	_beam.add_child(_beam_core)


func is_enraged() -> bool:
	return health <= max_hp * enraged_health_fraction


## Bosses ignore frost.
func apply_slow(_multiplier: float, _duration: float) -> void:
	pass


## The shockwave only chips the boss instead of killing it outright.
func emp_hit() -> void:
	take_damage(max_hp * emp_damage_fraction)


func _behave(delta: float) -> void:
	if not _hold_ready:
		_compute_hold_point()
	_state_time += delta
	_drift_time += delta
	_core.rotation += delta * (1.4 if is_enraged() else 0.7)

	match _state:
		State.ENTERING:
			var to_hold: Vector2 = _hold_point - global_position
			var step: float = move_speed * delta
			if to_hold.length() <= step:
				global_position = _hold_point
				_enter(State.IDLE)
			else:
				global_position += to_hold.normalized() * step
		State.IDLE:
			_drift()
			if _state_time >= _current_interval():
				_start_next_attack()
		State.SWEEP_AIM:
			_drift()
			var sweep_line: Array[float] = [_sweep_from]
			_show_aim_lines(sweep_line, 0.0)
			if _state_time >= sweep_telegraph_time:
				_hide_aim_lines()
				_beam_angle = _sweep_from
				_beam.visible = true
				_enter(State.SWEEP)
		State.SWEEP:
			_drift()
			var progress: float = clampf(_state_time / sweep_duration, 0.0, 1.0)
			_beam_angle = lerpf(_sweep_from, _sweep_to, progress)
			_update_beam(delta)
			if progress >= 1.0:
				_beam.visible = false
				_enter(State.IDLE)
		State.BURST_AIM:
			_drift()
			_show_aim_lines(_burst_angles, _state_time / burst_telegraph_time)
			if _state_time >= burst_telegraph_time:
				_fire_burst()
				_hide_aim_lines()
				_enter(State.IDLE)


func _compute_hold_point() -> void:
	_hold_point = _target.global_position + Vector2(0.0, -hold_distance)
	_hold_point.y = maxf(_hold_point.y, min_hold_y)
	_hold_ready = true


func _drift() -> void:
	global_position.x = _hold_point.x + sin(_drift_time * drift_speed * TAU * 0.5) * drift_amplitude


func _enter(next: State) -> void:
	_state = next
	_state_time = 0.0


func _current_interval() -> float:
	return attack_interval * (0.65 if is_enraged() else 1.0)


func _angle_to_station() -> float:
	return (_target.global_position - global_position).angle()


func _start_next_attack() -> void:
	# Sweep, burst, burst, sweep ...
	var use_sweep: bool = _attack_index % 3 == 0
	_attack_index += 1
	if use_sweep:
		var sweep_sign: float = 1.0 if randf() < 0.5 else -1.0
		var half_arc: float = deg_to_rad(sweep_arc_degrees) * 0.5
		var base: float = _angle_to_station()
		_sweep_from = base - sweep_sign * half_arc
		_sweep_to = base + sweep_sign * half_arc
		_beam_tick = 0.0
		_enter(State.SWEEP_AIM)
		attack_telegraphed.emit(&"sweep")
	else:
		var count: int = burst_count + (4 if is_enraged() else 0)
		var spread: float = deg_to_rad(burst_spread_degrees) * (1.4 if is_enraged() else 1.0)
		var base_angle: float = _angle_to_station()
		_burst_angles.clear()
		for i: int in count:
			var t: float = 0.5 if count == 1 else float(i) / float(count - 1)
			_burst_angles.append(base_angle + lerpf(-spread * 0.5, spread * 0.5, t))
		_enter(State.BURST_AIM)
		attack_telegraphed.emit(&"burst")


func _fire_burst() -> void:
	for angle: float in _burst_angles:
		var dir: Vector2 = Vector2.from_angle(angle)
		shot_fired.emit(global_position + dir * hit_radius, dir, burst_damage, burst_speed, &"boss")


## Thin red lines along each angle; they brighten as `progress` (0..1) nears 1.
func _show_aim_lines(angles: Array[float], progress: float) -> void:
	while _aim_lines.size() < angles.size():
		var line := Line2D.new()
		line.width = 3.0
		line.set_meta(&"no_tint", true)
		add_child(line)
		_aim_lines.append(line)
	var alpha: float = lerpf(0.35, 1.0, clampf(progress, 0.0, 1.0))
	if progress == 0.0:
		# Sweep telegraph: blink so it reads as a warning rather than a laser.
		alpha = 0.5 + 0.5 * absf(sin(_state_time * 9.0))
	for i: int in _aim_lines.size():
		var line: Line2D = _aim_lines[i]
		line.visible = i < angles.size()
		if line.visible:
			line.points = PackedVector2Array([Vector2.ZERO, Vector2.from_angle(angles[i]) * AIM_LINE_LENGTH])
			line.default_color = Color(1.0, 0.1, 0.15, alpha)


func _hide_aim_lines() -> void:
	for line: Line2D in _aim_lines:
		line.visible = false


## Positions the beam, stops it at the shield if the arc is in the way, and damages the station
## if it gets through.
func _update_beam(delta: float) -> void:
	var dir: Vector2 = Vector2.from_angle(_beam_angle)
	var length: float = BEAM_LENGTH
	var blocked: bool = false
	var hits_station: bool = false

	if _ring != null:
		var t: float = _ring.intercept_ray(global_position, dir)
		if t >= 0.0:
			length = t
			blocked = true
	if not blocked:
		var to_station: Vector2 = _target.global_position - global_position
		var along: float = to_station.dot(dir)
		if along > 0.0 and absf(to_station.cross(dir)) <= _target.radius + beam_width * 0.5:
			hits_station = true
			length = along

	var end: Vector2 = dir * length
	_beam.points = PackedVector2Array([Vector2.ZERO, end])
	_beam_core.points = _beam.points

	_beam_tick += delta
	if _beam_tick >= BEAM_TICK:
		_beam_tick -= BEAM_TICK
		if hits_station:
			hit_station.emit(self, beam_dps * BEAM_TICK)
		elif blocked:
			beam_blocked.emit(global_position + end)


func _pop() -> void:
	_hide_aim_lines()
	_beam.visible = false
	var tween: Tween = create_tween().set_parallel(true)
	tween.tween_property(self, "scale", scale * 1.5, 0.7)
	tween.tween_property(self, "modulate:a", 0.0, 0.7)
	tween.chain().tween_callback(queue_free)
