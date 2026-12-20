class_name TwinLaserTurret
extends Weapon
## Auto-firing turret on the ring. Aims at the nearest on-screen enemy and fires a bolt
## from each muzzle.

const BOLT_SCENE: PackedScene = preload("res://scenes/entities/laser_bolt.tscn")

@export var base_damage: float = 1.0
@export var damage_per_level: float = 0.3
## Volleys per second (each volley is two bolts).
@export var base_fire_rate: float = 2.5
@export var fire_rate_per_level: float = 0.4
@export var max_range: float = 1200.0
@export var turn_speed: float = 14.0
@export var aim_tolerance_degrees: float = 6.0

var _damage: float = 1.0
var _fire_rate: float = 2.5
var _cooldown: float = 0.0

@onready var _barrel: Node2D = $Barrel
@onready var _muzzles: Array[Marker2D] = [$Barrel/MuzzleLeft, $Barrel/MuzzleRight]


func _on_level_changed() -> void:
	_damage = base_damage * (1.0 + damage_per_level * float(level - 1))
	_fire_rate = base_fire_rate + fire_rate_per_level * float(level - 1)


func _physics_process(delta: float) -> void:
	if not is_active():
		return
	_cooldown = maxf(0.0, _cooldown - delta)
	var target: Enemy = Weapon.nearest_enemy(get_tree(), global_position, max_range, get_viewport().get_visible_rect())
	if target == null:
		return

	var desired: float = (target.global_position - global_position).angle()
	_barrel.global_rotation = lerp_angle(_barrel.global_rotation, desired, 1.0 - exp(-turn_speed * delta))

	var aimed: bool = absf(angle_difference(_barrel.global_rotation, desired)) <= deg_to_rad(aim_tolerance_degrees)
	if _cooldown <= 0.0 and aimed:
		_fire()


func _fire() -> void:
	_cooldown = 1.0 / _fire_rate
	fired.emit()
	var direction: Vector2 = Vector2.from_angle(_barrel.global_rotation)
	for muzzle: Marker2D in _muzzles:
		var bolt := BOLT_SCENE.instantiate() as LaserBolt
		bolt.setup(direction, scaled_damage(_damage))
		projectile_parent.add_child(bolt)
		bolt.global_position = muzzle.global_position
