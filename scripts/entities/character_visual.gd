class_name CharacterVisual
extends Node

## Self-contained visual driver for a skinned character instance that is a
## sibling of this node: plays Idle/Walk/Run based on the owning pawn's
## horizontal speed. Reads only public CharacterBody3D state, so it is
## unaffected by the PawnIntent input refactor (spine rule: presents state,
## owns no rules).
##
## Foot-drag fix: gait playback rate is matched to ground speed against a
## per-gait DESIGN speed (the speed the cycle was authored to cover at
## speed_scale 1.0). The old capped generic scale left the feet cycling for
## ~6.8 m/s while the body moved at 10.5 — the "dragging feet when strafing
## fast" artifact. The forward-only Idle/Walk/Run set can't animate a strafe,
## so a velocity-driven lean on the model sells lateral motion instead.

@export var walk_threshold: float = 0.5
@export var run_threshold: float = 3.4
## Ground speed each gait is authored to cover at speed_scale 1.0. Estimates
## for this CC0 rig (loops: Walk 1.03s, Run 0.70s); with pawn speeds retuned
## to 4.6/6.8 the match stays near 1.0 where small errors are invisible.
@export var walk_design_speed: float = 2.2
@export var run_design_speed: float = 4.5
## Design speeds for the directional side/back clips — their cycles cover less
## ground per loop than the forward gaits (loops: walk set ~1.4s, run ~0.7s).
@export var side_back_walk_design: float = 2.0
@export var side_back_run_design: float = 4.5
## Speed at which the lean reaches its maximum.
@export var lean_ref_speed: float = 8.0
@export var max_strafe_lean: float = 0.14   # rad, ~8 deg
@export var max_forward_lean: float = 0.10  # rad, ~6 deg

var _anim: AnimationPlayer
var _pawn: CharacterBody3D
var _model: Node3D = null
var _model_base_rot: Vector3 = Vector3.ZERO
var _current: StringName = &""
var _dir_last: String = "F"
var _lean: Vector2 = Vector2.ZERO  # smoothed (pitch, roll)

const LOCO_LIB_PATH := "res://assets/animations/retargeted_loco.tres"


func _ready() -> void:
	_pawn = _find_pawn()
	_anim = _find_anim()
	_model = _find_model()
	if _model != null:
		_model_base_rot = _model.rotation
	if _anim != null:
		_ensure_loco_library()
		_force_loop_all()
	if _anim != null and _anim.has_animation(&"Idle"):
		_play(&"Idle")


## The soldier GLB imports Idle/Walk/Run with loop_mode NONE, so a forward
## sprint froze on the last frame while the body kept moving (the "glide").
## Force-loop every clip this driver plays; idempotent, and it fixes the
## shared GLB resources for the enemy rig too. The retargeted Loco clips
## already loop.
func _force_loop_all() -> void:
	for a in _anim.get_animation_list():
		var an: Animation = _anim.get_animation(a)
		if an.loop_mode == Animation.LOOP_NONE:
			an.loop_mode = Animation.LOOP_LINEAR


## Registers the retargeted directional clips (tools/integrate_locomotion.gd)
## as a "Loco" library at runtime — no scene edits, so the open editor never
## races us for scene ownership.
func _ensure_loco_library() -> void:
	if not ResourceLoader.exists(LOCO_LIB_PATH):
		return
	if _anim.has_animation_library(&"Loco"):
		return
	var lib: AnimationLibrary = load(LOCO_LIB_PATH)
	if lib != null:
		_anim.add_animation_library(&"Loco", lib)


func _find_pawn() -> CharacterBody3D:
	var n: Node = get_parent()
	while n != null and not (n is CharacterBody3D):
		n = n.get_parent()
	return n as CharacterBody3D


func _find_anim() -> AnimationPlayer:
	var stack: Array[Node] = [get_parent()]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is AnimationPlayer:
			return n as AnimationPlayer
		for c in n.get_children():
			stack.append(c)
	return null


## The skinned model instance to lean (sibling "CharacterModel" under the
## pawn's VisualRoot). Leaning only the model keeps the weapon/muzzle/shield
## markers on VisualRoot steady.
func _find_model() -> Node3D:
	var p: Node = get_parent()
	if p == null:
		return null
	for c in p.get_children():
		if c.name == &"CharacterModel" and c is Node3D:
			return c as Node3D
	return null


