extends SceneTree

## One-shot check: instantiate the player pawn, wait for _ready to fire, then
## confirm CharacterVisual registered the retargeted Loco library.

var _inst: Node
var _frames: int = 0


func _initialize() -> void:
	var ps: PackedScene = load("res://scenes/entities/player_character.tscn")
	_inst = ps.instantiate()
	root.add_child(_inst)
	process_frame.connect(_on_frame)


func _on_frame() -> void:
	_frames += 1
	if _frames < 3:
		return
	var anim: AnimationPlayer = null
	var stack: Array[Node] = [_inst]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is AnimationPlayer:
			anim = n as AnimationPlayer
			break
		for c in n.get_children():
			stack.append(c)
	if anim == null:
		print("FAIL: no AnimationPlayer on pawn")
		quit(1)
		return
	print("libraries: ", anim.get_animation_library_list())
	var ok := true
	for n: String in ["Loco/Walk_B", "Loco/Walk_L", "Loco/Walk_R", "Loco/Run_B", "Loco/Run_L", "Loco/Run_R"]:
		var has: bool = anim.has_animation(StringName(n))
		ok = ok and has
		print("  has %s: %s" % [n, has])
	print("RESULT: ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)
