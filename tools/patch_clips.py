p = 'scripts/hero_model.gd'
s = open(p).read()

s = s.replace('''var _hood: Node3D''', '''var _hood: Node3D
var _player: AnimationPlayer
var _clips := {}''')

s = s.replace('''	if hood:
		_build_hood()
	return true''', '''	# The Unity character GLBs ship their clips inside the file (Idle, Walk, Run, Attack, Hit, Death...).
	# When they are there, play them by name; only fall back to the procedural cycle when they are not.
	_collect_clips()

	if hood and _clips.is_empty():
		_build_hood()
	return true


func _collect_clips() -> void:
	for n in _all_nodes(root):
		var ap := n as AnimationPlayer
		if ap != null:
			_player = ap
			break
	if _player == null:
		return
	for name in _player.get_animation_list():
		var key := String(name)
		if key.begins_with("RESET"):
			continue
		_clips[key] = true


func has_clips() -> bool:
	return not _clips.is_empty()


func clip_names() -> Array:
	return _clips.keys()


## Plays a clip if the model has one under that name; returns false when the model has no clips,
## which is the signal to fall back to the procedural cycle.
func play(clip: String, blend := 0.18) -> bool:
	if _player == null or not _clips.has(clip):
		return false
	_player.play(clip, blend)
	return true''')

# route animate() through clips when the model carries them
s = s.replace('''func animate(delta: float, speed: float, state: String, state_time: float) -> void:
	_t += delta''', '''func animate(delta: float, speed: float, state: String, state_time: float) -> void:
	_t += delta
	if has_clips():
		_animate_with_clips(speed, state)
		return''')

s = s.replace('''func _rot(key: String, delta_rot: Vector3) -> void:''', '''func _animate_with_clips(speed: float, state: String) -> void:
	match state:
		"light", "heavy":
			play("Attack", 0.08)
		"hitstun":
			play("Hit", 0.06)
		"dodge":
			play("Dodge", 0.06)
		_:
			if speed > 6.0:
				play("Run", 0.2)
			elif speed > 0.2:
				play("Walk", 0.2)
			else:
				play("Idle", 0.25)


func _rot(key: String, delta_rot: Vector3) -> void:''')

open(p, 'w').write(s)
print("hero_model.gd: clip playback added")
