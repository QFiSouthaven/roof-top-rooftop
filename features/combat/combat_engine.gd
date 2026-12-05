class_name CombatEngine
extends RefCounted

## Logic for the RPG button-mash duel that starts once the shooter picks the
## right block AND the same side the hider is behind.
##
## Deliberately scene-free (RefCounted, no nodes) so it can be driven headless in
## a smoke test and reused later if combat goes over the network.
##
## Each exchange both players mash one key. Whoever is attacking that exchange
## fills attack power; whoever is defending fills guard. Roles alternate every
## exchange, and the finder always attacks first.

signal exchange_started(exchange: int, attacker: int)
signal exchange_finished(exchange: int, attacker: int, damage: int, surprise_applied: bool)
signal encounter_ended(winner: int, reason: String)

const PLAYER_SHOOTER := 0
const PLAYER_HIDER := 1
const NAMES: Array[String] = ["SHOOTER", "HIDER"]

# Health
var max_hp := 100.0

# Timing
var exchange_duration := 2.5
var max_exchanges := 8

# Mashing
var mash_charge := 0.07
var charge_decay := 0.34
var max_guard_reduction := 0.45

# Damage
var base_damage := 14.0
var min_damage_scale := 0.35

## Finding the hider on the correct side means you caught them off guard: for the
## first `surprise_exchanges` exchanges the finder takes only `surprise_multiplier`
## of incoming damage. Set surprise_exchanges to 0 to switch the buff off, or flip
## `finder_is_surprised` if the reduction should instead favour the hider.
var surprise_exchanges := 2
var surprise_multiplier := 0.85

var hp: Array[float] = [100.0, 100.0]
## One value per player. Attack power while attacking, guard while defending.
var charge: Array[float] = [0.0, 0.0]
var finder := PLAYER_SHOOTER
var exchange := 0
var time_left := 0.0
var running := false
var finished := false
var winner := -1


func start(p_finder: int = PLAYER_SHOOTER) -> void:
	finder = p_finder
	hp = [max_hp, max_hp]
	charge = [0.0, 0.0]
	exchange = 0
	winner = -1
	finished = false
	running = true
	_begin_exchange()


func other(player: int) -> int:
	return PLAYER_HIDER if player == PLAYER_SHOOTER else PLAYER_SHOOTER


## The finder attacks first, then roles swap every exchange. `exchange` is
## 1-based (it is incremented before the first exchange starts), so odd = finder.
func attacker() -> int:
	return finder if exchange % 2 == 1 else other(finder)


func defender() -> int:
	return other(attacker())


## True while `player` still has the initiative buff from being found on the
## correct side (or, with finder_is_surprised, while they are the one caught).
func surprise_active(player: int) -> bool:
	if surprise_exchanges <= 0:
		return false
	# `exchange` is 1-based here, so <= keeps the buff on exchanges 1..N.
	return player == finder and exchange <= surprise_exchanges


## Returns true when the press counted as a mash. Key echo is filtered out by the
## caller, so holding a key down never counts as mashing.
func mash(player: int) -> bool:
	if not running or finished:
		return false
	charge[player] = minf(charge[player] + mash_charge, 1.0)
	return true


func tick(delta: float) -> void:
	if not running or finished:
		return
	time_left -= delta
	for player in [PLAYER_SHOOTER, PLAYER_HIDER]:
		charge[player] = maxf(charge[player] - charge_decay * delta, 0.0)
	if time_left <= 0.0:
		_resolve_exchange()


func _begin_exchange() -> void:
	exchange += 1
	time_left = exchange_duration
	charge = [0.0, 0.0]
	exchange_started.emit(exchange, attacker())


func _resolve_exchange() -> void:
	var atk := attacker()
	var dfn := defender()
	# Even a stalled mash lands something, so an exchange always has consequences.
	var raw := base_damage * (min_damage_scale + (1.0 - min_damage_scale) * charge[atk])
	raw *= 1.0 - clampf(charge[dfn], 0.0, 1.0) * max_guard_reduction
	var surprised := surprise_active(dfn)
	if surprised:
		raw *= surprise_multiplier
	var damage := int(round(raw))
	hp[dfn] = maxf(hp[dfn] - damage, 0.0)
	exchange_finished.emit(exchange, atk, damage, surprised)

	if hp[dfn] <= 0.0:
		_end(atk, "%s is down" % NAMES[other(dfn)])
		return
	if exchange >= max_exchanges:
		_end(_on_exchange_cap(), "exchange limit reached")
		return
	_begin_exchange()


func _on_exchange_cap() -> int:
	if hp[PLAYER_SHOOTER] > hp[PLAYER_HIDER]:
		return PLAYER_SHOOTER
	if hp[PLAYER_HIDER] > hp[PLAYER_SHOOTER]:
		return PLAYER_HIDER
	return finder


func _end(p_winner: int, reason: String) -> void:
	winner = p_winner
	finished = true
	running = false
	charge = [0.0, 0.0]
	encounter_ended.emit(winner, reason)
