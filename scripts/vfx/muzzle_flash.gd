class_name GunMuzzleFlash
extends Node3D

## One-shot muzzle flash: a short additive particle puff plus a warm OmniLight
## whose energy fades to 0 over flash_fade_time. Spawned by CombatComponent on
## every fire; self-frees after lifetime. Cosmetic only — never assume a
## renderer (safe in headless runs).

@export var flash_fade_time: float = 0.08
@export var lifetime: float = 0.3

@onready var flash_particles: GPUParticles3D = $Flash
@onready var flash_light: OmniLight3D = $OmniLight3D

func _ready() -> void:
	if flash_particles:
		flash_particles.emitting = true  # one_shot burst
	if flash_light:
		var t := create_tween()
		t.tween_property(flash_light, "light_energy", 0.0, flash_fade_time)
	# Free after the light is long gone; the particles stop by ~0.1 s.
	get_tree().create_timer(lifetime).timeout.connect(queue_free)
