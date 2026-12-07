extends CanvasLayer

@export var player_path: NodePath
@export var arena_manager_path: NodePath
@export var floating_text_scene: PackedScene

var player: PlayerCharacter
var target: Node3D
var arena_mgr: ArenaManager

@onready var player_hp_bar: ProgressBar = $Root/UnitFrames/PlayerFrame/VBox/HPBar
@onready var player_shield_label: Label = $Root/UnitFrames/PlayerFrame/VBox/HPBar/ShieldLabel
@onready var player_mana_bar: ProgressBar = $Root/UnitFrames/PlayerFrame/VBox/ManaBar
@onready var target_frame: PanelContainer = $Root/UnitFrames/TargetFrame
@onready var target_hp_bar: ProgressBar = $Root/UnitFrames/TargetFrame/VBox/HPBar
@onready var target_shield_label: Label = $Root/UnitFrames/TargetFrame/VBox/HPBar/ShieldLabel
@onready var cast_bar_box: VBoxContainer = $Root/CenterHUD/CastBarBox
@onready var cast_bar: ProgressBar = $Root/CenterHUD/CastBarBox/CastBar
@onready var cast_label: Label = $Root/CenterHUD/CastBarBox/CastLabel
@onready var cover_badge: Label = $Root/CenterHUD/CoverBadge
@onready var ammo_label: Label = $Root/BottomRight/AmmoLabel
@onready var match_banner: Label = $Root/TopBar/MatchBanner
@onready var score_label: Label = $Root/TopBar/ScoreLabel
@onready var timer_label: Label = $Root/TopBar/TimerLabel
@onready var round_overlay: PanelContainer = $Root/RoundOverlay
@onready var round_result_label: Label = $Root/RoundOverlay/VBox/ResultLabel
@onready var action_bar: HBoxContainer = $Root/ActionBar
@onready var crosshair: CrosshairVfx = $Root/Crosshair
@onready var vignette: TextureRect = $Root/Vignette

var cast_total: float = 0.0
var cast_elapsed: float = 0.0
var is_casting: bool = false

# Vignette state: low-health pulse + damage flash, combined in _process.
var _prev_hp: float = -1.0
var _dmg_flash: float = 0.0
var _low_hp: float = 0.0
var _time: float = 0.0

func _ready() -> void:
	player = get_node_or_null(player_path)
	arena_mgr = get_node_or_null(arena_manager_path)

	GameEvents.combat_text_requested.connect(_on_combat_text_requested)
	GameEvents.match_state_changed.connect(_on_match_state_changed)
	GameEvents.round_finished.connect(_on_round_finished)
	GameEvents.target_changed.connect(_on_target_changed)
	GameEvents.cover_state_changed.connect(_on_cover_state_changed)
	GameEvents.projectile_impacted.connect(_on_projectile_impacted)

	if player:
		player.health_comp.health_changed.connect(_on_player_hp)
		player.combat_comp.mana_changed.connect(_on_player_mana)
		player.combat_comp.ammo_changed.connect(_on_ammo_changed)
		player.combat_comp.cast_started.connect(_on_cast_started)
		player.combat_comp.cast_finished.connect(_on_cast_finished)
		player.combat_comp.cooldown_updated.connect(_on_cooldown_updated)
		if crosshair:
			player.combat_comp.fired.connect(crosshair.kick)
		_build_action_bar()

func _process(delta: float) -> void:
	if arena_mgr:
		var secs := int(ceilf(arena_mgr.time_remaining))
		timer_label.text = "%02d:%02d" % [secs / 60, secs % 60]

	if is_casting and cast_total > 0.0:
		cast_elapsed += delta
		cast_bar.value = clampf((cast_elapsed / cast_total) * 100.0, 0.0, 100.0)

	_update_vignette(delta)

## Red edge vignette: pulses up below ~45% HP, plus a flash when hit.
func _update_vignette(delta: float) -> void:
	if not vignette:
		return
	_time += delta
	_dmg_flash = maxf(0.0, _dmg_flash - delta * 1.2)
	var pulse := 0.5 + 0.5 * sin(_time * 4.0)
	var low := _low_hp * (0.22 + 0.10 * pulse)
	var m := vignette.self_modulate
	m.a = clampf(maxf(low, _dmg_flash), 0.0, 1.0)
	vignette.self_modulate = m

func _build_action_bar() -> void:
	for child in action_bar.get_children():
		child.queue_free()
	for ab in player.combat_comp.abilities:
		var slot := PanelContainer.new()
		slot.custom_minimum_size = Vector2(96, 72)
		slot.name = ab.id
		var vbox := VBoxContainer.new()
		var key_lbl := Label.new()
		key_lbl.text = "[%s]" % ab.key_hint
		key_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var name_lbl := Label.new()
		name_lbl.text = ab.display_name
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.add_theme_font_size_override("font_size", 11)
		var cd_lbl := Label.new()
		cd_lbl.name = "CD"
		cd_lbl.text = "READY"
		cd_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cd_lbl.modulate = ab.accent_color
		vbox.add_child(key_lbl)
		vbox.add_child(name_lbl)
		vbox.add_child(cd_lbl)
		slot.add_child(vbox)
		action_bar.add_child(slot)

