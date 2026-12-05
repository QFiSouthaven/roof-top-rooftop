# RoofTopRooftop — DECISIONS: hybrid Mode A / Mode B architecture (2026-12-01)

Godot 4.7.2 GDScript. Mode A = hyper-real FPS/TPS traversal. Mode B = MMORPG turn-based/button-mash
combat with manual cover/mount as defensive layers. Decisions below are agreed; *why* is included
because the reasoning is what prevents a future refactor from undoing them.

## The spine rule (everything else follows from this)

Plain `RefCounted` classes own ALL rules and are the only things that mutate numbers. Nodes exist to
emit intent or present state. **No feature reads another feature's Transform3D** — they exchange
snapshots. This is what keeps Mode B headless-unit-testable (already true: 16 passing checks) and
what makes "combat over the network later" achievable rather than aspirational.

## State machines: two layers, never one

- `GameState` (autoload, level scope): TRAVERSAL -> ENCOUNTER_TRANSITION -> ENCOUNTER -> RESOLUTION.
  Decides only WHO HAS INPUT and WHICH CAMERA IS ACTIVE; owns veto over mode requests and logs every
  rejection (silent refusal makes these bugs untraceable).
- `CharacterState` (pawn scope, Mode A only): Grounded/Airborne with an orthogonal STATE STACK for
  Aiming/Mounted/Braced so ADS coexists with crouch instead of N*M state explosion.
- Trigger: `ContactResolver` evaluates "finder chose the right block AND the same side" -> `ContactResult`,
  which maps onto the engine's EXISTING `surprise_exchanges` / `surprise_multiplier` buff rather than
  adding a parallel system. Anti-flap = hysteresis (enter <12 m, exit >18 m) + minimum dwell per mode.

## Control-scheme swap: possession, not disabling

`PawnIntent` (RefCounted) is the single input contract: move_input, aim_yaw, ads_amount, fire_held,
defensive command. In Mode A a TraversalInputDriver writes it; in Mode B `EncounterHost` takes the pen
and writes only `defensive`, leaving move_input at zero. Nobody calls set_physics_process(false), nobody
disables nodes, no re-parenting. **Lock intent, never freeze physics** — freezing the world is the
tempting shortcut that makes manual cover/mount impossible to implement later.

## Data flow between modes

Traversal writes continuously (cheap): CoverRegistry over existing `CoverSpots/Spot_N` + SideLeft/Right
Area3Ds -> nearest spot/side/LOS cache; WindZone3D -> wind vector. At transition, ONCE:
`CombatSnapshot{cover_spot_id, side, elevation_advantage, line_of_sight, contact, hp_start, seed}`.
Mode B consumes ONLY the snapshot + DefensiveCommand inputs. Exit writes back hp[], winner, final cover
spot, and cooldown carry-over (cooldowns DO carry across encounters, else players cheese every fight).

## Mode A feel

- Weight comes from asymmetric response curves (intent smoothing -> accel/decel asymmetry with decel >
  accel), NOT forces on CharacterBody3D and not velocity noise. Three spring stiffnesses camera->torso->hips.
- Foot drag is animation + a footfall phase accumulator; physics ignores it.
- ADS uses critically-damped springs, NOT Tweens (Tweens can't be interrupted cleanly and leave residual
  velocity). FOV leads, positional offset trails — that mismatch is the perceptual cue for heavy gun.
- Ballistics: ONE pure `BallisticSolver.integrate()` feeds both the ADS trajectory preview and live fire
  (writing the math twice guarantees they diverge). Hit detection marches segments through space queries
  (`intersect_ray`) instead of relying on RigidBody contacts — no tunnelling, deterministic. Wind is a
  constant acceleration sampled at launch so it stays predictable to the player.

## Mode B combat

- Exchange clock stays as-is (`tick(delta)`, exchange_duration). Cooldowns tick on SIM time, not wall
  clock, so paused combat pauses CDs and headless tests stay reproducible.
- Mash = RESOURCE generation (existing charge/decay path unchanged); abilities convert resource to damage.
  Gives mash its own skill ceiling while abilities supply build variety.
- Procs must NOT mutate state directly — they return `CombatEvent`s drained by the engine in strict order.
  Prevents proc-on-proc recursion and keeps damage reproducible.
- RNG MUST be injected (`var rng: RandomNumberGenerator`) with the seed logged per encounter, BEFORE any
  crit/proc lands: existing smoke test asserts exact damage (11/4/14) and unseeded RNG breaks it silently.
- Cover/mount stay manual in Mode B as committed cast-time verbs inside the exchange window; resolving an
  exchange mid-cast applies a NEGATIVE exposure penalty (caught moving). Both share one DefensiveCommand
  channel so key handling is not duplicated across modes.

## Biggest gap found

`CombatEngine` has no opponent — `MASH_KEYS` in combat_encounter.gd is hot-seat two-human (F/Space vs
J/L). PvE needs a `CombatAgent` interface with HumanAgent/AIAgent driving the same verbs. Do this FIRST;
retrofitting means untangling input from engine. Also: engine constants are hardcoded (max_hp 100,
base_damage 14) -> move to EncounterDef/AbilityDef .tres early or every designer tweak is a code edit.

## Camera

Phantom Camera addon already enabled: use priority swaps between AUTHORED PhantomCamera3Ds
(Traversal / ADS / Encounter). The Encounter camera must be authored, not derived from the player
transform — it has to frame both fighters and the cover geometry.
