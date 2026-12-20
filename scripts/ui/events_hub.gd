class_name EventsHub
extends Control
## Events & Rewards: 7-day login streak, daily missions, rotating event cards, and the Gem
## shop (crates, Tech Core pack, event refill). Presentation only: every claim and purchase goes
## through RetentionManager, which owns the rules and saves. The pages are rebuilt whenever
## it reports `changed`, which keeps the code simple (the lists are tiny).

const GOLD := Color(1.0, 0.8, 0.2)
const CYAN := Color(0.0, 0.9, 1.0)
const PINK := Color(1.0, 0.4, 0.8)
const DIM := Color(0.75, 0.85, 0.9, 0.75)
const TAB_NAMES: Array[String] = ["LOGIN", "MISSIONS", "EVENTS", "SHOP"]

enum Tab { LOGIN, MISSIONS, EVENTS, SHOP }

## Tab shown when the screen opens.
@export var initial_tab: Tab = Tab.LOGIN

var _tab_buttons: Array[Button] = []
var _badges: Array[NotificationBadge] = []
var _current_tab: Tab = Tab.LOGIN

@onready var _cores_label: Label = %CoresLabel
@onready var _gems_label: Label = %GemsLabel
@onready var _tabs: HBoxContainer = %Tabs
@onready var _login_list: VBoxContainer = %LoginList
@onready var _missions_list: VBoxContainer = %MissionsList
@onready var _events_list: VBoxContainer = %EventsList
@onready var _shop_list: VBoxContainer = %ShopList
@onready var _back_button: Button = %BackButton
@onready var _popup: RewardPopup = %RewardPopup
@onready var _pages: Array[Control] = [
	$Margin/VBox/Pages/LoginScroll,
	$Margin/VBox/Pages/MissionsScroll,
	$Margin/VBox/Pages/EventsScroll,
	$Margin/VBox/Pages/ShopScroll,
]


func _ready() -> void:
	var group := ButtonGroup.new()
	for i: int in TAB_NAMES.size():
		var button := Button.new()
		button.text = TAB_NAMES[i]
		button.toggle_mode = true
		button.button_group = group
		button.custom_minimum_size = Vector2(0, 96)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override(&"font_size", 30)
		button.pressed.connect(_show_tab.bind(i))
		_tabs.add_child(button)
		_tab_buttons.append(button)
		_badges.append(NotificationBadge.attach(button))

	_back_button.pressed.connect(func() -> void: get_tree().change_scene_to_file(ScenePaths.HANGAR))
	RetentionManager.changed.connect(_refresh)
	GameState.tech_cores_changed.connect(_on_currency_changed)
	GameState.gems_changed.connect(_on_currency_changed)

	RetentionManager.refresh()
	_show_tab(initial_tab)


func _show_tab(tab: int) -> void:
	_current_tab = tab as Tab
	for i: int in _pages.size():
		_pages[i].visible = i == tab
		_tab_buttons[i].set_pressed_no_signal(i == tab)
	_refresh()


func _on_currency_changed(_total: int) -> void:
	_refresh()


func _refresh() -> void:
	_cores_label.text = "TECH CORES  %s" % _fmt(GameState.tech_cores)
	_gems_label.text = "GEMS  %s" % _fmt(GameState.gems)
	_badges[Tab.LOGIN].set_active(RetentionManager.can_claim_login())
	_badges[Tab.MISSIONS].set_active(RetentionManager.claimable_missions() > 0)
	_badges[Tab.EVENTS].set_active(RetentionManager.claimable_events() > 0)
	_badges[Tab.SHOP].set_active(false)
	match _current_tab:
		Tab.LOGIN:
			_build_login()
		Tab.MISSIONS:
			_build_missions()
		Tab.EVENTS:
			_build_events()
		Tab.SHOP:
			_build_shop()


# --- Login streak -----------------------------------------------------------------------

func _build_login() -> void:
	_clear(_login_list)
	var day: int = RetentionManager.login_reward_day()
	var collected: int = RetentionManager.login_days_collected()
	var schedule: LoginRewardSchedule = RetentionManager.LOGIN_REWARDS

	_label(_login_list, "7-DAY LOGIN STREAK", 46, CYAN)
	_label(_login_list, "Come back every day. Miss one and the streak restarts.", 28, DIM, true)

	var row_a := _row(_login_list)
	var row_b := _row(_login_list)
	for d: int in range(1, schedule.day_count() + 1):
		var tile: PanelContainer = _login_tile(d, d <= collected, d == day, schedule)
		(row_a if d <= 4 else row_b).add_child(tile)

	var claim: Button = _button(_login_list, "", 130, 52)
	if day > 0:
		claim.text = "CLAIM DAY %d" % day
		claim.pressed.connect(_on_claim_login)
	else:
		claim.text = "COME BACK TOMORROW"
		claim.disabled = true


