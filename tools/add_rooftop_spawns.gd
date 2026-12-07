extends SceneTree

## Headless tool: adds two rooftop "building top" platforms (west + east) and
## moves the round spawns onto their tops — player 1 spawns on one building,
## player 2 on the other, per the rooftop premise. Idempotent.

const SCENE_PATH := "res://scenes/world/arena_world.tscn"
const MAT_PATH := "res://assets/materials/mat_cover_block.tres"
const ROOF_Y := 7.0


func _initialize() -> void:
	var ps: PackedScene = load(SCENE_PATH)
	var scene := ps.instantiate()
	var old := scene.get_node_or_null("RooftopBuildings")
	if old != null:
		old.free()
	var root := Node3D.new()
	root.name = "RooftopBuildings"
	scene.add_child(root)
	root.owner = scene
	var mat: Material = load(MAT_PATH)
	for side: int in [-1, 1]:
		var b := StaticBody3D.new()
		b.name = "BuildingWest" if side < 0 else "BuildingEast"
		b.collision_layer = 1
		b.collision_mask = 1
		b.position = Vector3(18.0 * side, ROOF_Y / 2.0, 0)
		root.add_child(b)
		b.owner = scene
		var mesh := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(8, ROOF_Y, 8)
		mesh.mesh = box
		mesh.material_override = mat
		b.add_child(mesh)
		mesh.owner = scene
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(8, ROOF_Y, 8)
		cs.shape = shape
		b.add_child(cs)
		cs.owner = scene
	# Round spawns onto the roofs, facing each other across the arena.
	var psn := scene.get_node("Spawns/PlayerSpawn")
	psn.position = Vector3(-18.0, ROOF_Y + 0.2, 0)
	psn.rotation.y = -PI / 2.0  # face east (+X)
	var esn := scene.get_node("Spawns/EnemySpawn")
	esn.position = Vector3(18.0, ROOF_Y + 0.2, 0)
	esn.rotation.y = PI / 2.0  # face west (-X)
	var packed := PackedScene.new()
	if packed.pack(scene) != OK:
		print("FAIL pack")
		scene.free()
		quit(1)
		return
	var err := ResourceSaver.save(packed, SCENE_PATH)
	print("rooftop spawns placed, save err=%d" % err)
	scene.free()
	quit(0 if err == OK else 1)
