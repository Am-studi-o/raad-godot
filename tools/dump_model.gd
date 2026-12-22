extends SceneTree

func _initialize() -> void:
	var packed := load("res://assets/characters/knight_rigged_120k.glb") as PackedScene
	var inst := packed.instantiate()
	_dump(inst, 0)
	quit()

func _dump(n: Node, depth: int) -> void:
	print("  ".repeat(depth), n.name, " [", n.get_class(), "]")
	if n is Skeleton3D:
		var sk := n as Skeleton3D
		print("  ".repeat(depth + 1), "bones=", sk.get_bone_count())
		for i in sk.get_bone_count():
			print("  ".repeat(depth + 2), i, " ", sk.get_bone_name(i), " parent=", sk.get_bone_parent(i))
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		print("  ".repeat(depth + 1), "aabb=", mi.get_aabb(), " skin=", mi.skin != null)
	for c in n.get_children():
		_dump(c, depth + 1)