func _login_tile(day: int, claimed: bool, is_today: bool, schedule: LoginRewardSchedule) -> PanelContainer:
	var epic: bool = schedule.crate_for(day) != null
	var color: Color = GOLD if (is_today or epic) else CYAN
	var box: VBoxContainer = _card(null, Color(color, 0.25 if claimed else 0.95), is_today)
	var panel := box.get_parent() as PanelContainer
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size = Vector2(0, 230)
	if epic:
		panel.size_flags_stretch_ratio = 2.0
	var text_color: Color = Color(color, 0.45) if claimed else color.lightened(0.3)
	_label(box, "DAY %d" % day, 30, text_color, false, true)
	_label(box, "%s CORES" % _fmt(schedule.cores_for(day)), 26, Color(GOLD, 0.45) if claimed else GOLD, false, true)
	_label(box, "+%d GEMS" % schedule.gems_for(day), 26, Color(PINK, 0.45) if claimed else PINK, false, true)
	if epic:
		_label(box, "+ EPIC CRATE", 28, text_color, false, true)
	var state: String = "CLAIMED" if claimed else ("TODAY" if is_today else "")
	_label(box, state, 22, Color(1, 1, 1, 0.6), false, true)
	return panel


func _on_claim_login() -> void:
	var result: Dictionary = RetentionManager.claim_login()
	if result.is_empty():
		return
	_popup.present("DAY %d REWARD" % int(result["day"]), "+%s CORES" % _fmt(int(result["cores"])),
			"+%d GEMS" % int(result["gems"]), GOLD, false)
	var crate_result: Dictionary = result["crate"]
	if not crate_result.is_empty():
		await _popup.closed
		_present_crate(crate_result)


# --- Daily missions ---------------------------------------------------------------------

func _build_missions() -> void:
	_clear(_missions_list)
	_label(_missions_list, "DAILY MISSIONS", 46, CYAN)
	_label(_missions_list, "3 new goals every day. Progress counts in any run.", 28, DIM, true)
	for i: int in RetentionManager.mission_count():
		_mission_row(i)


func _mission_row(index: int) -> void:
	var data: MissionData = RetentionManager.mission_data(index)
	if data == null:
		return
	var claimed: bool = RetentionManager.is_mission_claimed(index)
	var complete: bool = RetentionManager.is_mission_complete(index)
	var progress: int = RetentionManager.mission_progress(index)
	var color: Color = GOLD if complete and not claimed else CYAN
	var box: VBoxContainer = _card(_missions_list, Color(color, 0.35 if claimed else 0.8), complete and not claimed)

	_label(box, data.describe(), 36, color.lightened(0.3) if not claimed else DIM)
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, 30)
	bar.max_value = data.target
	bar.value = progress
	bar.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(6)
	bar.add_theme_stylebox_override(&"fill", fill)
	box.add_child(bar)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override(&"separation", 16)
	box.add_child(footer)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(info)
	_label(info, "%s / %s" % [_fmt(progress), _fmt(data.target)], 28, Color.WHITE)
	_label(info, "%s CORES  +  %d GEMS" % [_fmt(data.reward_cores), data.reward_gems], 26, GOLD)
	var claim := Button.new()
	claim.custom_minimum_size = Vector2(240, 100)
	claim.add_theme_font_size_override(&"font_size", 34)
	if claimed:
		claim.text = "CLAIMED"
		claim.disabled = true
	elif complete:
		claim.text = "CLAIM"
		claim.pressed.connect(_on_claim_mission.bind(index))
	else:
		claim.text = "IN PROGRESS"
		claim.disabled = true
	footer.add_child(claim)


func _on_claim_mission(index: int) -> void:
	var data: MissionData = RetentionManager.mission_data(index)
	if RetentionManager.claim_mission(index):
		_popup.present("MISSION COMPLETE", "+%s CORES" % _fmt(data.reward_cores), "+%d GEMS" % data.reward_gems, CYAN, false)


