class_name WeaponData
extends Resource
## One entry in the in-run upgrade pool: either a weapon (spawns a Weapon scene and levels it)
## or a passive (adds `value_per_level` to a named stat that the arena reads back).

enum Kind { WEAPON, PASSIVE }
## Where a weapon scene gets attached by WeaponManager.
enum Mount { NONE, TURRET_SLOT, RING, STATION }

@export var id: StringName
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var kind: Kind = Kind.WEAPON
@export var max_level: int = 5
@export var color: Color = Color(0.2, 0.95, 1.0)
## One line per level (index 0 = level 1), shown on the card for the level being offered.
@export var level_notes: PackedStringArray = PackedStringArray()
## AudioManager sound played whenever the weapon fires (empty = silent).
@export var fire_sound: StringName

@export_group("Weapon")
@export var scene: PackedScene
@export var mount: Mount = Mount.NONE
## Granted at the start of every run (the Twin Laser).
@export var starts_owned: bool = false

@export_group("Passive")
## Stat key read via WeaponManager.get_stat(), e.g. &"shield_arc".
@export var stat: StringName
@export var value_per_level: float = 0.0


func note_for_level(level: int) -> String:
	if level_notes.is_empty():
		return ""
	return level_notes[clampi(level - 1, 0, level_notes.size() - 1)]
