# Azeroth Cover Arena (Godot 4.8 — Windows 11)

A 1v1 3rd-person arena cover shooter fused with World of Warcraft-style button-mash ability combat, built end-to-end for **Godot 4.8** and ready to play or export on **Windows 11**.

## Quick Start (Windows 11)
1. Extract this folder anywhere on your PC.
2. Open **Godot 4.8**, click **Import**, and select `project.godot`.
3. Press **F5** to launch straight into the 1v1 Arena.
4. To export a standalone Windows 11 `.exe`, use **Project → Export → Windows 11 Desktop** (or run `build_win11.bat` if `godot` is in your PATH and export templates are installed).

## Controls
- **Move**: `W A S D` | **Jump**: `Space` | **Sprint**: `Shift`
- **Mount / Dismount Cover**: `C` (when near any blue-trimmed arena cover block)
- **Aim / Peek Over Cover**: Hold `Right-Click` (releasing drops back into 50% damage-reduction cover)
- **Auto-Shot (Rifle)**: `Left-Click` | **Reload**: `R`
- **Target Opponent**: `Tab`
- **WoW Ability Bar (Button-Mash + GCD)**:
  - `1` — **Arcane Bolt**: Spammable filler bolt, triggers 1.0s Global Cooldown.
  - `2` — **Pyroblast**: 1.2s cast bar; high burst + Burning DoT.
  - `3` — **Frost Nova**: Instant blast around you; slows enemy movement.
  - `4` — **Heroic Leap**: Rapid dash/reposition toward aim direction.
  - `5` — **Arcane Barrier**: Instant absorb shield blocking incoming damage.
  - `6` — **Execute**: High-damage finisher when enemy is below 35% HP.
- **Pause / Cursor Toggle**: `Esc`

## Folder Structure
- `project.godot` & `export_presets.cfg`: Godot 4.8 Forward+ & Windows 11 x86_64 configuration.
- `resources/abilities/`: Custom `AbilityData` `.tres` resources for all 6 WoW abilities.
- `scripts/core/`: `GameEvents` autoload bus & `ArenaManager` 1v1 round controller.
- `scripts/components/`: Modular `HealthComponent`, `CombatComponent`, and `CoverComponent`.
- `scripts/entities/`: `PlayerCharacter` (3rd-person controller + SpringArm camera) & `EnemyDuelist` (1v1 AI).
- `scenes/`: Ready-to-run `arena_world.tscn`, `player_character.tscn`, `enemy_duelist.tscn`, `cover_block.tscn`, `projectile.tscn`, and `hud.tscn`.
