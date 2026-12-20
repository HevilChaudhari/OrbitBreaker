class_name Hud
extends CanvasLayer
## Presentation only. The arena pushes values in through the set_* methods; the HUD
## reports player intent back through signals.

signal emp_requested
signal restart_requested
signal hangar_requested
## The pause button / Escape asked to pause, or the pause overlay asked to resume.
signal pause_requested
signal resume_requested
## Game-over offers. The arena decides what each one does.
signal revive_ad_requested
signal revive_gems_requested
signal double_cores_requested

@onready var dial: ThumbDial = %ThumbDial
@onready var emp_button: EmpButton = %EmpButton

@onready var _wave_label: Label = %WaveLabel
@onready var _cores_label: Label = %CoresLabel
@onready var _hull_bar: ProgressBar = %HullBar
@onready var _hull_label: Label = %HullLabel
@onready var _xp_bar: ProgressBar = %XpBar
@onready var _xp_label: Label = %XpLabel
@onready var _boss_box: Control = %BossBox
@onready var _boss_name_label: Label = %BossNameLabel
@onready var _boss_bar: ProgressBar = %BossBar
@onready var _banner: Label = %Banner
@onready var _pause_button: PauseButton = %PauseButton
@onready var _pause_overlay: Control = %PauseOverlay
@onready var _pause_info_label: Label = %PauseInfoLabel
@onready var _pause_note: Label = %PauseNote
@onready var _resume_button: Button = %ResumeButton
@onready var _pause_settings_button: Button = %PauseSettingsButton
@onready var _pause_restart_button: Button = %PauseRestartButton
@onready var _pause_hangar_button: Button = %PauseHangarButton
@onready var _title_label: Label = %TitleLabel
@onready var _game_over: Control = %GameOver
@onready var _stats_label: Label = %StatsLabel
@onready var _restart_button: Button = %RestartButton
@onready var _hangar_button: Button = %HangarButton
@onready var _revive_ad_button: Button = %ReviveAdButton
@onready var _revive_gems_button: Button = %ReviveGemsButton
@onready var _double_cores_button: Button = %DoubleCoresButton

var _summary_wave: int = 0
var _summary_note: String = ""
var _gems_affordable: bool = true


func _ready() -> void:
	_game_over.hide()
	_pause_overlay.hide()
	_pause_button.pressed.connect(func() -> void: pause_requested.emit())
	_resume_button.pressed.connect(func() -> void: resume_requested.emit())
	_pause_settings_button.pressed.connect(_open_settings)
	_pause_restart_button.pressed.connect(_on_restart_pressed)
	_pause_hangar_button.pressed.connect(_on_hangar_pressed)
	emp_button.pressed.connect(func() -> void: emp_requested.emit())
	_restart_button.pressed.connect(_on_restart_pressed)
	_hangar_button.pressed.connect(_on_hangar_pressed)
	_revive_ad_button.pressed.connect(func() -> void: revive_ad_requested.emit())
	_revive_gems_button.pressed.connect(func() -> void: revive_gems_requested.emit())
	_double_cores_button.pressed.connect(func() -> void: double_cores_requested.emit())


## Escape (or a gamepad B) toggles pause. The HUD never pauses, so it is always listening.
func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"ui_cancel") or _game_over.visible:
		return
	if get_node_or_null("SettingsPanel") != null:
		return   # the settings screen handles its own Escape
	get_viewport().set_input_as_handled()
	if _pause_overlay.visible:
		resume_requested.emit()
	else:
		pause_requested.emit()


## Shows the pause menu. `info` is the sector / wave line, `note` explains what leaving costs.
func show_pause(info: String, note: String) -> void:
	_pause_info_label.text = info
	_pause_note.text = note
	_pause_restart_button.disabled = false
	_pause_hangar_button.disabled = false
	_pause_overlay.show()


## Settings stack on top of the pause menu; closing them returns to it.
func _open_settings() -> void:
	if get_node_or_null("SettingsPanel") != null:
		return
	var panel := (load("res://scenes/ui/settings_panel.tscn") as PackedScene).instantiate() as SettingsPanel
	add_child(panel)


func hide_pause() -> void:
	_pause_overlay.hide()


func is_pause_open() -> bool:
	return _pause_overlay.visible


## Highlight colour for the wave counter (the sector accent).
func set_accent(color: Color) -> void:
	_wave_label.add_theme_color_override(&"font_color", color.lightened(0.5))
	_pause_button.add_theme_color_override(&"font_color", color.lightened(0.5))


