class_name EnemySpawnData
extends Resource
## One enemy type in the spawn catalog: which scene, from which wave, how often. A sector picks
## the rows it allows by name (SectorData.enabled_enemies), so the same row serves every sector.

## Matches SectorData.enabled_enemies, e.g. "SwarmDrone".
@export var enemy_name: String = ""
@export var scene: PackedScene
## First wave this enemy can appear in.
@export var min_wave: int = 1
## Relative chance against the other eligible rows.
@export var weight: float = 1.0
## Cap per wave (0 = unlimited). Keeps stationary enemies like snipers from piling up.
@export var max_per_wave: int = 0
## Cap per wave in endless runs (-1 = same as max_per_wave).
@export var endless_max_per_wave: int = -1


func cap_for(endless: bool) -> int:
	return endless_max_per_wave if endless and endless_max_per_wave >= 0 else max_per_wave
