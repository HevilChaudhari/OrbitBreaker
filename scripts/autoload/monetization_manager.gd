extends Node
## Ad-ready stub. Gameplay code only ever does this:
##
##     MonetizationManager.rewarded_ad_completed.connect(_on_ad_done)
##     MonetizationManager.ad_failed.connect(_on_ad_failed)
##     MonetizationManager.show_rewarded(MonetizationManager.PLACEMENT_REROLL)
##
## and reacts to the signals, filtering on the placement it asked for. A reward must only
## be granted from rewarded_ad_completed; ad_failed means "no reward, tell the player".
##
## While `use_mock` is true a fake ad dialog stands in for the network: it counts down, then
## lets you claim, close early (no reward) or simulate a failure, so every flow can be tested
## in the editor. To go live with the Godot AdMob plugin:
##   1. Set use_mock = false (or drive it from a project setting / feature tag).
##   2. Load the rewarded ad inside _show_real_rewarded() and call report_real_ad_result()
##      from the plugin's rewarded-earned / failed-to-load / dismissed callbacks.
##   Nothing outside this file needs to change.

## The player earned the reward for `placement`.
signal rewarded_ad_completed(placement: StringName)
## The ad didn't play or the player closed it early. Never grant the reward.
signal ad_failed(placement: StringName, reason: String)
signal ad_started(placement: StringName)

const PLACEMENT_REVIVE := &"revive"
const PLACEMENT_DOUBLE_CORES := &"double_cores"
const PLACEMENT_REROLL := &"reroll"

const THEME: Theme = preload("res://data/ui/neon_theme.tres")
const GOLD := Color(1.0, 0.8, 0.2)

## Use the fake ad dialog instead of a real network.
@export var use_mock: bool = true
## Master switch, e.g. for a future "Remove Ads" purchase that keeps rewarded ads optional.
@export var ads_enabled: bool = true
@export_group("Mock ad")
@export var mock_duration: float = 3.0
## Chance (0..1) the mock reports "no fill" without showing the dialog.
@export_range(0.0, 1.0) var mock_fail_chance: float = 0.0
## Skip the dialog and succeed on the next frame. For automated tests and quick QA.
@export var mock_auto_complete: bool = false

var _busy: bool = false
var _placement: StringName = &""
var _elapsed: float = 0.0

var _layer: CanvasLayer
var _dialog: Control
var _title_label: Label
var _status_label: Label
var _bar: ProgressBar
var _claim_button: Button
var _toast: Label
var _toast_tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()


func is_busy() -> bool:
	return _busy


func is_rewarded_ready() -> bool:
	return ads_enabled and not _busy


## Starts a rewarded ad for `placement`. Exactly one of rewarded_ad_completed / ad_failed
## follows (never both).
func show_rewarded(placement: StringName) -> void:
	if _busy:
		ad_failed.emit(placement, "Another ad is already showing.")
		return
	if not ads_enabled:
		ad_failed.emit(placement, "Ads are disabled.")
		_show_toast("Ads are unavailable.")
		return
	_busy = true
	_placement = placement
	_elapsed = 0.0
	ad_started.emit(placement)
	if not use_mock:
		_show_real_rewarded(placement)
	elif mock_auto_complete:
		_finish.call_deferred(true, "")
	elif randf() < mock_fail_chance:
		_finish.call_deferred(false, "No ad available right now.")
	else:
		_open_mock_dialog(placement)


## For the real SDK's callbacks. `success` is true only when the reward was earned.
func report_real_ad_result(success: bool, reason: String = "") -> void:
	if _busy:
		_finish(success, reason)


## Replace with the real rewarded-ad call. It must end in report_real_ad_result().
func _show_real_rewarded(_placement_id: StringName) -> void:
	push_warning("MonetizationManager: use_mock is false but no ad SDK is wired up yet.")
	_finish.call_deferred(false, "Ad SDK not installed.")


func _finish(success: bool, reason: String) -> void:
	if not _busy:
		return
	var placement: StringName = _placement
	_busy = false
	_placement = &""
	_dialog.hide()
	if success:
		rewarded_ad_completed.emit(placement)
	else:
		_show_toast(reason if reason != "" else "No reward: the ad was closed early.")
		ad_failed.emit(placement, reason if reason != "" else "dismissed")


# --- Mock dialog ----------------------------------------------------------------------

func _process(delta: float) -> void:
	if not _busy or not _dialog.visible:
		return
	_elapsed += delta
	var progress: float = clampf(_elapsed / maxf(0.01, mock_duration), 0.0, 1.0)
	_bar.value = progress
	if progress >= 1.0:
		_status_label.text = "Ad finished. Claim your reward!"
		_claim_button.disabled = false
	else:
		_status_label.text = "Reward in %.1fs" % (mock_duration - _elapsed)


func _open_mock_dialog(placement: StringName) -> void:
	_title_label.text = "MOCK REWARDED AD\n(%s)" % String(placement).replace("_", " ")
	_bar.value = 0.0
	_claim_button.disabled = true
	_status_label.text = "Reward in %.1fs" % mock_duration
	_dialog.show()


func _build_ui() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 100
	add_child(_layer)

	_dialog = Control.new()
	_dialog.theme = THEME
	_dialog.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dialog.mouse_filter = Control.MOUSE_FILTER_STOP
	_dialog.hide()
	_layer.add_child(_dialog)

	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.03, 0.88)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dialog.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dialog.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(860, 0)
	center.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 28)
	panel.add_child(box)

	_title_label = _make_label(box, "MOCK REWARDED AD", 52, GOLD)
	_make_label(box, "Placeholder for a real rewarded ad.", 28, Color(0.75, 0.85, 0.9, 0.8))

	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(0, 36)
	_bar.max_value = 1.0
	_bar.show_percentage = false
	box.add_child(_bar)

	_status_label = _make_label(box, "", 34, Color.WHITE)

	_claim_button = Button.new()
	_claim_button.text = "CLAIM REWARD"
	_claim_button.custom_minimum_size = Vector2(0, 110)
	_claim_button.add_theme_font_size_override(&"font_size", 44)
	_claim_button.pressed.connect(_finish.bind(true, ""))
	box.add_child(_claim_button)

	var close_button := Button.new()
	close_button.text = "CLOSE  (NO REWARD)"
	close_button.custom_minimum_size = Vector2(0, 90)
	close_button.pressed.connect(_finish.bind(false, ""))
	box.add_child(close_button)

	var fail_button := Button.new()
	fail_button.text = "SIMULATE AD FAILURE"
	fail_button.custom_minimum_size = Vector2(0, 80)
	fail_button.add_theme_font_size_override(&"font_size", 28)
	fail_button.pressed.connect(_finish.bind(false, "Ad failed to load."))
	box.add_child(fail_button)

	_toast = Label.new()
	_toast.theme = THEME
	_toast.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_toast.offset_left = -480.0
	_toast.offset_right = 480.0
	_toast.offset_top = -330.0
	_toast.offset_bottom = -250.0
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast.add_theme_font_size_override(&"font_size", 34)
	_toast.add_theme_color_override(&"font_color", Color(1.0, 0.5, 0.6))
	_toast.add_theme_color_override(&"font_outline_color", Color.BLACK)
	_toast.add_theme_constant_override(&"outline_size", 10)
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.modulate.a = 0.0
	_layer.add_child(_toast)


func _make_label(parent: Control, text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	parent.add_child(label)
	return label


func _show_toast(text: String) -> void:
	_toast.text = text
	if _toast_tween != null:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast.modulate.a = 1.0
	_toast_tween.tween_interval(1.8)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.5)
