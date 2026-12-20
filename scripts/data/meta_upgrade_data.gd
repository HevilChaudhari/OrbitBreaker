class_name MetaUpgradeData
extends Resource
## A permanent Hangar upgrade. `id` must match the GameState property that stores its level.

@export var id: StringName
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var color: Color = Color(0.2, 0.95, 1.0)
@export var max_level: int = 10

@export_group("Effect")
## Effective value at level 0 and the increase per level.
@export var base_value: float = 0.0
@export var value_per_level: float = 1.0
## Format string for display; the value is multiplied by display_scale first.
@export var value_format: String = "%d"
@export var display_scale: float = 1.0

@export_group("Cost")
@export var base_cost: int = 20
@export var cost_growth: float = 1.35


func value_at(level: int) -> float:
	return base_value + value_per_level * float(level)


func format_value(level: int) -> String:
	return value_format % (value_at(level) * display_scale)


## Price of going from `level` to `level + 1`.
func cost_for(level: int) -> int:
	return roundi(float(base_cost) * pow(cost_growth, float(level)))
