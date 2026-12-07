class_name CrosshairVfx
extends Control

## Code-drawn 4-bar crosshair with a fire "kick" (gap flare) and hit markers
## (white = hit, orange = crit, red = kill). Pure presentation — the HUD drives
## it from combat signals. No textures, no dependencies.

@export var bar_length: float = 7.0
@export var bar_thickness: float = 2.0
@export var base_gap: float = 5.0
@export var kick_gap: float = 13.0
@export var marker_lifetime: float = 0.25

var _gap: float = 5.0
var _marker_alpha: float = 0.0
var _marker_color: Color = Color.WHITE
var _marker_scale: float = 1.0
var _kick_tween: Tween = null
var _marker_tween: Tween = null

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gap = base_gap

## Flare the gap outward, then ease back — called on every shot.
func kick() -> void:
	if _kick_tween:
		_kill_tween(_kick_tween)
	_kick_tween = create_tween()
	_kick_tween.tween_method(_set_gap, base_gap + kick_gap, base_gap, 0.12)

func _kill_tween(t: Tween) -> void:
	t.kill()

## Flash an X at the center — called when one of the player's projectiles hits.
func hit_marker(is_crit: bool, killed: bool) -> void:
	if killed:
		_marker_color = Color(1.0, 0.25, 0.2)
		_marker_scale = 1.5
	elif is_crit:
		_marker_color = Color(1.0, 0.72, 0.2)
		_marker_scale = 1.25
	else:
		_marker_color = Color(1, 1, 1)
		_marker_scale = 1.0
	_marker_alpha = 1.0
	if _marker_tween:
		_marker_tween.kill()
	_marker_tween = create_tween()
	_marker_tween.tween_method(_set_marker, 1.0, 0.0, marker_lifetime)

func _set_gap(v: float) -> void:
	_gap = v
	queue_redraw()

func _set_marker(v: float) -> void:
	_marker_alpha = v
	queue_redraw()

func _draw() -> void:
	var c := size * 0.5
	var col := Color(1, 1, 1, 0.85)
	var t := bar_thickness
	var half := t * 0.5
	# four bars: left, right, top, bottom
	draw_rect(Rect2(c.x - _gap - bar_length - half, c.y - half, bar_length, t), col)
	draw_rect(Rect2(c.x + _gap - half, c.y - half, bar_length, t), col)
	draw_rect(Rect2(c.x - half, c.y - _gap - bar_length - half, t, bar_length), col)
	draw_rect(Rect2(c.x - half, c.y + _gap - half, t, bar_length), col)
	if _marker_alpha > 0.0:
		var m := _marker_color
		m.a = _marker_alpha
		var o := 4.0 * _marker_scale  # inner offset from center
		var d := 6.0 * _marker_scale  # arm length
		for s in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			draw_line(c + s * o, c + s * (o + d), m, t + 1.0)
