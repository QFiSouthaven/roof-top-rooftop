extends SceneTree

## Retargets the Mixamo directional locomotion FBX clips onto the soldier rig
## and saves them as a standalone AnimationLibrary (.tres) that CharacterVisual
## loads at runtime — no .tscn edits, so the open editor never races us.
##
## Bone names are identical (mixamorig_*) between the FBX exports and the
## soldier GLB; the only rewrites are the skeleton path prefix (derived from
## the soldier's own tracks) and dropping tracks for bones the soldier lacks.
## Idempotent: re-run after adding/replacing clips in assets/animations/mixamo.

const DIR := "res://assets/animations/mixamo"
const SOLDIER := "res://assets/models/character_soldier.glb"
const OUT := "res://assets/animations/retargeted_loco.tres"

const MAP := {
	"walk_backward.fbx": "Walk_B",
	"walk_strafe_left.fbx": "Walk_L",
	"walk_strafe_right.fbx": "Walk_R",
	"run_backward.fbx": "Run_B",
	"run_strafe_left.fbx": "Run_L",
	"run_strafe_right.fbx": "Run_R",
}


func _initialize() -> void:
	_run()
	quit(0)


func _run() -> void:
	# 1. Soldier side: bone set + the track-path prefix its AnimationPlayer uses.
	var sinst: Node = (load(SOLDIER) as PackedScene).instantiate()
	var sskel := _find(sinst, "Skeleton3D") as Skeleton3D
	var sanim := _find(sinst, "AnimationPlayer") as AnimationPlayer
	if sskel == null or sanim == null:
		print("FAIL: soldier skeleton/anim missing")
		sinst.free()
		return
	var bones: Dictionary = {}
	for i in sskel.get_bone_count():
		bones[sskel.get_bone_name(i)] = true
	var prefix := ""
	for aname in sanim.get_animation_list():
		var a: Animation = sanim.get_animation(aname)
		for ti in a.get_track_count():
			var p: String = a.track_get_path(ti)
			if p.contains(":"):
				prefix = p.get_slice(":", 0)
				break
		if prefix != "":
			break
	if prefix == "":
		print("FAIL: could not derive skeleton path prefix from soldier tracks")
		sinst.free()
		return
	print("soldier prefix: '%s'  bones: %d" % [prefix, bones.size()])
	sinst.free()

	# 2. Retarget each source clip.
	var lib := AnimationLibrary.new()
	var total := 0
	for fname: String in MAP:
		var src_path := DIR + "/" + fname
		if not ResourceLoader.exists(src_path):
			print("SKIP (missing): ", fname)
			continue
		var sinst2: Node = (load(src_path) as PackedScene).instantiate()
		var src_player := _find(sinst2, "AnimationPlayer") as AnimationPlayer
		if src_player == null:
			print("SKIP (no AnimationPlayer): ", fname)
			sinst2.free()
			continue
		var src: Animation = src_player.get_animation(src_player.get_animation_list()[0])
		var dst := Animation.new()
		dst.length = src.length
		dst.loop_mode = Animation.LOOP_LINEAR
		dst.step = src.step
		var kept := 0
		var dropped := 0
		for ti in src.get_track_count():
			var path: String = src.track_get_path(ti)
			var bone: String = path.get_slice(":", 1)
			if not bones.has(bone):
				dropped += 1
				continue
			src.copy_track(ti, dst)
			var tidx: int = dst.get_track_count() - 1
			dst.track_set_path(tidx, prefix + ":" + bone)
			kept += 1
		lib.add_animation(MAP[fname], dst)
		print("%s -> %s: len=%.3f kept=%d dropped=%d" % [fname, MAP[fname], dst.length, kept, dropped])
		total += 1
		sinst2.free()
	if total == 0:
		print("FAIL: nothing retargeted")
		return
	var err := ResourceSaver.save(lib, OUT)
	print("saved %s (%d anims) err=%d" % [OUT, total, err])

	# 3. Loop-length report: design speed sanity (stride/loop).
	print("design-speed notes: run set loops ~0.63-0.73s, walk set ~1.4-1.47s")


func _find(n: Node, cls: String) -> Node:
	if n.get_class() == cls:
		return n
	for c in n.get_children():
		var r := _find(c, cls)
		if r != null:
			return r
	return null
