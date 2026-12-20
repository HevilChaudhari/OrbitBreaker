class_name CrateEmblem
extends Control
## Placeholder crate art drawn with vector shapes: a neon hexagonal box that bursts open
## into rotating light rays. `open_amount` 0 = closed, 1 = fully burst. Used by RewardPopup.

@export var color: Color = Color(0.0, 0.9, 1.0):
	set(value):
		color = value
		queue_redraw()
@export_range(0.0, 1.0) var open_amount: float = 0.0:
	set(value):
		open_amount = value
		queue_redraw()

var _spin: float = 0.0


func _process(delta: float) -> void:
	_spin += delta
	if open_amount > 0.0:
		queue_redraw()


func _draw() -> void:
	var center: Vector2 = size * 0.5
	var radius: float = minf(size.x, size.y) * 0.32
	if open_amount > 0.0:
		var ray_count: int = 12
		var reach: float = radius * (1.2 + 1.6 * open_amount)
		for i: int in ray_count:
			var angle: float = _spin * 0.6 + TAU * float(i) / float(ray_count)
			var from: Vector2 = center + Vector2.from_angle(angle) * radius * 0.8
			var to: Vector2 = center + Vector2.from_angle(angle) * reach
			draw_line(from, to, Color(color, 0.55 * (1.0 - open_amount * 0.35)), 10.0 if i % 2 == 0 else 5.0, true)
		draw_circle(center, radius * (0.9 + 0.7 * open_amount), Color(color, 0.18))
	var hexagon := PackedVector2Array()
	for i: int in 6:
		hexagon.append(center + Vector2.from_angle(TAU * float(i) / 6.0 + PI / 6.0) * radius)
	draw_colored_polygon(hexagon, Color(0.03, 0.08, 0.14))
	var outline := hexagon.duplicate()
	outline.append(hexagon[0])
	draw_polyline(outline, color, 6.0, true)
	var lid_lift: float = open_amount * radius * 0.5
	draw_line(center + Vector2(-radius * 0.86, -radius * 0.25 - lid_lift), center + Vector2(radius * 0.86, -radius * 0.25 - lid_lift), color, 5.0, true)
	draw_line(center + Vector2(0.0, -radius * 0.25 - lid_lift), center + Vector2(0.0, radius * 0.9), Color(color, 0.7), 4.0, true)
	draw_circle(center + Vector2(0.0, radius * 0.2), radius * 0.13, Color(1.0, 0.8, 0.2))
