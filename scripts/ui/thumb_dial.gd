class_name ThumbDial
extends Control
## Circular drag dial. Touch anywhere inside the circle and sweep around the centre:
## `rotated` reports the angular change so the ring can follow the finger 1:1.
##
## Handles touch (multi-finger safe, so the EMP button works while dragging) and mouse
## (PC testing). On devices Godot also emulates a mouse from finger 0; that duplicate is
## ignored by letting the real touch event take over the pointer.

signal rotated(delta_radians: float)
signal double_tapped

const NO_POINTER := -1
const MOUSE_POINTER := -2

## Finger movements this close to the centre don't produce a stable angle.
@export var dead_zone: float = 40.0
@export var tap_max_duration: float = 0.25
@export var tap_max_travel: float = 28.0
@export var double_tap_window: float = 0.4
@export var accent: Color = Color(0.0, 0.9, 1.0)

var _pointer: int = NO_POINTER
var _last_angle: float = 0.0
var _knob: Vector2 = Vector2.ZERO
var _spin: float = 0.0
var _press_pos: Vector2 = Vector2.ZERO
var _press_time: float = 0.0
var _travel: float = 0.0
var _last_tap_time: float = -10.0


func _process(delta: float) -> void:
	if _pointer == NO_POINTER and not _knob.is_zero_approx():
		_knob = _knob.lerp(Vector2.ZERO, 1.0 - exp(-18.0 * delta))
		queue_redraw()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		var touch := make_input_local(event) as InputEventScreenTouch
		if touch.pressed:
			_press(touch.index, touch.position)
		else:
			_release(touch.index)
	elif event is InputEventScreenDrag:
		var drag := make_input_local(event) as InputEventScreenDrag
		_move(drag.index, drag.position)
	elif event is InputEventMouseButton:
		var button := make_input_local(event) as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_LEFT:
			if button.pressed:
				_press(MOUSE_POINTER, button.position)
			else:
				_release(MOUSE_POINTER)
	elif event is InputEventMouseMotion:
		var motion := make_input_local(event) as InputEventMouseMotion
		_move(MOUSE_POINTER, motion.position)


func _press(index: int, pos: Vector2) -> void:
	# A real touch arriving after its emulated mouse press: adopt it, don't restart.
	if _pointer == MOUSE_POINTER and index >= 0:
		_pointer = index
		return
	if _pointer != NO_POINTER:
		return
	var center: Vector2 = size * 0.5
	if pos.distance_to(center) > _radius():
		return
	_pointer = index
	_press_pos = pos
	_press_time = _now()
	_travel = 0.0
	_last_angle = (pos - center).angle()
	_update_knob(pos - center)


func _move(index: int, pos: Vector2) -> void:
	if index != _pointer:
		return
	var rel: Vector2 = pos - size * 0.5
	_travel = maxf(_travel, pos.distance_to(_press_pos))
	_update_knob(rel)
	if rel.length() < dead_zone:
		return
	var angle: float = rel.angle()
	var delta: float = angle_difference(_last_angle, angle)
	_last_angle = angle
	_spin += delta
	if not is_zero_approx(delta):
		rotated.emit(delta)


func _release(index: int) -> void:
	if index != _pointer:
		return
	_pointer = NO_POINTER
	var now: float = _now()
	if now - _press_time <= tap_max_duration and _travel <= tap_max_travel:
		if now - _last_tap_time <= double_tap_window:
			_last_tap_time = -10.0
			double_tapped.emit()
		else:
			_last_tap_time = now
	queue_redraw()


func _update_knob(rel: Vector2) -> void:
	_knob = rel.limit_length(_radius() * 0.7)
	queue_redraw()


func _radius() -> float:
	return minf(size.x, size.y) * 0.5 - 6.0


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _draw() -> void:
	var center: Vector2 = size * 0.5
	var r: float = _radius()
	var active: bool = _pointer != NO_POINTER
	var ring_alpha: float = 1.0 if active else 0.7

	draw_circle(center, r, Color(0.02, 0.05, 0.1, 0.6))
	draw_arc(center, r, 0.0, TAU, 96, Color(accent, ring_alpha), 6.0, true)
	draw_arc(center, r * 0.5, 0.0, TAU, 64, Color(accent, 0.25), 3.0, true)

	# Tick marks turn with the finger so the dial reads as a physical control.
	var ticks: int = 24
	for i: int in ticks:
		var dir: Vector2 = Vector2.from_angle(_spin + TAU * float(i) / float(ticks))
		var major: bool = i % 6 == 0
		var inner: float = r - (34.0 if major else 18.0)
		draw_line(center + dir * inner, center + dir * (r - 10.0), Color(accent, 0.9 if major else 0.45), 5.0 if major else 3.0, true)

	var knob_pos: Vector2 = center + _knob
	draw_circle(knob_pos, 46.0, Color(accent, 0.28 if not active else 0.5))
	draw_arc(knob_pos, 46.0, 0.0, TAU, 48, Color(accent, 1.0), 4.0, true)
