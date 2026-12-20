class_name HomingMissile
extends Node2D
## Launched in a given direction, then turns toward the closest on-screen enemy.
## Explodes on contact: full damage to the drone it hits, a fraction to those nearby.

@export var speed: float = 560.0
## Radians per second.
@export var turn_rate: float = 5.0
@export var lifetime: float = 4.0
@export var hit_radius: float = 12.0
@export var splash_radius: float = 90.0
@export var splash_fraction: float = 0.5

var damage: float = 3.0

var _target: Enemy


## Call before adding to the tree.
func setup(direction: Vector2, missile_damage: float) -> void:
	rotation = direction.angle()
	damage = missile_damage


func _physics_process(delta: float) -> void:
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()
		return

	var screen: Rect2 = get_viewport().get_visible_rect()
	if _target == null or not is_instance_valid(_target) or not _target.is_in_group(&"enemies"):
		_target = Weapon.nearest_enemy(get_tree(), global_position, INF, screen)
	if _target != null:
		var desired: float = (_target.global_position - global_position).angle()
		var diff: float = angle_difference(rotation, desired)
		var max_turn: float = turn_rate * delta
		rotation += clampf(diff, -max_turn, max_turn)

	var previous: Vector2 = global_position
	global_position += Vector2.from_angle(rotation) * speed * delta

	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as Enemy
		if enemy == null:
			continue
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(enemy.global_position, previous, global_position)
		if closest.distance_to(enemy.global_position) <= enemy.get_hit_radius() + hit_radius:
			_explode(enemy)
			return

	if not screen.grow(200.0).has_point(global_position):
		queue_free()


func _explode(direct_hit: Enemy) -> void:
	var blast_center: Vector2 = global_position
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as Enemy
		if enemy == null or enemy == direct_hit:
			continue
		if enemy.global_position.distance_to(blast_center) <= splash_radius + enemy.get_hit_radius():
			enemy.take_damage(damage * splash_fraction)
	direct_hit.take_damage(damage)
	BurstEffect.spawn(get_parent(), blast_center, splash_radius, Color(1.0, 0.7, 0.2))
	queue_free()
