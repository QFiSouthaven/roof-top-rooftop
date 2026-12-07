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

## 2026-12-07 — directional locomotion: Mixamo strafes retargeted (the real fix)

Root cause of "gliding on ice" finally named: the soldier shipped with only
forward Idle/Walk/Run clips, so strafing slid sideways and S moonwalked —
physics tuning can't fix foot *direction*. User downloaded 6 Mixamo clips
(FBX, without skin, in place) into `assets/animations/mixamo/`:
walk_backward/strafe_left/strafe_right (loops 1.40–1.47s), run_backward/
strafe_left/strafe_right (0.63–0.73s).

- **Wrong turn logged**: the AssetLib "Universal Animation Library" was
  installed first — it has NO strafe/backward clips and uses a DEF-* rig;
  fully removed (root Godot/Unity/Unreal folders + assets/animations/
  universal_lib). AssetLib API search is client-side; can't be queried
  headlessly.
- **`tools/integrate_locomotion.gd`** (idempotent): bone names are identical
  (mixamorig_*) between Mixamo FBX and the soldier, so retarget = derive the
  soldier's track-path prefix (`Character/Skeleton3D`) from its own clips,
  copy tracks via `src.copy_track(ti, dst)` (void in 4.7!), rewrite paths,
  drop 3 tracks/clip for bones the soldier lacks, force LOOP_LINEAR. Saves
  `assets/animations/retargeted_loco.tres` (Walk_B/L/R, Run_B/L/R).
- **Runtime wiring, zero .tscn edits**: `CharacterVisual._ensure_loco_library`
  loads the .tres and `add_animation_library(&"Loco", ...)` (NOT add_library —
  4.7 names: add_animation_library/has_animation_library). `_directional_clip`
  picks Loco/<Band>_<F|B|L|R> by dominant velocity axis (1.15x dominance +
  previous-direction tie-break so W+A doesn't flicker), falls back to the GLB's
  forward clips when absent. Per-direction design speeds:
  side_back_walk_design 1.6 / side_back_run_design 4.3 (estimates, tune).
- `tools/verify_loco_wiring.gd` regression-checks registration: PASS (all 6
  resolve as Loco/*). `tools/inspect_anim_library.gd` kept for future clips.
- Enemy duelist gets it free (same rig + CharacterVisual) — its AI strafes now
  play strafe clips.
- Verified: smoke **46/0** · headless game run clean · verify tool PASS.
- GOTCHA LOG: headless `--script` tools — `_ready` fires only after
  `_initialize` returns (defer queries to process_frame); a script error in
  `_initialize` skips `quit()` and hangs the run (wrap logic in a helper,
  always quit); AnimationPlayer library API is add_animation_library /
  has_animation_library / get_animation_library_list.

## 2026-12-07 — locomotion feel pass 3: slower + weightier (user: "gliding on ice")

User feedback after pass 2: still too fast, character glides like on ice. User
supplied two reference files as tuning notes (`~/Documents/player.gd`
Tarkov-style controller, `~/Documents/procedural_skeleton_articulator.gd`) —
used as NOTES, not installed: the articulator writes bone poses additively over
rest (would fight the AnimationPlayer clips) and reads Input directly (violates
the PawnIntent spine).

- **Speeds down** (pawn): move_speed 7.5→4.6, sprint 10.5→6.8, cover strafe
  4.5→3.6, enemy duelist 6.2→4.6 (parity), sprint FOV push 78→75.
- **Inertia model replaced** (supersedes pass 2's launch_boost/brake_grace —
  the grace window was itself a glide): now the notes' time-constant model —
  velocity step = `accel * inertia_scale * maxf(target_speed,1) * 0.25`, so
  every gait settles in ~0.35 s regardless of target. `acceleration`/
  `deceleration` 13, new `weight_ratio` export (0.25; scales all accel,
  0=light 1=overloaded), air_control 0.35→0.25.
- **CharacterVisual retuned to the new speeds**: run_threshold 7.0→3.4 (Run
  plays at normal movement now), walk_design_speed 2.2, lean_ref_speed 6.8.
  At 4.6/6.8 m/s the gait speed_scale sits ~0.9–1.4 — near 1.0 is where the
  foot/ground match is forgiving, which is the real anti-ice lever.
- **World gravity 9.8 → 18** (`physics/3d/default_gravity`, set through the
  open editor via godot-mcp-toolkit `project_set_setting` so project.godot
  stays authoritative; user's own call: "the world needs gravity"). Jump
  apex was ~2 m / 1.3 s hang — floaty. `jump_velocity` 6.2→7.2 keeps a
  practical ~1.4 m apex with ~0.8 s snappy airtime; landings now reach the
  squash clamp from normal rooftop falls. Projectiles are linear Area3Ds —
  unaffected.
- Tried measuring the clips' true design speeds headlessly (toe-bone sampling
  via seek-stepping tool) — bone-space values came out implausible in headless
  (cm-vs-m bone space + seek quirks), tool deleted. Design speeds stay
  estimates; the exports are the tuning knobs.
- Verified: `--import` exit 0 · smoke test **46/0** · 240-frame headless run clean.

## 2026-12-07 — locomotion feel pass 2: strafe drag, cover weight, start/stop inertia

Player-feedback pass (feet drag when strafing fast; cover entry should sell body
weight depending on speed; start/stop felt inertial). Script-only, no tscn edits:

- **Strafe foot-drag fix** (`character_visual.gd`): root cause was the gait
  `speed_scale` cap of 1.35 against a ~5 m/s design speed — feet cycled for
  ~6.8 m/s while the body moved at 10.5. Now per-gait DESIGN speeds
  (`walk/run_design_speed` exports) drive a linear foot-speed match, cap raised
  to 2.2. The forward-only Idle/Walk/Run set can't animate a strafe, so a
  velocity-driven lean (roll into lateral, pitch into forward, ~8°/6° max) is
  applied to `CharacterModel` only — weapon/muzzle/shield markers stay steady.
- **Cover entry weight** (`cover_component.gd` + pawn): `enter_cover` computes
  `entry_speed` (velocity component toward the cover) and emits new
  `impact(entry_speed)` signal. Pawn presents it: trauma² camera shake, squash
  and a hard stance snap, all speed-scaled; entries below 12% of sprint stay a
  soft lean-in. Slow vs sprint slam now read differently.
- **Start/stop inertia** (pawn): `launch_boost` 1.55 + `brake_grace` 0.07 s
  input buffer + deceleration 40→52; subtle accel-driven camera pitch lag
  (±0.03 rad) on top of the existing landing kick. *(The boost/grace half was
  superseded same day by pass 3's time-constant model — the grace window read
  as ice; the camera pitch lag stays.)*
- **Cover lateral cleanup**: `get_cover_lateral_movement` now returns a velocity
  (misleading `delta` param dropped, speed is a `cover_strafe_speed` export) and
  the pawn ramps it with the same acceleration curve.
- NOT done: impact/footstep audio (no assets in repo), true cover-entry animation
  variants (model ships Idle/Walk/Run only — weight is procedural).
- Tuning knob: `run_design_speed` (5.0) is an assumption about the CC0 soldier's
  authored cycle; if feet still slip at sprint, adjust in the inspector.
- Verified: `--import` exit 0 · smoke test **46/0** · 240-frame headless run of
  arena_world clean (signal wiring exercised in pawn `_ready`).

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
