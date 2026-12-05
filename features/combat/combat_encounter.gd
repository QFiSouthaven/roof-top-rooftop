extends Control

## Button-mash duel shown when the shooter picks the right block AND side.
##
## Hot-seat controls, one mash key each:
##   SHOOTER (left)  F or SPACE
##   HIDER   (right) J or L
## The same key is your attack on exchanges where you attack and your guard on
## exchanges where you defend. ENTER rematches after the duel ends.
##
## UI is built in code rather than stored in the .tscn so it stays easy to iterate
## on; swap a designed scene in later without touching CombatEngine.

const MASH_KEYS := {
	CombatEngine.PLAYER_SHOOTER: [KEY_F, KEY_SPACE],
	CombatEngine.PLAYER_HIDER: [KEY_J, KEY_L],
}

const COLOR_HP := Color(0.85, 0.24, 0.26)
const COLOR_ATTACK := Color(1.0, 0.62, 0.16)
const COLOR_GUARD := Color(0.30, 0.72, 1.0)
const COLOR_SURPRISE := Color(1.0, 0.85, 0.30)
const COLOR_BG := Color(0.07, 0.08, 0.10)
const COLOR_TRACK := Color(0.16, 0.18, 0.22)

var _engine := CombatEngine.new()

var _prompt: Label
var _timer_track: ColorRect
var _timer_fill: ColorRect
var _log: Label
var _end_label: Label
var _parts: Array[Dictionary] = []

# Filled by _layout(); _process bails out until the control has a real size.
var _track_rect := Rect2()
var _have_layout := false
var _hp_rects: Array[Rect2] = []
var _meter_rects: Array[Rect2] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var bg := _make_rect(COLOR_BG)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	_prompt = _make_label(32, HORIZONTAL_ALIGNMENT_CENTER)
	add_child(_prompt)

	for player in [CombatEngine.PLAYER_SHOOTER, CombatEngine.PLAYER_HIDER]:
		var parts := {
			"name": _make_label(26, HORIZONTAL_ALIGNMENT_CENTER),
			"hp_track": _make_rect(COLOR_TRACK),
			"hp_fill": _make_rect(COLOR_HP),
			"meter_track": _make_rect(COLOR_TRACK),
			"meter_fill": _make_rect(COLOR_ATTACK),
			"role": _make_label(18, HORIZONTAL_ALIGNMENT_CENTER),
			"surprise": _make_label(18, HORIZONTAL_ALIGNMENT_CENTER),
		}
		parts["name"].text = CombatEngine.NAMES[player]
		parts["surprise"].add_theme_color_override("font_color", COLOR_SURPRISE)
		# Tracks are added before their fills so the fill draws on top.
		for key in ["hp_track", "meter_track", "hp_fill", "meter_fill", "name", "role", "surprise"]:
			add_child(parts[key])
		_parts.append(parts)

	_timer_track = _make_rect(COLOR_TRACK)
	add_child(_timer_track)
	_timer_fill = _make_rect(Color(0.9, 0.92, 0.95))
	add_child(_timer_fill)

	_log = _make_label(18, HORIZONTAL_ALIGNMENT_CENTER)
	add_child(_log)
	_end_label = _make_label(52, HORIZONTAL_ALIGNMENT_CENTER)
	_end_label.add_theme_color_override("font_color", COLOR_SURPRISE)
	add_child(_end_label)

	resized.connect(_layout)
	_engine.exchange_started.connect(_on_exchange_started)
	_engine.exchange_finished.connect(_on_exchange_finished)
	_engine.encounter_ended.connect(_on_encounter_ended)
	_start(CombatEngine.PLAYER_SHOOTER)


func _start(finder: int) -> void:
	_end_label.text = ""
	_log.text = "Correct block and side: %s takes -%d%% incoming damage for the first %d exchanges" % [
		CombatEngine.NAMES[finder],
		int(round((1.0 - _engine.surprise_multiplier) * 100.0)),
		_engine.surprise_exchanges,
	]
	_engine.start(finder)


func _process(delta: float) -> void:
	_engine.tick(delta)
	if not _have_layout:
		return
	var frac := clampf(_engine.time_left / _engine.exchange_duration, 0.0, 1.0)
	_timer_fill.size = Vector2(_track_rect.size.x * frac, _track_rect.size.y)
	for player in [CombatEngine.PLAYER_SHOOTER, CombatEngine.PLAYER_HIDER]:
		var parts: Dictionary = _parts[player]
		var hp_frac := clampf(_engine.hp[player] / _engine.max_hp, 0.0, 1.0)
		var charge_frac := clampf(_engine.charge[player], 0.0, 1.0)
		parts["hp_fill"].size = Vector2(_hp_rects[player].size.x * hp_frac, _hp_rects[player].size.y)
		parts["meter_fill"].size = Vector2(_meter_rects[player].size.x * charge_frac, _meter_rects[player].size.y)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.is_echo():
		if event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
			if _engine.finished:
				_start(_engine.finder)
			return
		for player in MASH_KEYS.keys():
			if event.keycode in MASH_KEYS[player]:
				_engine.mash(player)


