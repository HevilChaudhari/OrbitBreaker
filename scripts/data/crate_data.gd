class_name CrateData
extends Resource
## A Tech Crate. Opening one rolls ONE outcome: a pile of Tech Cores or a permanent blueprint
## buff, picked by weight. If every blueprint is already maxed it always pays cores.

@export var id: StringName
@export var display_name: String = "Tech Crate"
@export var gem_cost: int = 50
@export var color: Color = Color(0.0, 0.9, 1.0)

@export_group("Outcomes")
@export var cores_min: int = 800
@export var cores_max: int = 1600
@export var cores_weight: float = 70.0
@export var blueprint_weight: float = 30.0
## Blueprint stacks granted when the blueprint outcome is rolled.
@export var blueprint_stacks: int = 1
