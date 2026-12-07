extends SceneTree

## Read-only inspection for the retarget step: dumps each Mixamo FBX in
## assets/animations/mixamo (animation names, loop mode/length, track-path
## shape, bone names) and the soldier GLB's bone names, so the retarget tool
## can map source tracks onto the soldier skeleton.

const DIR := "res://assets/animations/mixamo"
const SOLDIER := "res://assets/models/character_soldier.glb"


func _initialize() -> void:
	_run()
	quit(0)


func _run() -> void:
	var dir := DirAccess.open(DIR)
	if dir == null:
		print("FAIL: cannot open ", DIR)
		return
	var files: Array[String] = []
	for f in dir.get_files():
		if f.get_extension().to_lower() in ["fbx", "fbz"]:
			files.append(f)
	files.sort()
	for f in files:
		print("=== ", f)
		var ps: PackedScene = load(DIR + "/" + f)
		if ps == null:
			print("  FAIL load")
			continue
		var inst := ps.instantiate()
		var anim := _find(inst, "AnimationPlayer") as AnimationPlayer
		var skel := _find(inst, "Skeleton3D") as Skeleton3D
		if anim != null:
			for aname in anim.get_animation_list():
				var a: Animation = anim.get_animation(aname)
				print("  anim '%s' len=%.3f loop=%s tracks=%d" % [aname, a.length, a.loop_mode, a.get_track_count()])
				for ti in mini(a.get_track_count(), 3):
					print("    track: ", a.track_get_path(ti))
		if skel != null:
			var names: Array[String] = []
			for i in mini(skel.get_bone_count(), 12):
				names.append(skel.get_bone_name(i))
			print("  bones(%d): %s ..." % [skel.get_bone_count(), ", ".join(names)])
		inst.free()
	print("=== SOLDIER ", SOLDIER)
	var sps: PackedScene = load(SOLDIER)
	var sinst := sps.instantiate()
	var sskel := _find(sinst, "Skeleton3D") as Skeleton3D
	var sanim := _find(sinst, "AnimationPlayer") as AnimationPlayer
	if sskel != null:
		var sn: Array[String] = []
		for i in sskel.get_bone_count():
			sn.append(sskel.get_bone_name(i))
		print("  bones(%d): %s" % [sn.size(), ", ".join(sn)])
	if sanim != null:
		print("  soldier anims: ", anim_names(sanim))
		for prop in sanim.get_property_list():
			if String(prop.name).begins_with("libraries/"):
				print("  soldier lib: ", prop.name)
	sinst.free()


func anim_names(ap: AnimationPlayer) -> Array:
	return ap.get_animation_list()


func _find(n: Node, cls: String) -> Node:
	if n.get_class() == cls:
		return n
	for c in n.get_children():
		var r := _find(c, cls)
		if r != null:
			return r
	return null
