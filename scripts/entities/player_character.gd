class_name PlayerCharacter
extends CharacterBody3D

@export var jump_velocity: float = 7.2
@export var mouse_sensitivity: float = 0.0022

## Locomotion feel (build step 6 groundwork): acceleration curves instead of
## instant velocity, reduced air control, coyote time + jump buffering, and a
## subtle speed-scaled head bob. All pawn-side; the PawnIntent contract is
## untouched.
## Weighty inertia model (from the Tarkov-style reference notes): the velocity
## step scales with the target speed, so every gait reaches its target in
## roughly the same time (~0.35 s) — starts and stops read as mass, not as a
## switch. weight_ratio scales all of it (0 = light, 1 = heavily loaded).
@export var acceleration: float = 13.0
@export var deceleration: float = 13.0
@export_range(0.0, 1.0) var weight_ratio: float = 0.25
@export var air_control: float = 0.25
@export var coyote_time: float = 0.12
@export var jump_buffer_time: float = 0.12
@export var bob_amount: float = 0.035
@export var bob_frequency: float = 1.7

var _coyote_left: float = 0.0
var _jump_buffer_left: float = 0.0
var _bob_phase: float = 0.0
var _land_squash: float = 0.0
var _fall_speed: float = 0.0
var _was_on_floor: bool = true
var _base_pivot_y: float = 1.65
var _shake: float = 0.0
var _accel_pitch: float = 0.0
var _prev_hspeed: float = 0.0
var _camera_base_pos: Vector3 = Vector3.ZERO

var controls_enabled: bool = true
var current_target: Node3D = null
var pitch: float = -0.15

## The single input contract (features/intent/pawn_intent.gd). The pawn never
## calls Input itself: Mode A's TraversalInputDriver writes the intent (spawned
## in _ready when the scene has none); Mode B's EncounterHost will take the pen
## later and write the same object. The pawn only reads, then resets.
var intent: PawnIntent = PawnIntent.new()
var intent_driver: TraversalInputDriver = null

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
	_ensure_intent_driver()
	_base_pivot_y = camera_pivot.position.y
	_camera_base_pos = camera.position
	cover_comp.impact.connect(_on_cover_impact)

## Spawn (or adopt) the Mode A pen-holder without touching the .tscn.
func _ensure_intent_driver() -> void:
	for child in get_children():
		if child is TraversalInputDriver:
			intent_driver = child
			break
	if intent_driver == null:
		intent_driver = TraversalInputDriver.new()
		intent_driver.name = "TraversalInputDriver"
		add_child(intent_driver)
	intent_driver.intent = intent

func reset_for_round() -> void:
	velocity = Vector3.ZERO
	intent.reset()
	_coyote_left = 0.0
	_jump_buffer_left = 0.0
	_land_squash = 0.0
	_fall_speed = 0.0
	_bob_phase = 0.0
	_shake = 0.0
	_accel_pitch = 0.0
	_prev_hspeed = 0.0
	camera_pivot.position.y = _base_pivot_y
	camera.position = _camera_base_pos
	health_comp.reset()
	combat_comp.reset()
	cover_comp.exit_cover()
	_update_visual_stance(1.0)

func get_muzzle_position() -> Vector3:
	return muzzle.global_position if muzzle else global_position + Vector3(0, 1.4, 0)

