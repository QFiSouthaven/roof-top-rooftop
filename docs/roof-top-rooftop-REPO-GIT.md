# RoofTopRooftop — REPO / GIT findings (2026-12-01, updated 2026-12-05)

## UPDATE 2026-12-05 — supersedes the claims below where they conflict

Everything under "Uncommitted work as of 2026-12-01" is DONE and pushed. `master` advanced
`ba80643..522c2e9`, local == remote (verified with `git ls-remote origin refs/heads/master`):

| commit | contents |
|---|---|
| `4ae630f` | feature-based folder structure (greybox rename + features/, tests/, empty leaves) |
| `04cebb5` | docs/ — the three RAG documents |
| `3e499d6` | project.godot MCP addon swap + vendored `addons/godot_mcp/` + .gitignore hardening |
| `522c2e9` | state doc corrected to record the push |

Corrections to this file's earlier claims:
- `.gitignore` is no longer just `.godot/` + `/android/`; it now also ignores `.game-design-art/`
  (207 MB scratch), `.gdmcp/`, `_combat_test_out.txt`, `~*`, `*.TMP` and `/World.tscn`. So the duplicate
  root greybox can no longer be committed by accident — but it is still on disk and should still be
  deleted after closing its editor tab.
- The temp DLL `addons/terrain_3d/bin/~libterrain...dll` was NOT un-tracked: it is tracked and unchanged
  on disk, so pushing left it alone. `git rm --cached` remains available if wanted.
- `.editorconfig` corruption is STILL unfixed and deliberately kept OUT of the push (it would add ~925 KB
  of whitespace to history). It is the only dirty file in the tree: restore with
  `git checkout -- .editorconfig`, then commit that alone.
- Git identity is still the global placeholder, so all four new commits also map to GitHub's
  `invalid-email-address` ghost account. No `gh` CLI on this machine to look up a real one.

Remote: `https://github.com/QFiSouthaven/roof-top-rooftop.git` · branch `master` only · local IN SYNC
with origin/master (verified by fetch, 0 ahead / 0 behind).

## History is nearly empty and mis-attributed

Only 2 commits: `35481a1` Initial commit, `ba80643` "Sync 2026-11-28" (both Nov 28). Both authored
`Your Name <you@example.com>` -> GitHub resolves them to its **`invalid-email-address` ghost account**
(id 148100): no attribution, no avatar, no contribution credit. Fix forward with repo-local
`git config user.name/user.email`; the two pushed commits are not worth rewriting.

Tracked content is mostly vendored template material: ~2,212 files under `addons/`, 63 under `demo/`,
plus cross-engine leftovers (`Godot/`, `Unity/`, `Unreal Engine/`, Preview.png, Unity_Setup.png,
UnrealEngine_Setup.png). **Before the restructure only ONE game file was tracked: World.tscn.** The real
game code (Scripts/, Scenes/, Tests/) was untracked, so it had no git history — nothing was lost in the
move and `git mv` applied only to World.tscn. No README, no tags, no releases, no CI.

## BLOCKER 1 — greybox exists twice with different UIDs (needs user OK to fix)

```
World.tscn                 uid://5ljouarvl85v   mtime Nov 30 03:17   <- NEW, untracked duplicate
levels/main_greybox.tscn   uid://8k757rfw5qpd   mtime Nov 29 21:17   <- canonical (project.godot main_scene)
```

`diff` shows the files are byte-identical EXCEPT the `uid=` line. Cause: the Godot editor had World.tscn
open when it was moved externally; on save Godot wrote back to its remembered path and minted a fresh UID.
No work lost, but two sources of truth now exist and the one being edited may not be the one that runs.
Fix order: close scene tab -> delete root `World.tscn` -> reopen levels/main_greybox.tscn. Deleting while
the editor holds it open just makes it reappear.

## BLOCKER 2 — .editorconfig corrupted (pre-existing, needs user OK to restore)

Tracked `.editorconfig` is **925,042 bytes**; the diff replaces `root = true` with ~134 lines of pure
whitespace, so editor rules are effectively gone and any commit includes that noise. Predates this session
(mtime Nov 29 06:23). Suspect an MCP addon's atomic-write/path-template code. Recovery:
`git checkout -- .editorconfig`.

## Hygiene gaps

`.gitignore` contains only `.godot/` and `/android/`. Missing: `_combat_test_out.txt`, Godot atomic-write
temp patterns (`~*`, `*.TMP`), `.gdmcp/`, `.game-design-art/`, export/build output. It already bit the
project: a temp DLL `addons/terrain_3d/bin/~libterrain.windows.debug.x86_64.dll` was COMMITTED in
"Sync 2026-11-28", now shows deleted with a fresh `.TMP` untracked — same mess behind the Terrain3D
GDExtension load error seen during headless import (unrelated to code changes; also ".NET Sdk not found
'8.0.34'" from the mono editor build).

## Uncommitted work as of 2026-12-01

Staged: `RM World.tscn -> levels/main_greybox.tscn`. Untracked: assets/, core/, entities/, features/,
tests/, docs/. Nothing pushed. Plan: one commit `chore: feature-based folder structure`, then architecture
work as separate reviewable commits on top (no more 2,000-file "Sync" blobs).

## This AnythingLLM workspace's own state

Workspace "RooftopRooftop" = slug `my-workspace-44284866` (topN=8, similarityThreshold=0.25, rerank).
It was seeded 2026-11-28 from a GitHub snapshot of master (docpaths prefixed
`qfisouthaven-roof-top-rooftop-master-6da8/`, URLs `github://`). That snapshot is now STALE: it embeds the
old `World.tscn` path, all vendored addons, and binary assets parsed as text with absurd token estimates
(Unity AnimationLibrary .fbx ~5.05M tokens, Unreal AL_Standard.fbx ~6.09M) — these pollute retrieval and
should be un-embedded on user approval.
