class_name Vfx
extends Node2D
## Pooled one-shot CPUParticles2D bursts (no shaders, no per-burst allocation): enemy explosions,
## shield sparks and the EMP blast. Emitters are created once and reused round-robin.

@export var particles_enabled: bool = true
@export var explosion_pool_size: int = 12
@export var spark_pool_size: int = 8
@export var emp_pool_size: int = 2

@export_group("Explosion")
@export var explosion_amount: int = 14
@export var explosion_lifetime: float = 0.5
@export var explosion_speed: Vector2 = Vector2(140.0, 340.0)

@export_group("Shield sparks")
@export var spark_amount: int = 8
@export var spark_lifetime: float = 0.3
@export var spark_speed: Vector2 = Vector2(200.0, 420.0)
@export var spark_spread_degrees: float = 38.0

@export_group("EMP")
@export var emp_amount: int = 72
@export var emp_lifetime: float = 0.8
@export var emp_speed: Vector2 = Vector2(500.0, 900.0)

var _explosions: Array[CPUParticles2D] = []
var _sparks: Array[CPUParticles2D] = []
var _emps: Array[CPUParticles2D] = []
var _explosion_cursor: int = 0
var _spark_cursor: int = 0
var _emp_cursor: int = 0

var _fade_ramp: Gradient
var _shrink_curve: Curve


func _ready() -> void:
	_fade_ramp = Gradient.new()
	_fade_ramp.set_color(0, Color(1, 1, 1, 1))
	_fade_ramp.set_color(1, Color(1, 1, 1, 0))
	_shrink_curve = Curve.new()
	_shrink_curve.add_point(Vector2(0.0, 1.0))
	_shrink_curve.add_point(Vector2(1.0, 0.0))

	for i: int in explosion_pool_size:
		_explosions.append(_make_emitter(explosion_amount, explosion_lifetime, explosion_speed, 180.0, 3.0, 7.0, 180.0))
	for i: int in spark_pool_size:
		_sparks.append(_make_emitter(spark_amount, spark_lifetime, spark_speed, spark_spread_degrees, 2.5, 5.0, 150.0))
	for i: int in emp_pool_size:
		var emp: CPUParticles2D = _make_emitter(emp_amount, emp_lifetime, emp_speed, 180.0, 4.0, 9.0, 400.0)
		emp.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE_SURFACE
		emp.emission_sphere_radius = 60.0
		_emps.append(emp)


## Enemy destroyed. `radius` scales the particle size.
func explosion(at: Vector2, color: Color, radius: float = 28.0) -> void:
	var emitter: CPUParticles2D = _take(_explosions, _explosion_cursor)
	if emitter == null:
		return
	_explosion_cursor = (_explosion_cursor + 1) % _explosions.size()
	var size_factor: float = clampf(radius / 28.0, 0.6, 3.0)
	emitter.scale_amount_min = 3.0 * size_factor
	emitter.scale_amount_max = 7.0 * size_factor
	_fire(emitter, at, color)


## Shield block. `outward` points away from the station so sparks fly into the field.
func shield_sparks(at: Vector2, outward: Vector2, color: Color = Color(0.5, 1.0, 1.0)) -> void:
	var emitter: CPUParticles2D = _take(_sparks, _spark_cursor)
	if emitter == null:
		return
	_spark_cursor = (_spark_cursor + 1) % _sparks.size()
	emitter.direction = outward
	_fire(emitter, at, color)


func emp_blast(at: Vector2, color: Color = Color(1.0, 0.95, 0.4)) -> void:
	var emitter: CPUParticles2D = _take(_emps, _emp_cursor)
	if emitter == null:
		return
	_emp_cursor = (_emp_cursor + 1) % _emps.size()
	_fire(emitter, at, color)


func _take(pool: Array[CPUParticles2D], cursor: int) -> CPUParticles2D:
	if not particles_enabled or pool.is_empty():
		return null
	return pool[cursor]


func _fire(emitter: CPUParticles2D, at: Vector2, color: Color) -> void:
	emitter.global_position = at
	emitter.color = color
	emitter.restart()


func _make_emitter(amount: int, lifetime: float, speed: Vector2, spread: float, size_min: float, size_max: float, damping: float) -> CPUParticles2D:
	var emitter := CPUParticles2D.new()
	emitter.emitting = false
	emitter.one_shot = true
	emitter.explosiveness = 1.0
	emitter.amount = amount
	emitter.lifetime = lifetime
	emitter.local_coords = false
	emitter.direction = Vector2.UP
	emitter.spread = spread
	emitter.gravity = Vector2.ZERO
	emitter.initial_velocity_min = speed.x
	emitter.initial_velocity_max = speed.y
	emitter.damping_min = damping * 0.7
	emitter.damping_max = damping
	emitter.scale_amount_min = size_min
	emitter.scale_amount_max = size_max
	emitter.scale_amount_curve = _shrink_curve
	emitter.color_ramp = _fade_ramp
	add_child(emitter)
	return emitter
