class_name EventData
extends Resource
## A limited-time event card. Two kinds:
##   RUN     - launches a special run in `sector` (costs event energy).
##   COUNTER - counts `stat` during normal play while the event is active, then pays out.
## RetentionManager shows one RUN and one COUNTER event at a time and rotates through the
## pool each week, so adding a new .tres to its pool is all a new event needs.

enum Kind { RUN, COUNTER }

@export var id: StringName
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var kind: Kind = Kind.COUNTER
@export var color: Color = Color(1.0, 0.8, 0.2)

@export_group("Run event")
@export var sector: SectorData
## Event energy spent when the run is launched.
@export var energy_cost: int = 1

@export_group("Counter event")
@export var stat: StringName
@export var target: int = 3

@export_group("Rewards")
## Counter events pay this when claimed. (Run events pay through the sector's core multiplier.)
@export var reward_cores: int = 0
@export var reward_gems: int = 0
