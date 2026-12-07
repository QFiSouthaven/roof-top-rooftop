class_name SpecData
extends Resource

## One specialization under a class. Flat bonuses only; Loadout applies them.

@export var spec_id: StringName = &""
@export var display_name: String = ""
@export var parent_class_id: StringName = &""
@export_multiline var summary: String = ""
@export var speed_bonus: float = 0.0
@export var dmg_bonus: float = 0.0
@export var armor_bonus: float = 0.0
