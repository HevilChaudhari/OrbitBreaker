class_name LeechMine
extends Enemy
## Slow, spiky mine that drifts at the station and detonates for heavy hull damage if it gets
## there. It never shoots, so the answer is to kill it early or swat it with the shield.
## The core blinks faster the closer it gets, as a warning.

## Where and when it blew up (the arena adds the explosion, shake and sound).
signal detonated(at: Vector2)

@export var speed: float = 58.0
## Starts blinking faster inside this distance from the station.
@export var warning_distance: float = 520.0

var _clock: float = 0.0

@onready var _core: Node2D = $Core


func _behave(delta: float) -> void:
	if _crashed_into_station():
		detonated.emit(global_position)
		return
	var to_target: Vector2 = _target.global_position - global_position
	var dist: float = to_target.length()
	global_position += to_target / maxf(dist, 0.001) * speed * _speed_factor() * delta
	rotation += 0.9 * delta

	var urgency: float = clampf(1.0 - dist / warning_distance, 0.0, 1.0)
	_clock += delta * (3.0 + 15.0 * urgency)
	var pulse: float = 0.5 + 0.5 * sin(_clock)
	_core.modulate.a = 0.35 + 0.65 * pulse
	_core.scale = Vector2.ONE * (0.9 + 0.35 * pulse)
