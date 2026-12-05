class_name HealthComponent
extends Node

signal health_changed(current_hp: float, max_hp: float, shield_hp: float)
signal died()

@export var max_hp: float = 250.0
@export var cover_damage_reduction: float = 0.50

var current_hp: float = 250.0
var shield_hp: float = 0.0
var is_dead: bool = false

var dot_dps: float = 0.0
var dot_timer: float = 0.0
var slow_timer: float = 0.0

func _ready() -> void:
	reset()

func reset() -> void:
	current_hp = max_hp
	shield_hp = 0.0
	is_dead = false
	dot_dps = 0.0
	dot_timer = 0.0
	slow_timer = 0.0
	health_changed.emit(current_hp, max_hp, shield_hp)

func _process(delta: float) -> void:
	if is_dead:
		return

	if slow_timer > 0.0:
		slow_timer = maxf(0.0, slow_timer - delta)

	if dot_timer > 0.0:
		dot_timer -= delta
		var tick: float = dot_dps * delta
		_apply_raw_damage(tick, false, Color(0.85, 0.35, 1.0), false)

func is_slowed() -> bool:
	return slow_timer > 0.0

func apply_shield(amount: float) -> void:
	if is_dead:
		return
	shield_hp = minf(max_hp * 0.6, shield_hp + amount)
	health_changed.emit(current_hp, max_hp, shield_hp)
	var owner_3d := get_parent() as Node3D
	if owner_3d:
		GameEvents.combat_text_requested.emit(owner_3d.global_position + Vector3(0, 2.2, 0), "+%d SHIELD" % roundi(amount), Color(0.55, 0.78, 1.0), false)

func apply_dot(dps: float, duration: float) -> void:
	if is_dead or dps <= 0.0:
		return
	dot_dps = dps
	dot_timer = duration

func apply_slow(duration: float) -> void:
	if is_dead or duration <= 0.0:
		return
	slow_timer = maxf(slow_timer, duration)
	var owner_3d := get_parent() as Node3D
	if owner_3d:
		GameEvents.combat_text_requested.emit(owner_3d.global_position + Vector3(0, 2.3, 0), "SLOWED!", Color(0.45, 0.9, 1.0), false)

func take_damage(amount: float, is_crit: bool = false, text_color: Color = Color.WHITE) -> void:
	if is_dead:
		return

	var mitigated: float = amount
	var cover_comp := get_parent().get_node_or_null("CoverComponent")
	if cover_comp and cover_comp.in_cover and not cover_comp.is_peeking:
		mitigated *= (1.0 - cover_damage_reduction)
		var owner_3d := get_parent() as Node3D
		if owner_3d:
			GameEvents.combat_text_requested.emit(owner_3d.global_position + Vector3(0, 2.4, 0), "COVERED -50%", Color(0.5, 0.85, 1.0), false)

	_apply_raw_damage(mitigated, is_crit, text_color, true)

func _apply_raw_damage(amount: float, is_crit: bool, text_color: Color, show_number: bool) -> void:
	if is_dead or amount <= 0.0:
		return

	var remaining: float = amount
	if shield_hp > 0.0:
		var absorbed: float = minf(shield_hp, remaining)
		shield_hp -= absorbed
		remaining -= absorbed
		if show_number and absorbed >= 1.0:
			var owner_3d := get_parent() as Node3D
			if owner_3d:
				GameEvents.combat_text_requested.emit(owner_3d.global_position + Vector3(0, 2.0, 0), "(%d ABSORBED)" % roundi(absorbed), Color(0.7, 0.8, 1.0), false)

	current_hp = maxf(0.0, current_hp - remaining)
	health_changed.emit(current_hp, max_hp, shield_hp)

	if show_number and remaining >= 1.0:
		var owner_3d := get_parent() as Node3D
		if owner_3d:
			GameEvents.combat_text_requested.emit(owner_3d.global_position + Vector3(0, 1.9, 0), str(roundi(remaining)), text_color, is_crit)

	if current_hp <= 0.0 and not is_dead:
		is_dead = true
		died.emit()
