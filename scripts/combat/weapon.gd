class_name Weapon
extends Node2D
## Base class for everything WeaponManager can mount. Subclasses react to level changes
## in _on_level_changed() and scale their numbers with scaled_damage().

## Emitted each time the weapon fires (volley, salvo, pulse); drives audio.
signal fired

var level: int = 0
var damage_multiplier: float = 1.0
var station: Station
## Container that receives bolts, missiles and effects.
var projectile_parent: Node


## Called by the manager before the weapon enters the tree.
func setup(p_station: Station, p_projectile_parent: Node) -> void:
	station = p_station
	projectile_parent = p_projectile_parent


## Called by the manager after the weapon is in the tree.
func set_level(new_level: int) -> void:
	level = new_level
	_on_level_changed()


func set_damage_multiplier(multiplier: float) -> void:
	damage_multiplier = multiplier


func _on_level_changed() -> void:
	pass


func scaled_damage(base: float) -> float:
	return base * damage_multiplier


func is_active() -> bool:
	return level > 0 and projectile_parent != null


## Nearest enemy to `from` within `max_range` that is currently on screen.
static func nearest_enemy(tree: SceneTree, from: Vector2, max_range: float, screen: Rect2) -> Enemy:
	var best: Enemy = null
	var best_dist_sq: float = max_range * max_range
	for node: Node in tree.get_nodes_in_group(&"enemies"):
		var enemy := node as Enemy
		if enemy == null or not screen.has_point(enemy.global_position):
			continue
		var dist_sq: float = from.distance_squared_to(enemy.global_position)
		if dist_sq < best_dist_sq:
			best_dist_sq = dist_sq
			best = enemy
	return best
