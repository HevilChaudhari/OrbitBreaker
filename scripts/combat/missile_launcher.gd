class_name MissileLauncher
extends Weapon
## Fires a salvo of homing missiles from the station every few seconds, but only while
## there is something on screen to hit. Mounted on the station.

const MISSILE_SCENE: PackedScene = preload("res://scenes/weapons/homing_missile.tscn")

@export var base_interval: float = 3.2
@export var interval_reduction_per_level: float = 0.35
@export var min_interval: float = 1.2
@export var base_damage: float = 3.0
@export var damage_per_level: float = 1.0
## Angular spread between missiles in one salvo (radians).
@export var salvo_spread: float = 0.5

var _timer: float = 1.0


func _physics_process(delta: float) -> void:
	if not is_active():
		return
	_timer -= delta
	if _timer > 0.0:
		return
	var screen: Rect2 = get_viewport().get_visible_rect()
	if Weapon.nearest_enemy(get_tree(), global_position, INF, screen) == null:
		_timer = 0.25
		return
	_timer = maxf(min_interval, base_interval - interval_reduction_per_level * float(level - 1))
	_fire_salvo()


@warning_ignore("integer_division")
func missiles_per_salvo() -> int:
	return 1 + (level - 1) / 2


func _fire_salvo() -> void:
	fired.emit()
	var count: int = missiles_per_salvo()
	var damage: float = scaled_damage(base_damage + damage_per_level * float(level - 1) * 0.5)
	var base_angle: float = randf() * TAU
	for i: int in count:
		var offset: float = (float(i) - float(count - 1) * 0.5) * salvo_spread
		var missile := MISSILE_SCENE.instantiate() as HomingMissile
		missile.setup(Vector2.from_angle(base_angle + offset), damage)
		projectile_parent.add_child(missile)
		missile.global_position = global_position
