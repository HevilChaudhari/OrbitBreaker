class_name ShieldedDrone
extends SwarmDrone
## A drone wrapped in an energy shield. Damage has to chew through the shield first (it scales
## with the sector's enemy HP like normal health), then the drone underneath behaves like any
## other. The EMP and the ring's shield swat ignore the energy shield.

@export var shield_health: float = 4.0

var shield: float = 0.0
var max_shield: float = 0.0

@onready var _shield_ring: Line2D = $Shield


func _ready() -> void:
	super()
	max_shield = shield_health * health_scale
	shield = max_shield


func is_shielded() -> bool:
	return shield > 0.0


func take_damage(amount: float) -> void:
	if _dead:
		return
	if shield <= 0.0:
		super(amount)
		return
	var absorbed: float = minf(amount, shield)
	shield -= absorbed
	_queue_number(absorbed, false)
	if shield <= 0.0:
		_break_shield()
		if amount > absorbed:
			super(amount - absorbed)
	else:
		_shield_ring.modulate = Color(2.5, 2.5, 2.5)
		create_tween().tween_property(_shield_ring, "modulate", Color.WHITE, 0.12)


func _break_shield() -> void:
	var tween: Tween = create_tween().set_parallel(true)
	tween.tween_property(_shield_ring, "scale", Vector2.ONE * 1.7, 0.2)
	tween.tween_property(_shield_ring, "modulate:a", 0.0, 0.2)
	tween.chain().tween_callback(_shield_ring.hide)
