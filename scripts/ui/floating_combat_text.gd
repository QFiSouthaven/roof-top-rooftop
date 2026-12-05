class_name FloatingCombatText
extends Label

var velocity: Vector2 = Vector2(0, -65)
var lifetime: float = 0.95

func launch(screen_pos: Vector2, msg: String, color: Color, is_crit: bool) -> void:
	position = screen_pos + Vector2(randf_range(-24, 24), -16)
	text = msg + ("!" if is_crit else "")
	modulate = color
	add_theme_font_size_override("font_size", 28 if is_crit else 19)
	velocity = Vector2(randf_range(-18, 18), -85 if is_crit else -58)

func _process(delta: float) -> void:
	position += velocity * delta
	lifetime -= delta
	modulate.a = clampf(lifetime * 1.4, 0.0, 1.0)
	if lifetime <= 0.0:
		queue_free()
