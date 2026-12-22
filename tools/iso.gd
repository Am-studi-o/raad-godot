extends SceneTree
## Renders one model on its own, with no game code around it, so a deformation can be blamed on the
## file (or the import) instead of on the player script. Run under xvfb:
##   xvfb-run -a godot --path . -s tools/iso.gd

var frames := 0
var out_path := "/downloads/iso_model.png"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--out="):
			out_path = a.substr(6)

	var world := Node3D.new()
	root.add_child(world)

	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.22, 0.24, 0.27)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.8, 0.82, 0.85)
	e.ambient_light_energy = 0.6
	env.environment = e
	world.add_child(env)

	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, -0.7, 0.0)
	sun.light_energy = 2.0
	world.add_child(sun)

	var cam := Camera3D.new()
	cam.position = Vector3(0.9, 1.15, 2.6)
	world.add_child(cam)
	cam.look_at(Vector3(0.0, 0.95, 0.0), Vector3.UP)
	cam.current = true

	var packed := load("res://assets/characters/knight_rigged_120k.glb") as PackedScene
	var model := packed.instantiate() as Node3D
	world.add_child(model)
	for n in model.find_children("*", "Skeleton3D", true, false):
		var fixed := RaadHeroModel.fix_absolute_rig(n as Skeleton3D)
		print("[ISO] absolute-rig fix applied=", fixed)


func _process(_delta: float) -> bool:
	frames += 1
	if frames == 40:
		var img := root.get_texture().get_image()
		var err := img.save_png(out_path)
		print("[ISO] saved ", out_path, " err=", err)
		return true
	return false
