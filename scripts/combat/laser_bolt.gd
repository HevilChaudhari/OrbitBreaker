class_name LaserBolt
extends Node2D
## Fast turret projectile. Sweeps its movement segment against enemies so it can't tunnel.

@export var speed: float = 1600.0
@export var lifetime: float = 1.4
@export var hit_radius: float = 6.0

var damage: float = 1.0

var _direction: Vector2 = Vector2.UP


## Call before adding to the tree.
func setup(direction: Vector2, bolt_damage: float) -> void:
	_direction = direction.normalized()
	damage = bolt_damage
	rotation = _direction.angle()


func _physics_process(delta: float) -> void:
	var previous: Vector2 = global_position
	global_position += _direction * speed * delta
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()
		return

	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as Enemy
		if enemy == null:
			continue
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(enemy.global_position, previous, global_position)
		if closest.distance_to(enemy.global_position) <= enemy.get_hit_radius() + hit_radius:
			enemy.take_damage(damage)
			queue_free()
			return
