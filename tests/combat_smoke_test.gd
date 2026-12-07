extends SceneTree

## Headless smoke test for the scene-free rules: button-mash combat (CombatEngine),
## loadout rules (Loadout) and the PawnIntent input contract.
## Run:  godot_console.exe --headless --path . --script res://tests/combat_smoke_test.gd
## Writes res://_combat_test_out.txt and exits non-zero on failure.

const CombatEngineScript := preload("res://features/combat/combat_engine.gd")
const LoadoutScript := preload("res://features/loadouts/loadout.gd")
const PawnIntentScript := preload("res://features/intent/pawn_intent.gd")
const NOMAD := preload("res://resources/loadouts/classes/nomad.tres")
const MARINE := preload("res://resources/loadouts/specs/marine.tres")
const SPEED_1 := preload("res://resources/loadouts/talents/speed_1.tres")
const SPEED_2 := preload("res://resources/loadouts/talents/speed_2.tres")

var _lines: Array[String] = []
var _fails := 0


func _initialize() -> void:
	_test_damage_math_and_surprise()
	_test_ko_ends_encounter()
	_test_exchange_cap_favour_finder()
	_test_loadout_rules()
	_test_pawn_intent()
	_report()


## Builds an engine with deterministic mashing (no decay, fixed charge per press)
## and returns [engine, recorded exchange results].
func _make_engine() -> Array:
	var e = CombatEngineScript.new()
	e.charge_decay = 0.0
	e.mash_charge = 0.25
	var hits: Array = []
	e.exchange_finished.connect(
		func(exchange: int, atk: int, damage: int, surprise: bool) -> void:
			hits.append({"exchange": exchange, "attacker": atk, "damage": damage, "surprise": surprise})
	)
	return [e, hits]


func _mash(e, player: int, times: int) -> void:
	for i in times:
		e.mash(player)


func _test_damage_math_and_surprise() -> void:
	var made := _make_engine()
	var e = made[0]
	var hits: Array = made[1]
	e.start(CombatEngineScript.PLAYER_SHOOTER)

	# Exchange 1: finder (SHOOTER) attacks at full power, HIDER half-guards.
	_mash(e, 0, 4)
	_mash(e, 1, 2)
	e.tick(e.exchange_duration + 0.01)

	# Exchange 2: roles swap, so the finder is defending inside the surprise window.
	_mash(e, 1, 2)
	_mash(e, 0, 4)
	e.tick(e.exchange_duration + 0.01)

	# Exchange 3: the finder attacks again (odd exchange) and nobody guards, but it is
	# now outside the surprise window so nothing is reduced.
	_mash(e, 0, 4)
	_mash(e, 1, 0)
	e.tick(e.exchange_duration + 0.01)

	var base: float = e.base_damage
	_check("exchange count", hits.size(), 3)
	if hits.size() == 3:
		# 14 * (0.35 + 0.65*1.0) * (1 - 0.45*0.5) = 10.85 -> 11, no surprise on the hider.
		var want1 := int(round(base * (0.35 + 0.65 * 1.0) * (1.0 - 0.45 * 0.5)))
		_check("exchange 1 damage", hits[0]["damage"], want1)
		_check("exchange 1 attacker is finder", hits[0]["attacker"], CombatEngineScript.PLAYER_SHOOTER)
		_check("exchange 1 no surprise", hits[0]["surprise"], false)

		# Hider attacks at half power, finder full-guards and still has initiative.
		var want2 := int(round(base * (0.35 + 0.65 * 0.5) * (1.0 - 0.45 * 1.0) * e.surprise_multiplier))
		_check("exchange 2 damage", hits[1]["damage"], want2)
		_check("exchange 2 surprise applied", hits[1]["surprise"], true)

		# Unopposed full-power hit, no reduction: exactly base damage.
		var want3 := int(round(base * (0.35 + 0.65 * 1.0)))
		_check("exchange 3 damage", hits[2]["damage"], want3)
		_check("exchange 3 surprise expired", hits[2]["surprise"], false)

	# Sum everything the shooter landed (exchanges 1 and 3) against the hider.
	var expected_hider: float = e.max_hp
	for hit in hits:
		if hit["attacker"] == CombatEngineScript.PLAYER_SHOOTER:
			expected_hider -= hit["damage"]
	_check("hider hp tracked", int(round(e.hp[CombatEngineScript.PLAYER_HIDER])), int(round(expected_hider)))
	_check("still running after 3 exchanges", e.finished, false)


func _test_ko_ends_encounter() -> void:
	var made := _make_engine()
	var e = made[0]
	e.base_damage = 60.0
	e.start(CombatEngineScript.PLAYER_SHOOTER)
	for i in 4:
		_mash(e, 0, 4)
		_mash(e, 1, 0)
		e.tick(e.exchange_duration + 0.01)
		if e.finished:
			break
	_check("ko ends encounter", e.finished, true)
	_check("ko winner is shooter", e.winner, CombatEngineScript.PLAYER_SHOOTER)
	_check("loser hp zero", e.hp[CombatEngineScript.PLAYER_HIDER], 0.0)


