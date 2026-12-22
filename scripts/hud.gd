class_name RaadHud
extends CanvasLayer
## The HUD: health and stamina bars (the same 520x34 / 420x22 layout as Unity's HudBuild), three touch
## buttons that call the player's own combat methods, a virtual stick for movement, and the enemy's health.
## Reference space is 1280x720; the project stretches canvas items, so the same numbers hold on a phone.

const REF := Vector2(1280, 720)

var player: RaadPlayer
var enemy: RaadEnemy

var _hp_fill: ColorRect
var _hp_damage: ColorRect
var _stamina_fill: ColorRect
var _enemy_label: Label
var _state_label: Label
var _joy_base: Panel
var _joy_knob: Panel
var _joy_active := false
var _joy_index := -1
var _joy_center := Vector2.ZERO
var _shown_hp := 1.0


func bind(p: RaadPlayer, e: RaadEnemy) -> void:
	player = p
	enemy = e
	if player != null:
		player.health_changed.connect(_on_health)
		player.stamina_changed.connect(_on_stamina)
		player.state_changed.connect(_on_state)
		_on_health(player.health, RaadSpec.PLAYER_MAX_HEALTH)
		_on_stamina(player.stamina, RaadSpec.STAMINA_MAX)
	if enemy != null:
		enemy.health_changed.connect(_on_enemy_health)
		_on_enemy_health(enemy.health, RaadSpec.ENEMY_HIT_POINTS)


func _ready() -> void:
	layer = 20
	var root := Control.new()
	root.name = "HudRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_label(root, "RAAD  -  STAGE 1  -  VILLAGE", Vector2(REF.x * 0.5 - 210, 18), 22, Color(0.10, 0.10, 0.12))

	# health: a pale bar behind that drains slowly so the player sees what a hit took
	var hp_back := _rect(root, Vector2(60, 60), Vector2(520, 34), Color(0, 0, 0, 0.35))
	_hp_damage = _rect(hp_back, Vector2.ZERO, Vector2(520, 34), Color(0.55, 0.18, 0.12, 0.85))
	_hp_fill = _rect(hp_back, Vector2.ZERO, Vector2(520, 34), Color(0.72, 0.16, 0.12, 1.0))

	var st_back := _rect(root, Vector2(60, 104), Vector2(420, 22), Color(0, 0, 0, 0.35))
	_stamina_fill = _rect(st_back, Vector2.ZERO, Vector2(420, 22), Color(0.55, 0.62, 0.42, 1.0))

	_button(root, "Btn_Attack", "ATK", Vector2(1110, 545), Vector2(135, 135), Color(0.65, 0.18, 0.14, 0.8))
	_button(root, "Btn_Jump", "JUMP", Vector2(955, 585), Vector2(95, 95), Color(0.20, 0.24, 0.30, 0.8))
	_button(root, "Btn_Dodge", "DODGE", Vector2(830, 585), Vector2(95, 95), Color(0.20, 0.24, 0.30, 0.8))

	_enemy_label = _label(root, "ENEMY 30/30", Vector2(REF.x - 250, 60), 18, Color(0.32, 0.10, 0.09))
	_state_label = _label(root, "idle", Vector2(60, 140), 16, Color(0.12, 0.12, 0.14))
	_label(root, "WASD move   Shift sprint   J light   K heavy   Space jump   Q dodge   right-drag look",
		Vector2(60, REF.y - 34), 14, Color(0.10, 0.10, 0.12))

	_joy_base = _circle(root, 190, Color(1, 1, 1, 0.10))
	_joy_base.position = Vector2(120, REF.y - 300)
	_joy_base.visible = false
	_joy_knob = _circle(root, 90, Color(1, 1, 1, 0.22))
	_joy_knob.position = Vector2(170, REF.y - 250)
	_joy_knob.visible = false


func _rect(parent: Node, pos: Vector2, size: Vector2, color: Color) -> ColorRect:
	var r := ColorRect.new()
	r.position = pos
	r.size = size
	r.color = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	return r