# --- Events -----------------------------------------------------------------------------

func _build_events() -> void:
	_clear(_events_list)
	_label(_events_list, "LIMITED-TIME EVENTS", 46, CYAN)
	_label(_events_list, "New events rotate in every Monday.", 28, DIM, true)
	for event: EventData in RetentionManager.get_active_events():
		_event_card(event)

	var box: VBoxContainer = _card(_events_list, Color(CYAN, 0.6))
	_label(box, "EVENT ENERGY  %d / %d" % [GameState.event_energy, GameState.EVENT_ENERGY_MAX], 36, CYAN)
	_label(box, "Event runs cost energy. It refills fully every day.", 26, DIM, true)
	var refill: Button = _button(box, "REFILL  (%d GEMS)" % RetentionManager.event_refill_gem_cost, 100, 38)
	refill.disabled = not RetentionManager.can_refill_event_energy()
	refill.pressed.connect(_on_refill_pressed)


func _event_card(event: EventData) -> void:
	var box: VBoxContainer = _card(_events_list, Color(event.color, 0.9), true)
	_label(box, event.display_name.to_upper(), 42, event.color.lightened(0.25))
	_label(box, event.description, 28, Color.WHITE, true)
	var days: int = RetentionManager.event_days_left()
	_label(box, "ENDS TONIGHT" if days <= 1 else "ENDS IN %d DAYS" % days, 24, DIM)

	if event.kind == EventData.Kind.RUN:
		var best: int = RetentionManager.event_best_wave(event)
		var total: int = event.sector.total_waves if event.sector != null else 0
		var status: String = "COMPLETED THIS WEEK" if RetentionManager.is_event_completed(event) else "BEST WAVE  %d / %d" % [best, total]
		_label(box, status, 30, GOLD)
		var start: Button = _button(box, "START  (%d ENERGY)" % event.energy_cost, 110, 42)
		start.disabled = not RetentionManager.can_start_event_run(event)
		start.pressed.connect(_on_start_event.bind(event))
	else:
		_label(box, "PROGRESS  %d / %d" % [RetentionManager.event_progress(event), event.target], 30, GOLD)
		_label(box, "REWARD  %s" % _reward_text(event.reward_cores, event.reward_gems), 28, PINK)
		var claim: Button = _button(box, "", 110, 42)
		if RetentionManager.is_event_claimed(event):
			claim.text = "CLAIMED"
			claim.disabled = true
		elif RetentionManager.can_claim_event(event):
			claim.text = "CLAIM"
			claim.pressed.connect(_on_claim_event.bind(event))
		else:
			claim.text = "IN PROGRESS"
			claim.disabled = true


func _on_start_event(event: EventData) -> void:
	if RetentionManager.start_event_run(event):
		get_tree().change_scene_to_file(ScenePaths.COMBAT_ARENA)


func _on_claim_event(event: EventData) -> void:
	if RetentionManager.claim_event(event):
		_popup.present(event.display_name.to_upper(), "BOUNTY PAID", _reward_text(event.reward_cores, event.reward_gems), event.color, false)


func _on_refill_pressed() -> void:
	if RetentionManager.refill_event_energy():
		AudioManager.play(&"level_up")


# --- Shop: crates, Tech Core pack, blueprints -------------------------------------------

func _build_shop() -> void:
	_clear(_shop_list)
	_label(_shop_list, "SUPPLY DEPOT", 46, CYAN)
	_label(_shop_list, "Spend Gems on crates and Tech Cores.", 28, DIM, true)
	_crate_card(RetentionManager.CRATE_STANDARD, "Tech Cores or a permanent blueprint buff.")
	_crate_card(RetentionManager.CRATE_EPIC, "Big Tech Core hauls and double-stack blueprints.")

	var pack: VBoxContainer = _card(_shop_list, Color(GOLD, 0.8))
	_label(pack, "TECH CORE PACK", 40, GOLD)
	_label(pack, "%s Gems  >  %s Tech Cores" % [_fmt(RetentionManager.core_pack_gem_cost), _fmt(RetentionManager.core_pack_cores)], 30, Color.WHITE)
	var buy: Button = _button(pack, "EXCHANGE  %d GEMS" % RetentionManager.core_pack_gem_cost, 100, 38)
	buy.disabled = not RetentionManager.can_buy_core_pack()
	buy.pressed.connect(_on_buy_pack)

	var blueprint_box: VBoxContainer = _card(_shop_list, Color(CYAN, 0.5))
	_label(blueprint_box, "INSTALLED BLUEPRINTS", 36, CYAN)
	for data: BlueprintData in GameState.BLUEPRINTS:
		var stacks: int = GameState.get_blueprint_stacks(data)
		var line := HBoxContainer.new()
		blueprint_box.add_child(line)
		var name_label: Label = _label(line, data.display_name, 28, data.color.lightened(0.3) if stacks > 0 else DIM)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_label(line, "%s   %d / %d" % [data.format_bonus(stacks), stacks, data.max_stacks], 28, Color.WHITE if stacks > 0 else DIM)


