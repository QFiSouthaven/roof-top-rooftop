class_name BulletTracer
extends Node3D

## Thin stretched emissive streak that flies from the muzzle toward the aim
## point and fades over its short lifetime. Cosmetic only. Call setup() right
## after adding the node to the tree (it needs the tree for look_at).

@export var speed: float = 120.0
@export var lifetime: float = 0.25

var direction: Vector3 = Vector3.FORWARD
var _age: float = 0.0
var _launched: bool = false
var _mat: StandardMaterial3D = null

@onready var mesh: MeshInstance3D = $MeshInstance3D

func setup(from: Vector3, to: Vector3) -> void:
	global_position = from
	var d := to - from
	direction = d.normalized() if d.length_squared() > 0.0001 else Vector3.FORWARD
	look_at(global_position + direction, Vector3.UP)
	_launched = true

func _ready() -> void:
	# Clone the shared scene material so per-instance alpha fades don't leak
	# into other tracers or the .tscn sub-resource.
	if mesh and mesh.material_override is StandardMaterial3D:
		_mat = (mesh.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
		mesh.material_override = _mat

func _process(delta: float) -> void:
	if not _launched:
		return
	global_position += direction * speed * delta
	_age += delta
	if _mat:
		_mat.albedo_color.a = clampf(1.0 - _age / lifetime, 0.0, 1.0)
	if _age >= lifetime:
		queue_free()
