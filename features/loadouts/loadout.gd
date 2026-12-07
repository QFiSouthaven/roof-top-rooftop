class_name Loadout
extends RefCounted

## Scene-free loadout rules: a chosen class + spec + unlocked talent ranks, and
## the numbers derived from them. Deliberately RefCounted (no nodes, no scene)
## so it is headless-testable and network-ready, like CombatEngine. This is the
## spine-compliant replacement for the starter pack's Node-based
## ClassManager/TalentManager/ProgressTracker — those owned numbers in Nodes.
##
## Data lives in res://resources/loadouts/ as Resources. Nothing here is wired
## into CombatEngine yet: combat_modifiers() is inert until the duel
## integration step, so the agreed build order and the seeded damage
## assertions stay untouched.

const XP_TO_NEXT_BASE := 100
const XP_CURVE := 1.25
const POINTS_PER_LEVEL := 1

var class_data: ClassData
var spec_data: SpecData
## node_id: StringName -> unlocked rank: int
var talent_ranks: Dictionary = {}
var talent_points := 0
var level := 1
var xp := 0
var xp_to_next := XP_TO_NEXT_BASE

var _unlocked_nodes: Array[TalentNodeData] = []


func set_class(p_class: ClassData) -> void:
	class_data = p_class


func set_spec(p_spec: SpecData) -> void:
	spec_data = p_spec


func rank_of(node: TalentNodeData) -> int:
	return int(talent_ranks.get(node.node_id, 0))


## Base bars from the class, or empty when no class is selected.
func base_stats() -> Dictionary:
	if class_data == null:
		return {}
	return {
		&"health": class_data.base_health,
		&"stamina": class_data.base_stamina,
		&"willpower": class_data.base_willpower,
		&"agility": class_data.base_agility,
	}


## Flat modifiers for a future duel integration: spec bonuses plus the summed
## talent columns (speed -> miss_chance, dmg -> dot_power, armor -> slow_power).
func combat_modifiers() -> Dictionary:
	var mods := {
		&"dmg_bonus": 0.0,
		&"speed_bonus": 0.0,
		&"armor_bonus": 0.0,
		&"miss_chance": 0.0,
		&"dot_power": 0.0,
		&"slow_power": 0.0,
	}
	if spec_data != null:
		mods[&"dmg_bonus"] = spec_data.dmg_bonus
		mods[&"speed_bonus"] = spec_data.speed_bonus
		mods[&"armor_bonus"] = spec_data.armor_bonus
	for node in _unlocked_nodes:
		var total: float = node.value_per_rank * rank_of(node)
		match node.column:
			TalentNodeData.Column.SPEED:
				mods[&"miss_chance"] += total
			TalentNodeData.Column.DMG:
				mods[&"dot_power"] += total
			TalentNodeData.Column.ARMOR:
				mods[&"slow_power"] += total
	return mods


func can_unlock(node: TalentNodeData) -> bool:
	if talent_points <= 0:
		return false
	if rank_of(node) >= node.max_rank:
		return false
	if node.prerequisite_id != &"" and int(talent_ranks.get(node.prerequisite_id, 0)) <= 0:
		return false
	return true


func unlock(node: TalentNodeData) -> bool:
	if not can_unlock(node):
		return false
	talent_points -= 1
	talent_ranks[node.node_id] = rank_of(node) + 1
	_unlocked_nodes.append(node)
	return true


## Feeds XP; every level grants POINTS_PER_LEVEL talent points. Returns the
## number of levels gained. Curve: 100, then *1.25 compounding per level.
func add_xp(amount: int) -> int:
	xp += amount
	var gained := 0
	while xp >= xp_to_next:
		xp -= xp_to_next
		level += 1
		gained += 1
		xp_to_next = int(xp_to_next * XP_CURVE)
		talent_points += POINTS_PER_LEVEL
	return gained
