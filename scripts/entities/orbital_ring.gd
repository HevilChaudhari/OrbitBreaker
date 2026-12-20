class_name OrbitalRing
extends Node2D
## Ring around the station: a curved shield arc plus one turret slot (WeaponManager mounts
## the Twin Laser there).
## It does not rotate itself; OrbitalController drives `rotation`.
##
## Anything in group "shield_blockable" that touches the arc is swatted via
## on_shield_block() and reported through projectile_blocked.

signal projectile_blocked(charge: float)
## Same event, with where it happened and which way the contact normal points (for sparks).
signal blocked_at(point: Vector2, outward: Vector2)
## What was blocked: an enemy projectile's kind (&"standard", &"sniper", &"boss") or &"contact".
signal shot_blocked(kind: StringName)

@export var ring_radius: float = 230.0
@export var shield_arc_degrees: float = 110.0
@export var shield_thickness: float = 22.0
## Local angle (degrees, 0 = +X, clockwise) at the middle of the shield arc. -90 = up.
@export var shield_center_degrees: float = -90.0
## Local angle (degrees) of the turret mount.
@export var turret_slot_degrees: float = 90.0

@onready var track: Line2D = %Track
@onready var shield_arc: Line2D = %ShieldArc
@onready var shield_glow: Line2D = %ShieldGlow
@onready var turret_slot: Node2D = %TurretSlot


func _ready() -> void:
	add_to_group(&"orbital_ring")
	rebuild_geometry()


func _physics_process(_delta: float) -> void:
	var shield_dir: float = global_rotation + deg_to_rad(shield_center_degrees)
	var half_arc: float = deg_to_rad(shield_arc_degrees) * 0.5
	var half_thickness: float = shield_thickness * 0.5

	for node: Node in get_tree().get_nodes_in_group(&"shield_blockable"):
		var body := node as Node2D
		if body == null or not body.has_method(&"on_shield_block"):
			continue
		var offset: Vector2 = body.global_position - global_position
		var reach: float = half_thickness
		if body.has_method(&"get_hit_radius"):
			reach += float(body.call(&"get_hit_radius"))
		if absf(offset.length() - ring_radius) > reach:
			continue
		if absf(angle_difference(shield_dir, offset.angle())) > half_arc:
			continue
		var charge: float = 0.0
		var raw: Variant = body.get(&"emp_charge_value")
		if raw != null:
			charge = float(raw)
		var kind: StringName = &"contact"
		if body.has_method(&"get_block_kind"):
			kind = body.call(&"get_block_kind")
		body.call(&"on_shield_block")
		shot_blocked.emit(kind)
		projectile_blocked.emit(charge)
		blocked_at.emit(body.global_position, offset.normalized())
		_flash_shield()


## Distance along a ray (unit `direction` from `origin`) at which the shield arc stops it,
## or -1 if it would pass through a gap. Used by the boss beam.
func intercept_ray(origin: Vector2, direction: Vector2) -> float:
	var to_origin: Vector2 = origin - global_position
	var b: float = to_origin.dot(direction)
	var discriminant: float = b * b - (to_origin.dot(to_origin) - ring_radius * ring_radius)
	if discriminant < 0.0:
		return -1.0
	var t: float = -b - sqrt(discriminant)
	if t < 0.0:
		return -1.0
	var hit: Vector2 = origin + direction * t - global_position
	var shield_dir: float = global_rotation + deg_to_rad(shield_center_degrees)
	if absf(angle_difference(shield_dir, hit.angle())) <= deg_to_rad(shield_arc_degrees) * 0.5:
		return t
	return -1.0


## Recolours the ring and shield for the sector theme (the glow and track are translucent versions).
func set_accent(color: Color) -> void:
	track.default_color = Color(color, 0.28)
	shield_glow.default_color = Color(color, 0.2)
	shield_arc.default_color = color.lightened(0.45)


## Rebuilds the arc and slot from the exported values (call after changing shield_arc_degrees).
func rebuild_geometry() -> void:
	var circle := PackedVector2Array()
	var steps: int = 96
	for i: int in steps:
		circle.append(Vector2.from_angle(TAU * float(i) / float(steps)) * ring_radius)
	track.points = circle

	var half_arc: float = deg_to_rad(shield_arc_degrees) * 0.5
	var start: float = deg_to_rad(shield_center_degrees) - half_arc
	var arc_steps: int = maxi(8, int(shield_arc_degrees / 4.0))
	var arc := PackedVector2Array()
	for i: int in arc_steps + 1:
		var a: float = start + (half_arc * 2.0) * float(i) / float(arc_steps)
		arc.append(Vector2.from_angle(a) * ring_radius)
	shield_arc.points = arc
	shield_arc.width = shield_thickness * 0.7
	shield_glow.points = arc
	shield_glow.width = shield_thickness * 1.8

	var slot_angle: float = deg_to_rad(turret_slot_degrees)
	turret_slot.position = Vector2.from_angle(slot_angle) * ring_radius
	turret_slot.rotation = slot_angle


func _flash_shield() -> void:
	shield_arc.modulate = Color(3.0, 3.0, 3.0)
	shield_glow.modulate = Color(2.0, 2.0, 2.0)
	var tween: Tween = create_tween().set_parallel(true)
	tween.tween_property(shield_arc, "modulate", Color.WHITE, 0.15)
	tween.tween_property(shield_glow, "modulate", Color.WHITE, 0.15)
