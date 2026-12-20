class_name SettingsPanel
extends Control
## The Settings overlay: master and effects volume, vibration on/off and strength.
## Reusable: the main menu and the in-run pause menu both add one as a child and free it when
## `closed` fires. Runs while the tree is paused. It only talks to SettingsManager; the audio
## and haptics systems react to that on their own.

signal closed

const GRABBER_SIZE := 64
const ACCENT := Color(0.35, 1.0, 1.0)

@onready var _master_slider: HSlider = %MasterSlider
@onready var _master_value: Label = %MasterValue
@onready var _sfx_slider: HSlider = %SfxSlider
@onready var _sfx_value: Label = %SfxValue
@onready var _haptics_button: Button = %HapticsButton
@onready var _strength_slider: HSlider = %StrengthSlider
@onready var _strength_value: Label = %StrengthValue
@onready var _test_button: Button = %TestButton
@onready var _device_note: Label = %DeviceNote
@onready var _reset_button: Button = %ResetButton
@onready var _back_button: Button = %BackButton

var _syncing: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for slider: HSlider in [_master_slider, _sfx_slider, _strength_slider]:
		_style_slider(slider)
	_strength_slider.min_value = SettingsManager.MIN_HAPTICS_STRENGTH * 100.0

	_master_slider.value_changed.connect(func(v: float) -> void: _on_slider(&"master", v))
	_sfx_slider.value_changed.connect(func(v: float) -> void: _on_slider(&"sfx", v))
	_strength_slider.value_changed.connect(func(v: float) -> void: _on_slider(&"strength", v))
	# Letting go of a slider is the moment to save, and to let the player hear / feel the result.
	_master_slider.drag_ended.connect(func(_c: bool) -> void: _on_released(&"master"))
	_sfx_slider.drag_ended.connect(func(_c: bool) -> void: _on_released(&"sfx"))
	_strength_slider.drag_ended.connect(func(_c: bool) -> void: _on_released(&"strength"))

	_haptics_button.pressed.connect(_on_haptics_toggled)
	_test_button.pressed.connect(func() -> void: HapticsManager.play(&"heavy"))
	_reset_button.pressed.connect(_on_reset_pressed)
	_back_button.pressed.connect(close)
	SettingsManager.changed.connect(_refresh)

	# Desktops have no vibration motor: say so, so the toggle doesn't look broken.
	_device_note.visible = not OS.has_feature("mobile")
	_refresh()
	_back_button.grab_focus.call_deferred()


func _exit_tree() -> void:
	if SettingsManager.changed.is_connected(_refresh):
		SettingsManager.changed.disconnect(_refresh)


## Escape / back closes just this panel (and not the pause menu underneath it).
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func close() -> void:
	SettingsManager.commit()
	closed.emit()
	queue_free()


## Shows the stored settings in the controls without feeding them back as changes.
func _refresh() -> void:
	_syncing = true
	_master_slider.value = roundf(SettingsManager.master_volume * 100.0)
	_sfx_slider.value = roundf(SettingsManager.sfx_volume * 100.0)
	_strength_slider.value = roundf(SettingsManager.haptics_strength * 100.0)
	_syncing = false
	_master_value.text = "%d%%" % roundi(SettingsManager.master_volume * 100.0)
	_sfx_value.text = "%d%%" % roundi(SettingsManager.sfx_volume * 100.0)
	_strength_value.text = "%d%%" % roundi(SettingsManager.haptics_strength * 100.0)
	var on: bool = SettingsManager.haptics_enabled
	_haptics_button.text = "VIBRATION:  ON" if on else "VIBRATION:  OFF"
	_haptics_button.add_theme_color_override(&"font_color", Color(0.5, 1.0, 0.8) if on else Color(1.0, 0.5, 0.55))
	_strength_slider.editable = on
	_test_button.disabled = not on
	_strength_slider.modulate = Color.WHITE if on else Color(1, 1, 1, 0.4)


func _on_slider(which: StringName, percent: float) -> void:
	if _syncing:
		return
	match which:
		&"master": SettingsManager.set_master_volume(percent / 100.0)
		&"sfx": SettingsManager.set_sfx_volume(percent / 100.0)
		&"strength": SettingsManager.set_haptics_strength(percent / 100.0)


func _on_released(which: StringName) -> void:
	SettingsManager.commit()
	match which:
		&"master", &"sfx": AudioManager.play(&"block", 2.0)
		&"strength": HapticsManager.play(&"heavy")


func _on_haptics_toggled() -> void:
	SettingsManager.set_haptics_enabled(not SettingsManager.haptics_enabled)
	SettingsManager.commit()
	if SettingsManager.haptics_enabled:
		HapticsManager.play(&"medium")


func _on_reset_pressed() -> void:
	SettingsManager.reset_to_defaults()
	SettingsManager.commit()
	AudioManager.play(&"block", 2.0)


## Thumb-sized slider: tall hit area, round grabber, filled track in the accent colour.
func _style_slider(slider: HSlider) -> void:
	slider.min_value = 0.0
	slider.max_value = 100.0
	slider.step = 5.0
	slider.custom_minimum_size = Vector2(0, 84)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.scrollable = false   # a finger scrolling the page must not nudge volume

	var grabber: ImageTexture = _make_disc(GRABBER_SIZE, ACCENT)
	var grabber_lit: ImageTexture = _make_disc(GRABBER_SIZE, Color.WHITE)
	slider.add_theme_icon_override(&"grabber", grabber)
	slider.add_theme_icon_override(&"grabber_highlight", grabber_lit)
	slider.add_theme_icon_override(&"grabber_disabled", _make_disc(GRABBER_SIZE, Color(0.4, 0.45, 0.5)))

	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.1, 0.16, 0.22)
	track.set_corner_radius_all(10)
	track.content_margin_top = 10
	track.content_margin_bottom = 10
	var fill := StyleBoxFlat.new()
	fill.bg_color = ACCENT.darkened(0.25)
	fill.set_corner_radius_all(10)
	fill.content_margin_top = 10
	fill.content_margin_bottom = 10
	slider.add_theme_stylebox_override(&"slider", track)
	slider.add_theme_stylebox_override(&"grabber_area", fill)
	slider.add_theme_stylebox_override(&"grabber_area_highlight", fill)


static func _make_disc(diameter: int, color: Color) -> ImageTexture:
	var image := Image.create(diameter, diameter, false, Image.FORMAT_RGBA8)
	var center := Vector2(diameter, diameter) * 0.5 - Vector2(0.5, 0.5)
	var radius: float = diameter * 0.5 - 1.0
	for y: int in diameter:
		for x: int in diameter:
			var d: float = Vector2(x, y).distance_to(center)
			var edge: float = clampf(radius - d + 0.5, 0.0, 1.0)
			var ring: float = clampf(d - (radius - 7.0), 0.0, 1.0)   # darker core, bright rim
			var c: Color = color.darkened(0.45).lerp(color, ring)
			image.set_pixel(x, y, Color(c.r, c.g, c.b, edge))
	return ImageTexture.create_from_image(image)
