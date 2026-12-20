class_name WeaponManager
extends Node
## Owns the in-run upgrade pool. Each WeaponData in `catalog` is either a weapon (its scene is
## spawned on first pick and levelled up afterwards) or a passive (its value is exposed
## through get_stat() for the arena to apply). Nothing here knows about the UI.

signal upgrade_applied(data: WeaponData, new_level: int)
## A weapon node was created (first pick). Lets the arena hook its `fired` signal.
signal weapon_added(data: WeaponData, weapon: Weapon)
## A passive changed; re-read get_stat().
signal stats_changed

@export var catalog: Array[WeaponData] = []

## StringName id -> int level. Missing = not owned.
var levels: Dictionary = {}

var _weapons: Dictionary = {}
var _ring: OrbitalRing
var _station: Station
var _projectile_parent: Node
var _damage_multiplier: float = 1.0


func setup(ring: OrbitalRing, station: Station, projectile_parent: Node) -> void:
	_ring = ring
	_station = station
	_projectile_parent = projectile_parent


## Grants every catalog entry flagged starts_owned (the Twin Laser).
func grant_starting_weapons() -> void:
	for data: WeaponData in catalog:
		if data.starts_owned and get_level(data.id) == 0:
			apply_upgrade(data)


func get_level(id: StringName) -> int:
	return int(levels.get(id, 0))


## Sum of value_per_level * level over all passives that modify `stat`.
func get_stat(stat: StringName) -> float:
	var total: float = 0.0
	for data: WeaponData in catalog:
		if data.kind == WeaponData.Kind.PASSIVE and data.stat == stat:
			total += data.value_per_level * float(get_level(data.id))
	return total


## Up to `count` distinct upgrades that aren't maxed out, in random order.
func roll_choices(count: int) -> Array[WeaponData]:
	var pool: Array[WeaponData] = []
	for data: WeaponData in catalog:
		if get_level(data.id) < data.max_level:
			pool.append(data)
	pool.shuffle()
	var picked: Array[WeaponData] = []
	for i: int in mini(count, pool.size()):
		picked.append(pool[i])
	return picked


func apply_upgrade(data: WeaponData) -> void:
	var new_level: int = mini(get_level(data.id) + 1, data.max_level)
	levels[data.id] = new_level
	if data.kind == WeaponData.Kind.WEAPON:
		var weapon: Weapon = _weapons.get(data.id) as Weapon
		if weapon == null:
			weapon = _spawn_weapon(data)
		if weapon != null:
			weapon.set_level(new_level)
	else:
		stats_changed.emit()
	upgrade_applied.emit(data, new_level)


## Re-applies saved upgrade levels (id String -> level) on top of the starting weapons.
func restore_levels(saved: Dictionary) -> void:
	for data: WeaponData in catalog:
		var target: int = mini(int(saved.get(String(data.id), 0)), data.max_level)
		while get_level(data.id) < target:
			apply_upgrade(data)


## All weapon damage is multiplied by this (the Hangar Base Damage upgrade).
func set_damage_multiplier(multiplier: float) -> void:
	_damage_multiplier = multiplier
	for weapon: Weapon in _weapons.values():
		weapon.set_damage_multiplier(multiplier)


func get_weapon(id: StringName) -> Weapon:
	return _weapons.get(id) as Weapon


func _spawn_weapon(data: WeaponData) -> Weapon:
	if data.scene == null:
		push_warning("WeaponManager: %s has no scene" % data.id)
		return null
	var weapon := data.scene.instantiate() as Weapon
	weapon.setup(_station, _projectile_parent)
	weapon.set_damage_multiplier(_damage_multiplier)
	_mount_for(data.mount).add_child(weapon)
	_weapons[data.id] = weapon
	weapon_added.emit(data, weapon)
	return weapon


func _mount_for(mount: WeaponData.Mount) -> Node:
	match mount:
		WeaponData.Mount.TURRET_SLOT:
			return _ring.turret_slot
		WeaponData.Mount.RING:
			return _ring
		WeaponData.Mount.STATION:
			return _station
		_:
			return self
