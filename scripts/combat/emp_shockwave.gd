class_name EmpShockwave
extends Node2D
## Expanding ring that wipes every enemy and enemy projectile it sweeps over. Each target is
## hit once; enemies decide what that means (most die, the boss takes a chunk of HP).

@export var max_radius: float = 1700.0
@export var duration: float = 0.7
@export var color: Color = Color(1.0, 0.95, 0.4)

var _elapsed: float = 0.0
var _radius: float = 0.0
## Instance ids already hit, so tough enemies (the boss) take the blast only once.
var _already_hit: Dictionary = {}


func _process(delta: float) -> void:
	_elapsed += delta
	var progress: float = clampf(_elapsed / duration, 0.0, 1.0)
	_radius = max_radius * (1.0 - pow(1.0 - progress, 3.0))

	# Enemies (including ones the shield can't swat, like the boss) and their shots.
	var targets: Array[Node] = get_tree().get_nodes_in_group(&"enemies")
	targets.append_array(get_tree().get_nodes_in_group(&"enemy_projectiles"))
	for node: Node in targets:
		var body := node as Node2D
		if body == null or _already_hit.has(body.get_instance_id()) or not body.has_method(&"emp_hit"):
			continue
		if body.global_position.distance_to(global_position) <= _radius:
			_already_hit[body.get_instance_id()] = true
			body.call(&"emp_hit")

	queue_redraw()
	if progress >= 1.0:
		queue_free()


func _draw() -> void:
	var fade: float = 1.0 - clampf(_elapsed / duration, 0.0, 1.0)
	draw_circle(Vector2.ZERO, _radius, Color(color, 0.08 * fade))
	draw_arc(Vector2.ZERO, _radius, 0.0, TAU, 128, Color(color, fade), 14.0, true)
	draw_arc(Vector2.ZERO, maxf(0.0, _radius - 24.0), 0.0, TAU, 128, Color(color, 0.4 * fade), 6.0, true)
