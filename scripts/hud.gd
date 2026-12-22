class_name RaadHud
extends CanvasLayer
## The HUD, built from the art the user's icon agent produced (assets/ui/, 15.9 px/mm at 1080p):
## the health and stamina frames, the gold button ring, the icons, the move stick.
## One input layer does the hit testing, so two thumbs work at the same time: the stick owns its own
## touch index and every button owns the touch that landed on it.

const UI := "res://assets/ui/"
const DESIGN_H := 1080.0
const UI_SCALE := 0.68

var player: RaadPlayer
var enemy: RaadEnemy
var stage: RaadStage

var _root: Control
var _hp_fill: ColorRect
var _st_fill: ColorRect
var _enemy_label: Label
var _state_label: Label
var _toast: Label
var _knob: TextureRect
var _stick_rect := Rect2()
var _stick_centre := Vector2.ZERO
var _stick_radius := 1.0
var _rects := {}
var _nodes := {}
var _held := {}
var _stick_index := -1
var _scale := 1.0
var _hp := 1.0
var _st := 1.0
var _toast_time := 0.0
var _tag: Label


func _ready() -> void:
	layer = 20
	Input.emulate_mouse_from_touch = false
	_root = Control.new()
	_root.name = "HudRoot"
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	_build()
	_build_tag()
	_layout()
	get_viewport().size_changed.connect(_layout)


## Anchored to the bottom right corner, so a resize or a phone in portrait cannot lose it.
func _place_tag() -> void:
	if _tag == null:
		return
	var vp := get_viewport().get_visible_rect().size
	_tag.position = Vector2(vp.x - 110.0, vp.y - 24.0)
	_tag.size = Vector2(100, 16)


func bind(p: RaadPlayer, e: RaadEnemy) -> void:
	player = p
	enemy = e
	if player != null:
		# bind() can run more than once (stage re-binds the focus enemy); connect once only
		if not player.health_changed.is_connected(_on_health):
			player.health_changed.connect(_on_health)
		if not player.stamina_changed.is_connected(_on_stamina):
			player.stamina_changed.connect(_on_stamina)
		if not player.state_changed.is_connected(_on_state):
			player.state_changed.connect(_on_state)
		_on_health(player.health, RaadSpec.PLAYER_MAX_HEALTH)
		_on_stamina(player.stamina, RaadSpec.STAMINA_MAX)
	if enemy != null:
		if not enemy.health_changed.is_connected(_on_enemy_health):
			enemy.health_changed.connect(_on_enemy_health)
		_on_enemy_health(enemy.health, RaadSpec.ENEMY_HIT_POINTS)


func _pic(name: String, file: String) -> TextureRect:
	var t := TextureRect.new()
	t.name = name
	t.texture = load(UI + file)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(t)
	return t


func _build() -> void:
	_nodes["bar_health"] = _pic("BarHealth", "bar_health.png")
	_nodes["bar_stamina"] = _pic("BarStamina", "bar_stamina.png")

	_hp_fill = ColorRect.new()
	_hp_fill.color = Color(0.62, 0.06, 0.07, 0.55)
	_hp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_hp_fill)
	_st_fill = ColorRect.new()
	_st_fill.color = Color(0.75, 0.80, 0.85, 0.35)
	_st_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_st_fill)

	_nodes["stick_ring"] = _pic("StickRing", "stick_ring.png")
	_knob = _pic("StickKnob", "stick_knob.png")
	_nodes["stick_knob"] = _knob

	_button("Attack", "btn_attack.png", 18.0)
	_button("Dodge", "btn_dodge.png", 12.0)
	_button("Guard", "btn_guard.png", 12.0)
	_button("Deflect", "btn_deflect.png", 12.0)
	_button("Heal", "btn_heal.png", 12.0)
	_button("Jump", "btn_jump.png", 12.0)
	_button("Map", "btn_map.png", 9.0)
	_button("Bag", "btn_bag.png", 9.0)
	_button("Settings", "btn_settings.png", 9.0)

	_enemy_label = _label("ENEMIES 0 / 70", 22, Color(0.90, 0.84, 0.72))
	_state_label = _label("", 20, Color(0.85, 0.80, 0.70))
	_state_label.visible = false
	_toast = _label("", 22, Color(0.95, 0.88, 0.70))


