class_name PawnIntent
extends RefCounted

## The single input contract between whoever holds the pen and the pawn
## (docs/roof-top-rooftop-DECISIONS-architecture.md, "Control-scheme swap:
## possession, not disabling").
##
## Pure data: no nodes, no Input calls — headless-testable by design.
## Mode A: TraversalInputDriver writes every field (collect() polls the held
## channels, _unhandled_input sets the edge channels).
## Mode B (later): EncounterHost takes the pen and writes only
## defensive_pressed, leaving move_input at zero. Nobody disables nodes and
## nobody freezes physics — only the writer changes.
##
## Consumption pattern: the pawn reads the fields it needs in
## _physics_process, then calls reset(). consume() is the one-shot
## alternative (snapshot + clear) for consumers that want the frame as a value.
##
## Field names vs the DECISIONS doc: move_input / fire_held are the doc's
## names. The doc's aim_yaw / ads_amount arrive as look_delta / ads_held
## today (raw per-frame mouse delta, boolean hold); the smoothed absolute
## forms land with the step-6 locomotion/ADS feel work.

## Strafe/forward vector with Input.get_vector semantics: x = +right,
## y = +backward (y is "back" so basis * Vector3(x, 0, y) stays correct).
var move_input: Vector2 = Vector2.ZERO
## Accumulated raw mouse motion in pixels since the last consumption. The
## pawn scales this by its own mouse_sensitivity (feel stays pawn-side).
var look_delta: Vector2 = Vector2.ZERO
## Edge: jump went down since the last consumption.
var jump_pressed: bool = false
## Held: sprint modifier.
var sprint_held: bool = false
## Held: aim / peek over cover (doc: ads_amount, boolean today).
var ads_held: bool = false
## Held: primary fire (doc: fire_held).
var fire_held: bool = false
## Edge: the shared DefensiveCommand channel (doc). Mode A: mount/dismount
## cover. Mode B: the committed cover/mount verb — one channel, so key
## handling is not duplicated across modes.
var defensive_pressed: bool = false
## Edge: reload.
var reload_pressed: bool = false
## Edge: cycle target.
var target_cycle_pressed: bool = false
## Edges: ability bar slots 1..6 (indices 0..5).
var ability_pressed: Array[bool] = [false, false, false, false, false, false]

## Clear every channel back to the fresh-intent (neutral) defaults. The
## pen-holder may write again immediately after this.
func reset() -> void:
	move_input = Vector2.ZERO
	look_delta = Vector2.ZERO
	jump_pressed = false
	sprint_held = false
	ads_held = false
	fire_held = false
	defensive_pressed = false
	reload_pressed = false
	target_cycle_pressed = false
	for i in ability_pressed.size():
		ability_pressed[i] = false

## Consume pattern: hand this frame's intent over as a snapshot and clear the
## live instance so the next writer starts neutral. The pawn reads fields
## directly + reset() (no per-frame allocation); consume() is for consumers
## that want the frame as a value (and for the headless tests).
func consume() -> PawnIntent:
	var snapshot := PawnIntent.new()
	snapshot.move_input = move_input
	snapshot.look_delta = look_delta
	snapshot.jump_pressed = jump_pressed
	snapshot.sprint_held = sprint_held
	snapshot.ads_held = ads_held
	snapshot.fire_held = fire_held
	snapshot.defensive_pressed = defensive_pressed
	snapshot.reload_pressed = reload_pressed
	snapshot.target_cycle_pressed = target_cycle_pressed
	snapshot.ability_pressed = ability_pressed.duplicate()
	reset()
	return snapshot
