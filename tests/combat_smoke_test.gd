extends SceneTree

## Headless smoke test for the button-mash combat rules.
## Run:  godot_console.exe --headless --path . --script res://tests/combat_smoke_test.gd
## Writes res://_combat_test_out.txt and exits non-zero on failure.

const CombatEngineScript := preload("res://features/combat/combat_engine.gd")

var _lines: Array[String] = []
var _fails := 0


func _initialize() -> void:
	_test_damage_math_and_surprise()
	_test_ko_ends_encounter()
	_test_exchange_cap_favour_finder()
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
