class_name EnemyProjectile
extends Node2D
## Shot fired by enemies. Blockable by the shield arc (which charges the EMP).
## `kind` selects the look: standard (orange), sniper (long red streak), boss (large magenta).

signal hit_station(damage: float)

@export var speed: float = 420.0
@export var damage: float = 5.0
@export var hit_radius: float = 10.0
@export var lifetime: float = 8.0
@export var emp_charge_value: float = 8.0

var _target: Station
var _direction: Vector2 = Vector2.DOWN
var _kind: StringName = &"standard"
var _dead: bool = false

@onready var _orb: Polygon2D = $Orb
@onready var _glow: Polygon2D = $Glow


func _ready() -> void:
	add_to_group(&"enemy_projectiles")
	add_to_group(&"shield_blockable")
	apply_kind(_kind)


## Call before adding to the tree.
func setup(target: Station, direction: Vector2, shot_damage: float, shot_speed: float = 420.0, kind: StringName = &"standard") -> void:
	_target = target
	_direction = direction.normalized()
	damage = shot_damage
	speed = shot_speed
	_kind = kind
	rotation = _direction.angle()


## Lets the shield report what it stopped (for missions).
func get_block_kind() -> StringName:
	return _kind


func apply_kind(kind: StringName) -> void:
	match kind:
		&"sniper":
			_orb.color = Color(1.0, 0.2, 0.2)
			_glow.color = Color(1.0, 0.1, 0.1, 0.35)
			scale = Vector2(2.4, 0.7)
			emp_charge_value = 18.0
		&"boss":
			_orb.color = Color(1.0, 0.3, 0.8)
			_glow.color = Color(1.0, 0.2, 0.7, 0.35)
			scale = Vector2(1.3, 1.3)
			emp_charge_value = 6.0
		_:
			pass


func _process(delta: float) -> void:
	if _dead or _target == null:
		return
	global_position += _direction * speed * delta
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()
		return
	if global_position.distance_to(_target.global_position) <= _target.radius + hit_radius:
		_dead = true
		hit_station.emit(damage)
		queue_free()


func get_hit_radius() -> float:
	return hit_radius * maxf(scale.x, scale.y)


func emp_hit() -> void:
	_dead = true
	queue_free()


func on_shield_block() -> void:
	_dead = true
	queue_free()
