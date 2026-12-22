extends SceneTree
func _initialize() -> void:
	var hero := load("res://assets/characters/knight_final.glb") as PackedScene
	var node := hero.instantiate()
	root.add_child(node)
	var sk: Skeleton3D = null
	for n in node.find_children("*", "Skeleton3D", true, false):
		sk = n
		break
	var names := []
	for b in sk.get_bone_count():
		names.append(sk.get_bone_name(b))
	print("[PEEK] hero bones: ", names)
	var packed := load("res://assets/anim/idle.glb") as PackedScene
	var inst := packed.instantiate()
	root.add_child(inst)
	var ap: AnimationPlayer = null
	for n in inst.find_children("*", "AnimationPlayer", true, false):
		ap = n
		break
	var anim: Animation = ap.get_animation(ap.get_animation_list()[0])
	var paths := []
	for t in range(mini(6, anim.get_track_count())):
		paths.append(str(anim.track_get_path(t)))
	print("[PEEK] clip tracks: ", paths)
	quit(0)
