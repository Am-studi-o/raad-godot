extends SceneTree

const NAMES := ["idle", "walk", "run", "sprint", "attack", "dodge", "hit", "death"]


func _initialize() -> void:
	var hero := load("res://assets/characters/knight_final.glb") as PackedScene
	var node := hero.instantiate()
	root.add_child(node)
	var skeleton: Skeleton3D = null
	for n in node.find_children("*", "Skeleton3D", true, false):
		skeleton = n
		break
	if skeleton == null:
		print("[CLIPS] no skeleton in the hero")
		quit(1)
		return
	var bone_names := {}
	for b in skeleton.get_bone_count():
		bone_names[skeleton.get_bone_name(b)] = true
	print("[CLIPS] hero bones=", skeleton.get_bone_count(), " path=", str(root.get_path_to(skeleton)))

	var lib := AnimationLibrary.new()
	for key in NAMES:
		var path := "res://assets/anim/%s.glb" % key
		if not ResourceLoader.exists(path):
			print("[CLIPS] missing ", path)
			continue
		var packed := load(path) as PackedScene
		var inst := packed.instantiate()
		root.add_child(inst)
		var ap: AnimationPlayer = null
		for n in inst.find_children("*", "AnimationPlayer", true, false):
			ap = n
			break
		if ap == null:
			print("[CLIPS] no AnimationPlayer in ", key)
			inst.queue_free()
			continue
		var names := ap.get_animation_list()
		var src: Animation = ap.get_animation(names[0])
		var out := Animation.new()
		out.length = src.length
		out.loop_mode = Animation.LOOP_LINEAR if key in ["idle", "walk", "run", "sprint"] else Animation.LOOP_NONE
		var kept := 0
		for t in src.get_track_count():
			var tp := str(src.track_get_path(t))
			var bone := tp.get_slice("/", tp.get_slice_count("/") - 1)
			if tp.contains(":"):
				bone = tp.get_slice(":", tp.get_slice_count(":") - 1)
			if not bone_names.has(bone):
				continue
			var new_path := str(skeleton.get_path()) + ":" + bone
			var idx := out.add_track(src.track_get_type(t))
			out.track_set_path(idx, NodePath(new_path))
			out.track_set_interpolation_type(idx, src.track_get_interpolation_type(t))
			for k in src.track_get_key_count(t):
				out.track_insert_key(idx, src.track_get_key_time(t, k), src.track_get_key_value(t, k))
			kept += 1
		lib.add_animation(key, out)
		print("[CLIPS] %s length=%.2f tracks=%d/%d" % [key, out.length, kept, src.get_track_count()])
		inst.queue_free()
	var err := ResourceSaver.save(lib, "res://assets/anim/clips.res")
	print("[CLIPS] saved err=", err, " clips=", lib.get_animation_list().size())
	quit(0)
