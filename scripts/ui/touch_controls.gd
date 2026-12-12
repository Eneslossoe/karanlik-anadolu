class_name TouchControls
extends Control
## Touch controls: floating joystick (left side), look drag (right side) and
## round icon buttons. All touches are handled in _input with their finger
## index, so moving, looking and pressing buttons work at the same time.
## Button positions are user editable (edit_mode) and saved in
## Settings.touch_layout as screen fractions of the button centre.
## Hidden while a UI panel is open, so panels receive touches normally.

var hud: Node
var edit_mode := false
var buttons := {}               ## id -> TouchButton
var extra_targets := []         ## [Control, Callable]: HUD elements tappable while moving

var _stick_idx := -1
var _stick_origin := Vector2.ZERO
var _stick_vec := Vector2.ZERO
var _stick_push := 0.0          ## raw finger distance / radius
var _look_idx := -1
var _sprint_toggle := false
var _sprinting := false
var _pressed := {}              ## touch index -> button id
var _drag_id := ""
var _drag_idx := -1
var _drag_off := Vector2.ZERO
var _k := 1.0

## id -> [icon, default centre (fraction of screen), base diameter (900p)]
## Attack: tap = light strike, hold = heavy. Block: hold (tap just before a
## blow lands = parry). Dodge: roll. Lock: lock on to the nearest enemy.
const LAYOUT := {
	"attack":    ["sword", Vector2(0.905, 0.78), 150.0],
	"block":     ["shield", Vector2(0.78, 0.70), 104.0],
	"dodge":     ["arrow_rotate", Vector2(0.905, 0.565), 100.0],
	"lock":      ["target", Vector2(0.93, 0.375), 76.0],
	"jump":      ["jump", Vector2(0.81, 0.50), 100.0],
	"interact":  ["hand", Vector2(0.765, 0.885), 100.0],
	"sprint":    ["fastForward", Vector2(0.69, 0.60), 88.0],
	"crouch":    ["down", Vector2(0.665, 0.895), 86.0],
	"rotate":    ["arrow_rotate", Vector2(0.69, 0.60), 88.0],
	"cancel":    ["cross", Vector2(0.905, 0.78), 110.0],
	"camera":    ["video", Vector2(0.705, 0.09), 76.0],
	"build":     ["wrench", Vector2(0.78, 0.09), 76.0],
	"inventory": ["menuGrid", Vector2(0.855, 0.09), 76.0],
	"menu":      ["pause", Vector2(0.94, 0.09), 76.0],
}
## Build-mode buttons take the place of sprint / attack (hidden while building).
const SHARED := {"rotate": "sprint", "cancel": "attack"}
const STICK_HOME := Vector2(0.15, 0.74)
const STICK_R := 115.0

class TouchButton extends Control:
	var tex: Texture2D
	var down := false
	var active := false
	var editing := false
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var r := size.x * 0.5
		var c := size * 0.5
		var a := Settings.touch_opacity
		var fill := Color(0.06, 0.05, 0.04, 0.5 * a)
		if active:
			fill = Color(0.55, 0.36, 0.14, 0.55 * a)
		if down:
			fill = Color(0.75, 0.5, 0.2, 0.75 * a)
		if editing:
			fill = Color(0.6, 0.42, 0.18, 0.7)
		draw_circle(c, r, fill)
		var ring := UiTheme.BRONZE_LIGHT if (down or active or editing) else UiTheme.BRONZE
		draw_arc(c, r - 1.5, 0, TAU, 48, Color(ring, 0.9 * a if not editing else 1.0), 3.0, true)
		if tex:
			var s := size * 0.5
			draw_texture_rect(tex, Rect2(c - s * 0.5, s), false, Color(1, 0.96, 0.88, a if not editing else 1.0))

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for id in LAYOUT:
		var b := TouchButton.new()
		b.tex = UiTheme.icon(LAYOUT[id][0])
		add_child(b)
		buttons[id] = b
	resized.connect(_place_all)
	visibility_changed.connect(_reset_touches)
	_place_all.call_deferred()

func _process(_delta: float) -> void:
	if edit_mode:
		return
	var hide := Game.ui_blocking
	if visible == hide:
		visible = not hide
	var p = Game.local_player
	var building: bool = p != null and is_instance_valid(p) and p.build_type != ""
	buttons.rotate.visible = building
	buttons.cancel.visible = building
	buttons.sprint.visible = not building
	buttons.attack.visible = not building
	buttons.block.visible = not building
	buttons.dodge.visible = not building
	buttons.lock.visible = not building
	buttons.block.active = p != null and is_instance_valid(p) and p.combat != null and p.combat.blocking()
	buttons.lock.active = p != null and is_instance_valid(p) and p.combat != null and p.combat.lock_id >= 0
	buttons.interact.tex = UiTheme.icon("checkmark" if building else "hand")
	buttons.crouch.active = p != null and is_instance_valid(p) and p.crouching
	buttons.sprint.active = _sprinting
	for b in buttons.values():
		b.queue_redraw()
	queue_redraw()