## `total` is the sector's wave count, or 0 for endless.
func set_wave(wave: int, total: int = 0) -> void:
	_wave_label.text = "WAVE %d / %d" % [wave, total] if total > 0 else "WAVE %d" % wave


func show_boss(boss_name: String, current: float, maximum: float) -> void:
	_boss_name_label.text = boss_name
	_boss_box.show()
	set_boss_health(current, maximum)


func set_boss_health(current: float, maximum: float) -> void:
	_boss_bar.max_value = maximum
	_boss_bar.value = current


func hide_boss() -> void:
	_boss_box.hide()


## Big centred text that fades in, holds, and fades out. Works while the tree is paused.
func show_banner(text: String, color: Color = Color(1.0, 0.3, 0.4), hold: float = 1.6) -> void:
	_banner.text = text
	_banner.add_theme_color_override(&"font_color", color)
	var tween: Tween = create_tween()
	tween.tween_property(_banner, "modulate:a", 1.0, 0.2)
	tween.tween_interval(hold)
	tween.tween_property(_banner, "modulate:a", 0.0, 0.5)


func set_tech_cores(amount: int) -> void:
	_cores_label.text = "CORES %d" % amount


func set_hull(current: float, maximum: float) -> void:
	_hull_bar.max_value = maximum
	_hull_bar.value = current
	_hull_label.text = "HULL %d / %d" % [ceili(current), ceili(maximum)]


func set_xp(current: int, needed: int, level: int) -> void:
	_xp_bar.max_value = needed
	_xp_bar.value = current
	_xp_label.text = "LV %d   XP %d / %d" % [level, current, needed]


func set_emp(value: float, max_value: float) -> void:
	emp_button.set_charge(value, max_value)


## `banked_cores` is what the run is worth after the Core Salvage bonus.
func show_game_over(wave: int, cores_collected: int, banked_cores: int, victory: bool = false, note: String = "") -> void:
	_summary_note = note
	_title_label.text = "SECTOR CLEARED" if victory else "STATION LOST"
	_title_label.add_theme_color_override(&"font_color", Color(0.3, 1.0, 0.8) if victory else Color(1.0, 0.25, 0.55))
	_summary_wave = wave
	update_summary(cores_collected, banked_cores)
	_revive_ad_button.hide()
	_revive_gems_button.hide()
	_double_cores_button.hide()
	_restart_button.disabled = false
	_hangar_button.disabled = false
	_game_over.show()


## Rewrites the results text (the arena calls this again after the 2x ad).
func update_summary(cores_collected: int, banked_cores: int, doubled: bool = false) -> void:
	var cores_text: String = "Tech Cores: %d" % cores_collected
	if banked_cores != cores_collected:
		cores_text += "  >  %d banked" % banked_cores
	if doubled:
		cores_text += "   (2X!)"
	_stats_label.text = "Reached wave %d\n%s" % [_summary_wave, cores_text]
	if _summary_note != "":
		_stats_label.text += "\n" + _summary_note


## Shows or hides the three optional buttons under the results.
## `gem_revive_cost` of 0 hides the Gem revive.
func set_game_over_offers(revive_ad: bool, gem_revive_cost: int, can_afford_gems: bool, double_cores: bool) -> void:
	_revive_ad_button.visible = revive_ad
	_revive_gems_button.visible = gem_revive_cost > 0
	_revive_gems_button.text = "REVIVE  (%d GEMS)" % gem_revive_cost
	_gems_affordable = can_afford_gems
	_revive_gems_button.disabled = not can_afford_gems
	_double_cores_button.visible = double_cores


## Locks the offer buttons while a rewarded ad is on screen.
func set_offers_busy(busy: bool) -> void:
	_revive_ad_button.disabled = busy
	_double_cores_button.disabled = busy
	_revive_gems_button.disabled = busy or not _gems_affordable
	_restart_button.disabled = busy
	_hangar_button.disabled = busy


func hide_game_over() -> void:
	_game_over.hide()


func _on_restart_pressed() -> void:
	_lock_game_over_buttons()
	restart_requested.emit()


func _on_hangar_pressed() -> void:
	_lock_game_over_buttons()
	hangar_requested.emit()


## Both buttons bank the run, so only one press may go through.
func _lock_game_over_buttons() -> void:
	_restart_button.disabled = true
	_hangar_button.disabled = true
	_pause_restart_button.disabled = true
	_pause_hangar_button.disabled = true
