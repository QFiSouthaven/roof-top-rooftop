# RoofTopRooftop — STATE (created 2026-12-01, updated 2026-12-07)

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
   Smoke test from new path = **16 checks, 0 failures**; main_scene UID still resolves
   (uid_cache.bin maps it to levels/main_greybox.tscn). project.godot was NOT touched by the restructure —
   its later changes came from the editor/MCP addon swap, see Open items.
4. Architecture design for the Mode A <-> Mode B hybrid delivered (see DECISIONS doc).
5. **Pushed to GitHub 2026-12-05**: `master ba80643..3e499d6`, local == remote (verified by ls-remote).
   `4ae630f` feature-based folder structure · `04cebb5` docs (this set) · `3e499d6` MCP addon swap +
   .gitignore hardening. Pack size 60 MiB.

## 2026-12-07 — starter-pack zips merged into the architecture

The three root starter zips were surveyed and merged selectively (user chose
selective + spine-compliant; loadout data stays INERT, not wired into CombatEngine):

- `godot-472-rpg-systems-starter` -> **`features/loadouts/loadout.gd`** (`Loadout`, RefCounted:
  class/spec selection, talent gating, XP curve 100×1.25/level granting points — the
  spine-compliant replacement for the pack's Node-based ClassManager/TalentManager/
  ProgressTracker) + **`resources/loadouts/`** (`class_data.gd`, `spec_data.gd`,
  `talent_node_data.gd` schemas; the pack's 3 class + 6 spec `.tres` ported verbatim;
  6 sample 2-tier talent nodes created — the pack shipped none). Node managers,
  PlayerStats, companion bot, drone stub and the UI were NOT ported (duplicate HP
  ownership / stubs / out of scope).
- Smoke test extended: **29 checks, 0 failures** (original 16 combat assertions
  untouched + 13 new loadout checks). Suite now covers all scene-free rules.
- `godot_bridge_exporter` -> installed + enabled in Blender 5.3.0 (addon v1.1, operator
  namespace `godot_bridge`, 8 ops + N-panel `Godot 4.7` tab verified registered).
  **`ASSET_MANIFEST.md`** created at repo root (the addon appends export rows under
  `## 3D Models`; it refuses to run without the file existing).
- `godot-472-claude-starter` -> dropped as superseded (basic walker vs ACA pawn, print
  game_manager, two-machine Halogen launch scripts not used here).
- Zips kept at repo root as untracked scratch; `_zip_inspect/` was temporary.

## 2026-12-07 — older open items verified resolved

All five items listed below were since resolved: `.editorconfig` restored; duplicate root
`World.tscn` deleted; Terrain3D temp DLL untracked (`c4857e8`); repo-local git identity set
(`QFiSouthaven <175416796+QFiSouthaven@users.noreply.github.com>`, global still the
placeholder but overridden); AGENTS.md updated re Funplay MCP (`d514ee1`).
NEW open item: local `master` is 3 commits ahead of origin (`3c0a4ba` ACA adoption,
`82cf9ce`, `06beca3`) — not pushed.

## Open items — exact next commands

- Restore corrupted .editorconfig: `git checkout -- .editorconfig`  (AWAITING USER OK)
- Delete duplicate greybox root `World.tscn` AFTER closing its editor tab, then reopen
  `levels/main_greybox.tscn`.  (AWAITING USER OK — the open editor tab re-saves it otherwise)
- DONE in `3e499d6`: `.gitignore` now covers `_combat_test_out.txt`, `~*`, `*.TMP`, `.gdmcp/`,
  `.game-design-art/` (207 MB of scratch art) and `/World.tscn`. STILL OPEN: the committed temp DLL
  `addons/terrain_3d/bin/~libterrain.windows.debug.x86_64.dll` is tracked and unchanged on disk, so it
  was left alone; un-track with `git rm --cached "addons/terrain_3d/bin/~libterrain...dll"` if wanted.
- Git identity is STILL the global placeholder in `C:/Users/Falki/.gitconfig`
  (`Your Name <you@example.com>`), so every commit incl. the Dec 5 ones maps to GitHub's
  `invalid-email-address` ghost account. Fix forward: `git config user.name "..." && git config
  user.email "..."` (repo-local; no gh CLI installed here to look it up).
- `project.godot` changed outside this session and is now pushed: funplay_mcp + godot_ai plugins
  DISABLED, `_mcp_game_helper` autoload removed, `addons/godot_mcp/` enabled (+ new MCPRuntimeProbe,
  vendored in `3e499d6`). [AGENTS.md](../AGENTS.md) still documents the Funplay MCP endpoint even though
  that plugin is off — needs an owner decision.
- Duplicate root `World.tscn` left on disk but now gitignored (`/World.tscn`), so it can no longer be
  committed by accident. Still delete it after closing its editor tab.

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
