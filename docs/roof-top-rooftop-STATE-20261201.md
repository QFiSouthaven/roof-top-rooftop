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

## 2026-12-07 (later) — subagent wave: spine step 1 + VFX + dress pass 2 + characters

Three parallel agents + orchestrator work, all verified together (smoke test now
**46 checks, 0 failures** = 16 combat + 13 loadout + 17 intent):

- **Build step 1 DONE — PawnIntent split**: `features/intent/pawn_intent.gd`
  (RefCounted input contract: move_input/look_delta/jump/sprint/ads/fire/defensive/
  reload/target_cycle/ability_pressed[6], reset()/consume()) + `TraversalInputDriver`
  node (only node touching Input; pawn calls driver.collect() then intent.reset() —
  possession, never freeze). Pawn refactored, exports/API unchanged, driver spawned in
  code (no tscn edit). Gotcha found: parent _physics_process runs BEFORE child's in
  4.7.2 and process_priority does not reorder physics — hence explicit collect().
- **Gun VFX**: `scenes/vfx/` + `scripts/vfx/` — muzzle flash (particles+light, self-free),
  tracer (120 m/s, per-instance material clone), bullet hole (runtime-generated decal
  texture + sparks; Decal uses `texture_albedo`, NOT `texture`). Hooked at the single
  fire choke point in combat_component.gd + impact in projectile.gd (raycast recovers
  true surface point for fast projectiles). Probe-verified: 41 fire / 35 impact runs, 0 errors.
- **Dress pass 2**: 6 more kit pieces (skylight, pipe_run, satellite_duct, hvac_duct,
  exhaust_fan, billboard_box) + Poly Haven CC0 PBR (concrete_floor_worn_001 floor,
  concrete_block_wall walls, world-triplanar uv because box faces have 0..1 UVs) via
  `tools/dress_pass2.gd`. Godot 4 StandardMaterial3D property names differ from Godot 3
  (albedo_texture/normal_texture/normal_scale).
- **Character + rooftop spawns**: CC0 rigged soldier (`assets/models/character_soldier.glb`,
  Idle/Walk/Run) on both pawns via `tools/add_character_models.gd` (placeholders hidden,
  Weapon/Muzzle kept as VFX anchor) + `CharacterVisual` driver (Idle/Walk/Run from pawn
  velocity). `tools/add_rooftop_spawns.gd` adds two 8x8x7 building-top platforms at x=±18
  and moves PlayerSpawn/EnemySpawn onto them facing each other (user request: players
  start on opposite building tops).
- **INCIDENT — arena_world.tscn corruption**: the editor's confused scene state (greybox
  content under the arena_world tab) got saved to disk and was captured in commit 389d42a.
  Restored from 06beca3 + re-ran dressers. **Protocol learned: headless scene tools are
  idempotent and must be the LAST writer; concurrent agents + the open editor race on
  arena_world.tscn — after any headless scene write, reload in the editor before it saves.**

## 2026-12-07 — rooftop kit: first 3D art pass (Blender -> Godot pipeline proven)

- 8 modular kit pieces generated parametrically in Blender via bpy (AC unit, water tank,
  vent box, antenna mast w/ emissive beacon, stair access box, ladder, chain-link fence
  panel, crate stack), real-world scale, origin bottom-center, each with a `_convcol`
  collision box + simple PBR materials. Exported through the `godot_bridge` addon to
  `assets/models/*.glb`; ASSET_MANIFEST.md rows auto-written.
- `tools/place_rooftop_kit.gd` (headless SceneTree tool, idempotent) dresses
  `arena_world.tscn` with 29 instances under `RooftopDressing/`, clear of cover lanes
  and the spawn corridor. Run order: `--import` first, then the tool.
  **Godot gotcha learned:** `node.owner = scene_root` is REJECTED unless the node is
  already in the tree ("Owner must be an ancestor") — set owner AFTER `add_child`,
  or `PackedScene.pack()` silently drops the nodes while `save()` still returns OK.
- Verified in-game via Win32 `PrintWindow` capture: props render, beacon glows, no
  scene errors. **Screenshot fallback:** toolkit `runtime_screenshot` fails with
  AUTH_FAILED ("no token path") until the editor is relaunched; `PrintWindow(hwnd, hdc,
  PW_RENDERFULLCONTENT=2)` from PowerShell captures the game window even when occluded
  (game window title: `RoofTopRooftop (DEBUG)`).
- Editor gotcha: `scene_open` reuses the editor's cached in-memory copy of a scene it
  already had open — after headless scene edits, use the editor's Revert/Reload prompt,
  don't trust a re-open.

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