func _on_cooldown_updated(ability_id: String, remaining: float, _total: float) -> void:
	var slot := action_bar.get_node_or_null(ability_id)
	if slot:
		var cd_lbl := slot.get_node("VBoxContainer/CD") as Label
		cd_lbl.text = "READY" if remaining <= 0.05 else "%.1fs" % remaining

func _on_player_hp(hp: float, max_hp: float, shield: float) -> void:
	player_hp_bar.max_value = max_hp
	player_hp_bar.value = hp
	player_shield_label.text = "%d / %d" % [roundi(hp), roundi(max_hp)] + (" (+%d)" % roundi(shield) if shield > 0.0 else "")
	# Vignette inputs: flash on damage taken, ramp below 45% HP.
	if _prev_hp >= 0.0 and hp < _prev_hp:
		_dmg_flash = 0.35
	_prev_hp = hp
	var ratio := hp / max_hp if max_hp > 0.0 else 0.0
	_low_hp = clampf((0.45 - ratio) / 0.45, 0.0, 1.0)

## Hit markers: only flash for the player's own projectiles.
func _on_projectile_impacted(shooter: Node3D, _target: Node3D, is_crit: bool, killed: bool) -> void:
	if shooter == player and crosshair:
		crosshair.hit_marker(is_crit, killed)

func _on_player_mana(mana: float, max_mana: float) -> void:
	player_mana_bar.max_value = max_mana
	player_mana_bar.value = mana

func _on_ammo_changed(cur: int, mx: int, reloading: bool) -> void:
	ammo_label.text = "RELOADING..." if reloading else "AMMO: %d / %d" % [cur, mx]

func _on_target_changed(new_target: Node3D) -> void:
	target = new_target
	target_frame.visible = target != null
	if target and target.has_node("HealthComponent"):
		var hc := target.get_node("HealthComponent") as HealthComponent
		if not hc.health_changed.is_connected(_on_target_hp):
			hc.health_changed.connect(_on_target_hp)
		_on_target_hp(hc.current_hp, hc.max_hp, hc.shield_hp)

func _on_target_hp(hp: float, max_hp: float, shield: float) -> void:
	target_hp_bar.max_value = max_hp
	target_hp_bar.value = hp
	target_shield_label.text = "%d / %d" % [roundi(hp), roundi(max_hp)] + (" (+%d)" % roundi(shield) if shield > 0.0 else "")

func _on_cast_started(ab_name: String, duration: float) -> void:
	is_casting = true
	cast_total = duration
	cast_elapsed = 0.0
	cast_label.text = ab_name
	cast_bar.value = 0.0
	cast_bar_box.visible = true

func _on_cast_finished() -> void:
	is_casting = false
	cast_bar_box.visible = false

func _on_cover_state_changed(owner_node: Node3D, in_cover: bool, is_peeking: bool) -> void:
	if owner_node != player:
		return
	if not in_cover:
		cover_badge.text = "EXPOSED (Press C near Cover)"
		cover_badge.modulate = Color(0.8, 0.85, 0.95)
	elif is_peeking:
		cover_badge.text = "PEEKING OVER COVER (Ready to Fire)"
		cover_badge.modulate = Color(1.0, 0.85, 0.35)
	else:
		cover_badge.text = "MOUNTED IN COVER (-50% Damage Taken)"
		cover_badge.modulate = Color(0.35, 0.9, 1.0)

func _on_match_state_changed(state_name: String, p_score: int, e_score: int) -> void:
	round_overlay.visible = false
	match_banner.text = state_name
	score_label.text = "YOU %d  -  %d OPPONENT" % [p_score, e_score]

func _on_round_finished(winner_name: String, p_score: int, e_score: int) -> void:
	score_label.text = "YOU %d  -  %d OPPONENT" % [p_score, e_score]
	round_result_label.text = winner_name
	round_overlay.visible = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

func _on_rematch_pressed() -> void:
	round_overlay.visible = false
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	if arena_mgr:
		arena_mgr.restart_match()

func _on_combat_text_requested(world_pos: Vector3, text: String, color: Color, is_crit: bool) -> void:
	if not floating_text_scene:
		return
	var cam := get_viewport().get_camera_3d()
	if not cam or cam.is_position_behind(world_pos):
		return
	var ft := floating_text_scene.instantiate() as FloatingCombatText
	add_child(ft)
	ft.launch(cam.unproject_position(world_pos), text, color, is_crit)
