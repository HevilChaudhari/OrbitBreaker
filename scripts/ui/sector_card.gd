class_name SectorCard
extends Button
## One tile in the Hangar's sector strip: "SECTOR 3 / Red Void / 20 waves / 2.2x CORES".
## Display only: the Hangar decides what is locked or selected and calls refresh(). The card
## just emits the standard `pressed` signal; a locked card still emits it so the Hangar can
## explain why it can't be launched.

const CARD_SIZE := Vector2(292, 250)

var sector: SectorData

var _title: Label
var _name: Label
var _waves: Label
var _mult: Label
var _status: Label


func setup(p_sector: SectorData) -> void:
	sector = p_sector
	custom_minimum_size = CARD_SIZE
	toggle_mode = false
	focus_mode = Control.FOCUS_NONE
	clip_contents = true

	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override(&"separation", 2)
	add_child(box)

	_title = _make_label(box, 26, HORIZONTAL_ALIGNMENT_CENTER)
	_name = _make_label(box, 30, HORIZONTAL_ALIGNMENT_CENTER)
	_waves = _make_label(box, 24, HORIZONTAL_ALIGNMENT_CENTER)
	_mult = _make_label(box, 34, HORIZONTAL_ALIGNMENT_CENTER)
	_status = _make_label(box, 22, HORIZONTAL_ALIGNMENT_CENTER)

	_title.text = sector.get_short_name()
	_name.text = sector.sector_name.to_upper()
	_waves.text = "%d waves" % sector.total_waves
	_mult.text = "%s CORES" % sector.core_mult_text()
	_name.add_theme_color_override(&"font_color", sector.accent_color.lightened(0.35))
	_mult.add_theme_color_override(&"font_color", Color(1.0, 0.82, 0.25))
	_title.add_theme_color_override(&"font_color", Color(0.75, 0.85, 0.9, 0.8))
	_waves.add_theme_color_override(&"font_color", Color(0.75, 0.85, 0.9, 0.8))
	refresh(false, false, false)


## `unlocked`: can be launched. `cleared`: Endless Mode is open for it. `selected`: highlighted.
func refresh(unlocked: bool, cleared: bool, selected: bool, endless_selected: bool = false) -> void:
	if sector == null:
		return
	var accent: Color = sector.accent_color
	if not unlocked:
		_status.text = "LOCKED  (CLEAR S%d)" % (sector.sector_id - 1)
		_status.add_theme_color_override(&"font_color", Color(1.0, 0.45, 0.5))
	elif selected:
		_status.text = "SELECTED  ENDLESS" if endless_selected else "SELECTED"
		_status.add_theme_color_override(&"font_color", accent.lightened(0.4))
	elif cleared:
		_status.text = "CLEARED"
		_status.add_theme_color_override(&"font_color", Color(0.4, 1.0, 0.7))
	else:
		_status.text = "READY"
		_status.add_theme_color_override(&"font_color", Color(0.75, 0.85, 0.9, 0.8))
	modulate = Color.WHITE if unlocked else Color(0.55, 0.55, 0.6)

	var width: int = 6 if selected else 2
	for state: StringName in [&"normal", &"hover", &"pressed", &"focus"]:
		add_theme_stylebox_override(state, _make_style(accent, width, unlocked, state == &"pressed"))


func _make_style(accent: Color, border_width: int, unlocked: bool, pressed_look: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = sector.bg_color.lerp(accent, 0.22 if pressed_look else 0.10)
	style.border_color = accent if unlocked else accent.darkened(0.55)
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(18)
	return style


func _make_label(parent: Control, font_size: int, align: HorizontalAlignment) -> Label:
	var label := Label.new()
	label.horizontal_alignment = align
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override(&"font_size", font_size)
	parent.add_child(label)
	return label
