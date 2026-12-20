class_name FloatingText
extends Node2D
## Pooled floating damage numbers. A fixed set of Labels is created up front and recycled;
## one _process loop animates every active label (drift up, fade out), so there are no tweens
## and no allocations while playing. Lives in the world, so it moves with screen shake.

@export var enabled: bool = true
@export var pool_size: int = 40
@export var lifetime: float = 0.75
@export var rise_speed: float = 95.0
@export var horizontal_jitter: float = 16.0
@export var font_size: int = 30
@export var default_color: Color = Color(1.0, 1.0, 1.0)

const LABEL_SIZE := Vector2(120.0, 44.0)

var _labels: Array[Label] = []
var _ages: PackedFloat32Array = PackedFloat32Array()
var _active: PackedByteArray = PackedByteArray()
var _cursor: int = 0


func _ready() -> void:
	_ages.resize(pool_size)
	_active.resize(pool_size)
	for i: int in pool_size:
		var label := Label.new()
		label.size = LABEL_SIZE
		label.custom_minimum_size = LABEL_SIZE
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_font_size_override(&"font_size", font_size)
		label.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.85))
		label.add_theme_constant_override(&"outline_size", 7)
		label.visible = false
		add_child(label)
		_labels.append(label)


## Shows `text` centred on `world_position`. `size_scale` > 1 for big hits.
func spawn(text: String, world_position: Vector2, color: Color = Color.TRANSPARENT, size_scale: float = 1.0) -> void:
	if not enabled or _labels.is_empty():
		return
	var index: int = _cursor
	_cursor = (_cursor + 1) % _labels.size()
	var label: Label = _labels[index]
	label.text = text
	label.add_theme_color_override(&"font_color", default_color if color == Color.TRANSPARENT else color)
	label.pivot_offset = LABEL_SIZE * 0.5
	label.scale = Vector2.ONE * size_scale
	label.global_position = world_position - LABEL_SIZE * 0.5 + Vector2(randf_range(-horizontal_jitter, horizontal_jitter), -20.0)
	label.modulate.a = 1.0
	label.visible = true
	_ages[index] = 0.0
	_active[index] = 1


## Convenience for damage values: whole numbers, at least 1.
func spawn_damage(amount: float, world_position: Vector2, color: Color = Color.TRANSPARENT) -> void:
	var size_scale: float = clampf(0.9 + amount * 0.02, 0.9, 1.8)
	spawn(str(maxi(1, roundi(amount))), world_position, color, size_scale)


func _process(delta: float) -> void:
	for i: int in _labels.size():
		if _active[i] == 0:
			continue
		_ages[i] += delta
		var label: Label = _labels[i]
		if _ages[i] >= lifetime:
			_active[i] = 0
			label.visible = false
			continue
		label.position.y -= rise_speed * delta
		label.modulate.a = 1.0 - pow(_ages[i] / lifetime, 2.0)