func _physics_process(delta: float) -> void:
	# The pen-holder fills the held channels this tick (Mode A). When controls
	# are locked nobody holds the pen; once GameState exists, Mode B's
	# EncounterHost will write the intent directly instead.
	if controls_enabled and intent_driver:
		intent_driver.collect()

	_apply_look()

	if not is_on_floor():
		velocity += get_gravity() * delta

	if not controls_enabled:
		intent.reset()
		move_and_slide()
		return

	var aiming: bool = intent.ads_held
	cover_comp.set_peeking(aiming)

	var hspeed_now: float = Vector2(velocity.x, velocity.z).length()
	var sprinting: bool = intent.sprint_held and hspeed_now > GameSettings.walk_speed * 0.9
	var target_fov: float = 56.0 if aiming else (75.0 if sprinting else 72.0)
	var target_arm: float = 2.3 if aiming else 3.6
	camera.fov = lerpf(camera.fov, target_fov, 12.0 * delta)
	spring_arm.spring_length = lerpf(spring_arm.spring_length, target_arm, 12.0 * delta)

	_update_visual_stance(delta)

	if intent.fire_held:
		if not cover_comp.in_cover or cover_comp.is_peeking:
			combat_comp.try_primary_fire(get_muzzle_position(), _get_aim_world_point())

	var input_dir := intent.move_input
	var inertia: float = lerpf(1.0, 0.48, weight_ratio)
	if cover_comp.in_cover:
		var lat := cover_comp.get_cover_lateral_movement(input_dir.x)
		var lat_step: float = acceleration * inertia * maxf(cover_comp.cover_strafe_speed, 1.0) * 0.25 * delta
		velocity.x = move_toward(velocity.x, lat.x, lat_step)
		velocity.z = move_toward(velocity.z, lat.z, lat_step)
		if intent.jump_pressed:
			cover_comp.exit_cover()
			velocity.y = jump_velocity
	else:
		var direction := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
		var speed := GameSettings.sprint_speed if intent.sprint_held else GameSettings.walk_speed
		if health_comp.is_slowed():
			speed *= 0.55
		# Acceleration curves: ramp toward the target velocity instead of
		# snapping to it. Air keeps only a fraction of the control authority.
		var control: float = air_control if not is_on_floor() else 1.0
		if direction:
			# Time-constant ramp: step scales with target speed, so walk and
			# sprint both settle in ~0.35 s (the notes' inertia model).
			var step: float = acceleration * inertia * maxf(speed, 1.0) * 0.25 * control * delta
			velocity.x = move_toward(velocity.x, direction.x * speed, step)
			velocity.z = move_toward(velocity.z, direction.z * speed, step)
		else:
			var dstep: float = deceleration * inertia * maxf(GameSettings.walk_speed, 1.0) * 0.25 * control * delta
			velocity.x = move_toward(velocity.x, 0.0, dstep)
			velocity.z = move_toward(velocity.z, 0.0, dstep)

		# Coyote time + jump buffering: a jump pressed just after walking off a
		# ledge still fires, and a jump pressed just before landing fires on
		# touchdown — the two cheap tricks that make platforming feel fair.
		if intent.jump_pressed:
			_jump_buffer_left = jump_buffer_time
		else:
			_jump_buffer_left = maxf(_jump_buffer_left - delta, 0.0)
		if _jump_buffer_left > 0.0 and _coyote_left > 0.0:
			velocity.y = jump_velocity
			_coyote_left = 0.0
			_jump_buffer_left = 0.0

	_consume_command_edges()
	intent.reset()

	if not is_on_floor():
		_fall_speed = maxf(_fall_speed, -velocity.y)
	move_and_slide()

	# Post-move feel: coyote refresh, landing squash, speed-scaled head bob.
	var grounded := is_on_floor()
	if grounded:
		if not _was_on_floor and _fall_speed > 4.0:
			_land_squash = clampf(_fall_speed / 40.0, 0.04, 0.18)
			# Small camera pitch kick on hard landings.
			pitch = clampf(pitch + _land_squash * 0.35, -1.1, 0.75)
		_coyote_left = coyote_time
		_fall_speed = 0.0
	else:
		_coyote_left = maxf(_coyote_left - delta, 0.0)
	_was_on_floor = grounded
	_land_squash = lerpf(_land_squash, 0.0, clampf(10.0 * delta, 0.0, 1.0))

	var hspeed: float = Vector2(velocity.x, velocity.z).length()
	if grounded and hspeed > 0.5:
		_bob_phase += hspeed * delta * bob_frequency
		var bob: float = sin(_bob_phase) * bob_amount * clampf(hspeed / GameSettings.walk_speed, 0.0, 1.4)
		camera_pivot.position.y = _base_pivot_y + bob
	else:
		camera_pivot.position.y = lerpf(camera_pivot.position.y, _base_pivot_y, clampf(10.0 * delta, 0.0, 1.0))

	# Cover-impact shake: trauma-squared noise on the camera, fast decay.
	if _shake > 0.0:
		_shake = maxf(_shake - delta * 2.4, 0.0)
		var s: float = _shake * _shake * 0.07
		camera.position = _camera_base_pos + Vector3(randf_range(-s, s), randf_range(-s, s), 0.0)
	elif camera.position != _camera_base_pos:
		camera.position = _camera_base_pos

	# Subtle camera lag: pitch lifts under launch, dips under hard braking.
	var accel: float = (hspeed - _prev_hspeed) / maxf(delta, 0.0001)
	_prev_hspeed = hspeed
	_accel_pitch = lerpf(_accel_pitch, clampf(-accel * 0.0012, -0.03, 0.03), clampf(10.0 * delta, 0.0, 1.0))
	camera_pivot.rotation.x = pitch + _accel_pitch

## Mouse look: the driver accumulates raw pixel motion; the pawn owns the feel
## (sensitivity + pitch clamp), same numbers as before the split.
func _apply_look() -> void:
	if intent.look_delta == Vector2.ZERO:
		return
	rotate_y(-intent.look_delta.x * mouse_sensitivity)
	pitch = clampf(pitch - intent.look_delta.y * mouse_sensitivity, -1.1, 0.75)
	camera_pivot.rotation.x = pitch + _accel_pitch

## One-shot commands that used to live in _unhandled_input (cover toggle,
## reload, target cycle, ability bar). Consumed once per physics tick, then
## cleared by intent.reset().
func _consume_command_edges() -> void:
	if intent.defensive_pressed:
		cover_comp.toggle_cover()
	if intent.reload_pressed:
		combat_comp.start_reload()
	if intent.target_cycle_pressed:
		_cycle_target()
	for i in intent.ability_pressed.size():
		if intent.ability_pressed[i]:
			combat_comp.try_use_ability(i, current_target, _get_aim_world_point())

var _stance_scale: float = 1.0

func _update_visual_stance(delta: float) -> void:
	var target_y_scale: float = 0.65 if (cover_comp.in_cover and not cover_comp.is_peeking) else 1.0
	_stance_scale = lerpf(_stance_scale, target_y_scale, clampf(12.0 * delta, 0.0, 1.0))
	# Stance and landing squash compose: crouch stays crouched, squash rides on top.
	visual_root.scale.y = _stance_scale * (1.0 - _land_squash)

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

## Weight on cover entry: a slow approach stays a soft lean-in; a sprint slam
## gets a camera shake, a squash and a hard stance snap, all speed-scaled.
func _on_cover_impact(entry_speed: float) -> void:
	var strength: float = clampf(entry_speed / GameSettings.sprint_speed, 0.0, 1.0)
	if strength < 0.12:
		return
	_shake = maxf(_shake, strength)
	_land_squash = maxf(_land_squash, strength * 0.10)
	_stance_scale = lerpf(_stance_scale, 0.65, strength * 0.85)

func _on_health_changed(_hp: float, _max: float, shield: float) -> void:
	if shield_mesh:
		shield_mesh.visible = shield > 0.0
