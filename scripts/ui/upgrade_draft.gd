class_name UpgradeDraft
extends CanvasLayer
## Level-up overlay: shows upgrade cards and reports the pick. Runs in PROCESS_MODE_ALWAYS so it
## stays interactive while the arena is paused. It does not apply anything itself.

signal card_selected(data: WeaponData)
## Emitted when the player taps Re-roll. The arena answers by showing a rewarded ad
## (MonetizationManager) and, once it completes, calling show_choices() with fresh choices.
signal reroll_requested

const CARD_SCENE: PackedScene = preload("res://scenes/ui/upgrade_card.tscn")
## Ignore taps briefly after the overlay appears so a stray tap can't pick a card.
const INPUT_DELAY := 0.35

@onready var _title: Label = %TitleLabel
@onready var _cards: VBoxContainer = %Cards
@onready var _reroll_button: Button = %RerollButton

var _reroll_pending: bool = false


func _ready() -> void:
	hide()
	_reroll_button.pressed.connect(func() -> void: reroll_requested.emit())


## `levels` maps upgrade id -> current level (missing = not owned).
func show_choices(choices: Array[WeaponData], levels: Dictionary, player_level: int) -> void:
	_title.text = "LEVEL %d" % player_level
	for child: Node in _cards.get_children():
		_cards.remove_child(child)
		child.queue_free()

	for data: WeaponData in choices:
		var card := CARD_SCENE.instantiate() as UpgradeCard
		_cards.add_child(card)
		card.setup(data, int(levels.get(data.id, 0)))
		card.chosen.connect(_on_card_chosen)

	_set_inputs_enabled(false)
	show()
	get_tree().create_timer(INPUT_DELAY).timeout.connect(_set_inputs_enabled.bind(true))


func close() -> void:
	hide()


func _on_card_chosen(data: WeaponData) -> void:
	_set_inputs_enabled(false)
	card_selected.emit(data)


## Locks the Re-roll button while its rewarded ad is showing (the cards stay usable).
func set_reroll_busy(busy: bool) -> void:
	_reroll_pending = busy
	_reroll_button.disabled = busy


func _set_inputs_enabled(enabled: bool) -> void:
	_reroll_button.disabled = not enabled or _reroll_pending
	for child: Node in _cards.get_children():
		var card := child as UpgradeCard
		if card != null:
			card.disabled = not enabled
