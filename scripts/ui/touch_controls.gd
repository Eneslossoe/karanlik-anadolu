extends Control
## Android touch controls: floating joystick (left half), look drag (right
## half), action buttons. Feeds the same input actions as keyboard/mouse.

var hud: Node
var _stick_idx := -1
var _stick_origin := Vector2.ZERO
var _stick_vec := Vector2.ZERO
var _look_idx := -1
var _sprint := false
var _stick_draw: Control

const STICK_R := 110.0

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var left := Control.new()
	left.anchor_right = 0.5
	left.anchor_bottom = 1.0
	left.gui_input.connect(_left_input)
	add_child(left)
	var right := Control.new()
	right.anchor_left = 0.5
	right.anchor_right = 1.0
	right.anchor_bottom = 1.0
	right.gui_input.connect(_right_input)
	add_child(right)
	_stick_draw = Control.new()
	_stick_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stick_draw.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stick_draw.draw.connect(_draw_stick)
	add_child(_stick_draw)
	# Buttons, bottom right cluster + top row.
	_btn("Zıpla", Vector2(-170, -170), Vector2(140, 140), func(): _tap("jump"))
	_btn("Etkileşim", Vector2(-330, -150), Vector2(140, 120), func():
		var p = Game.local_player
		if p:
			if p.build_type != "":
				p.confirm_build()
			else:
				p.interact())
	_btn("Koş", Vector2(-170, -330), Vector2(140, 120), func():
		_sprint = not _sprint
		if _sprint:
			Input.action_press("sprint")
		else:
			Input.action_release("sprint"))
	_btn("Kamera", Vector2(-330, -300), Vector2(140, 110), func(): _tap("toggle_camera", true))
	_btn("Döndür", Vector2(-490, -150), Vector2(140, 110), func(): _tap("rotate_build", true))
	_btn("Envanter", Vector2(-640, 20), Vector2(150, 80), func(): hud.toggle_inventory(), true)
	_btn("İnşa", Vector2(-480, 20), Vector2(150, 80), func(): hud.toggle_build(), true)
	_btn("Menü", Vector2(-170, 20), Vector2(150, 80), func():
		hud.pause_panel.visible = true
		hud._update_mouse(), true)

func _btn(text: String, off: Vector2, size: Vector2, cb: Callable, top := false) -> void:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.anchor_left = 1.0
	b.anchor_right = 1.0
	b.anchor_top = 0.0 if top else 1.0
	b.anchor_bottom = b.anchor_top
	b.offset_left = off.x
	b.offset_top = off.y
	b.offset_right = off.x + size.x
	b.offset_bottom = off.y + size.y
	b.modulate.a = 0.75
	b.pressed.connect(cb)
	add_child(b)

func _tap(action: String, as_event := false) -> void:
	if as_event:
		var ev := InputEventAction.new()
		ev.action = action
		ev.pressed = true
		Input.parse_input_event(ev)
		var up := InputEventAction.new()
		up.action = action
		up.pressed = false
		Input.parse_input_event(up)
	else:
		Input.action_press(action)
		get_tree().create_timer(0.1).timeout.connect(func(): Input.action_release(action))

func _left_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed and _stick_idx == -1:
			_stick_idx = e.index
			_stick_origin = e.position
			_set_stick(Vector2.ZERO)
		elif not e.pressed and e.index == _stick_idx:
			_stick_idx = -1
			_set_stick(Vector2.ZERO)
	elif e is InputEventScreenDrag and e.index == _stick_idx:
		_set_stick((e.position - _stick_origin) / STICK_R)

func _right_input(e: InputEvent) -> void:
	if Game.ui_blocking:
		return
	if e is InputEventScreenTouch:
		if e.pressed and _look_idx == -1:
			_look_idx = e.index
		elif not e.pressed and e.index == _look_idx:
			_look_idx = -1
	elif e is InputEventScreenDrag and e.index == _look_idx and Game.local_player:
		Game.local_player.add_look(e.relative * Settings.touch_sensitivity)

func _set_stick(v: Vector2) -> void:
	_stick_vec = v.limit_length(1.0)
	_axis("move_left", maxf(0.0, -_stick_vec.x))
	_axis("move_right", maxf(0.0, _stick_vec.x))
	_axis("move_forward", maxf(0.0, -_stick_vec.y))
	_axis("move_back", maxf(0.0, _stick_vec.y))
	_stick_draw.queue_redraw()

func _axis(action: String, s: float) -> void:
	if s > 0.05:
		Input.action_press(action, s)
	else:
		Input.action_release(action)

func _draw_stick() -> void:
	if _stick_idx == -1:
		return
	_stick_draw.draw_circle(_stick_origin, STICK_R, Color(1, 1, 1, 0.12))
	_stick_draw.draw_circle(_stick_origin + _stick_vec * STICK_R, 42.0, Color(1, 1, 1, 0.35))
