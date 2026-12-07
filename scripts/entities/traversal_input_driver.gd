class_name TraversalInputDriver
extends Node

## Mode A pen-holder (docs/roof-top-rooftop-DECISIONS-architecture.md): the
## only node that touches Input for the pawn. It WRITES the pawn's PawnIntent
## and never moves anything itself. When Mode B takes the pen, the pawn stops
## calling collect() and EncounterHost writes the same intent instead — no
## node is disabled and no physics is frozen ("lock intent, never freeze
## physics").

const ABILITY_COUNT := 6

## The intent this driver writes. Assigned by PlayerCharacter when it spawns
## (or adopts) the driver. Null-safe so a scene-authored driver can exist
## before the pawn wires it up.
var intent: PawnIntent = null

## Fill the level-triggered (held) channels from live Input. Called by the
## pawn at the top of its _physics_process: the pawn is the parent and parents
## tick before children in Godot, so a self-polling child would deliver input
## one physics tick late. Explicit collection keeps sampling lag-free and
## makes the pen hand-off point obvious.
func collect() -> void:
	if intent == null:
		return
	intent.move_input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	intent.sprint_held = Input.is_action_pressed("sprint")
	intent.ads_held = Input.is_action_pressed("aim_peek")
	intent.fire_held = Input.is_action_pressed("fire_primary")

## Edge channels + mouse look. _unhandled_input runs in the input phase,
## before the frame's physics ticks, so presses land in the same frame the
## pawn consumes them. Look is written even while the pawn's controls are
## locked (matches the pre-split pawn: looking around during the round
## countdown was always allowed); the pawn discards gated edges when locked.
func _unhandled_input(event: InputEvent) -> void:
	if intent == null:
		return
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		intent.look_delta += event.relative
	if event.is_action_pressed("jump"):
		intent.jump_pressed = true
	if event.is_action_pressed("cover_toggle"):
		intent.defensive_pressed = true
	if event.is_action_pressed("reload"):
		intent.reload_pressed = true
	if event.is_action_pressed("target_cycle"):
		intent.target_cycle_pressed = true
	for i in ABILITY_COUNT:
		if event.is_action_pressed("ability_%d" % (i + 1)):
			intent.ability_pressed[i] = true
