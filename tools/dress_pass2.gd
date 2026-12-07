extends SceneTree

## Editor-time tool: dress pass 2 for arena_world.tscn. Adds a DressPass2 node
## with one instance of each of the six pass-2 kit pieces from
## res://assets/models/, and applies the Poly Haven PBR materials to the arena
## floor (HilltopPad) and walls (if present). Idempotent — replaces the
## DressPass2 node on every run. Run AFTER `--import` so the .glb/.tres files
## are imported:
##   godot_console.exe --headless --path . --script res://tools/dress_pass2.gd

const SCENE_PATH := "res://scenes/world/arena_world.tscn"
const FLOOR_MAT_PATH := "res://assets/materials/mat_rooftop_floor.tres"
const WALL_MAT_PATH := "res://assets/materials/mat_rooftop_wall.tres"

## piece -> [x, z, rot_deg]. One instance each, on the perimeter ring: clear of
## the cover lanes (|x|<=13, |z|<=8), the spawn corridor at z=+-16 near x=0,
## the walls at +-25.5, and the pass-1 RooftopDressing props.
const PLACEMENTS := {
	"skylight": [[15, 15, 20]],
	"pipe_run": [[-10, 17, 0]],
	"satellite_dish": [[-24, -16, 200]],
	"hvac_duct": [[-15, -16, 0]],
	"exhaust_fan": [[20, -14, 0]],
	"billboard_box": [[-23, 0, 0]],
}


func _initialize() -> void:
	var ps: PackedScene = load(SCENE_PATH)
	if ps == null:
		print("FAIL: cannot load " + SCENE_PATH)
		quit(1)
		return
	var scene := ps.instantiate()
	var old := scene.get_node_or_null("DressPass2")
	if old != null:
		old.free()
	var root := Node3D.new()
	root.name = "DressPass2"
	scene.add_child(root)
	root.owner = scene  # must be after add_child — owner must be an ancestor in-tree

	var count := 0
	for piece: String in PLACEMENTS:
		var glb: PackedScene = load("res://assets/models/%s.glb" % piece)
		if glb == null:
			print("FAIL: missing res://assets/models/%s.glb" % piece)
			quit(1)
			return
		var i := 0
		for p: Array in PLACEMENTS[piece]:
			i += 1
			var inst := glb.instantiate()
			inst.name = "%s_%d" % [piece, i]
			inst.position = Vector3(p[0], 0.0, p[1])
			inst.rotation.y = deg_to_rad(p[2])
			root.add_child(inst)
			inst.owner = scene
			_own_recursive(inst, scene)
			count += 1
			print("placed %s at (%s, %s) rot %s" % [inst.name, p[0], p[1], p[2]])

	# Floor: prefer the MeshInstance3D under Geometry/Floor (current arena),
	# then a plain Floor, then the legacy HilltopPad CSG pad.
	var floor_mat: Material = load(FLOOR_MAT_PATH)
	if floor_mat == null:
		print("FAIL: cannot load " + FLOOR_MAT_PATH)
		quit(1)
		return
	var floor_node: GeometryInstance3D = null
	for path: String in ["Geometry/Floor/MeshInstance3D", "Floor/MeshInstance3D", "Floor", "HilltopPad"]:
		var n := scene.get_node_or_null(path)
		if n is GeometryInstance3D:
			floor_node = n
			break
	if floor_node != null:
		floor_node.material_override = floor_mat
		print("floor material set on " + str(floor_node.get_parent().name) + "/" + str(floor_node.name))
	else:
		print("WARN: no floor node found (Geometry/Floor, Floor, HilltopPad)")

	# Walls: every MeshInstance3D under a Wall* container (direct child of the
	# root or of Geometry). Skips with a warning if none exist.
	var wall_mat: Material = load(WALL_MAT_PATH)
	if wall_mat == null:
		print("FAIL: cannot load " + WALL_MAT_PATH)
		quit(1)
		return
	var walls: Array = []
	var containers: Array = [scene]
	var geo := scene.get_node_or_null("Geometry")
	if geo != null:
		containers.append(geo)
	for cont: Node in containers:
		for c: Node in cont.get_children():
			if str(c.name).to_lower().begins_with("wall"):
				_collect_meshes(c, walls)
	if walls.is_empty():
		print("WARN: no wall nodes found — wall material not applied")
	for w: Node in walls:
		(w as GeometryInstance3D).material_override = wall_mat
		print("wall material set on " + str(w.name) + " (under " + str(w.get_parent().name) + ")")

	var packed := PackedScene.new()
	var pack_err := packed.pack(scene)
	if pack_err != OK:
		print("FAIL: pack err=%d" % pack_err)
		scene.free()
		quit(1)
		return
	var err := ResourceSaver.save(packed, SCENE_PATH)
	print("placed %d props, save err=%d" % [count, err])
	var check: PackedScene = ResourceLoader.load(SCENE_PATH, "", ResourceLoader.CACHE_MODE_IGNORE)
	var check_scene = check.instantiate()
	var dressing = check_scene.get_node_or_null("DressPass2")
	print("DEBUG: reread DressPass2=%s children=%s" % [
		str(dressing != null), str(dressing.get_child_count()) if dressing != null else "-"])
	var fl: GeometryInstance3D = null
	for path: String in ["Geometry/Floor/MeshInstance3D", "Floor/MeshInstance3D", "Floor", "HilltopPad"]:
		var n = check_scene.get_node_or_null(path)
		if n is GeometryInstance3D:
			fl = n
			break
	if fl != null:
		var m: Material = fl.material_override
		print("DEBUG: reread floor material=%s" % (m.resource_path if m != null else "<none>"))
	check_scene.free()
	scene.free()
	quit(0 if err == OK else 1)


func _collect_meshes(node: Node, out: Array) -> void:
	if node is GeometryInstance3D:
		out.append(node)
	for c: Node in node.get_children():
		_collect_meshes(c, out)


func _own_recursive(node: Node, owner_node: Node) -> void:
	for c: Node in node.get_children():
		c.owner = owner_node
		_own_recursive(c, owner_node)
