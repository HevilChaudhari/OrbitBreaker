class_name UpgradeCard
extends Button
## One choice in the upgrade draft. Purely presentational: emits `chosen` and nothing else.

signal chosen(data: WeaponData)

var data: WeaponData

@onready var _stripe: ColorRect = %Stripe
@onready var _name_label: Label = %NameLabel
@onready var _tag_label: Label = %TagLabel
@onready var _description_label: Label = %DescriptionLabel
@onready var _note_label: Label = %NoteLabel


func _ready() -> void:
	pressed.connect(func() -> void: chosen.emit(data))


## Call after the card is in the tree. `current_level` is 0 for an upgrade not yet owned.
func setup(upgrade: WeaponData, current_level: int) -> void:
	data = upgrade
	var next_level: int = current_level + 1
	_stripe.color = upgrade.color
	_name_label.text = upgrade.display_name
	_name_label.add_theme_color_override(&"font_color", upgrade.color.lightened(0.4))
	_description_label.text = upgrade.description
	_note_label.text = upgrade.note_for_level(next_level)

	var kind_text: String = "WEAPON" if upgrade.kind == WeaponData.Kind.WEAPON else "PASSIVE"
	if current_level == 0:
		_tag_label.text = "NEW  " + kind_text
	else:
		_tag_label.text = "LV %d > %d  %s" % [current_level, next_level, kind_text]
	_tag_label.add_theme_color_override(&"font_color", upgrade.color)

	add_theme_stylebox_override(&"normal", _box(Color(0.03, 0.06, 0.11, 0.96), upgrade.color))
	add_theme_stylebox_override(&"hover", _box(upgrade.color.darkened(0.75), upgrade.color.lightened(0.3)))
	add_theme_stylebox_override(&"pressed", _box(upgrade.color.darkened(0.55), Color.WHITE))
	add_theme_stylebox_override(&"disabled", _box(Color(0.03, 0.06, 0.11, 0.7), Color(upgrade.color, 0.35)))
	add_theme_stylebox_override(&"focus", StyleBoxEmpty.new())


func _box(background: Color, border: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = background
	box.border_color = border
	box.set_border_width_all(3)
	box.set_corner_radius_all(18)
	return box
