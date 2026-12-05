class_name ArenaManager
extends Node

@export var player_path: NodePath
@export var enemy_path: NodePath
@export var player_spawn_path: NodePath
@export var enemy_spawn_path: NodePath
@export var round_duration: float = 120.0
@export var rounds_to_win: int = 2

var player: Node3D
var enemy: Node3D
var player_spawn: Marker3D
var enemy_spawn: Marker3D

var player_score: int = 0
var enemy_score: int = 0
var time_remaining: float = 120.0
var match_active: bool = false
var round_over: bool = false
var countdown_timer: float = 0.0

func _ready() -> void:
	player = get_node_or_null(player_path)
	enemy = get_node_or_null(enemy_path)
	player_spawn = get_node_or_null(player_spawn_path)
	enemy_spawn = get_node_or_null(enemy_spawn_path)

	if player and player.has_node("HealthComponent"):
		player.get_node("HealthComponent").died.connect(_on_player_died)
	if enemy and enemy.has_node("HealthComponent"):
		enemy.get_node("HealthComponent").died.connect(_on_enemy_died)

	call_deferred("_start_round")

func _process(delta: float) -> void:
	if round_over:
		return

	if countdown_timer > 0.0:
		countdown_timer -= delta
		if countdown_timer <= 0.0:
			match_active = true
			_set_combatants_enabled(true)
			GameEvents.match_state_changed.emit("FIGHT!", player_score, enemy_score)
		else:
			GameEvents.match_state_changed.emit("DUEL IN %d..." % ceili(countdown_timer), player_score, enemy_score)
		return

	if match_active:
		time_remaining -= delta
		if time_remaining <= 0.0:
			time_remaining = 0.0
			_resolve_timeout()

func _start_round() -> void:
	round_over = false
	match_active = false
	time_remaining = round_duration
	countdown_timer = 2.0

	if player and player_spawn:
		player.global_transform = player_spawn.global_transform
		if player.has_method("reset_for_round"):
			player.reset_for_round()
	if enemy and enemy_spawn:
		enemy.global_transform = enemy_spawn.global_transform
		if enemy.has_method("reset_for_round"):
			enemy.reset_for_round()

	_set_combatants_enabled(false)
	if enemy:
		GameEvents.target_changed.emit(enemy)
	GameEvents.match_state_changed.emit("PREPARE", player_score, enemy_score)

func _set_combatants_enabled(enabled: bool) -> void:
	if player and "controls_enabled" in player:
		player.controls_enabled = enabled
	if enemy and "ai_enabled" in enemy:
		enemy.ai_enabled = enabled

func _on_player_died() -> void:
	if round_over:
		return
	enemy_score += 1
	_finish_round("OPPONENT WINS THE ROUND")

func _on_enemy_died() -> void:
	if round_over:
		return
	player_score += 1
	_finish_round("YOU WIN THE ROUND")

func _resolve_timeout() -> void:
	var p_hp: float = player.get_node("HealthComponent").current_hp if player else 0.0
	var e_hp: float = enemy.get_node("HealthComponent").current_hp if enemy else 0.0
	if p_hp >= e_hp:
		player_score += 1
		_finish_round("TIME UP - YOU WIN")
	else:
		enemy_score += 1
		_finish_round("TIME UP - OPPONENT WINS")

func _finish_round(banner: String) -> void:
	round_over = true
	match_active = false
	_set_combatants_enabled(false)
	GameEvents.round_finished.emit(banner, player_score, enemy_score)

func restart_match() -> void:
	if player_score >= rounds_to_win or enemy_score >= rounds_to_win:
		player_score = 0
		enemy_score = 0
	_start_round()
