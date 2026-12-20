class_name EnergyShard
extends Node2D
## Dropped by destroyed enemies. Drifts slowly toward the station and snaps into a
## fast magnet pull once inside magnet_range. Emits collected() on contact.

signal collected(xp: int, cores: int)

const XP_COLOR := Color(0.2, 0.95, 1.0)
const CORE_COLOR := Color(1.0, 0.8, 0.2)

@export var magnet_range: float = 380.0
@export var magnet_acceleration: float = 2800.0
@export var max_speed: float = 1500.0
@export var drift_speed: float = 45.0
@export var lifetime: float = 25.0

var xp_value: int = 10
var core_value: int = 0

var _target: Station
var _velocity: Vector2 = Vector2.ZERO
var _speed: float = 0.0
var _age: float = 0.0
var _magnetized: bool = false

@onready var _visual: Polygon2D = $Visual
@onready var _glow: Polygon2D = $Glow


func _ready() -> void:
	add_to_group(&"shards")
	var color: Color = CORE_COLOR if core_value > 0 else XP_COLOR
	_visual.color = color
	_glow.color = Color(color, 0.3)


func set_magnet_range(value: float) -> void:
	magnet_range = value


## Call before adding to the tree.
func setup(target: Station, xp: int, cores: int, burst_velocity: Vector2) -> void:
	_target = target
	xp_value = xp
	core_value = cores
	_velocity = burst_velocity


func _process(delta: float) -> void:
	if _target == null:
		return
	_age += delta
	rotation += delta * 3.0

	var to_target: Vector2 = _target.global_position - global_position
	var dist: float = to_target.length()
	if dist <= _target.radius + 6.0:
		collected.emit(xp_value, core_value)
		queue_free()
		return

	var dir: Vector2 = to_target / dist
	if not _magnetized and dist <= magnet_range:
		_magnetized = true
		_speed = _velocity.length()

	if _magnetized:
		_speed = minf(_speed + magnet_acceleration * delta, max_speed)
		_velocity = dir * _speed
	else:
		_velocity = _velocity.move_toward(dir * drift_speed, 500.0 * delta)
		_fade_out_near_end()
	global_position += _velocity * delta


func _fade_out_near_end() -> void:
	var remaining: float = lifetime - _age
	if remaining <= 0.0:
		queue_free()
	elif remaining < 4.0:
		modulate.a = 0.4 + 0.6 * absf(sin(_age * 10.0))