func _label(parent: Node, text: String, pos: Vector2, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _button(parent: Node, node_name: String, text: String, pos: Vector2, size: Vector2, color: Color) -> Button:
	var b := Button.new()
	b.name = node_name
	b.text = text
	b.position = pos
	b.size = size
	b.add_theme_font_size_override("font_size", 20)
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(int(size.x * 0.5))
	b.add_theme_stylebox_override("normal", sb)
	var sb_hover := sb.duplicate() as StyleBoxFlat
	sb_hover.bg_color = color.lightened(0.15)
	b.add_theme_stylebox_override("hover", sb_hover)
	b.add_theme_stylebox_override("pressed", sb_hover)
	parent.add_child(b)
	match node_name:
		"Btn_Attack":
			b.pressed.connect(_press_attack)
		"Btn_Jump":
			b.pressed.connect(_press_jump)
		"Btn_Dodge":
			b.pressed.connect(_press_dodge)
	return b


func _press_attack() -> void:
	if player != null:
		player.try_light()


func _press_jump() -> void:
	if player != null:
		player.try_jump()


func _press_dodge() -> void:
	if player != null:
		player.try_dodge()


func _circle(parent: Node, size: float, color: Color) -> Panel:
	var p := Panel.new()
	p.size = Vector2(size, size)
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(int(size * 0.5))
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	return p


# ---------------------------------------------------------------- input

func _input(event: InputEvent) -> void:
	if player == null:
		return
	if event is InputEventScreenTouch:
		if event.pressed and event.position.x < REF.x * 0.42 and not _joy_active:
			_joy_active = true
			_joy_index = event.index
			_joy_center = event.position
			_joy_base.visible = true
			_joy_knob.visible = true
			_joy_base.position = _joy_center - Vector2(95, 95)
			_joy_knob.position = _joy_center - Vector2(45, 45)
		elif not event.pressed and event.index == _joy_index:
			_release_stick()
	elif event is InputEventScreenDrag and _joy_active and event.index == _joy_index:
		_steer(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and event.position.x < REF.x * 0.42 and not _joy_active:
			_joy_active = true
			_joy_index = -1
			_joy_center = event.position
			_joy_base.visible = true
			_joy_knob.visible = true
			_joy_base.position = _joy_center - Vector2(95, 95)
			_joy_knob.position = _joy_center - Vector2(45, 45)
		elif not event.pressed and _joy_index == -1:
			_release_stick()
	elif event is InputEventMouseMotion and _joy_active and _joy_index == -1:
		_steer(event.position)


func _steer(pos: Vector2) -> void:
	var v := (pos - _joy_center) / 90.0
	if v.length() > 1.0:
		v = v.normalized()
	player.touch_move = v
	_joy_knob.position = _joy_center + v * 70.0 - Vector2(45, 45)


func _release_stick() -> void:
	_joy_active = false
	_joy_index = -1
	if player != null:
		player.touch_move = Vector2.ZERO
	_joy_base.visible = false
	_joy_knob.visible = false


# ---------------------------------------------------------------- bars

func _on_health(current: float, maximum: float) -> void:
	var ratio := clampf(current / maxf(1.0, maximum), 0.0, 1.0)
	if ratio > _shown_hp:
		_shown_hp = ratio
	if _hp_fill != null:
		_hp_fill.size.x = 520.0 * ratio


func _on_stamina(current: float, maximum: float) -> void:
	var ratio := clampf(current / maxf(1.0, maximum), 0.0, 1.0)
	if _stamina_fill != null:
		_stamina_fill.size.x = 420.0 * ratio


func _on_enemy_health(current: float, maximum: float) -> void:
	if _enemy_label != null:
		_enemy_label.text = "ENEMY %d/%d" % [int(round(current)), int(round(maximum))]


func _on_state(state_name: String) -> void:
	if _state_label != null:
		_state_label.text = state_name


func _process(delta: float) -> void:
	if player == null or _hp_damage == null:
		return
	var ratio := clampf(player.health / RaadSpec.PLAYER_MAX_HEALTH, 0.0, 1.0)
	if _shown_hp > ratio:
		_shown_hp = maxf(ratio, _shown_hp - 0.35 * delta)
		_hp_damage.size.x = 520.0 * _shown_hp
	else:
		_shown_hp = ratio
		_hp_damage.size.x = 520.0 * ratio
