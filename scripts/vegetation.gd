## Water + vegetation pass.
## The moat ring is a real annulus with a low-roughness surface so the sky and the fire light it;
## the greenery is MultiMesh, thousands of instances in a handful of draw calls, because the target
## device is a Mali-G57 and every blade cannot be a node.
extends Node3D
class_name RaadVegetation

const MOAT_INNER := 30.0
const MOAT_OUTER := 46.0
const MOAT_Y := -1.15
# the village sits away from the castle: greenery follows the streets, the moat follows the keep
const VILLAGE := Vector2(30.0, 17.0)

var grass_count := 0
var shrub_count := 0
var tree_count := 0
var rock_count := 0
var water := false
var _water_mat: StandardMaterial3D
var _t := 0.0


func build() -> Dictionary:
	_build_moat()
	_scatter_grass()
	_scatter_brush()
	return {"water": water, "grass": grass_count, "shrubs": shrub_count, "trees": tree_count, "rocks": rock_count}


# ------------------------------------------------------------------ water

func _water_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.045, 0.085, 0.10)
	m.roughness = 0.06
	m.metallic = 0.0
	m.metallic_specular = 0.85
	m.emission_enabled = true
	m.emission = Color(0.03, 0.07, 0.09)
	m.emission_energy_multiplier = 0.35
	# a slow normal ripple, generated in code so the water needs no texture file
	var nt := NoiseTexture2D.new()
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.02
	n.fractal_octaves = 3
	nt.noise = n
	nt.width = 256
	nt.height = 256
	nt.seamless = true
	m.normal_enabled = true
	m.normal_texture = nt
	m.normal_scale = 0.55
	m.uv1_scale = Vector3(14, 14, 1)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _build_moat() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 96
	for i in segs:
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		var p := [
			Vector3(cos(a0) * MOAT_INNER, 0, sin(a0) * MOAT_INNER),
			Vector3(cos(a0) * MOAT_OUTER, 0, sin(a0) * MOAT_OUTER),
			Vector3(cos(a1) * MOAT_OUTER, 0, sin(a1) * MOAT_OUTER),
			Vector3(cos(a1) * MOAT_INNER, 0, sin(a1) * MOAT_INNER),
		]
		var uvs := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
		for tri in [[0, 1, 2], [0, 2, 3]]:
			for k in tri:
				st.set_uv(uvs[k])
				st.add_vertex(p[k])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "MoatWater"
	mi.mesh = st.commit()
	mi.material_override = _water_material()
	mi.position = Vector3(100, MOAT_Y, 100)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	water = true


# ------------------------------------------------------------------ greenery

func _green(shade: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.10 * shade, 0.20 * shade, 0.075 * shade)
	m.roughness = 0.92
	m.metallic = 0.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _mesh(path: String) -> Mesh:
	if not ResourceLoader.exists(path):
		return null
	var r := load(path)
	return r as Mesh


func _multimesh(mesh: Mesh, mat: Material, spots: Array, s_min: float, s_max: float, sway: bool) -> void:
	if mesh == null or spots.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = spots.size()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261222
	for i in spots.size():
		var p: Vector3 = spots[i]
		var s := rng.randf_range(s_min, s_max)
		var b := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s, s, s))
		mm.set_instance_transform(i, Transform3D(b, p))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


## Every blade in a wide band around the streets, kept off the cobbles.
func _grass_spots(count: int, radius: float) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7717
	var out: Array = []
	var tries := 0
	while out.size() < count and tries < count * 6:
		tries += 1
		var ang := rng.randf_range(0.0, TAU)
		var r := sqrt(rng.randf()) * radius
		var p := Vector3(VILLAGE.x + cos(ang) * r, 0.02, VILLAGE.y + sin(ang) * r)
		# keep the plaza clear, and never inside a building block
		if r < 12.0:
			continue
		# keep the grass out of the streets: the rows are at z = 0, 13, 26, 39 and the main run
		# is the one at z = 0
		var on_street := false
		for row in [0.0, 13.0, 26.0, 39.0]:
			if absf(p.z - row) < 3.4:
				on_street = true
				break
		if on_street:
			continue
		if p.distance_to(Vector3(100, 0.02, 100)) < MOAT_OUTER + 4.0:
			continue
		out.append(p)
	return out


func _scatter_grass() -> void:
	var a := _mesh("res://assets/nature/grass_wild_a.obj")
	var b := _mesh("res://assets/nature/grass_wild_b.obj")
	var mat := _green(1.0)
	mat.vertex_color_use_as_albedo = false
	var sa := _grass_spots(2600, 74.0)
	var sb := _grass_spots(2600, 74.0)
	_multimesh(a, mat, sa, 0.05, 0.11, false)
	_multimesh(b, mat, sb, 0.045, 0.10, false)
	grass_count = sa.size() + sb.size()


func _scatter_brush() -> void:
	var shrub := _mesh("res://assets/nature/shrub_dry_a.obj")
	var shrub2 := _mesh("res://assets/nature/shrub_dry_b.obj")
	var tree := _mesh("res://assets/nature/tree_dead_a.obj")
	var rock := _mesh("res://assets/nature/rock_medium.obj")
	var rubble := _mesh("res://assets/nature/rubble_pile.obj")
	var smat := _green(1.15)
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.20, 0.20, 0.21)
	rmat.roughness = 0.95
	var tmat := StandardMaterial3D.new()
	tmat.albedo_color = Color(0.13, 0.11, 0.09)
	tmat.roughness = 0.95
	var ss := _grass_spots(320, 76.0)
	var ss2 := _grass_spots(240, 76.0)
	var rs := _grass_spots(220, 80.0)
	var ts := _grass_spots(110, 76.0)
	var rbs := _grass_spots(90, 60.0)
	_multimesh(shrub, smat, ss, 0.06, 0.14, false)
	_multimesh(shrub2, smat, ss2, 0.06, 0.14, false)
	_multimesh(rock, rmat, rs, 0.05, 0.16, false)
	_multimesh(rubble, rmat, rbs, 0.06, 0.14, false)
	_multimesh(tree, tmat, ts, 0.07, 0.16, false)
	shrub_count = ss.size() + ss2.size()
	rock_count = rs.size() + rbs.size()
	tree_count = ts.size()
