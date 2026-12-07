extends Node

signal combat_text_requested(world_pos: Vector3, text: String, color: Color, is_crit: bool)
signal match_state_changed(state_name: String, player_score: int, enemy_score: int)
signal round_finished(winner_name: String, player_score: int, enemy_score: int)
signal target_changed(target_node: Node3D)
signal ability_used(owner_node: Node3D, ability_id: String)
signal cover_state_changed(owner_node: Node3D, in_cover: bool, is_peeking: bool)
signal projectile_impacted(shooter: Node3D, target: Node3D, is_crit: bool, killed: bool)
