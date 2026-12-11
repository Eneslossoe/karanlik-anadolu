extends Control
## Touch controls: floating joystick (left half), look drag (right half) and
## action buttons. Feeds the same input actions as keyboard/mouse.
## Button positions are user editable (edit_mode) and saved in
## Settings.touch_layout as screen fractions of the button centre.

var hud: Node
var edit_mode := false
var buttons := {}          ## id -> Button

var _stick_idx := -1
var _stick_origin := Vector2.ZERO
var _stick_vec := Vector2.ZERO
var _look_idx := -1
var _sprint := false
var _stick_draw: Control
var _drag_id := ""
var _drag_off := Vector2.ZERO

const STICK_R := 110.0
## id -> [label, default centre (fraction of screen), base size]
const LAYOUT := {
	"jump":     ["Zıpla",     Vector2(0.93, 0.84), Vector2(130, 130)],
	"interact": ["Etkileşim", Vector2(0.81, 0.86), Vector2(130, 110)],
	"attack":   ["Saldır",    Vector2(0.81, 0.69), Vector2(120, 110)],
	"sprint":   ["Koş",       Vector2(0.93, 0.66), Vector2(120, 100)],
	"crouch":   ["Eğil",      Vector2(0.69, 0.88), Vector2(110, 90)],
	"camera":   ["Kamera",    Vector2(0.93, 0.50), Vector2(110, 90)],
	"rotate":   ["Döndür",    Vector2(0.69, 0.73), Vector2(110, 90)],
	"inventory": ["Envanter", Vector2(0.62, 0.07), Vector2(140, 76)],
	"build":    ["İnşa",      Vector2(0.75, 0.07), Vector2(140, 76)],
	"menu":     ["Menü",      Vector2(0.92, 0.07), Vector2(140, 76)],
}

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
	for id in LAYOUT:
		_make_button(id)
	resized.connect(_place_all)
	_place_all.call_deferred()

func _make_button(id: String) -> void:
	var b := Button.new()
	b.text = LAYOUT[id][0]
	b.focus_mode = Control.FOCUS_NONE
	b.modulate.a = Settings.touch_opacity
	b.pressed.connect(func(): if not edit_mode: _press(id))
	b.gui_input.connect(func(e): _button_edit_input(id, e))
	add_child(b)
	buttons[id] = b

func _press(id: String) -> void:
	var p = Game.local_player
	match id:
		"jump": _tap("jump")
		"interact":
			if p:
				if p.build_type != "":
					p.confirm_build()
				else:
					p.interact()
		"attack":
			if p:
				p.attack()
		"sprint":
			_sprint = not _sprint
			if _sprint:
				Input.action_press("sprint")
			else:
				Input.action_release("sprint")
			buttons.sprint.modulate = Color(1.0, 0.85, 0.5, Settings.touch_opacity) if _sprint \
				else Color(1, 1, 1, Settings.touch_opacity)
		"crouch": _tap("crouch", true)
		"camera": _tap("toggle_camera", true)
		"rotate": _tap("rotate_build", true)
		"inventory":
			if hud: hud.toggle_inventory()
		"build":
			if hud: hud.toggle_build()
		"menu":
			if hud:
				hud.pause_panel.visible = true
				hud._update_mouse()

func centre_of(id: String) -> Vector2:
	var c = Settings.touch_layout.get(id)
	if c is Dictionary:
		return Vector2(float(c.x), float(c.y))
	return LAYOUT[id][1]

func _place_all() -> void:
	var vs := size if size.x > 0 else get_viewport_rect().size
	# Button sizes are designed for a 1080p-high screen; scale with height.
	var k := Settings.touch_scale * clampf(vs.y / 1080.0, 0.55, 1.6) * 1.15
	for id in buttons:
		var b: Button = buttons[id]
		var sz: Vector2 = LAYOUT[id][2] * k
		var c := centre_of(id) * vs
		b.position = c - sz * 0.5
		b.size = sz
		b.add_theme_font_size_override("font_size", int(20 * k))

func reset_layout() -> void:
	Settings.touch_layout = {}
	_place_all()

func save_layout() -> void:
	var d := {}
	for id in buttons:
		var c: Vector2 = (buttons[id].position + buttons[id].size * 0.5) / size
		d[id] = {"x": snappedf(c.x, 0.001), "y": snappedf(c.y, 0.001)}
	Settings.touch_layout = d
	Settings.save_settings()

func set_edit_mode(on: bool) -> void:
	edit_mode = on
	for id in buttons:
		buttons[id].modulate = Color(1.0, 0.9, 0.6, 0.95) if on else Color(1, 1, 1, Settings.touch_opacity)
	_stick_draw.queue_redraw()

## Drag buttons around while editing (touch or mouse).
func _button_edit_input(id: String, e: InputEvent) -> void:
	if not edit_mode:
		return
	var b: Button = buttons[id]
	if (e is InputEventScreenTouch or e is InputEventMouseButton) and e.pressed:
		_drag_id = id
		_drag_off = e.position
	elif (e is InputEventScreenTouch or e is InputEventMouseButton) and not e.pressed:
		_drag_id = ""
	elif (e is InputEventScreenDrag or e is InputEventMouseMotion) and _drag_id == id:
		b.position = (b.position + e.position - _drag_off).clamp(Vector2.ZERO, size - b.size)
	accept_event()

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
	if edit_mode:
		return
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
	if Game.ui_blocking or edit_mode:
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
	if edit_mode:
		# Show where the joystick lives while editing.
		_stick_draw.draw_rect(Rect2(Vector2.ZERO, Vector2(size.x * 0.5, size.y)), Color(1, 1, 1, 0.05))
		_stick_draw.draw_circle(Vector2(size.x * 0.18, size.y * 0.75), STICK_R, Color(1, 1, 1, 0.12))
		return
	if _stick_idx == -1:
		return
	_stick_draw.draw_circle(_stick_origin, STICK_R, Color(1, 1, 1, 0.12))
	_stick_draw.draw_circle(_stick_origin + _stick_vec * STICK_R, 42.0, Color(1, 1, 1, 0.35))