func _test_exchange_cap_favour_finder() -> void:
	var made := _make_engine()
	var e = made[0]
	e.start(CombatEngineScript.PLAYER_SHOOTER)
	for i in e.max_exchanges + 2:
		if e.finished:
			break
		e.tick(e.exchange_duration + 0.01)
	_check("cap ends encounter", e.finished, true)
	_check("cap exchanges", e.exchange, e.max_exchanges)
	# Nobody mashed, so both are at full health and the tie goes to the finder.
	_check("tie goes to finder", e.winner, CombatEngineScript.PLAYER_SHOOTER)


func _test_loadout_rules() -> void:
	var l := LoadoutScript.new()
	# Class bases come through untouched; spec bonuses surface in the modifier bag.
	l.set_class(NOMAD)
	_check("nomad base health", l.base_stats()[&"health"], 115.0)
	l.set_spec(MARINE)
	_check("marine dmg bonus", l.combat_modifiers()[&"dmg_bonus"], 0.15)
	# No points yet: nothing can be unlocked.
	_check("no points no unlock", l.can_unlock(SPEED_1), false)
	# Level 2 grants exactly one point; curve is 100 then 125.
	_check("xp levels gained", l.add_xp(100), 1)
	_check("xp next threshold", l.xp_to_next, 125)
	_check("xp point granted", l.talent_points, 1)
	# Prereq gating: speed_2 needs speed_1 first.
	_check("prereq blocks speed_2", l.can_unlock(SPEED_2), false)
	_check("unlock speed_1", l.unlock(SPEED_1), true)
	_check("miss after speed_1", l.combat_modifiers()[&"miss_chance"], 0.05)
	_check("points spent", l.talent_points, 0)
	# Level 3: the new point unlocks the now-unblocked tier-2 node.
	l.add_xp(125)
	_check("unlock speed_2 after prereq", l.unlock(SPEED_2), true)
	_check("miss stacks per node", l.combat_modifiers()[&"miss_chance"], 0.10)
	# Max-rank gating: speed_1 is 1/1 now, so a spare point cannot re-pick it.
	l.talent_points += 1
	_check("max rank blocks re-unlock", l.can_unlock(SPEED_1), false)


func _test_pawn_intent() -> void:
	# Fresh intent = neutral input: nothing held, nothing pressed. This is also
	# what Mode B leaves behind on the movement channels while it owns the pen.
	var i = PawnIntentScript.new()
	_check("intent fresh move", i.move_input, Vector2.ZERO)
	_check("intent fresh look", i.look_delta, Vector2.ZERO)
	_check("intent fresh jump", i.jump_pressed, false)
	_check("intent fresh held", i.sprint_held or i.ads_held or i.fire_held, false)
	_check("intent fresh edges", i.defensive_pressed or i.reload_pressed or i.target_cycle_pressed, false)
	_check("intent fresh abilities", i.ability_pressed.has(true), false)

	# Consumption round-trip: the pen-holder writes one frame of input, the
	# consumer takes it via consume(), and the live intent returns to neutral.
	i.move_input = Vector2(1.0, -1.0)
	i.look_delta = Vector2(12.0, -3.0)
	i.jump_pressed = true
	i.sprint_held = true
	i.ads_held = true
	i.fire_held = true
	i.defensive_pressed = true
	i.reload_pressed = true
	i.target_cycle_pressed = true
	i.ability_pressed[2] = true
	var frame = i.consume()
	_check("consume move", frame.move_input, Vector2(1.0, -1.0))
	_check("consume look", frame.look_delta, Vector2(12.0, -3.0))
	_check("consume jump", frame.jump_pressed, true)
	_check("consume held", frame.sprint_held and frame.ads_held and frame.fire_held, true)
	_check("consume edges", frame.defensive_pressed and frame.reload_pressed and frame.target_cycle_pressed, true)
	_check("consume ability slot", frame.ability_pressed[2], true)
	_check("consume clears live", i.move_input == Vector2.ZERO and not i.jump_pressed \
		and not i.fire_held and not i.ability_pressed.has(true), true)
	# The snapshot is an independent copy, not a view onto the cleared live intent.
	_check("consume snapshot independent", frame.ability_pressed.has(true), true)

	# reset() alone (the pawn's per-frame path: read fields, then reset) also
	# returns a written intent to the fresh defaults.
	i.move_input = Vector2(0.5, 0.5)
	i.jump_pressed = true
	i.ability_pressed[0] = true
	i.reset()
	_check("reset move", i.move_input, Vector2.ZERO)
	_check("reset edges", i.jump_pressed, false)
	_check("reset abilities", i.ability_pressed.has(true), false)


func _check(label: String, got, want) -> void:
	var ok: bool = false
	if got is float or want is float:
		ok = is_equal_approx(float(got), float(want))
	else:
		ok = got == want
	if not ok:
		_fails += 1
	_lines.append("%s %s: got %s want %s" % ["PASS" if ok else "FAIL", label, str(got), str(want)])


func _report() -> void:
	var summary := "%d checks, %d failures" % [_lines.size(), _fails]
	_lines.append(summary)
	var text := "\n".join(_lines) + "\n"
	var f := FileAccess.open("res://_combat_test_out.txt", FileAccess.WRITE)
	if f != null:
		f.store_string(text)
		f.close()
	print(text)
	quit(1 if _fails > 0 else 0)