func _button(key: String, icon: String, mm: float) -> void:
	var holder := Control.new()
	holder.name = "Btn_" + key
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(holder)
	var frame := TextureRect.new()
	frame.texture = load(UI + "btn_frame.png")
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.stretch_mode = TextureRect.STRETCH_SCALE
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.add_child(frame)
	var pic := TextureRect.new()
	pic.texture = load(UI + icon)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(pic)
	holder.set_meta("mm", mm)
	holder.set_meta("icon", pic)
	_nodes[key] = holder


## Which build is on screen: the user and the art director both need to know they are looking at
## the same thing. Bumped with every pushed commit.
const BUILD_TAG := "d88ccdf"


func _build_tag() -> void:
	_tag = _label("build " + BUILD_TAG, 13, Color(0.62, 0.66, 0.72))
	_tag.name = "BuildTag"
	_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.75))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(l)
	return l


func _layout() -> void:
	_place_tag()
	var vp := get_viewport().get_visible_rect().size
	if vp.y <= 1.0:
		return
	_scale = vp.y / DESIGN_H
	var mm := 15.9 * _scale * UI_SCALE

	var bar_w := 62.0 * mm * 0.70
	var hp_h := bar_w * 206.0 / 1748.0
	var st_h := bar_w * 182.0 / 1725.0
	var left := 30.0 * _scale
	_nodes["bar_health"].position = Vector2(left, 26.0 * _scale)
	_nodes["bar_health"].size = Vector2(bar_w, hp_h)
	var st_y := 26.0 * _scale + hp_h + 12.0 * _scale
	_nodes["bar_stamina"].position = Vector2(left, st_y)
	_nodes["bar_stamina"].size = Vector2(bar_w, st_h)

	var inset := bar_w * 0.045
	_hp_fill.position = Vector2(left + inset, 26.0 * _scale + hp_h * 0.30)
	_hp_fill.size = Vector2((bar_w - inset * 2.0) * _hp, hp_h * 0.40)
	_st_fill.position = Vector2(left + inset, st_y + st_h * 0.32)
	_st_fill.size = Vector2((bar_w - inset * 2.0) * _st, st_h * 0.36)

	var atk := 18.0 * mm
	var small := 12.0 * mm
	var pad := 26.0 * _scale
	var ax := vp.x - pad - atk * 0.5
	var ay := vp.y - pad - atk * 0.5
	_place("Attack", Vector2(ax, ay), atk)
	_place("Jump", Vector2(ax, ay - atk * 0.62 - small * 0.62), small)
	_place("Dodge", Vector2(ax - atk * 0.62 - small * 0.62, ay), small)
	_place("Guard", Vector2(ax - atk * 0.58 - small * 0.55, ay - atk * 0.58 - small * 0.55), small)
	_place("Deflect", Vector2(ax + 4.0 * _scale, ay - atk * 0.60 - small * 1.55), small)
	_place("Heal", Vector2(ax - atk * 0.60 - small * 1.55, ay + 2.0 * _scale), small)

	var tiny := 9.0 * mm
	_place("Settings", Vector2(vp.x - pad - tiny * 0.5, 40.0 * _scale + tiny * 0.5), tiny)
	_place("Bag", Vector2(vp.x - pad - tiny * 1.7, 40.0 * _scale + tiny * 0.5), tiny)
	_place("Map", Vector2(vp.x - pad - tiny * 2.9, 40.0 * _scale + tiny * 0.5), tiny)

	var ring := 20.0 * mm
	var knob := 9.0 * mm
	_stick_centre = Vector2(pad + ring * 0.5, vp.y - pad - ring * 0.5)
	_stick_radius = ring * 0.5
	_stick_rect = Rect2(_stick_centre - Vector2(ring, ring) * 0.5, Vector2(ring, ring))
	_nodes["stick_ring"].position = _stick_rect.position
	_nodes["stick_ring"].size = _stick_rect.size
	_knob.size = Vector2(knob, knob)
	_knob.position = _stick_centre - Vector2(knob, knob) * 0.5

	_enemy_label.position = Vector2(vp.x - 330.0 * _scale, 26.0 * _scale)
	_state_label.position = Vector2(left + 6.0 * _scale, st_y + st_h + 20.0 * _scale)
	_toast.position = Vector2(vp.x * 0.5 - 120.0 * _scale, vp.y * 0.22)


