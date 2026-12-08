class_name EnemyDuelist
extends CharacterBody3D

@export var move_speed: float = 5.8
@export var player_path: NodePath

var ai_enabled: bool = false
var player: Node3D = null
var ai_decision_timer: float = 0.0
var strafe_dir: float = 1.0
var desired_cover: CoverNode = null

@onready var visual_root: Node3D = $VisualRoot
@onready var muzzle: Marker3D = $VisualRoot/Weapon/Muzzle
@onready var shield_mesh: MeshInstance3D = $VisualRoot/ShieldAura
@onready var health_comp: HealthComponent = $HealthComponent
@onready var combat_comp: CombatComponent = $CombatComponent
@onready var cover_comp: CoverComponent = $CoverComponent

func _ready() -> void:
	add_to_group("combatants")
	player = get_node_or_null(player_path)
	health_comp.health_changed.connect(_on_health_changed)

func reset_for_round() -> void:
	velocity = Vector3.ZERO
	desired_cover = null
	health_comp.reset()
	combat_comp.reset()
	cover_comp.exit_cover()

func get_muzzle_position() -> Vector3:
	return muzzle.global_position if muzzle else global_position + Vector3(0, 1.4, 0)

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta

	if not ai_enabled or not player or health_comp.is_dead:
		move_and_slide()
		return

	var to_player := player.global_position - global_position
	to_player.y = 0.0
	if to_player.length() > 0.2:
		look_at(global_position + to_player, Vector3.UP)

	ai_decision_timer -= delta
	if ai_decision_timer <= 0.0:
		ai_decision_timer = randf_range(1.2, 2.4)
		strafe_dir = -1.0 if randf() < 0.5 else 1.0
		_evaluate_tactics()

	_move_ai(delta, to_player)
	_combat_ai()

	var target_y_scale: float = 0.65 if (cover_comp.in_cover and not cover_comp.is_peeking) else 1.0
	visual_root.scale.y = lerpf(visual_root.scale.y, target_y_scale, 10.0 * delta)
	move_and_slide()

func _evaluate_tactics() -> void:
	if health_comp.current_hp < health_comp.max_hp * 0.65 and not cover_comp.in_cover:
		desired_cover = _pick_cover_node()
	elif cover_comp.in_cover:
		cover_comp.set_peeking(randf() < 0.65)
		if randf() < 0.25:
			cover_comp.exit_cover()
			desired_cover = null

func _pick_cover_node() -> CoverNode:
	var nodes := get_tree().get_nodes_in_group("cover_nodes")
	if nodes.is_empty():
		return null
	return nodes[randi() % nodes.size()] as CoverNode

func _move_ai(_delta: float, to_player: Vector3) -> void:
	var speed := move_speed * (0.55 if health_comp.is_slowed() else 1.0)
	if cover_comp.in_cover:
		velocity.x = 0.0
		velocity.z = 0.0
		return

	if desired_cover:
		var to_cov := desired_cover.global_position - global_position
		to_cov.y = 0.0
		if to_cov.length() < 2.2:
			cover_comp.enter_cover(desired_cover)
			cover_comp.set_peeking(true)
			return
		var dir := to_cov.normalized()
		velocity.x = dir.x * speed
		velocity.z = dir.z * speed
	else:
		var dist := to_player.length()
		var fwd := to_player.normalized() if dist > 0.1 else Vector3.FORWARD
		var right := fwd.cross(Vector3.UP).normalized()
		var move_vec := right * strafe_dir
		if dist > 18.0:
			move_vec += fwd * 0.7
		elif dist < 8.0:
			move_vec -= fwd * 0.6
		move_vec = move_vec.normalized()
		velocity.x = move_vec.x * speed
		velocity.z = move_vec.z * speed

func _combat_ai() -> void:
	if GameSettings.bot_passive:
		return
	if cover_comp.in_cover and not cover_comp.is_peeking:
		return
	var aim := player.global_position + Vector3(randf_range(-0.4, 0.4), 1.2, randf_range(-0.4, 0.4))
	if health_comp.current_hp < health_comp.max_hp * 0.5:
		combat_comp.try_use_ability(4, self, aim)
	if not combat_comp.try_use_ability(5, player, aim):
		if not combat_comp.try_use_ability(1, player, aim):
			if not combat_comp.try_use_ability(0, player, aim):
				combat_comp.try_primary_fire(get_muzzle_position(), aim)

func _on_health_changed(_hp: float, _max: float, shield: float) -> void:
	if shield_mesh:
		shield_mesh.visible = shield > 0.0