func centre_of(id: String) -> Vector2:
	if SHARED.has(id):
		return centre_of(SHARED[id])
	var c = Settings.touch_layout.get(id)
	if c is Dictionary:
		return Vector2(float(c.x), float(c.y))
	return LAYOUT[id][1]

func _place_all() -> void:
	var vs := size if size.x > 0 else get_viewport_rect().size
	_k = Settings.touch_scale * clampf(vs.y / 900.0, 0.6, 1.5)
	for id in buttons:
		var b: TouchButton = buttons[id]
		var d: float = LAYOUT[id][2] * _k
		b.size = Vector2(d, d)
		b.position = centre_of(id) * vs - b.size * 0.5
	queue_redraw()

func reset_layout() -> void:
	Settings.touch_layout = {}
	_place_all()

func save_layout() -> void:
	var d := {}
	for id in buttons:
		if SHARED.has(id):
			continue
		var c: Vector2 = (buttons[id].position + buttons[id].size * 0.5) / size
		d[id] = {"x": snappedf(c.x, 0.001), "y": snappedf(c.y, 0.001)}
	Settings.touch_layout = d
	Settings.save_settings()

func set_edit_mode(on: bool) -> void:
	edit_mode = on
	for id in buttons:
		buttons[id].editing = on
		buttons[id].visible = not SHARED.has(id)
		buttons[id].queue_redraw()
	queue_redraw()

func _hit(p: Vector2) -> String:
	var best := ""
	var bd := INF
	for id in buttons:
		var b: TouchButton = buttons[id]
		if not b.visible:
			continue
		var c := b.global_position + b.size * 0.5
		# Slightly larger than the drawn circle: easier to hit with a thumb.
		var d := c.distance_to(p)
		if d < b.size.x * 0.62 and d < bd:
			bd = d
			best = id
	return best

