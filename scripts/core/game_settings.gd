class_name GameSettings
extends RefCounted
## Cross-scene run settings, set from the title screen and pause menu.
## Statics survive scene changes, so tuning persists title -> arena -> title.

static var bot_passive: bool = false

## Player ground speeds (m/s), live-tunable from the pause menu.
static var walk_speed: float = 2.0
static var sprint_speed: float = 4.0

## Multipliers on locomotion animation playback rates, live-tunable from the
## pause menu. One per clip family: forward walk/run, each strafe direction
## per band, and backward (both bands). Defaults are the values the author
## tuned to in-game (slow glide + fast feet).
static var anim_walk_mult: float = 12.0
static var anim_run_mult: float = 12.0
static var anim_walk_l: float = 12.0
static var anim_walk_r: float = 12.0
static var anim_run_l: float = 12.0
static var anim_run_r: float = 12.0
static var anim_back: float = 12.0
