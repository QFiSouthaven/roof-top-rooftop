class_name ClassData
extends Resource

## One selectable class. Ported from the rpg-systems starter pack; pure data,
## rules live in features/loadouts/loadout.gd.

@export var class_id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var base_health: float = 100.0
@export var base_stamina: float = 100.0
@export var base_willpower: float = 100.0
@export var base_agility: float = 100.0
@export var specs: Array[Resource] = []
