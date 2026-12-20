class_name FrostRing
extends Node2D
## Expanding icy ring. Each enemy it sweeps over is slowed once.

@export var duration: float = 0.8
@export var color: Color = Color(0.5, 0.85, 1.0)

var max_radius: float = 420.0
var slow_multiplier: float = 0.55
var chill_time: float = 2.0

var _elapsed: float = 0.0
var _radius: float = 0.0
var _already_hit: Dictionary = {}


## Call before adding to the tree.
func setup(radius: float, slow: float, chill_seconds: float) -> void:
	max_radius = radius
	slow_multiplier = slow
	chill_time = chill_seconds


func _process(delta: float) -> void:
	_elapsed += delta
	var progress: float = clampf(_elapsed / duration, 0.0, 1.0)
	_radius = max_radius * (1.0 - pow(1.0 - progress, 2.0))

	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as Enemy
		if enemy == null or _already_hit.has(enemy.get_instance_id()):
			continue
		if enemy.global_position.distance_to(global_position) <= _radius:
			_already_hit[enemy.get_instance_id()] = true
			enemy.apply_slow(slow_multiplier, chill_time)

	queue_redraw()
	if progress >= 1.0:
		queue_free()


func _draw() -> void:
	var fade: float = 1.0 - clampf(_elapsed / duration, 0.0, 1.0)
	draw_circle(Vector2.ZERO, _radius, Color(color, 0.07 * fade))
	draw_arc(Vector2.ZERO, _radius, 0.0, TAU, 96, Color(color, 0.9 * fade), 8.0, true)
	draw_arc(Vector2.ZERO, maxf(0.0, _radius - 16.0), 0.0, TAU, 96, Color(color, 0.35 * fade), 4.0, true)
