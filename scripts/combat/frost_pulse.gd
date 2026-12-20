class_name FrostPulse
extends Weapon
## Every few seconds releases an expanding FrostRing from the station that slows enemies.
## Waits until an enemy is within reach so pulses are never wasted. Mounted on the station.

const RING_SCENE: PackedScene = preload("res://scenes/weapons/frost_ring.tscn")

@export var base_interval: float = 6.0
@export var interval_reduction_per_level: float = 0.7
@export var base_radius: float = 420.0
@export var radius_per_level: float = 40.0
## Enemy speed multiplier while chilled (lower = slower).
@export var base_slow: float = 0.55
@export var slow_per_level: float = 0.05
@export var base_chill_time: float = 2.0
@export var chill_time_per_level: float = 0.5

var _timer: float = 1.5


func _physics_process(delta: float) -> void:
	if not is_active():
		return
	_timer -= delta
	if _timer > 0.0:
		return
	var radius: float = _radius()
	var screen: Rect2 = get_viewport().get_visible_rect()
	if Weapon.nearest_enemy(get_tree(), global_position, radius, screen) == null:
		_timer = 0.25
		return
	_timer = base_interval - interval_reduction_per_level * float(level - 1)
	fired.emit()
	var ring := RING_SCENE.instantiate() as FrostRing
	ring.setup(
		radius,
		maxf(0.2, base_slow - slow_per_level * float(level - 1)),
		base_chill_time + chill_time_per_level * float(level - 1))
	projectile_parent.add_child(ring)
	ring.global_position = global_position


func _radius() -> float:
	return base_radius + radius_per_level * float(level - 1)
