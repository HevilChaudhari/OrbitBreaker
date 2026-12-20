class_name EmpButton
extends Control
## Round EMP button with a charge ring. Handles touch directly (instead of using Button)
## so it works while another finger is dragging the dial.

signal pressed

## A touch and its emulated mouse click land within this window; only the first counts.
const DEDUPE_MSEC := 200

@export var accent: Color = Color(1.0, 0.9, 0.3)

var _fraction: float = 0.0
var _last_press_msec: int = -10000
var _pulse: float = 0.0

@onready var _caption: Label = $Caption


func _ready() -> void:
	set_charge(0.0, 1.0)


func _process(delta: float) -> void:
	if _fraction >= 1.0:
		_pulse += delta
		queue_redraw()


func set_charge(value: float, max_value: float) -> void:
	_fraction = clampf(value / maxf(max_value, 0.001), 0.0, 1.0)
	var charged: bool = _fraction >= 1.0
	_caption.modulate = Color.WHITE if charged else Color(1, 1, 1, 0.5)
	if not charged:
		_pulse = 0.0
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		var touch := make_input_local(event) as InputEventScreenTouch
		if touch.pressed and _hit(touch.position):
			_press()
	elif event is InputEventMouseButton:
		var button := make_input_local(event) as InputEventMouseButton
		if button.pressed and button.button_index == MOUSE_BUTTON_LEFT and _hit(button.position):
			_press()


func _hit(pos: Vector2) -> bool:
	return pos.distance_to(size * 0.5) <= _radius()


func _press() -> void:
	var now: int = Time.get_ticks_msec()
	if now - _last_press_msec < DEDUPE_MSEC:
		return
	_last_press_msec = now
	pressed.emit()


func _radius() -> float:
	return minf(size.x, size.y) * 0.5 - 8.0


func _draw() -> void:
	var center: Vector2 = size * 0.5
	var r: float = _radius()
	var charged: bool = _fraction >= 1.0

	if charged:
		var glow: float = 0.25 + 0.2 * sin(_pulse * 7.0)
		draw_circle(center, r, Color(accent, glow))
	else:
		draw_circle(center, r, Color(0.04, 0.05, 0.1, 0.7))

	draw_arc(center, r, 0.0, TAU, 64, Color(1, 1, 1, 0.15), 8.0, true)
	if _fraction > 0.0:
		draw_arc(center, r, -PI * 0.5, -PI * 0.5 + TAU * _fraction, 64, accent, 10.0, true)
