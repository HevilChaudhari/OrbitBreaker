class_name RewardPopup
extends Control
## Full-screen "you got something" popup with a short suspense beat: the emblem shakes, a flash
## goes off, then the reward pops in. present() is awaitable-friendly: `closed` fires after the
## player taps Collect. Used for crates, the login streak and the Tech Core pack.

signal closed

## Seconds the emblem shakes before the reveal.
@export var suspense_time: float = 0.8

@onready var _dim: ColorRect = %Dim
@onready var _title_label: Label = %TitleLabel
@onready var _emblem: CrateEmblem = %Emblem
@onready var _headline_label: Label = %HeadlineLabel
@onready var _detail_label: Label = %DetailLabel
@onready var _collect_button: Button = %CollectButton
@onready var _flash: ColorRect = %Flash
@onready var _burst: CPUParticles2D = %Burst

var _tween: Tween


func _ready() -> void:
	hide()
	_collect_button.pressed.connect(_on_collect_pressed)


## Shows the popup. `suspense` false skips the shake (for a plain payout).
func present(title: String, headline: String, detail: String, color: Color, suspense: bool = true) -> void:
	_title_label.text = title
	_title_label.add_theme_color_override(&"font_color", color)
	_headline_label.text = headline
	_headline_label.add_theme_color_override(&"font_color", color.lightened(0.25))
	_detail_label.text = detail
	_emblem.color = color
	_emblem.open_amount = 0.0
	_emblem.pivot_offset = _emblem.size * 0.5
	_emblem.scale = Vector2.ONE
	_emblem.rotation = 0.0
	_headline_label.modulate.a = 0.0
	_detail_label.modulate.a = 0.0
	_collect_button.hide()
	_flash.color.a = 0.0
	_burst.color = color
	show()
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	if suspense:
		_tween.tween_method(_shake_emblem, 0.0, 1.0, suspense_time)
	_tween.tween_callback(_reveal)


func _shake_emblem(progress: float) -> void:
	var strength: float = 0.05 + 0.25 * progress
	_emblem.rotation = randf_range(-strength, strength)
	_emblem.scale = Vector2.ONE * (1.0 + 0.18 * progress)


func _reveal() -> void:
	AudioManager.play(&"emp", -10.0, 1.4)
	AudioManager.play(&"level_up")
	_emblem.rotation = 0.0
	_burst.restart()
	_burst.emitting = true
	_flash.color.a = 0.85
	_headline_label.pivot_offset = _headline_label.size * 0.5
	_headline_label.scale = Vector2(1.6, 1.6)
	var reveal: Tween = create_tween().set_parallel(true)
	reveal.tween_property(_flash, "color:a", 0.0, 0.35)
	reveal.tween_property(_emblem, "open_amount", 1.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	reveal.tween_property(_emblem, "scale", Vector2.ONE * 1.1, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	reveal.tween_property(_headline_label, "modulate:a", 1.0, 0.15)
	reveal.tween_property(_headline_label, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	reveal.tween_property(_detail_label, "modulate:a", 1.0, 0.4).set_delay(0.25)
	reveal.chain().tween_callback(_collect_button.show)


func _on_collect_pressed() -> void:
	AudioManager.play(&"pickup")
	hide()
	closed.emit()
