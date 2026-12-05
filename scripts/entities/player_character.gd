class_name PlayerCharacter
extends CharacterBody3D

@export var move_speed: float = 7.5
@export var sprint_speed: float = 10.5
@export var jump_velocity: float = 6.2
@export var mouse_sensitivity: float = 0.0022

var controls_enabled: bool = true
var current_target: Node3D = null
var pitch: float = -0.15

@onready var camera_pivot: Node3D = $CameraPivot
@onready var spring_arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var camera: Camera3D = $CameraPivot/SpringArm3D/Camera3D
@onready var visual_root: Node3D = $VisualRoot
@onready var muzzle: Marker3D = $VisualRoot/Weapon/Muzzle
@onready var shield_mesh: MeshInstance3D = $VisualRoot/ShieldAura

@onready var health_comp: HealthComponent = $HealthComponent
@onready var combat_comp: CombatComponent = $CombatComponent
@onready var cover_comp: CoverComponent = $CoverComponent

func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	add_to_group("combatants")
	health_comp.health_changed.connect(_on_health_changed)

func reset_for_round() -> void:
	velocity = Vector3.ZERO
	health_comp.reset()
	combat_comp.reset()
	cover_comp.exit_cover()
	_update_visual_stance(1.0)

func get_muzzle_position() -> Vector3:
	return muzzle.global_position if muzzle else global_position + Vector3(0, 1.4, 0)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * mouse_sensitivity)
		pitch = clampf(pitch - event.relative.y * mouse_sensitivity, -1.1, 0.75)
		camera_pivot.rotation.x = pitch

	if not controls_enabled:
		return

	if event.is_action_pressed("cover_toggle"):
		cover_comp.toggle_cover()
	elif event.is_action_pressed("reload"):
		combat_comp.start_reload()
	elif event.is_action_pressed("target_cycle"):
		_cycle_target()

	for i in range(6):
		if event.is_action_pressed("ability_%d" % (i + 1)):
			combat_comp.try_use_ability(i, current_target, _get_aim_world_point())

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta

	if not controls_enabled:
		move_and_slide()
		return

	var aiming: bool = Input.is_action_pressed("aim_peek")
	cover_comp.set_peeking(aiming)

	var target_fov: float = 56.0 if aiming else 72.0
	var target_arm: float = 2.3 if aiming else 3.6
	camera.fov = lerpf(camera.fov, target_fov, 12.0 * delta)
	spring_arm.spring_length = lerpf(spring_arm.spring_length, target_arm, 12.0 * delta)

	_update_visual_stance(delta)

	if Input.is_action_pressed("fire_primary"):
		if not cover_comp.in_cover or cover_comp.is_peeking:
			combat_comp.try_primary_fire(get_muzzle_position(), _get_aim_world_point())

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if cover_comp.in_cover:
		var lat := cover_comp.get_cover_lateral_movement(input_dir.x, 1.0)
		velocity.x = lat.x
		velocity.z = lat.z
		if Input.is_action_just_pressed("jump"):
			cover_comp.exit_cover()
			velocity.y = jump_velocity
	else:
		var direction := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
		var speed := sprint_speed if Input.is_action_pressed("sprint") else move_speed
		if health_comp.is_slowed():
			speed *= 0.55
		if direction:
			velocity.x = direction.x * speed
			velocity.z = direction.z * speed
		else:
			velocity.x = move_toward(velocity.x, 0, speed)
			velocity.z = move_toward(velocity.z, 0, speed)

		if Input.is_action_just_pressed("jump") and is_on_floor():
			velocity.y = jump_velocity

	move_and_slide()

func _update_visual_stance(delta: float) -> void:
	var target_y_scale: float = 0.65 if (cover_comp.in_cover and not cover_comp.is_peeking) else 1.0
	visual_root.scale.y = lerpf(visual_root.scale.y, target_y_scale, clampf(12.0 * delta, 0.0, 1.0))

func _get_aim_world_point() -> Vector3:
	var vp := get_viewport()
	var center := vp.get_visible_rect().size * 0.5
	var origin := camera.project_ray_origin(center)
	var end := origin + camera.project_ray_normal(center) * 120.0
	var query := PhysicsRayQueryParameters3D.create(origin, end)
	query.exclude = [self]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit:
		return hit.position
	return end

func _cycle_target() -> void:
	for node in get_tree().get_nodes_in_group("combatants"):
		if node != self and node is Node3D:
			current_target = node
			GameEvents.target_changed.emit(current_target)
			return

func _on_health_changed(_hp: float, _max: float, shield: float) -> void:
	if shield_mesh:
		shield_mesh.visible = shield > 0.0
