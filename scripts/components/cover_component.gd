class_name CoverComponent
extends Node

@export var cover_detect_radius: float = 2.6
@export var snap_speed: float = 14.0
@export var cover_strafe_speed: float = 3.6

## Emitted on enter_cover with the speed (m/s) the pawn arrived at the wall
## with. Presentation hook: the pawn turns this into squash/shake weight.
signal impact(entry_speed: float)

var nearby_cover: CoverNode = null
var active_cover: CoverNode = null
var in_cover: bool = false
var is_peeking: bool = false
var cover_normal: Vector3 = Vector3.FORWARD
var entry_speed: float = 0.0

func _physics_process(_delta: float) -> void:
	if not in_cover:
		nearby_cover = _find_nearest_cover()

func _find_nearest_cover() -> CoverNode:
	var owner_3d := get_parent() as Node3D
	if not owner_3d:
		return null
	var best: CoverNode = null
	var best_dist: float = cover_detect_radius
	for node in get_tree().get_nodes_in_group("cover_nodes"):
		if node is CoverNode:
			var d: float = owner_3d.global_position.distance_to(node.global_position)
			if d < best_dist:
				best_dist = d
				best = node
	return best

func toggle_cover() -> bool:
	if in_cover:
		exit_cover()
		return false
	if nearby_cover:
		enter_cover(nearby_cover)
		return true
	return false

func enter_cover(cover: CoverNode) -> void:
	active_cover = cover
	in_cover = true
	is_peeking = false
	var owner_3d := get_parent() as Node3D
	if owner_3d:
		var to_owner := owner_3d.global_position - cover.global_position
		to_owner.y = 0.0
		if absf(to_owner.x) > absf(to_owner.z):
			cover_normal = Vector3(signf(to_owner.x), 0.0, 0.0)
		else:
			cover_normal = Vector3(0.0, 0.0, signf(to_owner.z))
		# Arrival speed at the wall: velocity component toward the cover.
		# Drives the pawn's impact weight (slow = lean-in, sprint = slam).
		entry_speed = 0.0
		if owner_3d is CharacterBody3D:
			var toward := cover.global_position - owner_3d.global_position
			toward.y = 0.0
			if toward.length_squared() > 0.0001:
				entry_speed = maxf(0.0, (owner_3d as CharacterBody3D).velocity.dot(toward.normalized()))
	GameEvents.cover_state_changed.emit(get_parent(), in_cover, is_peeking)
	impact.emit(entry_speed)

func exit_cover() -> void:
	in_cover = false
	is_peeking = false
	active_cover = null
	GameEvents.cover_state_changed.emit(get_parent(), in_cover, is_peeking)

func set_peeking(peeking: bool) -> void:
	if not in_cover:
		is_peeking = false
		return
	if is_peeking != peeking:
		is_peeking = peeking
		GameEvents.cover_state_changed.emit(get_parent(), in_cover, is_peeking)

## Velocity along the cover face for a given lateral input. Returns a velocity
## (not a per-frame displacement) so the pawn can ramp it like any other move.
func get_cover_lateral_movement(input_x: float) -> Vector3:
	if not in_cover or not active_cover:
		return Vector3.ZERO
	var tangent := cover_normal.cross(Vector3.UP).normalized()
	return tangent * input_x * cover_strafe_speed
