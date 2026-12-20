class_name MissionData
extends Resource
## One kind of daily mission. Three are picked per day from the pool in RetentionManager.
## Progress comes from combat through RetentionManager.report() / report_max() using `stat`.

enum Track {
	## Progress adds up across runs (kills, blocks...).
	SUM,
	## Progress is the best value seen (e.g. highest wave reached).
	MAX,
}

@export var id: StringName
## May contain one %d, replaced by `target`. Example: "Destroy %d Drones".
@export var title: String = "Destroy %d Drones"
@export var stat: StringName
@export var track: Track = Track.SUM
@export var target: int = 10
@export var reward_cores: int = 50
@export var reward_gems: int = 5


func describe() -> String:
	return title % target if title.contains("%d") else title
