class_name BurstEffect
extends Node2D
## Throwaway expanding ring used for explosions. Create with BurstEffect.spawn().

var max_radius: float = 80.0
var color: Color = Color(1.0, 0.7, 0.2)
var life: float = 0.3

var _elapsed: float = 0.0


static func spawn(parent: Node, at: Vector2, radius: float, tint: Color, duration: float = 0.3) -> void:
	var fx := BurstEffect.new()
	fx.max_radius = radius
	fx.color = tint
	fx.life = duration
	parent.add_child(fx)
	fx.global_position = at


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= life:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var progress: float = clampf(_elapsed / life, 0.0, 1.0)
	var radius: float = max_radius * (0.3 + 0.7 * progress)
	var fade: float = 1.0 - progress
	draw_circle(Vector2.ZERO, radius, Color(color, 0.25 * fade))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 40, Color(color, fade), 4.0, true)