func _crate_card(crate: CrateData, blurb: String) -> void:
	var box: VBoxContainer = _card(_shop_list, Color(crate.color, 0.85))
	_label(box, crate.display_name.to_upper(), 40, crate.color.lightened(0.25))
	_label(box, blurb, 26, DIM, true)
	var open: Button = _button(box, "OPEN  (%d GEMS)" % crate.gem_cost, 100, 40)
	open.disabled = GameState.gems < crate.gem_cost
	open.pressed.connect(_on_open_crate.bind(crate))


func _on_open_crate(crate: CrateData) -> void:
	var result: Dictionary = RetentionManager.open_crate(crate)
	if not result.is_empty():
		_present_crate(result)


func _on_buy_pack() -> void:
	if RetentionManager.buy_core_pack():
		_popup.present("TECH CORE PACK", "+%s CORES" % _fmt(RetentionManager.core_pack_cores), "Paid %d Gems." % RetentionManager.core_pack_gem_cost, GOLD)


## The punchy reveal for a crate result (see RetentionManager.open_crate).
func _present_crate(result: Dictionary) -> void:
	var crate: CrateData = result["crate"]
	var headline: String
	var detail: String
	if str(result["type"]) == "blueprint":
		var blueprint: BlueprintData = result["blueprint"]
		var stacks: int = GameState.get_blueprint_stacks(blueprint)
		headline = "%s  +%d" % [blueprint.display_name.to_upper(), int(result["stacks"])]
		detail = "%s\nPermanent bonus: %s  (%d / %d)" % [blueprint.description, blueprint.format_bonus(stacks), stacks, blueprint.max_stacks]
	else:
		headline = "+%s TECH CORES" % _fmt(int(result["cores"]))
		detail = "Added to your stash."
	_popup.present(crate.display_name.to_upper(), headline, detail, crate.color)


# --- UI building helpers ----------------------------------------------------------------

func _clear(container: Control) -> void:
	for child: Node in container.get_children():
		container.remove_child(child)
		child.queue_free()


func _row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 14)
	parent.add_child(row)
	return row


## A bordered panel with a VBox inside; returns the VBox. A null parent leaves the panel
## unattached (the caller adds `box.get_parent()`).
func _card(parent: Control, border: Color, glow: bool = false) -> VBoxContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.06, 0.11, 0.92)
	style.border_color = border
	style.set_border_width_all(4 if glow else 2)
	style.set_corner_radius_all(18)
	style.content_margin_left = 22.0
	style.content_margin_right = 22.0
	style.content_margin_top = 18.0
	style.content_margin_bottom = 18.0
	panel.add_theme_stylebox_override(&"panel", style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 10)
	panel.add_child(box)
	if parent != null:
		parent.add_child(panel)
	return box


func _label(parent: Control, text: String, font_size: int, color: Color, wrap: bool = false, centered: bool = false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if centered:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(label)
	return label


func _button(parent: Control, text: String, min_height: float, font_size: int) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, min_height)
	button.add_theme_font_size_override(&"font_size", font_size)
	parent.add_child(button)
	return button


func _reward_text(cores: int, gems: int) -> String:
	var parts: Array[String] = []
	if cores > 0:
		parts.append("%s CORES" % _fmt(cores))
	if gems > 0:
		parts.append("%d GEMS" % gems)
	return "  +  ".join(parts)


## 2500 -> "2,500"
func _fmt(value: int) -> String:
	var digits: String = str(absi(value))
	var out: String = ""
	for i: int in digits.length():
		if i > 0 and (digits.length() - i) % 3 == 0:
			out += ","
		out += digits[i]
	return ("-" if value < 0 else "") + out
