class_name SniperPod
extends Enemy
## Flies to a firing position near the screen edge, stops, shows a thin red aiming line for
## `telegraph_time` seconds, then fires one fast shot at the station. Repeats until destroyed.
## The shot is meant to be blocked by the shield arc.

signal aim_started

enum State { MOVING, AIMING, COOLDOWN }

@export var edge_inset: float = 150.0
## Keeps the hold point below the top HUD bar.
@export var min_hold_y: float = 280.0
@export var move_speed: float = 260.0
@export var telegraph_time: float = 1.2
@export var cooldown_time: float = 2.4
@export var shot_damage: float = 14.0
@export var shot_speed: float = 1100.0

var _state: State = State.MOVING
var _state_time: float = 0.0
var _hold_point: Vector2 = Vector2.ZERO
var _hold_ready: bool = false

@onready var _aim: Line2D = $Aim


func _ready() -> void:
	gravity_affected = false
	_aim.set_meta(&"no_tint", true)
	super()
	_aim.visible = false


func _behave(delta: float) -> void:
	if not _hold_ready:
		_choose_hold_point()
	_state_time += delta
	var dir: Vector2 = (_target.global_position - global_position).normalized()
	match _state:
		State.MOVING:
			var to_hold: Vector2 = _hold_point - global_position
			var step: float = move_speed * speed_scale * _slow_multiplier * delta
			if to_hold.length() <= step:
				global_position = _hold_point
				_enter(State.AIMING)
			else:
				global_position += to_hold.normalized() * step
				rotation = dir.angle()
		State.AIMING:
			rotation = dir.angle()
			_update_telegraph()
			if _state_time >= telegraph_time:
				shot_fired.emit(global_position + dir * 34.0, dir, shot_damage, shot_speed, &"sniper")
				_enter(State.COOLDOWN)
		State.COOLDOWN:
			if _state_time >= cooldown_time:
				_enter(State.AIMING)


func _choose_hold_point() -> void:
	var area: Rect2 = get_viewport().get_visible_rect().grow(-edge_inset)
	_hold_point = Vector2(
		clampf(global_position.x, area.position.x, area.end.x),
		clampf(global_position.y, maxf(min_hold_y, area.position.y), area.end.y))
	_hold_ready = true


func _enter(next: State) -> void:
	_state = next
	_state_time = 0.0
	_aim.visible = next == State.AIMING
	if next == State.AIMING:
		aim_started.emit()


## The line thickens and brightens as the shot nears, and flickers in the last moments.
func _update_telegraph() -> void:
	var progress: float = clampf(_state_time / telegraph_time, 0.0, 1.0)
	_aim.points = PackedVector2Array([Vector2.ZERO, to_local(_target.global_position)])
	_aim.width = lerpf(2.0, 6.0, progress)
	var alpha: float = lerpf(0.35, 1.0, progress)
	if progress > 0.8 and int(_state_time * 24.0) % 2 == 0:
		alpha *= 0.4
	_aim.default_color = Color(1.0, 0.1, 0.15, alpha)


func _pop() -> void:
	_aim.visible = false
	super()
