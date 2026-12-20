class_name MeteorChunk
extends Enemy
## Slow, tough asteroid. When shot to pieces it splits into smaller, faster fragments
## (the shield swats it whole, without splitting). The spawner reacts to split_requested.

## Asks whoever owns the wave to create `count` fragments where this chunk died.
signal split_requested(chunk: MeteorChunk, count: int)

@export var speed: float = 75.0
@export var spin_speed: float = 1.2
@export_group("Fragments")
@export var fragment_count: int = 2
@export var fragment_scale: float = 0.55
@export var fragment_health_fraction: float = 0.4
@export var fragment_speed_boost: float = 1.35
@export var fragment_contact_damage: float = 8.0

var is_fragment: bool = false

var _spin_direction: float = 1.0


func _ready() -> void:
	super()
	_spin_direction = 1.0 if randf() < 0.5 else -1.0
	rotation = randf() * TAU


## Turns this chunk into a small fragment. Call before adding to the tree.
func make_fragment() -> void:
	is_fragment = true
	scale = Vector2.ONE * fragment_scale
	hit_radius *= fragment_scale
	max_health *= fragment_health_fraction
	contact_damage = fragment_contact_damage
	speed *= fragment_speed_boost
	emp_charge_value *= 0.5


func _behave(delta: float) -> void:
	if _crashed_into_station():
		return
	var dir: Vector2 = (_target.global_position - global_position).normalized()
	global_position += dir * speed * _speed_factor() * delta
	rotation += spin_speed * _spin_direction * delta


func _on_died() -> void:
	if not is_fragment:
		split_requested.emit(self, fragment_count)
