class_name Projectile
extends Area3D

var shooter: Node3D
var direction: Vector3 = Vector3.FORWARD
var speed: float = 60.0
var damage: float = 15.0
var is_crit: bool = false
var ability_ref: AbilityData = null
var lifetime: float = 2.5

@onready var mesh_instance: MeshInstance3D = $MeshInstance3D

func setup(p_shooter: Node3D, p_dir: Vector3, p_dmg: float, p_speed: float, p_crit: bool, color: Color, ab: AbilityData) -> void:
	shooter = p_shooter
	direction = p_dir.normalized()
	damage = p_dmg
	speed = p_speed
	is_crit = p_crit
	ability_ref = ab
	look_at(global_position + direction, Vector3.UP)

	if mesh_instance:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = 3.0
		mesh_instance.material_override = mat

func _physics_process(delta: float) -> void:
	global_position += direction * speed * delta
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()

func _on_body_entered(body: Node3D) -> void:
	if body == shooter:
		return
	if body.has_node("HealthComponent"):
		var hc := body.get_node("HealthComponent") as HealthComponent
		var color := ability_ref.accent_color if ability_ref else Color(1.0, 0.9, 0.4)
		hc.take_damage(damage, is_crit, color)
		if ability_ref and ability_ref.dot_damage > 0.0:
			hc.apply_dot(ability_ref.dot_damage, ability_ref.dot_duration)
	queue_free()
