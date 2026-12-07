extends SceneTree

## Editor-time tool: dresses arena_world.tscn with the rooftop kit from
## res://assets/models/. Idempotent — replaces the RooftopDressing node on
## every run. Run AFTER `--import` so the .glb files are imported:
##   godot_console.exe --headless --path . --script res://tools/place_rooftop_kit.gd

const SCENE_PATH := "res://scenes/world/arena_world.tscn"

## piece -> [x, z, rot_deg] list. Placed on the floor (y=0), clear of the
## cover lanes (|x|<=13, |z|<=8) and the spawn corridor at z=+-16.
const PLACEMENTS := {
	"ac_unit": [[22, -8, 90], [-18, -14, 20], [18, 18, 0], [-22, 16, 0], [12, 22, 90], [-12, -22, 0]],
	"water_tank": [[19, 12, 0], [-21, 6, 0], [16, -21, 0]],
	"vent_box": [[-7, 11, 0], [7, -11, 0], [10, 5, 0], [-10, -5, 0]],
	"antenna_mast": [[23, 23, 0], [-23, -23, 0], [-23, 22, 0]],
	"stair_box": [[-20, -20, 45], [21, -18, 180]],
	"ladder": [[-24.6, 5, 90], [24.6, -5, -90]],
	"fence_panel": [[-6, -24.6, 0], [0, -24.6, 0], [6, -24.6, 0], [24.6, 8, 90], [24.6, -8, 90]],
	"crate_stack": [[5, 12, 15], [-5, -12, 45], [14, 3, 0], [-14, -3, 30]],
}


func _initialize() -> void:
	var ps: PackedScene = load(SCENE_PATH)
	if ps == null:
		print("FAIL: cannot load " + SCENE_PATH)
		quit(1)
		return
	var scene := ps.instantiate()
	var old := scene.get_node_or_null("RooftopDressing")
	if old != null:
		old.free()
	var root := Node3D.new()
	root.name = "RooftopDressing"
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
	var dressing = check_scene.get_node_or_null("RooftopDressing")
	print("DEBUG: reread dressing=%s children=%s" % [
		str(dressing != null), str(dressing.get_child_count()) if dressing != null else "-"])
	check_scene.free()
	scene.free()
	quit(0 if err == OK else 1)


func _own_recursive(node: Node, owner_node: Node) -> void:
	for c: Node in node.get_children():
		c.owner = owner_node
		_own_recursive(c, owner_node)
