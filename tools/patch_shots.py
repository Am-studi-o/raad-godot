p = 'scripts/game.gd'
s = open(p).read()

s = s.replace('''func _aerial() -> void:''', '''## A close look at the head, to check the hood and the face shadow.
func _head_shot() -> void:
	player.rotation.y = 0.0
	var cam := Camera3D.new()
	cam.name = "HeadCamera"
	cam.fov = 40.0
	add_child(cam)
	cam.global_position = player.global_position + Vector3(0.55, 1.78, -1.05)
	cam.look_at(player.global_position + Vector3(0.0, 1.62, 0.0), Vector3.UP)
	cam.current = true


func _aerial() -> void:''')

s = s.replace('''	if _arg("--walk") != "":''', '''	if _arg("--head") != "":
		_head_shot()
	if _arg("--enemy") != "":
		enemy.global_position = player.global_position + Vector3(3.0, 0.1, -1.2)
	if _arg("--walk") != "":''')

s = s.replace('''	if _arg("--aerial") == "":
		player.rotation.y = -PI * 0.5''', '''	if _arg("--aerial") == "" and _arg("--head") == "":
		player.rotation.y = -PI * 0.5''')
open(p, 'w').write(s)
print("patched game.gd")
