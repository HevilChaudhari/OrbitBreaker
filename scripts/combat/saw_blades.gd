class_name SawBlades
extends Weapon
## Blades orbit outside the ring (so they reach drones before the shield does) and deal
## damage in ticks to every drone they overlap. Mounted on the ring node.

const BLADE_SCENE: PackedScene = preload("res://scenes/weapons/saw_blade.tscn")

@export var orbit_radius: float = 310.0
@export var orbit_speed: float = 2.2
@export var spin_speed: float = 10.0
@export var blade_radius: float = 30.0
@export var base_dps: float = 7.0
@export var dps_per_level: float = 2.0
@export var tick_interval: float = 0.15

var _blades: Array[Node2D] = []
var _orbit_angle: float = 0.0
var _tick: float = 0.0


func _on_level_changed() -> void:
	var wanted: int = level + 1
	while _blades.size() < wanted:
		var blade := BLADE_SCENE.instantiate() as Node2D
		add_child(blade)
		_blades.append(blade)


func _physics_process(delta: float) -> void:
	if level <= 0:
		return
	_orbit_angle += orbit_speed * delta
	var count: int = _blades.size()
	for i: int in count:
		var blade: Node2D = _blades[i]
		blade.position = Vector2.from_angle(_orbit_angle + TAU * float(i) / float(count)) * orbit_radius
		blade.rotation += spin_speed * delta

	_tick += delta
	if _tick >= tick_interval:
		_tick -= tick_interval
		_damage_contacts()


func _damage_contacts() -> void:
	var tick_damage: float = scaled_damage(base_dps + dps_per_level * float(level - 1)) * tick_interval
	for blade: Node2D in _blades:
		for node: Node in get_tree().get_nodes_in_group(&"enemies"):
			var enemy := node as Enemy
			if enemy != null and blade.global_position.distance_to(enemy.global_position) <= blade_radius + enemy.get_hit_radius():
				enemy.take_damage(tick_damage)