func _input(e: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if edit_mode:
		_edit_input(e)
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			var id := _hit(e.position)
			if id != "":
				_pressed[e.index] = id
				buttons[id].down = true
				_press(id)
				_consume()
				return
			for t in extra_targets:
				var ctl: Control = t[0]
				if ctl.is_visible_in_tree() and ctl.get_global_rect().has_point(e.position):
					t[1].call(e.position)
					_consume()
					return
			if e.position.x < size.x * 0.45 and _stick_idx == -1:
				_stick_idx = e.index
				_stick_origin = e.position
				_set_stick(Vector2.ZERO)
				_consume()
			elif _look_idx == -1:
				_look_idx = e.index
				_consume()
		else:
			if _pressed.has(e.index):
				var id: String = _pressed[e.index]
				buttons[id].down = false
				_pressed.erase(e.index)
				_release(id)
				_consume()
			if e.index == _stick_idx:
				_stick_idx = -1
				_set_stick(Vector2.ZERO)
			if e.index == _look_idx:
				_look_idx = -1
	elif e is InputEventScreenDrag:
		if e.index == _stick_idx:
			_set_stick((e.position - _stick_origin) / (STICK_R * _k))
			_consume()
		elif e.index == _look_idx and Game.local_player:
			Game.local_player.add_look(e.relative * Settings.touch_sensitivity)
			_consume()

func _consume() -> void:
	get_viewport().set_input_as_handled()

func _reset_touches() -> void:
	for id in _pressed.values():
		_release(id)
	_stick_idx = -1
	_look_idx = -1
	_pressed.clear()
	for b in buttons.values():
		b.down = false
	_set_stick(Vector2.ZERO)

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
			if p and p.combat:
				p.combat.attack_pressed()
		"block":
			if p and p.combat:
				p.combat.block_pressed()
		"dodge":
			if p and p.combat:
				p.combat.dodge()
		"lock":
			if p and p.combat:
				p.combat.toggle_lock()
		"sprint":
			_sprint_toggle = not _sprint_toggle
			_update_sprint()
		"crouch": _tap("crouch", true)
		"camera": _tap("toggle_camera", true)
		"rotate": _tap("rotate_build", true)
		"cancel":
			if p:
				p.cancel_build()
		"inventory":
			if hud: hud.toggle_inventory()
		"build":
			if hud: hud.toggle_build()
		"menu":
			if hud: hud.open_pause()

func _release(id: String) -> void:
	var p = Game.local_player
	if p == null or not is_instance_valid(p) or p.combat == null:
		return
	if id == "attack":
		p.combat.attack_released()
	elif id == "block":
		p.combat.block_released()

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
		get_tree().create_timer(0.12).timeout.connect(func(): Input.action_release(action))

func _set_stick(v: Vector2) -> void:
	_stick_push = v.length()
	_stick_vec = v.limit_length(1.0)
	_axis("move_left", maxf(0.0, -_stick_vec.x))
	_axis("move_right", maxf(0.0, _stick_vec.x))
	_axis("move_forward", maxf(0.0, -_stick_vec.y))
	_axis("move_back", maxf(0.0, _stick_vec.y))
	_update_sprint()
	queue_redraw()

func _update_sprint() -> void:
	var auto := Settings.auto_sprint and _stick_push > 1.25 and _stick_vec.y < -0.5
	var want := (_sprint_toggle and _stick_push > 0.2) or auto
	if want != _sprinting:
		_sprinting = want
		if want:
			Input.action_press("sprint")
		else:
			Input.action_release("sprint")

func _axis(action: String, s: float) -> void:
	if s > 0.05:
		Input.action_press(action, s)
	else:
		Input.action_release(action)

func _draw() -> void:
	var r := STICK_R * _k
	var a := Settings.touch_opacity
	if edit_mode:
		draw_rect(Rect2(Vector2.ZERO, Vector2(size.x * 0.45, size.y)), Color(1, 1, 1, 0.04))
	var origin := _stick_origin if _stick_idx != -1 else STICK_HOME * size
	var nub := origin + _stick_vec * r
	var idle := _stick_idx == -1
	draw_circle(origin, r, Color(0.05, 0.04, 0.03, (0.18 if idle else 0.35) * a))
	draw_arc(origin, r, 0, TAU, 64, Color(UiTheme.BRONZE, (0.35 if idle else 0.8) * a), 2.5, true)
	if not idle and Settings.auto_sprint:
		draw_arc(origin, r * 1.25, -PI * 0.75, -PI * 0.25, 24,
			Color(UiTheme.BRONZE_LIGHT, (0.9 if _sprinting else 0.3) * a), 4.0, true)
	draw_circle(nub, r * 0.42, Color(0.85, 0.62, 0.3, (0.3 if idle else 0.7) * a))
	draw_arc(nub, r * 0.42, 0, TAU, 40, Color(1, 0.9, 0.7, (0.4 if idle else 0.9) * a), 2.0, true)

# ------------------------------------------------------------------ editor

func _edit_input(e: InputEvent) -> void:
	var pressed := false
	var released := false
	var pos := Vector2.ZERO
	var idx := 0
	if e is InputEventScreenTouch:
		pressed = e.pressed
		released = not e.pressed
		pos = e.position
		idx = e.index
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not DisplayServer.is_touchscreen_available():
		pressed = e.pressed
		released = not e.pressed
		pos = e.position
	elif (e is InputEventScreenDrag and e.index == _drag_idx) or (e is InputEventMouseMotion and _drag_idx == 0 \
			and not DisplayServer.is_touchscreen_available()):
		if _drag_id != "":
			var b: TouchButton = buttons[_drag_id]
			b.global_position = (e.position - _drag_off).clamp(Vector2.ZERO, size - b.size)
			_consume()
		return
	else:
		return
	if pressed:
		var id := _hit(pos)
		if id != "":
			_drag_id = id
			_drag_idx = idx
			_drag_off = pos - buttons[id].global_position
			_consume()
	elif released and _drag_id != "":
		_drag_id = ""
		_drag_idx = -1
		_consume()

## Full-screen layout editor (used by the main menu and the pause menu).
static func open_editor(parent: Control) -> void:
	var layer := Control.new()
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(layer)
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.04, 0.03, 0.82)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var tcs := TouchControls.new()
	layer.add_child(tcs)
	tcs.set_edit_mode(true)
	var bar := PanelContainer.new()
	bar.anchor_left = 0.5
	bar.anchor_right = 0.5
	bar.anchor_top = 0.32
	bar.anchor_bottom = 0.32
	bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	layer.add_child(bar)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	bar.add_child(v)
	var info := UiTheme.heading("Butonları sürükleyerek yerleştir.")
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(info)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(h)
	h.add_child(UiTheme.button("Kaydet", func():
		tcs.save_layout()
		layer.queue_free(), "checkmark", true))
	h.add_child(UiTheme.button("Varsayılan", func(): tcs.reset_layout(), "arrow_rotate"))
	h.add_child(UiTheme.button("İptal", func(): layer.queue_free(), "cross"))
