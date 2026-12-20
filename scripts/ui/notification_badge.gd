class_name NotificationBadge
extends PanelContainer
## Small gold "!" dot pinned to the top-right corner of a button or tab. It ignores input.
## NotificationBadge.attach(button) adds one; set_active() shows or hides it.

const SIZE := 40.0

var _label: Label


static func attach(target: Control) -> NotificationBadge:
	var badge := NotificationBadge.new()
	target.add_child(badge)
	return badge


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(SIZE, SIZE)
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	offset_left = -SIZE * 0.7
	offset_right = SIZE * 0.3
	offset_top = -SIZE * 0.3
	offset_bottom = SIZE * 0.7
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var style := StyleBoxFlat.new()
	style.bg_color = Color(1.0, 0.8, 0.2)
	style.border_color = Color(0.05, 0.05, 0.1)
	style.set_border_width_all(3)
	style.set_corner_radius_all(int(SIZE))
	style.set_content_margin_all(0.0)
	add_theme_stylebox_override(&"panel", style)
	_label = Label.new()
	_label.text = "!"
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override(&"font_size", 28)
	_label.add_theme_color_override(&"font_color", Color(0.05, 0.05, 0.1))
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	hide()


func set_active(active: bool) -> void:
	visible = active
