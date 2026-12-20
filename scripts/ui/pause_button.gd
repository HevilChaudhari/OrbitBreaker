class_name PauseButton
extends Button
## The "II" button in the HUD's top bar. The bars are drawn (no font glyph needed), in the
## button's current font colour, so it follows the theme and the sector accent.

@export var bar_size: Vector2 = Vector2(12.0, 34.0)
@export var bar_gap: float = 14.0


func _ready() -> void:
	custom_minimum_size = Vector2(88.0, 76.0)
	focus_mode = Control.FOCUS_NONE
	text = ""


func _draw() -> void:
	var color: Color = get_theme_color(&"font_color")
	if is_hovered() or is_pressed():
		color = color.lightened(0.3)
	var total_w: float = bar_size.x * 2.0 + bar_gap
	var origin := Vector2((size.x - total_w) * 0.5, (size.y - bar_size.y) * 0.5)
	draw_rect(Rect2(origin, bar_size), color)
	draw_rect(Rect2(origin + Vector2(bar_size.x + bar_gap, 0.0), bar_size), color)