func _on_exchange_started(exchange: int, atk: int) -> void:
	var dfn := _engine.other(atk)
	_prompt.text = "EXCHANGE %d   %s ATTACKS   %s GUARDS" % [exchange, CombatEngine.NAMES[atk], CombatEngine.NAMES[dfn]]
	for player in [CombatEngine.PLAYER_SHOOTER, CombatEngine.PLAYER_HIDER]:
		var parts: Dictionary = _parts[player]
		parts["role"].text = "ATTACK - mash for power" if player == atk else "GUARD - mash to soak"
		parts["meter_fill"].color = COLOR_ATTACK if player == atk else COLOR_GUARD
		parts["surprise"].text = (
			"SURPRISED  incoming -%d%%" % int(round((1.0 - _engine.surprise_multiplier) * 100.0))
			if _engine.surprise_active(player) else ""
		)


func _on_exchange_finished(_exchange: int, atk: int, damage: int, surprise_applied: bool) -> void:
	var dfn := _engine.other(atk)
	_log.text = "%s hits %s for %d%s" % [
		CombatEngine.NAMES[atk],
		CombatEngine.NAMES[dfn],
		damage,
		"  (surprise reduction)" if surprise_applied else "",
	]


func _on_encounter_ended(winner: int, reason: String) -> void:
	_prompt.text = "DUEL OVER - %s" % reason
	for player in [CombatEngine.PLAYER_SHOOTER, CombatEngine.PLAYER_HIDER]:
		_parts[player]["role"].text = ""
		_parts[player]["surprise"].text = ""
	_end_label.text = "%s WINS  -  press ENTER" % CombatEngine.NAMES[winner]


func _layout() -> void:
	var s := size
	if s.x <= 0.0 or s.y <= 0.0:
		return
	var margin_x := maxf(s.x * 0.06, 24.0)
	var panel_w := (s.x - margin_x * 3.0) * 0.5
	var top := s.y * 0.20

	_prompt.size = Vector2(s.x, 42.0)
	_prompt.position = Vector2(0.0, s.y * 0.07)
	_end_label.size = Vector2(s.x, 70.0)
	_end_label.position = Vector2(0.0, s.y * 0.45)

	_hp_rects.clear()
	_meter_rects.clear()
	for player in [CombatEngine.PLAYER_SHOOTER, CombatEngine.PLAYER_HIDER]:
		var x := margin_x + (panel_w + margin_x) * player
		var parts: Dictionary = _parts[player]
		parts["name"].position = Vector2(x, top - 34.0)
		parts["name"].size = Vector2(panel_w, 30.0)

		var hp_rect := Rect2(x, top + 6.0, panel_w, 26.0)
		var meter_rect := Rect2(x, top + 58.0, panel_w, 16.0)
		_hp_rects.append(hp_rect)
		_meter_rects.append(meter_rect)

		parts["hp_track"].position = hp_rect.position
		parts["hp_track"].size = hp_rect.size
		parts["meter_track"].position = meter_rect.position
		parts["meter_track"].size = meter_rect.size
		var hp_frac := clampf(_engine.hp[player] / _engine.max_hp, 0.0, 1.0)
		var charge_frac := clampf(_engine.charge[player], 0.0, 1.0)
		parts["hp_fill"].position = hp_rect.position
		parts["hp_fill"].size = Vector2(hp_rect.size.x * hp_frac, hp_rect.size.y)
		parts["meter_fill"].position = meter_rect.position
		parts["meter_fill"].size = Vector2(meter_rect.size.x * charge_frac, meter_rect.size.y)

		parts["role"].position = Vector2(x, top + 84.0)
		parts["role"].size = Vector2(panel_w, 24.0)
		parts["surprise"].position = Vector2(x, top + 112.0)
		parts["surprise"].size = Vector2(panel_w, 24.0)

	_track_rect = Rect2(margin_x, s.y * 0.72, s.x - margin_x * 2.0, 10.0)
	_timer_track.position = _track_rect.position
	_timer_track.size = _track_rect.size
	_timer_fill.position = _track_rect.position

	_log.size = Vector2(s.x, 30.0)
	_log.position = Vector2(0.0, s.y * 0.78)
	_have_layout = true


func _make_label(font_size: int, align: HorizontalAlignment) -> Label:
	var label := Label.new()
	label.horizontal_alignment = align
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	return label


func _make_rect(color: Color) -> ColorRect:
	var rect := ColorRect.new()
	rect.color = color
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect
