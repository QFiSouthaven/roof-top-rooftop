class_name BulletHoleVfx
extends Node3D

## Bullet-hole decal + one-shot spark burst (merged into one scene to keep the
## impact path simple). The decal texture is generated at runtime (64x64 radial
## dark blob) so the scene carries no texture dependency. Self-frees after
## lifetime with a short modulate fade. Call orient() with the surface normal
## right after adding the node to the tree.

@export var lifetime: float = 8.0
@export var fade_time: float = 1.5

var _age: float = 0.0

@onready var decal: Decal = $Decal
@onready var sparks: GPUParticles3D = $Sparks

func orient(normal: Vector3) -> void:
	# Decals project along local -Y, so aim local +Y along the surface normal.
	# Build a right-handed basis with Y = normal (any orthonormal X/Z works).
	var n := normal.normalized()
	if n == Vector3.ZERO:
		return
	var ref := Vector3.UP if absf(n.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT
	var x := n.cross(ref).normalized()
	var z := x.cross(n).normalized()
	global_basis = Basis(x, n, z)

func _ready() -> void:
	if decal and decal.texture_albedo == null:
		decal.texture_albedo = _make_hole_texture()
	if sparks:
		sparks.emitting = true  # one_shot burst

func _process(delta: float) -> void:
	_age += delta
	if decal and _age > lifetime - fade_time:
		decal.modulate.a = clampf((lifetime - _age) / fade_time, 0.0, 1.0)
	if _age >= lifetime:
		queue_free()

## Radial dark blob with a faint charred ring; alpha falls off to transparent.
func _make_hole_texture() -> ImageTexture:
	var size := 64
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var center := Vector2(size, size) * 0.5
	for y in size:
		for x in size:
			var d := Vector2(x, y).distance_to(center) / (size * 0.5)
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = pow(a, 1.6) * 0.9
			var lum := 0.25 if (d > 0.55 and d < 0.8) else 0.05
			img.set_pixel(x, y, Color(lum, lum, lum, a))
	return ImageTexture.create_from_image(img)
