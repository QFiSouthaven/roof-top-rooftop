class_name AbilityData
extends Resource

@export var id: String = ""
@export var display_name: String = "Ability"
@export var key_hint: String = "1"
@export_multiline var description: String = ""
@export var mana_cost: float = 10.0
@export var cooldown: float = 0.0
@export var cast_time: float = 0.0
@export var triggers_gcd: bool = true
@export var damage: float = 20.0
@export var dot_damage: float = 0.0
@export var dot_duration: float = 0.0
@export var shield_amount: float = 0.0
@export var slow_duration: float = 0.0
@export var execute_threshold: float = 0.0
@export var projectile_speed: float = 55.0
@export var accent_color: Color = Color(0.3, 0.75, 1.0, 1.0)
