p = 'scripts/hero_model.gd'
s = open(p).read()

s = s.replace('const MODEL := "res://assets/characters/raad_rigged_v1.glb"',
              'const MODEL := "res://assets/characters/knight_rigged_120k.glb"')
s = s.replace('func build(model_path := MODEL, tint := Color(0, 0, 0, 0), height := TARGET_HEIGHT, hood := true) -> bool:',
              'func build(model_path := MODEL, tint := Color(0, 0, 0, 0), height := TARGET_HEIGHT, hood := false) -> bool:')

# material tuning: the TRELLIS export ships metallic 1 / roughness 1, which flattens every detail
s = s.replace('''	var b := _measure()
	if b.size.y > 0.01:''', '''	_tune_materials()

	var b := _measure()
	if b.size.y > 0.01:''')

s = s.replace('''func _all_nodes(n: Node) -> Array:''', '''## The exported material is fully metallic and fully rough, which kills the texture. Cloth and skin
## want metallic 0 and roughness around 0.7; only the metal parts stay metallic. The base colour
## texture is kept as it came in the file.
func _tune_materials() -> void:
	for n in _all_nodes(root):
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var src := mi.get_active_material(i)
			if src == null:
				continue
			var m := src.duplicate() as StandardMaterial3D
			if m == null:
				continue
			m.metallic = 0.0
			m.metallic_specular = 0.35
			m.roughness = 0.72
			if m.albedo_texture != null:
				m.albedo_texture = m.albedo_texture
			mi.set_surface_override_material(i, m)


func _all_nodes(n: Node) -> Array:''')
open(p, 'w').write(s)
print("hero_model.gd -> knight")
