extends SceneTree

func _init() -> void:
	var path := "res://assets/village_kit/House_1.glb"
	var ps := load(path) as PackedScene
	var root := ps.instantiate()
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var m := mi.mesh
		print("NODE %s surfaces=%d aabb=%s" % [mi.name, m.get_surface_count(), str(m.get_aabb())])
		for i in m.get_surface_count():
			var arr := m.surface_get_arrays(i)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var mn := Vector3(1e9, 1e9, 1e9)
			var mx := Vector3(-1e9, -1e9, -1e9)
			var far := 0
			for v in verts:
				mn = mn.min(v)
				mx = mx.max(v)
				if v.length() > 50.0:
					far += 1
			print("  surf %d verts=%d min=%s max=%s far_from_origin=%d" % [i, verts.size(), str(mn.snapped(Vector3.ONE*0.01)), str(mx.snapped(Vector3.ONE*0.01)), far])
	root.free()
	quit()