func _place(key: String, centre: Vector2, diameter: float) -> void:
	var holder: Control = _nodes[key]
	holder.position = centre - Vector2(diameter, diameter) * 0.5
	holder.size = Vector2(diameter, diameter)
	var icon: TextureRect = holder.get_meta("icon")
	var side := diameter * 0.55
	icon.position = Vector2(diameter, diameter) * 0.5 - Vector2(side, side) * 0.5
	icon.size = Vector2(side, side)
	_rects[key] = Rect2(holder.position, holder.size)


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_press(event.index, event.position)
		else:
			_release(event.index)
	elif event is InputEventScreenDrag:
		if event.index == _stick_index:
			_drag(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_press(-1, event.position)
		else:
			_release(-1)
	elif event is InputEventMouseMotion and _stick_index == -1 and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		if _stick_rect.has_point(event.position):
			_drag(event.position)


func _press(index: int, pos: Vector2) -> void:
	if _stick_rect.has_point(pos) and _stick_index == -1:
		_stick_index = index
		_drag(pos)
		return
	for key in _rects:
		if _rects[key].has_point(pos):
			if _held.values().has(key):
				return
			_held[index] = key
			_act(key, true)
			return


func _release(index: int) -> void:
	if index == _stick_index:
		_stick_index = -1
		if player != null:
			player.touch_move = Vector2.ZERO
		if _knob != null:
			_knob.position = _stick_centre - _knob.size * 0.5
		return
	if _held.has(index):
		_act(_held[index], false)
		_held.erase(index)


func _drag(pos: Vector2) -> void:
	if player == null:
		return
	var off := pos - _stick_centre
	if off.length() > _stick_radius:
		off = off.normalized() * _stick_radius
	player.touch_move = Vector2(off.x, -off.y) / _stick_radius
	_knob.position = _stick_centre + off - _knob.size * 0.5


func _act(key: String, down: bool) -> void:
	if player == null:
		return
	match key:
		"Attack":
			if down:
				player.try_light()
		"Jump":
			if down:
				player.try_jump()
		"Dodge":
			if down:
				player.try_dodge()
		"Guard":
			player.set_guard(down)
		"Deflect":
			if down:
				player.try_deflect()
		"Heal":
			if down:
				if not player.try_heal():
					_say("no heal yet")
		"Map":
			if down:
				_say("map - not built yet")
		"Bag":
			if down:
				_say("bag - not built yet")
		"Settings":
			if down:
				_say("settings - not built yet")


func _say(text: String) -> void:
	_toast.text = text
	_toast_time = 1.6


func _on_health(current: float, maximum: float) -> void:
	_hp = clampf(current / maxf(1.0, maximum), 0.0, 1.0)
	_layout()


func _on_stamina(current: float, maximum: float) -> void:
	_st = clampf(current / maxf(1.0, maximum), 0.0, 1.0)
	_layout()


func _on_enemy_health(current: float, maximum: float) -> void:
	if _enemy_label != null:
		_enemy_label.text = "ENEMY %d / %d" % [int(round(current)), int(round(maximum))]


func _on_state(state_name: String) -> void:
	if _state_label != null:
		_state_label.text = state_name


func _process(delta: float) -> void:
	if stage != null and _enemy_label != null:
		# the counter is the stage, not the one enemy the HUD happens to be watching
		_enemy_label.text = "ENEMIES %d / %d" % [stage.live.size(), stage.target_total()]
	if _toast_time > 0.0:
		_toast_time -= delta
		if _toast_time <= 0.0:
			_toast.text = ""
