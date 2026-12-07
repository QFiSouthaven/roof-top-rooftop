extends SceneTree

## Headless tool: swaps the blocky placeholder visuals on both pawns for the
## CC0 rigged soldier (Idle/Walk/Run) + a CharacterVisual driver node.
## Idempotent. Placeholder meshes are hidden, not deleted — Weapon/Muzzle stay
## in the tree (hidden) so the VFX muzzle anchor keeps its global transform.

const TARGETS := {
	"res://scenes/entities/player_character.tscn": "VisualRoot",
	"res://scenes/entities/enemy_duelist.tscn": "VisualRoot",
}
const HIDE: Array[String] = ["Torso", "LeftPauldron", "RightPauldron", "Head", "Weapon"]
const VISUAL_SCRIPT := preload("res://scripts/entities/character_visual.gd")


func _initialize() -> void:
	var soldier: PackedScene = load("res://assets/models/character_soldier.glb")
	if soldier == null:
		print("FAIL: soldier glb missing")
		quit(1)
		return
	for path: String in TARGETS:
		var ps: PackedScene = load(path)
		var scene := ps.instantiate()
		var vr := scene.get_node(TARGETS[path])
		var old := vr.get_node_or_null("CharacterModel")
		if old != null:
			old.free()
		for h: String in HIDE:
			var m := vr.get_node_or_null(h)
			if m != null:
				m.visible = false
		var model := soldier.instantiate()
		model.name = "CharacterModel"
		# No extra rotation: the glTF importer already flips imported models
		# 180 deg into Godot's -Z-forward convention. Adding PI here made the
		# soldier face the camera (looked like a backwards camera).
		model.rotation.y = 0.0
		vr.add_child(model)
		model.owner = scene
		_own_recursive(model, scene)
		var drv: Node = VISUAL_SCRIPT.new()
		drv.name = "CharacterVisual"
		vr.add_child(drv)
		drv.owner = scene
		var packed := PackedScene.new()
		var pack_err := packed.pack(scene)
		if pack_err != OK:
			print("FAIL pack %s err=%d" % [path, pack_err])
			scene.free()
			quit(1)
			return
		var err := ResourceSaver.save(packed, path)
		print("dressed %s err=%d" % [path, err])
		scene.free()
	quit(0)


func _own_recursive(node: Node, owner_node: Node) -> void:
	for c: Node in node.get_children():
		c.owner = owner_node
		_own_recursive(c, owner_node)
