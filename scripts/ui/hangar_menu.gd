class_name HangarMenu
extends Control
## Permanent upgrade screen plus sector / mode selection. Buying spends Tech Cores via
## GameState and saves immediately.

const ROW_SCENE: PackedScene = preload("res://scenes/ui/hangar_upgrade_row.tscn")

## Unlocks every sector and every Endless Mode for testing. Turn OFF for release.
@export var debug_unlock_all: bool = true

var _rows: Array[HangarUpgradeRow] = []
var _cards: Array[SectorCard] = []

@onready var _cores_label: Label = %CoresLabel
@onready var _gems_label: Label = %GemsLabel
@onready var _sector_scroll: ScrollContainer = %SectorScroll
@onready var _sector_cards: HBoxContainer = %SectorCards
@onready var _campaign_button: Button = %CampaignButton
@onready var _endless_button: Button = %EndlessButton
@onready var _mode_info_label: Label = %ModeInfoLabel
@onready var _upgrade_list: VBoxContainer = %UpgradeList
@onready var _launch_button: Button = %LaunchButton
@onready var _back_button: Button = %BackButton
@onready var _events_button: Button = %EventsButton

var _events_badge: NotificationBadge


func _ready() -> void:
	for data: MetaUpgradeData in GameState.META_UPGRADES:
		var row := ROW_SCENE.instantiate() as HangarUpgradeRow
		_upgrade_list.add_child(row)
		row.setup(data)
		row.purchase_requested.connect(_on_purchase_requested)
		_rows.append(row)

	for sector: SectorData in GameState.CAMPAIGN_SECTORS:
		var card := SectorCard.new()
		_sector_cards.add_child(card)
		card.setup(sector)
		card.pressed.connect(_on_sector_card_pressed.bind(sector.sector_id))
		_cards.append(card)

	var mode_group := ButtonGroup.new()
	_campaign_button.button_group = mode_group
	_endless_button.button_group = mode_group
	_campaign_button.pressed.connect(_on_mode_chosen.bind(false))
	_endless_button.pressed.connect(_on_mode_chosen.bind(true))

	GameState.tech_cores_changed.connect(_on_tech_cores_changed)
	GameState.gems_changed.connect(_on_gems_changed)
	GameState.upgrades_changed.connect(_refresh_rows)
	_launch_button.pressed.connect(_on_launch_pressed)
	_back_button.pressed.connect(_on_back_pressed)
	_events_button.pressed.connect(func() -> void: get_tree().change_scene_to_file(ScenePaths.EVENTS_HUB))
	_events_badge = NotificationBadge.attach(_events_button)
	RetentionManager.changed.connect(_refresh_badge)
	RetentionManager.refresh()

	_on_tech_cores_changed(GameState.tech_cores)
	_on_gems_changed(GameState.gems)
	_sanitize_selection()
	_refresh_mode()
	_scroll_to_selected.call_deferred()


func is_sector_available(id: int) -> bool:
	return debug_unlock_all or GameState.is_sector_unlocked(id)


func is_endless_available(id: int) -> bool:
	return debug_unlock_all or GameState.is_endless_unlocked(id)


## A saved selection may point at something that is locked (for example after debug_unlock_all
## is turned off): fall back to the highest sector the player really has.
func _sanitize_selection() -> void:
	if not is_sector_available(GameState.current_sector):
		GameState.current_sector = GameState.highest_unlocked_sector
	if GameState.play_endless and not is_endless_available(GameState.current_sector):
		GameState.play_endless = false


func _on_sector_card_pressed(id: int) -> void:
	if not is_sector_available(id):
		AudioManager.play(&"warning", -8.0)
		_mode_info_label.text = "%s is locked.\nClear %s to open it." % [GameState.get_sector(id).sector_name.to_upper(), GameState.get_sector(id - 1).sector_name.to_upper()]
		return
	GameState.current_sector = id
	if GameState.play_endless and not is_endless_available(id):
		GameState.play_endless = false
	SaveManager.save_game()
	_refresh_mode()


func _on_mode_chosen(endless: bool) -> void:
	if endless and not is_endless_available(GameState.current_sector):
		endless = false
	GameState.play_endless = endless
	SaveManager.save_game()
	_refresh_mode()


func _scroll_to_selected() -> void:
	var card: SectorCard = _cards[GameState.current_sector - 1]
	_sector_scroll.scroll_horizontal = maxi(0, int(card.position.x - (_sector_scroll.size.x - card.size.x) * 0.5))


func _refresh_mode() -> void:
	var id: int = GameState.current_sector
	var chosen: SectorData = GameState.get_sector(id)
	var endless_ok: bool = is_endless_available(id)

	for card: SectorCard in _cards:
		var cid: int = card.sector.sector_id
		card.refresh(is_sector_available(cid), GameState.is_endless_unlocked(cid), cid == id, GameState.play_endless)

	_campaign_button.text = "CAMPAIGN"
	_endless_button.disabled = not endless_ok
	_endless_button.text = "ENDLESS" if endless_ok else "ENDLESS  (CLEAR TO UNLOCK)"
	_campaign_button.set_pressed_no_signal(not GameState.play_endless)
	_endless_button.set_pressed_no_signal(GameState.play_endless)

	var info: String = "%s  -  %s\n%s" % [chosen.get_short_name(), chosen.sector_name.to_upper(), chosen.description]
	info += "\n%d waves  |  %s Tech Cores  |  Boss: %s" % [chosen.total_waves, chosen.core_mult_text(), chosen.boss_name]
	if GameState.play_endless:
		var best: int = GameState.get_best_endless_wave(id)
		info += "\nEndless: never ends, scales forever." + ("  Best: wave %d" % best if best > 0 else "")
	elif not endless_ok:
		info += "\nClear this sector to unlock its Endless Mode."
	_mode_info_label.text = info
	_launch_button.text = "LAUNCH  %s" % GameState.get_selected_sector().launch_label()


func _refresh_badge() -> void:
	_events_badge.set_active(RetentionManager.has_claimable())


func _on_purchase_requested(data: MetaUpgradeData) -> void:
	if GameState.purchase_upgrade(data):
		SaveManager.save_game()


func _on_tech_cores_changed(total: int) -> void:
	_cores_label.text = "TECH CORES  %d" % total
	_refresh_rows()


func _on_gems_changed(total: int) -> void:
	_gems_label.text = "GEMS  %d" % total


func _refresh_rows() -> void:
	for row: HangarUpgradeRow in _rows:
		row.refresh()


func _on_launch_pressed() -> void:
	get_tree().change_scene_to_file(ScenePaths.COMBAT_ARENA)


func _on_back_pressed() -> void:
	get_tree().change_scene_to_file(ScenePaths.MAIN_MENU)
