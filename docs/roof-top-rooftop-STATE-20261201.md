# RoofTopRooftop — STATE 2026-12-01

Project: RoofTopRooftop (Godot 4.7.2-stable mono, GDScript, Jolt physics, Forward Plus, D3D12).
Local path: C:/Users/Falki/Documents/roof-top-rooftop
AnythingLLM workspace: name "RooftopRooftop", slug `my-workspace-44284866` (NOT roof-top-rooftop).
Game premise: rooftop shooter finds a hider behind the correct block AND side; that contact starts a
button-mash duel. Mode A = FPS/TPS traversal, Mode B = turn-based/mash combat.

## Verified done (all re-verified by running the engine)

1. Feature-based folder structure created; old `Scripts/`, `Scenes/`, `Tests/` removed.
   - `World.tscn` -> `levels/main_greybox.tscn` via git mv, UID preserved (`uid://8k757rfw5qpd`).
   - Combat prototype kept atomic in `features/combat/`: combat_engine.gd, combat_encounter.gd,
     combat_encounter.tscn (renamed from PascalCase to snake_case; .gd.uid sidecars moved with them).
   - Smoke test -> `tests/combat_smoke_test.gd`. New empty leaves hold `.gitkeep`.
2. All 3 stale path references fixed: tscn ext_resource, test preload, test run-command comment.
3. Verified: `godot_console.exe --headless --path . --import` exit 0, no dangling res:// refs.
   Smoke test from new path = **16 checks, 0 failures**. project.godot untouched; main_scene UID still
   resolves (uid_cache.bin now maps it to levels/main_greybox.tscn).
4. Architecture design for the Mode A <-> Mode B hybrid delivered (see DECISIONS doc).

## Open items — exact next commands

- Restore corrupted .editorconfig: `git checkout -- .editorconfig`  (AWAITING USER OK)
- Delete duplicate greybox root `World.tscn` AFTER closing its editor tab, then reopen
  `levels/main_greybox.tscn`.  (AWAITING USER OK — the open editor tab re-saves it otherwise)
- Set real git identity: `git config user.name "..." && git config user.email "..."`
- Expand `.gitignore`: `_combat_test_out.txt`, `~*`, `*.TMP`, `.gdmcp/`, `.game-design-art/`
  and un-track the committed temp DLL:
  `git rm --cached "addons/terrain_3d/bin/~libterrain.windows.debug.x86_64.dll"`
- Commit restructure as one commit (`chore: feature-based folder structure`). Do NOT push unprompted.

## Build order agreed for the hybrid architecture (each step independently testable)

1 `PawnIntent` + possession split -> 2 `CombatAgent` + AI stub -> 3 seeded RNG + EncounterDef
-> 4 CoverRegistry over existing CoverSpots -> 5 GameState + transition contract -> 6 locomotion
weight curves + ADS springs -> 7 BallisticSolver + preview==live test -> 8 AbilityManager + stances.

## Three design forks awaiting the user

1. "Mount" = riding a mount, or vaulting/mounting rooftop cover for high ground?
2. Does Mode B freeze world time (solo bubble) or stay live (physics keeps running)? Assumed LIVE.
3. Replace hot-seat 2-player with an AI opponent now, or keep local 2P as prototype target?

## Key paths

`features/combat/combat_engine.gd` (Mode B core, scene-free RefCounted) ·
`features/combat/combat_encounter.gd` (hot-seat UI: F/Space vs J/L) ·
`levels/main_greybox.tscn` (has CoverSpots/Spot_N each with SideLeft + SideRight Area3D) ·
`tests/combat_smoke_test.gd` · `docs/` (this doc set).
