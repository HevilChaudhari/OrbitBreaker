class_name SectorMap
extends Control
## "How long is this game?" screen: every campaign sector in order, with what is in it and
## whether it is locked, open or cleared. Read-only; progress lives in GameState.

const DIM := Color(0.75, 0.85, 0.9, 0.85)
const GOLD := Color(1.0, 0.82, 0.25)
const GOOD := Color(0.4, 1.0, 0.7)
const BAD := Color(1.0, 0.45, 0.5)

const HAZARD_TEXT := {
	"meteor_storm": "Meteor storm: extra rocks fall from above",
	"gravity_pull": "Gravity pull: enemies speed up as they near the station",
}

@onready var _summary_label: Label = %SummaryLabel
@onready var _progress_label: Label = %ProgressLabel
@onready var _progress_bar: ProgressBar = %ProgressBar
@onready var _scroll: ScrollContainer = %Scroll
@onready var _list: VBoxContainer = %List
@onready var _back_button: Button = %BackButton

var _selected_entry: Control


func _ready() -> void:
	_back_button.pressed.connect(func() -> void: get_tree().change_scene_to_file(ScenePaths.MAIN_MENU))
	_build()
	_scroll_to_selected.call_deferred()


func _build() -> void:
	var sectors: Array[SectorData] = GameState.CAMPAIGN_SECTORS
	var total_waves: int = 0
	var total_bosses: int = 0
	var cleared: int = 0
	for sector: SectorData in sectors:
		total_waves += sector.total_waves
		total_bosses += _boss_count(sector)
		if GameState.is_endless_unlocked(sector.sector_id):
			cleared += 1
	_summary_label.text = "%d SECTORS  |  %d WAVES  |  %d BOSSES" % [sectors.size(), total_waves, total_bosses]
	_progress_label.text = "CLEARED  %d / %d" % [cleared, sectors.size()]
	_progress_bar.max_value = sectors.size()
	_progress_bar.value = cleared

	for i: int in sectors.size():
		if i > 0:
			_list.add_child(_make_connector(sectors[i], GameState.is_sector_unlocked(sectors[i].sector_id)))
		var entry: PanelContainer = _make_entry(sectors[i])
		_list.add_child(entry)
		if sectors[i].sector_id == GameState.current_sector:
			_selected_entry = entry


@warning_ignore("integer_division")
func _boss_count(sector: SectorData) -> int:
	return sector.total_waves / sector.boss_every if sector.boss_every > 0 and sector.boss_scene != null else 0


func _make_entry(sector: SectorData) -> PanelContainer:
	var id: int = sector.sector_id
	var unlocked: bool = GameState.is_sector_unlocked(id)
	var cleared: bool = GameState.is_endless_unlocked(id)
	var selected: bool = id == GameState.current_sector
	var accent: Color = sector.accent_color

	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = sector.bg_color.lerp(accent, 0.10)
	style.border_color = accent if (unlocked or selected) else accent.darkened(0.55)
	style.set_border_width_all(6 if selected else 2)
	style.set_corner_radius_all(20)
	style.set_content_margin_all(24)
	panel.add_theme_stylebox_override(&"panel", style)
	if not unlocked:
		panel.modulate = Color(0.72, 0.72, 0.78)

	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 8)
	panel.add_child(box)

	var head := HBoxContainer.new()
	box.add_child(head)
	var number: Label = _label(head, "SECTOR %d" % id, 30, DIM)
	number.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tag_text: String
	var tag_color: Color
	if cleared:
		tag_text = "CLEARED"
		tag_color = GOOD
	elif unlocked:
		tag_text = "OPEN"
		tag_color = accent.lightened(0.3)
	elif selected:
		tag_text = "DEBUG UNLOCK"
		tag_color = GOLD
	else:
		tag_text = "LOCKED"
		tag_color = BAD
	if selected and (unlocked or cleared):
		tag_text += "   > SELECTED"
	_label(head, tag_text, 28, tag_color)

	_label(box, sector.sector_name.to_upper(), 52, accent.lightened(0.35))
	_label(box, sector.description, 26, DIM).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	var stats: String = "%d waves   |   boss every %d   |   %s" % [sector.total_waves, sector.boss_every, sector.boss_name]
	_label(box, stats, 26, Color.WHITE).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label(box, "%s Tech Cores" % sector.core_mult_text(), 34, GOLD)

	var enemies: PackedStringArray = []
	for enemy_name: String in sector.enabled_enemies:
		enemies.append(_pretty(enemy_name))
	_label(box, "Enemies: " + ", ".join(enemies), 24, DIM).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if HAZARD_TEXT.has(sector.hazard_type):
		_label(box, "Hazard: " + String(HAZARD_TEXT[sector.hazard_type]), 24, GOLD).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	var endless_text: String
	var endless_color: Color = DIM
	if cleared:
		var best: int = GameState.get_best_endless_wave(id)
		endless_text = "Endless Mode: unlocked" + ("   (best wave %d)" % best if best > 0 else "")
		endless_color = GOOD
	else:
		endless_text = "Endless Mode: clear this sector to unlock"
	_label(box, endless_text, 24, endless_color)
	if not unlocked:
		_label(box, "Clear Sector %d to unlock" % (id - 1), 26, BAD)
	return panel


## The little line between two sectors: bright if the next one is open, dark if not.
func _make_connector(next_sector: SectorData, next_open: bool) -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(0, 44)
	var line := ColorRect.new()
	line.color = next_sector.accent_color if next_open else Color(0.3, 0.33, 0.4)
	line.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	line.offset_left = -3.0
	line.offset_right = 3.0
	line.offset_top = -22.0
	line.offset_bottom = 22.0
	holder.add_child(line)
	return holder


func _scroll_to_selected() -> void:
	if _selected_entry == null:
		return
	await get_tree().process_frame
	_scroll.ensure_control_visible(_selected_entry)


func _label(parent: Control, text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	parent.add_child(label)
	return label


## "SniperPod" -> "Sniper Pod".
static func _pretty(enemy_name: String) -> String:
	var out: String = ""
	for i: int in enemy_name.length():
		var c: String = enemy_name[i]
		if i > 0 and c == c.to_upper() and c != c.to_lower():
			out += " "
		out += c
	return out
