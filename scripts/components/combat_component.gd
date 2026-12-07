class_name CombatComponent
extends Node

signal mana_changed(current_mana: float, max_mana: float)
signal ammo_changed(current_ammo: int, max_ammo: int, reloading: bool)
signal cast_started(ability_name: String, duration: float)
signal cast_finished()
signal cooldown_updated(ability_id: String, remaining: float, total: float)
signal fired()  # a projectile left the muzzle (drives crosshair kick)

# Gun-feel VFX (cosmetic only, spawned in _spawn_fire_vfx). Preloaded here so
# no scene wiring is needed in player/enemy .tscn files.
const MUZZLE_FLASH_SCENE: PackedScene = preload("res://scenes/vfx/muzzle_flash.tscn")
const TRACER_SCENE: PackedScene = preload("res://scenes/vfx/tracer.tscn")

@export var abilities: Array[AbilityData] = []
@export var projectile_scene: PackedScene
@export var max_mana: float = 100.0
@export var mana_regen_per_sec: float = 9.0
@export var gcd_duration: float = 1.0
@export var max_ammo: int = 18
@export var fire_rate: float = 0.16
@export var reload_duration: float = 1.3

var current_mana: float = 100.0
var current_ammo: int = 18
var is_reloading: bool = false
var reload_timer: float = 0.0

var gcd_remaining: float = 0.0
var fire_cooldown: float = 0.0
var cooldowns: Dictionary = {}

var casting_ability: AbilityData = null
var cast_timer: float = 0.0
var cast_target: Node3D = null
var cast_aim_point: Vector3 = Vector3.ZERO

func _ready() -> void:
	reset()

func reset() -> void:
	current_mana = max_mana
	current_ammo = max_ammo
	is_reloading = false
	reload_timer = 0.0
	gcd_remaining = 0.0
	fire_cooldown = 0.0
	cooldowns.clear()
	casting_ability = null
	cast_timer = 0.0
	mana_changed.emit(current_mana, max_mana)
	ammo_changed.emit(current_ammo, max_ammo, is_reloading)

func _process(delta: float) -> void:
	if current_mana < max_mana:
		current_mana = minf(max_mana, current_mana + mana_regen_per_sec * delta)
		mana_changed.emit(current_mana, max_mana)

	if gcd_remaining > 0.0:
		gcd_remaining = maxf(0.0, gcd_remaining - delta)

	if fire_cooldown > 0.0:
		fire_cooldown = maxf(0.0, fire_cooldown - delta)

	for id in cooldowns.keys():
		if cooldowns[id] > 0.0:
			cooldowns[id] = maxf(0.0, cooldowns[id] - delta)
			var total := _get_ability_cd(id)
			cooldown_updated.emit(id, cooldowns[id], total)

	if is_reloading:
		reload_timer -= delta
		if reload_timer <= 0.0:
			is_reloading = false
			current_ammo = max_ammo
			ammo_changed.emit(current_ammo, max_ammo, false)

	if casting_ability:
		cast_timer -= delta
		if cast_timer <= 0.0:
			var finished := casting_ability
			casting_ability = null
			cast_finished.emit()
			_execute_ability(finished, cast_target, cast_aim_point)

func _get_ability_cd(id: String) -> float:
	for ab in abilities:
		if ab and ab.id == id:
			return ab.cooldown
	return 1.0

func start_reload() -> void:
	if is_reloading or current_ammo == max_ammo:
		return
	is_reloading = true
	reload_timer = reload_duration
	ammo_changed.emit(current_ammo, max_ammo, true)

func try_primary_fire(muzzle_pos: Vector3, aim_point: Vector3) -> bool:
	if is_reloading or fire_cooldown > 0.0 or casting_ability != null:
		return false
	if current_ammo <= 0:
		start_reload()
		return false

	current_ammo -= 1
	fire_cooldown = fire_rate
	ammo_changed.emit(current_ammo, max_ammo, false)

	var is_crit := randf() < 0.20
	var dmg := 12.0 * (1.75 if is_crit else 1.0)
	_spawn_projectile(muzzle_pos, aim_point, dmg, 72.0, is_crit, Color(1.0, 0.85, 0.35), null)
	return true

