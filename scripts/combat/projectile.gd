class_name Projectile
extends Area3D

# Impact VFX (cosmetic only). Preloaded here so no scene wiring is needed.
const BULLET_HOLE_SCENE := preload("res://scenes/vfx/bullet_hole.tscn")

var shooter: Node3D
var direction: Vector3 = Vector3.FORWARD
var speed: float = 60.0
var damage: float = 15.0
var is_crit: bool = false
var ability_ref: AbilityData = null
var lifetime: float = 2.5
var _last_pos: Vector3 = Vector3.ZERO  # position before the last physics step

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
	_last_pos = global_position

func _physics_process(delta: float) -> void:
	_last_pos = global_position
	global_position += direction * speed * delta
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()

func _on_body_entered(body: Node3D) -> void:
	if body == shooter:
		return
	var killed := false
	if body.has_node("HealthComponent"):
		var hc := body.get_node("HealthComponent") as HealthComponent
		var color := ability_ref.accent_color if ability_ref else Color(1.0, 0.9, 0.4)
		hc.take_damage(damage, is_crit, color)
		if ability_ref and ability_ref.dot_damage > 0.0:
			hc.apply_dot(ability_ref.dot_damage, ability_ref.dot_duration)
		killed = hc.current_hp <= 0.0
	# HUD hit-marker feed (shooter identity is only known here).
	GameEvents.projectile_impacted.emit(shooter, body, is_crit, killed)
	_spawn_impact_vfx(body)
	queue_free()

## Cosmetic impact VFX: bullet-hole decal + sparks. body_entered gives no
## contact point, so raycast from the previous position (known to be outside
## the collider) to ours (possibly deep inside it after a fast step) to recover
## the surface point and normal. Null-guarded throughout — VFX never breaks
## gameplay.
func _spawn_impact_vfx(body: Node3D) -> void:
	var scene := get_tree().current_scene
	if not scene:
		return
	var pos := global_position
	var n := -direction
	var world := get_world_3d()
	if world and _last_pos != global_position:
		var q := PhysicsRayQueryParameters3D.create(_last_pos, global_position)
		if shooter:
			q.exclude = [shooter]
		var hit := world.direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			pos = hit.position
			if hit.normal.length_squared() > 0.0:
				n = hit.normal
	var vfx := BULLET_HOLE_SCENE.instantiate() as Node3D
	if not vfx:
		return
	scene.add_child(vfx)
	vfx.global_position = pos + n * 0.04  # sit just proud of the surface
	if vfx.has_method("orient"):
		vfx.orient(n)
	# No floating decals on characters — sparks only.
	if body.has_node("HealthComponent"):
		var d := vfx.get_node_or_null("Decal") as Decal
		if d:
			d.visible = false
