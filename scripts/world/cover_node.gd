class_name CoverNode
extends StaticBody3D

@export var cover_label: String = "Cover Wall"

func _ready() -> void:
	add_to_group("cover_nodes")
