class_name HangarUpgradeRow
extends PanelContainer
## One permanent upgrade in the Hangar. Reads GameState for display, but never changes it:
## the buy button only emits purchase_requested.

signal purchase_requested(data: MetaUpgradeData)

var data: MetaUpgradeData

@onready var _name_label: Label = %NameLabel
@onready var _description_label: Label = %DescriptionLabel
@onready var _value_label: Label = %ValueLabel
@onready var _level_bar: ProgressBar = %LevelBar
@onready var _buy_button: Button = %BuyButton


func _ready() -> void:
	_buy_button.pressed.connect(func() -> void: purchase_requested.emit(data))


## Call after the row is in the tree.
func setup(upgrade: MetaUpgradeData) -> void:
	data = upgrade
	_name_label.text = upgrade.display_name
	_name_label.add_theme_color_override(&"font_color", upgrade.color.lightened(0.35))
	_description_label.text = upgrade.description
	_level_bar.max_value = upgrade.max_level

	var fill := StyleBoxFlat.new()
	fill.bg_color = upgrade.color
	fill.set_corner_radius_all(6)
	_level_bar.add_theme_stylebox_override(&"fill", fill)

	var frame := StyleBoxFlat.new()
	frame.bg_color = Color(0.03, 0.06, 0.11, 0.92)
	frame.border_color = Color(upgrade.color, 0.65)
	frame.set_border_width_all(2)
	frame.set_corner_radius_all(18)
	frame.content_margin_left = 24.0
	frame.content_margin_right = 24.0
	frame.content_margin_top = 18.0
	frame.content_margin_bottom = 18.0
	add_theme_stylebox_override(&"panel", frame)
	refresh()


func refresh() -> void:
	var level: int = GameState.get_upgrade_level(data)
	_level_bar.value = level
	if GameState.is_upgrade_maxed(data):
		_value_label.text = "%s   MAX" % data.format_value(level)
		_buy_button.text = "MAX"
		_buy_button.disabled = true
	else:
		_value_label.text = "%s  >  %s" % [data.format_value(level), data.format_value(level + 1)]
		_buy_button.text = "%d\nCORES" % GameState.get_upgrade_cost(data)
		_buy_button.disabled = not GameState.can_purchase(data)
