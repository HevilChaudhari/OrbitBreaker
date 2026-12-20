class_name BlueprintData
extends Resource
## A permanent buff found in Tech Crates. Stacks add on top of the Hangar upgrades;
## GameState reads them in get_max_hull(), get_damage_multiplier() and friends.

## Which stat it changes: &"hull", &"damage", &"core_bonus" or &"magnet".
@export var id: StringName
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var stat: StringName
@export var value_per_stack: float = 1.0
@export var max_stacks: int = 10
@export var color: Color = Color(0.0, 0.9, 1.0)


func format_bonus(stacks: int) -> String:
	var total: float = value_per_stack * float(stacks)
	match stat:
		&"hull":
			return "+%d HP" % roundi(total)
		&"magnet":
			return "+%d px" % roundi(total)
		_:
			return "+%d%%" % roundi(total * 100.0)
