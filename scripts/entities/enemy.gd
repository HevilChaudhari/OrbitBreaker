class_name Enemy
extends Node2D
## Shared behaviour for everything the player shoots at: health, hit flash, damage numbers,
## slow effects, EMP and shield reactions. Subclasses implement _behave() (movement and attacks).
##
## Joins "enemies" so weapons can target it and, if `blockable`, "shield_blockable" so the
## ring can swat it. It only talks to the rest of the game through signals.

## Killed by damage or EMP: the arena drops loot for this. Not emitted when the shield swats it.
signal died(enemy: Enemy)
## The enemy dealt damage to the station (drone contact, boss beam ticks).
signal hit_station(enemy: Enemy, damage: float)
## `kind` picks the projectile style (see EnemyProjectile.apply_kind).
signal shot_fired(origin: Vector2, direction: Vector2, damage: float, speed: float, kind: StringName)
## Throttled so rapid ticks (saw blades) read as a few numbers instead of a blur.
signal damaged(amount: float, at: Vector2)
signal health_changed(current: float, maximum: float)

@export var max_health: float = 2.0
@export var hit_radius: float = 28.0
@export var contact_damage: float = 10.0
## EMP charge granted when the shield swats this enemy.
@export var emp_charge_value: float = 4.0
@export var vfx_color: Color = Color(1.0, 0.2, 0.6)
@export var blockable: bool = true
## Sector gravity wells speed this enemy up as it nears the station. Enemies that hold a
## position instead of charging (snipers, bosses) turn this off.
@export var gravity_affected: bool = true

@export_group("Feedback")
@export var hit_flash_color: Color = Color(3.0, 3.0, 3.0)
@export var hit_flash_time: float = 0.06
## Minimum seconds between floating damage numbers for one enemy.
@export var number_interval: float = 0.12

var health: float = 0.0
var max_hp: float = 0.0
var health_scale: float = 1.0
var speed_scale: float = 1.0

## Set by the spawner for gravity_pull sectors; 0 = no gravity.
var gravity_strength: float = 0.0
var gravity_range: float = 800.0

var _target: Station
var _dead: bool = false
var _slow_multiplier: float = 1.0
var _slow_time: float = 0.0
var _flash_tween: Tween
var _pending_number: float = 0.0
var _last_number_msec: int = 0
var _tint_targets: Array[CanvasItem] = []
var _gravity_factor: float = 1.0


func _ready() -> void:
	add_to_group(&"enemies")
	if blockable:
		add_to_group(&"shield_blockable")
	max_hp = max_health * health_scale
	health = max_hp
	_tint_targets = _find_tint_targets()


## Call before adding to the tree.
func setup(target: Station, p_health_scale: float = 1.0, p_speed_scale: float = 1.0) -> void:
	_target = target
	health_scale = p_health_scale
	speed_scale = p_speed_scale


func _process(delta: float) -> void:
	if _dead or _target == null:
		return
	if _slow_time > 0.0:
		_slow_time -= delta
		if _slow_time <= 0.0:
			_set_chilled(false)
	_update_gravity()
	_behave(delta)


## Enables the sector gravity well for this enemy (see SectorData.gravity_strength).
func set_gravity(strength: float, well_range: float) -> void:
	gravity_strength = strength
	gravity_range = well_range


## Movement speed multiplier: sector speed, frost slow and gravity combined. Walking enemies
## multiply their base speed by this.
func _speed_factor() -> float:
	return speed_scale * _slow_multiplier * _gravity_factor


## Gravity grows with the square of how deep into the well the enemy is, so the pull is gentle
## at the edge of the screen and savage near the ring.
func _update_gravity() -> void:
	if gravity_strength <= 0.0 or not gravity_affected:
		_gravity_factor = 1.0
		return
	var depth: float = clampf(1.0 - global_position.distance_to(_target.global_position) / gravity_range, 0.0, 1.0)
	_gravity_factor = 1.0 + gravity_strength * depth * depth


## Override: movement, shooting, special attacks.
func _behave(_delta: float) -> void:
	pass


## Override: extra reaction to dying (e.g. splitting). Runs after `died` is emitted.
func _on_died() -> void:
	pass


func get_hit_radius() -> float:
	return hit_radius


func is_dead() -> bool:
	return _dead


func take_damage(amount: float) -> void:
	if _dead:
		return
	health -= amount
	var killed: bool = health <= 0.0
	_queue_number(amount, killed)
	health_changed.emit(maxf(health, 0.0), max_hp)
	if killed:
		die()
	else:
		_hit_flash()


## Killed (by weapons or EMP): reports death so loot drops.
func die() -> void:
	if _dead:
		return
	_dead = true
	_leave_groups()
	if _flash_tween != null:
		_flash_tween.kill()
	modulate = Color.WHITE
	died.emit(self)
	_on_died()
	_pop()


## EMP shockwave contact. Called once per enemy per shockwave.
func emp_hit() -> void:
	die()


## Ring contact: destroyed without loot.
func on_shield_block() -> void:
	if _dead:
		return
	_dead = true
	_leave_groups()
	if _flash_tween != null:
		_flash_tween.kill()
	_pop()


## Slows movement to `multiplier` (0..1) for `duration` seconds. A stronger slow wins; time refreshes.
func apply_slow(multiplier: float, duration: float) -> void:
	if _dead:
		return
	if _slow_time <= 0.0:
		_slow_multiplier = multiplier
	else:
		_slow_multiplier = minf(_slow_multiplier, multiplier)
	_slow_time = maxf(_slow_time, duration)
	_set_chilled(true)


## True (and the enemy is removed) if it has touched the station. Helper for melee enemies.
func _crashed_into_station() -> bool:
	if global_position.distance_to(_target.global_position) > _target.radius + hit_radius:
		return false
	hit_station.emit(self, contact_damage)
	_dead = true
	_leave_groups()
	queue_free()
	return true


func _leave_groups() -> void:
	remove_from_group(&"enemies")
	remove_from_group(&"shield_blockable")


func _pop() -> void:
	var tween: Tween = create_tween().set_parallel(true)
	tween.tween_property(self, "scale", scale * 1.6, 0.15)
	tween.tween_property(self, "modulate:a", 0.0, 0.15)
	tween.chain().tween_callback(queue_free)


func _hit_flash() -> void:
	if _flash_tween != null:
		_flash_tween.kill()
	modulate = hit_flash_color
	_flash_tween = create_tween()
	_flash_tween.tween_interval(hit_flash_time)
	_flash_tween.tween_callback(func() -> void: modulate = Color.WHITE)


## Collects damage and emits it at most every `number_interval` seconds (always on the kill).
func _queue_number(amount: float, force: bool) -> void:
	_pending_number += amount
	var now: int = Time.get_ticks_msec()
	if force or float(now - _last_number_msec) / 1000.0 >= number_interval:
		damaged.emit(_pending_number, global_position)
		_pending_number = 0.0
		_last_number_msec = now


func _set_chilled(chilled: bool) -> void:
	if not chilled:
		_slow_multiplier = 1.0
	var tint: Color = Color(0.55, 0.85, 1.0) if chilled else Color.WHITE
	for item: CanvasItem in _tint_targets:
		item.self_modulate = tint


## Visual children that get the frost tint. Children tagged with meta "no_tint" are skipped.
func _find_tint_targets() -> Array[CanvasItem]:
	var found: Array[CanvasItem] = []
	for child: Node in get_children():
		var item := child as CanvasItem
		if item != null and not item.has_meta(&"no_tint") and (item is Polygon2D or item is Line2D):
			found.append(item)
	return found