func _physics_process(_delta: float) -> void:
	if _anim == null or _pawn == null:
		return
	var delta: float = get_physics_process_delta_time()
	var speed: float = Vector2(_pawn.velocity.x, _pawn.velocity.z).length()
	var design: float = walk_design_speed
	var mult: float = GameSettings.anim_walk_mult
	if speed > walk_threshold:
		var band: String = "Run" if speed > run_threshold else "Walk"
		var clip := _directional_clip(band)
		var forward: bool = _dir_last == "F"
		if band == "Run":
			design = run_design_speed if forward else side_back_run_design
			mult = GameSettings.anim_run_mult if forward else _sideback_mult(band)
		else:
			design = walk_design_speed if forward else side_back_walk_design
			mult = GameSettings.anim_walk_mult if forward else _sideback_mult(band)
		_play(clip)
	else:
		_play(&"Idle")
	# Foot-speed match: cycle rate tracks ground speed / design speed, so the
	# feet cover the same distance the body actually travels at any gait.
	var target_scale: float = clampf(speed / design * mult, 0.1, 20.0) if speed > walk_threshold else 1.0
	_anim.speed_scale = lerpf(_anim.speed_scale, target_scale, clampf(10.0 * delta, 0.0, 1.0))
	_update_lean(delta)


## Directional locomotion: picks Walk_F/B/L/R / Run_F/B/L/R when the retargeted
## Mixamo clips are present (see tools/integrate_locomotion.gd), falling back
## to the forward-only clips the GLB ships with. Direction comes from velocity
## in pawn-local space (Godot forward is -Z); the dominant axis wins, and on a
## diagonal tie the previous direction is kept so W+A doesn't flicker.
func _directional_clip(band: String) -> StringName:
	var local_v: Vector3 = _pawn.global_transform.basis.inverse() * _pawn.velocity
	var ax: float = absf(local_v.x)
	var az: float = absf(local_v.z)
	var dir: String
	if ax > az * 1.15:
		dir = "R" if local_v.x > 0.0 else "L"
	elif az > ax * 1.15:
		dir = "B" if local_v.z > 0.0 else "F"
	elif _dir_last == "L" or _dir_last == "R":
		dir = _dir_last
	else:
		dir = "B" if local_v.z > 0.0 else "F"
	var candidate := StringName("Loco/" + band + "_" + dir)
	if not _anim.has_animation(candidate):
		candidate = StringName(band + "_" + dir)
	if _anim.has_animation(candidate):
		_dir_last = dir
		return candidate
	_dir_last = "F"
	return StringName(band)


## Per-direction multiplier for the retargeted side/back clips, keyed by the
## direction _directional_clip just picked (pause-menu tunable per family).
func _sideback_mult(band: String) -> float:
	match _dir_last:
		"L":
			return GameSettings.anim_walk_l if band == "Walk" else GameSettings.anim_run_l
		"R":
			return GameSettings.anim_walk_r if band == "Walk" else GameSettings.anim_run_r
		_:
			return GameSettings.anim_back


## Velocity-driven lean: roll into a strafe, pitch forward with speed. The
## pawn's facing is camera-driven (mouse look), so a strafe has no matching
## animation — the lean is what tells the eye the body is pushing sideways.
func _update_lean(delta: float) -> void:
	if _model == null:
		return
	var local_v: Vector3 = _pawn.global_transform.basis.inverse() * _pawn.velocity
	var lat_ratio: float = clampf(local_v.x / lean_ref_speed, -1.0, 1.0)
	var fwd_ratio: float = clampf(-local_v.z / lean_ref_speed, -1.0, 1.0)
	var target := Vector2(-fwd_ratio * max_forward_lean, -lat_ratio * max_strafe_lean)
	_lean = _lean.lerp(target, clampf(8.0 * delta, 0.0, 1.0))
	_model.rotation = _model_base_rot + Vector3(_lean.x, 0.0, _lean.y)


func _play(anim_name: StringName) -> void:
	if _current == anim_name or not _anim.has_animation(anim_name):
		return
	_current = anim_name
	# 0.15 s crossfade between states — no popping between Idle/Walk/Run.
	_anim.play(anim_name, -1.0, 0.15)
