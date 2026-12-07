class_name TalentNodeData
extends Resource

## One node in a talent column. Columns map to derived modifiers the same way
## the starter pack defined them: speed -> miss, dmg -> DoT, armor -> slow.

enum Column { SPEED, DMG, ARMOR }

@export var node_id: StringName = &""
@export var title: String = ""
@export var column: Column = Column.SPEED
@export var tier: int = 1
@export var prerequisite_id: StringName = &""
@export var max_rank: int = 1
@export var effect_tag: StringName = &"" # e.g. &"miss", &"dot", &"slow"
@export var value_per_rank: float = 0.05
