class_name MainMenu
extends Control
## Title screen: launch straight into a run or visit the Hangar.

var _spin: float = 0.0

@onready var _launch_button: Button = %LaunchButton
@onready var _hangar_button: Button = %HangarButton
@onready var _resume_button: Button = %ResumeButton
@onready var _sector_map_button: Button = %SectorMapButton
@onready var _settings_button: Button = %SettingsButton
@onready var _cores_label: Label = %CoresLabel
@onready var _gems_label: Label = %GemsLabel


func _ready() -> void:
	_launch_button.text = "LAUNCH  %s" % GameState.get_selected_sector().launch_label()
	_launch_button.pressed.connect(func() -> void: get_tree().change_scene_to_file(ScenePaths.COMBAT_ARENA))
	_hangar_button.pressed.connect(func() -> void: get_tree().change_scene_to_file(ScenePaths.HANGAR))
	_sector_map_button.pressed.connect(func() -> void: get_tree().change_scene_to_file(ScenePaths.SECTOR_MAP))
	_settings_button.pressed.connect(_open_settings)
	_setup_resume_button()
	NotificationBadge.attach(_hangar_button).set_active(RetentionManager.has_claimable())
	_cores_label.text = "TECH CORES  %d" % GameState.tech_cores
	_gems_label.text = "GEMS  %d" % GameState.gems


func _process(delta: float) -> void:
	_spin += delta * 0.4
	queue_redraw()


## Decorative orbit behind the title; drawn before the children so it sits underneath them.
func _draw() -> void:
	# The layout reserves the top ~700px above the title for this; keep the art inside it.
	var center := Vector2(size.x * 0.5, 390.0)
	draw_arc(center, 190.0, 0.0, TAU, 96, Color(0, 0.9, 1, 0.2), 3.0, true)
	draw_arc(center, 190.0, _spin, _spin + 1.9, 48, Color(0.35, 1, 1, 0.95), 16.0, true)
	draw_arc(center, 280.0, 0.0, TAU, 96, Color(0, 0.9, 1, 0.1), 2.0, true)
	draw_arc(center, 280.0, -_spin * 0.7, -_spin * 0.7 + 1.2, 48, Color(1, 0.3, 0.6, 0.8), 8.0, true)
	draw_circle(center, 18.0, Color(0, 0.95, 1, 0.9))


## Settings open over the menu; the menu buttons stay put underneath.
func _open_settings() -> void:
	if get_node_or_null("SettingsPanel") != null:
		return
	var panel := (load("res://scenes/ui/settings_panel.tscn") as PackedScene).instantiate() as SettingsPanel
	add_child(panel)


## Offers to pick an interrupted run back up (saved when the app was paused).
func _setup_resume_button() -> void:
	_resume_button.visible = GameState.has_resumable_run()
	if not _resume_button.visible:
		return
	var run: Dictionary = GameState.saved_run
	_resume_button.text = "RESUME RUN  (WAVE %d)" % int(run.get("wave", 1))
	_resume_button.pressed.connect(func() -> void:
		GameState.resume_requested = true
		get_tree().change_scene_to_file(ScenePaths.COMBAT_ARENA))
