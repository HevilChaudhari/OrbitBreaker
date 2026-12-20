class_name SwarmDrone
extends Enemy
## Basic enemy. Flies straight at the station, firing the odd shot on the way in.

@export var speed: float = 130.0
@export var shot_damage: float = 5.0
@export var fire_interval_range: Vector2 = Vector2(2.0, 4.5)
## Drones stop firing once closer than this, so shots never spawn inside the shield.
@export var min_shoot_distance: float = 420.0

var _fire_timer: float = 0.0


func _ready() -> void:
	super()
	_fire_timer = randf_range(fire_interval_range.x, fire_interval_range.y)


func _behave(delta: float) -> void:
	if _crashed_into_station():
		return
	var to_target: Vector2 = _target.global_position - global_position
	var dist: float = to_target.length()
	var dir: Vector2 = to_target / maxf(dist, 0.001)
	global_position += dir * speed * _speed_factor() * delta
	rotation = dir.angle()

	_fire_timer -= delta
	if _fire_timer <= 0.0:
		_fire_timer = randf_range(fire_interval_range.x, fire_interval_range.y)
		if dist > min_shoot_distance:
			shot_fired.emit(global_position, dir, shot_damage, 420.0, &"standard")