func try_use_ability(slot_index: int, target: Node3D, aim_point: Vector3) -> bool:
	if slot_index < 0 or slot_index >= abilities.size():
		return false
	var ab := abilities[slot_index]
	if not ab or casting_ability != null:
		return false
	if ab.triggers_gcd and gcd_remaining > 0.0:
		return false
	if cooldowns.get(ab.id, 0.0) > 0.0:
		return false
	if current_mana < ab.mana_cost:
		return false

	if ab.execute_threshold > 0.0 and target and target.has_node("HealthComponent"):
		var hc: HealthComponent = target.get_node("HealthComponent")
		if (hc.current_hp / hc.max_hp) > ab.execute_threshold:
			var owner_3d := get_parent() as Node3D
			if owner_3d:
				GameEvents.combat_text_requested.emit(owner_3d.global_position + Vector3(0, 2.2, 0), "TARGET > 35% HP", Color(1.0, 0.4, 0.4), false)
			return false

	current_mana -= ab.mana_cost
	mana_changed.emit(current_mana, max_mana)

	if ab.triggers_gcd:
		gcd_remaining = gcd_duration
	if ab.cooldown > 0.0:
		cooldowns[ab.id] = ab.cooldown
		cooldown_updated.emit(ab.id, ab.cooldown, ab.cooldown)

	if ab.cast_time > 0.0:
		casting_ability = ab
		cast_timer = ab.cast_time
		cast_target = target
		cast_aim_point = aim_point
		cast_started.emit(ab.display_name, ab.cast_time)
	else:
		_execute_ability(ab, target, aim_point)
	return true

func _execute_ability(ab: AbilityData, target: Node3D, aim_point: Vector3) -> void:
	var owner_3d := get_parent() as Node3D
	if not owner_3d:
		return
	GameEvents.ability_used.emit(owner_3d, ab.id)

	if ab.id == "arcane_barrier":
		var hc := owner_3d.get_node_or_null("HealthComponent") as HealthComponent
		if hc:
			hc.apply_shield(ab.shield_amount)
		return

	if ab.id == "heroic_leap":
		var dir := (aim_point - owner_3d.global_position)
		dir.y = 0.0
		if dir.length() > 0.1 and owner_3d is CharacterBody3D:
			owner_3d.velocity = dir.normalized() * 26.0 + Vector3(0, 5.5, 0)
			var cover_comp := owner_3d.get_node_or_null("CoverComponent") as CoverComponent
			if cover_comp and cover_comp.in_cover:
				cover_comp.exit_cover()
		return

	if ab.id == "frost_nova":
		if target and target.global_position.distance_to(owner_3d.global_position) <= 14.0:
			var thc := target.get_node_or_null("HealthComponent") as HealthComponent
			if thc:
				thc.take_damage(ab.damage, false, ab.accent_color)
				thc.apply_slow(ab.slow_duration)
		return

	var muzzle_pos := owner_3d.global_position + Vector3(0, 1.4, 0)
	if owner_3d.has_method("get_muzzle_position"):
		muzzle_pos = owner_3d.get_muzzle_position()
	var final_aim := target.global_position + Vector3(0, 1.2, 0) if (target and aim_point == Vector3.ZERO) else aim_point
	var is_crit := randf() < 0.25
	var dmg := ab.damage * (1.6 if is_crit else 1.0)
	_spawn_projectile(muzzle_pos, final_aim, dmg, ab.projectile_speed, is_crit, ab.accent_color, ab)

func _spawn_projectile(muzzle_pos: Vector3, aim_point: Vector3, dmg: float, speed: float, is_crit: bool, color: Color, ab: AbilityData) -> void:
	if not projectile_scene:
		return
	var proj := projectile_scene.instantiate() as Projectile
	get_tree().current_scene.add_child(proj)
	proj.global_position = muzzle_pos
	var dir := (aim_point - muzzle_pos).normalized()
	proj.setup(get_parent(), dir, dmg, speed, is_crit, color, ab)
	# VFX hook: muzzle_pos is the shooter's Muzzle marker (weapon tip) when the
	# owner exposes get_muzzle_position(), else chest height — good either way.
	_spawn_fire_vfx(muzzle_pos, aim_point, dir)
	fired.emit()

## Muzzle flash + tracer on every successful fire. Purely cosmetic: every step
## is null-guarded so a missing scene or parent can never break firing.
func _spawn_fire_vfx(muzzle_pos: Vector3, aim_point: Vector3, dir: Vector3) -> void:
	var vfx := _get_vfx_root()
	if not vfx:
		return
	if MUZZLE_FLASH_SCENE:
		var flash := MUZZLE_FLASH_SCENE.instantiate() as Node3D
		if flash:
			vfx.add_child(flash)
			flash.global_position = muzzle_pos + dir * 0.15
			if dir != Vector3.ZERO:
				flash.look_at(flash.global_position + dir, Vector3.UP)
	if TRACER_SCENE:
		var tracer := TRACER_SCENE.instantiate() as Node3D
		if tracer and tracer.has_method("setup"):
			vfx.add_child(tracer)
			tracer.setup(muzzle_pos + dir * 0.3, aim_point)

## Lazily creates a "Vfx" container under the current scene so transient
## effects don't clutter the world root.
func _get_vfx_root() -> Node:
	var cs := get_tree().current_scene
	if not cs:
		return null
	var root: Node = cs.get_node_or_null(^"Vfx")
	if not root:
		root = Node3D.new()
		root.name = "Vfx"
		cs.add_child(root)
	return root
