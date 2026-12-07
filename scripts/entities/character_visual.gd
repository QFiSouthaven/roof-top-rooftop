class_name CharacterVisual
extends Node

## Self-contained visual driver for a skinned character instance that is a
## sibling of this node: plays Idle/Walk/Run based on the owning pawn's
## horizontal speed. Reads only public CharacterBody3D state, so it is
## unaffected by the PawnIntent input refactor (spine rule: presents state,
## owns no rules).

@export var walk_threshold: float = 0.5
@export var run_threshold: float = 7.0

var _anim: AnimationPlayer
var _pawn: CharacterBody3D
var _current: StringName = &""


func _ready() -> void:
	_pawn = _find_pawn()
	_anim = _find_anim()
	if _anim != null and _anim.has_animation(&"Idle"):
		_play(&"Idle")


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


func _physics_process(_delta: float) -> void:
	if _anim == null or _pawn == null:
		return
	var speed: float = Vector2(_pawn.velocity.x, _pawn.velocity.z).length()
	if speed > run_threshold:
		_play(&"Run")
	elif speed > walk_threshold:
		_play(&"Walk")
	else:
		_play(&"Idle")
	# Smooth the pace so acceleration ramps read as a speeding-up gait instead
	# of a snap. Run anim already covers sprint pace at 1.0.
	var target_scale: float = clampf(speed / 5.0, 0.6, 1.35) if speed > walk_threshold else 1.0
	_anim.speed_scale = lerpf(_anim.speed_scale, target_scale, clampf(8.0 * get_physics_process_delta_time(), 0.0, 1.0))


func _play(anim_name: StringName) -> void:
	if _current == anim_name or not _anim.has_animation(anim_name):
		return
	_current = anim_name
	# 0.15 s crossfade between states — no popping between Idle/Walk/Run.
	_anim.play(anim_name, -1.0, 0.15)
