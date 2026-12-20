class_name LoginRewardSchedule
extends Resource
## The 7-day login streak. Index 0 is Day 1. The last day also opens a free crate.

@export var cores: PackedInt32Array = PackedInt32Array([100, 150, 200, 300, 400, 500, 750])
@export var gems: PackedInt32Array = PackedInt32Array([5, 5, 10, 10, 15, 20, 50])
@export var final_day_crate: CrateData


func day_count() -> int:
	return cores.size()


func cores_for(day: int) -> int:
	return cores[clampi(day - 1, 0, cores.size() - 1)]


func gems_for(day: int) -> int:
	return gems[clampi(day - 1, 0, gems.size() - 1)]


func crate_for(day: int) -> CrateData:
	return final_day_crate if day >= day_count() else null
