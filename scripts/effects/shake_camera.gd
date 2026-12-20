class_name ShakeCamera
extends Camera2D
## Trauma-based screen shake. Anchored to the top-left so world coordinates still equal
## screen coordinates; only `offset` moves. HUD layers are unaffected.
##
## Call add_trauma(0..1). Shake strength is trauma squared, so small hits are subtle and
## stacking big events feels heavy.

@export var enabled_shake: bool = true
@export var max_offset: Vector2 = Vector2(26.0, 20.0)
## Trauma lost per second.
@export var decay: float = 1.9
@export var max_trauma: float = 1.0

var trauma: float = 0.0


func _ready() -> void:
	anchor_mode = Camera2D.ANCHOR_MODE_FIXED_TOP_LEFT
	position = Vector2.ZERO
	make_current()


func add_trauma(amount: float) -> void:
	if enabled_shake:
		trauma = minf(max_trauma, trauma + amount)


func _process(delta: float) -> void:
	if trauma <= 0.0:
		if offset != Vector2.ZERO:
			offset = Vector2.ZERO
		return
	trauma = maxf(0.0, trauma - decay * delta)
	var strength: float = trauma * trauma
	offset = Vector2(randf_range(-1.0, 1.0) * max_offset.x, randf_range(-1.0, 1.0) * max_offset.y) * strength
