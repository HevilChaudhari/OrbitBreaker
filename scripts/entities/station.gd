class_name Station
extends Node2D
## The central space station. Owns Hull HP; everything that hurts it calls take_damage().

signal hull_changed(current: float, maximum: float)
signal destroyed
## Hull was lost (drives screen shake and audio).
signal damaged(amount: float)

## Contact radius used by enemies, projectiles and shards.
@export var radius: float = 66.0
@export var max_hull: float = 100.0

var hull: float = 100.0

var _invulnerable_for: float = 0.0

@onready var _core: Node2D = $Core


func _ready() -> void:
	hull = max_hull
	hull_changed.emit(hull, max_hull)


func _process(delta: float) -> void:
	_core.rotation += delta * 0.6
	if _invulnerable_for > 0.0:
		_invulnerable_for -= delta
		# Gentle pulse so the player can see the grace period.
		modulate.a = 0.55 + 0.25 * sin(Time.get_ticks_msec() * 0.015)
		if _invulnerable_for <= 0.0:
			modulate.a = 1.0


## Applies the upgrade-adjusted hull and fully repairs.
func configure(new_max_hull: float) -> void:
	max_hull = new_max_hull
	hull = max_hull
	hull_changed.emit(hull, max_hull)


func take_damage(amount: float) -> void:
	if hull <= 0.0 or _invulnerable_for > 0.0:
		return
	hull = maxf(0.0, hull - amount)
	hull_changed.emit(hull, max_hull)
	damaged.emit(amount)
	_flash()
	if hull <= 0.0:
		destroyed.emit()


func repair(amount: float) -> void:
	if hull <= 0.0:
		return
	hull = minf(max_hull, hull + amount)
	hull_changed.emit(hull, max_hull)


func _flash() -> void:
	modulate = Color(1.0, 0.35, 0.35)
	create_tween().tween_property(self, "modulate", Color.WHITE, 0.2)


## Sets the hull directly (restoring a saved run).
func set_hull(value: float) -> void:
	hull = clampf(value, 0.0, max_hull)
	hull_changed.emit(hull, max_hull)


## Brings a destroyed station back at `fraction` of its max hull, immune to damage for a moment.
func revive(fraction: float, invulnerable_seconds: float = 2.5) -> void:
	hull = maxf(1.0, max_hull * clampf(fraction, 0.0, 1.0))
	_invulnerable_for = invulnerable_seconds
	hull_changed.emit(hull, max_hull)
