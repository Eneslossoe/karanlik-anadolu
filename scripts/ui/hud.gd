extends CanvasLayer
## In-game UI.
## HUD: survival stats, compass + clock, current goal, hotbar (first 6
## inventory slots), crosshair, interaction prompt, pickup feed, hurt vignette.
## Windows: inventory (bag / crafting / skills / goals, shared storage),
## build menu, pause (multiplayer code, settings, main menu).
## Touch controls sit underneath and hide while a window is open.

const HOTBAR := 6

var root: Control
var hud_layer: Control
var win_layer: Control
var touch: TouchControls
var goals: Goals

var stat_rows := {}             ## key -> [ProgressBar, Label, Control row]
var compass: Control
var clock_label: Label
var fps_label: Label
var goal_title: Label
var goal_box: PanelContainer
var prompt_box: PanelContainer
var prompt_key: Label
var prompt_text: Label
var hot_slots := []             ## PanelContainer per hotbar slot
var feed: VBoxContainer
var vignette: TextureRect
var crosshair: Control

var dim: ColorRect
var inv_win: PanelContainer
var build_win: PanelContainer
var pause_win: PanelContainer
var settings_win: PanelContainer
var inv_tabs: TabContainer
var bag_grid: GridContainer
var store_col: VBoxContainer
var store_grid: GridContainer
var store_title: Label
var detail_box: VBoxContainer
var craft_list: VBoxContainer
var skills_box: VBoxContainer
var goals_list: VBoxContainer
var code_label: Label
var code_big: Label
var open_btn: Button
var players_label: Label

var storage_key := ""
var selected := -1
var move_from := -1
var _last_health := -1.0
var _hurt := 0.0
var _goal_t := 0.0
var _feed_items := {}           ## item id -> [pill, count, time]
var _goal_first := true        ## first check after loading: no announcements

class StatIcon extends Control:
	var kind := ""
	var color := Color.WHITE
	func _draw() -> void:
		var s := size
		var c := s * 0.5
		var r := minf(s.x, s.y) * 0.5
		match kind:
			"health":
				draw_circle(c + Vector2(-r * 0.36, -r * 0.18), r * 0.42, color)
				draw_circle(c + Vector2(r * 0.36, -r * 0.18), r * 0.42, color)
				draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.8, -r * 0.05),
					c + Vector2(r * 0.8, -r * 0.05), c + Vector2(0, r * 0.85)]), color)
			"hunger":
				draw_circle(c + Vector2(-r * 0.2, -r * 0.2), r * 0.55, color)
				draw_line(c + Vector2(r * 0.1, r * 0.1), c + Vector2(r * 0.75, r * 0.75), color, r * 0.28)
				draw_circle(c + Vector2(r * 0.8, r * 0.62), r * 0.16, color)
				draw_circle(c + Vector2(r * 0.62, r * 0.8), r * 0.16, color)
			"thirst":
				draw_circle(c + Vector2(0, r * 0.25), r * 0.55, color)
				draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.5, r * 0.05),
					c + Vector2(r * 0.5, r * 0.05), c + Vector2(0, -r * 0.9)]), color)
			"stamina":
				draw_colored_polygon(PackedVector2Array([c + Vector2(r * 0.2, -r * 0.95),
					c + Vector2(-r * 0.55, r * 0.15), c + Vector2(-r * 0.02, r * 0.15),
					c + Vector2(-r * 0.25, r * 0.95), c + Vector2(r * 0.55, -r * 0.2),
					c + Vector2(r * 0.03, -r * 0.2)]), color)
			"sun":
				draw_circle(c, r * 0.45, color)
				for i in 8:
					var a := i * TAU / 8.0
					draw_line(c + Vector2.from_angle(a) * r * 0.62, c + Vector2.from_angle(a) * r * 0.92, color, 2.0)
			"moon":
				draw_circle(c, r * 0.7, color)
				draw_circle(c + Vector2(r * 0.35, -r * 0.2), r * 0.6, Color(0.08, 0.07, 0.06, 1.0))
			"goal":
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r * 0.8), c + Vector2(r * 0.8, 0),
					c + Vector2(0, r * 0.8), c + Vector2(-r * 0.8, 0)]), color)

class Compass extends Control:
	var markers := []           ## [world position, color, label]
	func _process(_d: float) -> void:
		queue_redraw()
	func _draw() -> void:
		var cam := get_viewport().get_camera_3d()
		if cam == null:
			return
		var w := size.x
		var h := size.y
		draw_style_box(UiTheme.pill_box(), Rect2(Vector2.ZERO, size))
		var fwd := -cam.global_basis.z
		var heading := atan2(fwd.x, -fwd.z)
		var fov := deg_to_rad(150.0)
		var font := UiTheme.bold()
		var names := {0: tr("K"), 45: tr("KD"), 90: tr("D"), 135: tr("GD"), 180: tr("G"), 225: tr("GB"),
			270: tr("B"), 315: tr("KB")}
		for deg in range(0, 360, 15):
			var rel := wrapf(deg_to_rad(deg) - heading, -PI, PI)
			if absf(rel) > fov * 0.5:
				continue
			var x := w * 0.5 + rel / (fov * 0.5) * (w * 0.5 - 18)
			var fade := 1.0 - absf(rel) / (fov * 0.5)
			if names.has(deg):
				var t: String = names[deg]
				var major := deg % 90 == 0
				var fs := 20 if major else 15
				var tw := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				var col := (UiTheme.BRONZE_LIGHT if deg == 0 else UiTheme.TEXT) if major else UiTheme.TEXT_DIM
				draw_string(font, Vector2(x - tw * 0.5, h * 0.5 + fs * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
					Color(col, 0.35 + 0.65 * fade))
			else:
				draw_line(Vector2(x, h * 0.32), Vector2(x, h * 0.68), Color(UiTheme.TEXT_DIM, 0.6 * fade), 1.5)
		for m in markers:
			var d: Vector3 = m[0] - cam.global_position
			var rel := wrapf(atan2(d.x, -d.z) - heading, -PI, PI)
			var x := w * 0.5 + clampf(rel / (fov * 0.5), -1.0, 1.0) * (w * 0.5 - 18)
			var col: Color = m[1]
			draw_colored_polygon(PackedVector2Array([Vector2(x, h - 4), Vector2(x - 7, h - 14), Vector2(x + 7, h - 14)]), col)
			draw_circle(Vector2(x, 7), 4.0, col)
		draw_line(Vector2(w * 0.5, 2), Vector2(w * 0.5, 9), UiTheme.BRONZE_LIGHT, 2.0)

class Crosshair extends Control:
	var active := false
	func _process(_d: float) -> void:
		queue_redraw()
	func _draw() -> void:
		var c := size * 0.5
		draw_circle(c, 2.5, Color(1, 1, 1, 0.9))
		if active:
			draw_arc(c, 13, 0, TAU, 32, Color(UiTheme.BRONZE_LIGHT, 0.95), 2.0, true)

func _ready() -> void:
	layer = 10
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiTheme.get_theme()
	add_child(root)
	goals = Goals.new(Net.world_name)
	goals.completed.connect(_on_goal_done)
	_build_vignette()
	if Settings.use_touch_ui():
		touch = TouchControls.new()
		touch.hud = self
		root.add_child(touch)
	hud_layer = Control.new()
	hud_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hud_layer)
	win_layer = Control.new()
	win_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	win_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(win_layer)
	_apply_safe_area()
	get_viewport().size_changed.connect(_apply_safe_area)
	_build_stats()
	_build_top()
	_build_bottom()
	_build_windows()
	Game.notify.connect(_toast)
	Game.item_gained.connect(_on_gain)
	Game.player_down.connect(_on_player_down)
	Game.world.inventory_changed.connect(func(_k): _refresh_all())
	Game.world.skills_changed.connect(func(): _refresh_skills())
	_refresh_hotbar()
	_update_mouse()
	if Settings.is_mobile():
		DisplayServer.screen_set_keep_on(true)

func _exit_tree() -> void:
	if Settings.is_mobile():
		DisplayServer.screen_set_keep_on(false)

## Keep the HUD clear of notches / rounded corners on phones.
func _apply_safe_area() -> void:
	var vs := root.get_viewport_rect().size
	var ss := Vector2(DisplayServer.screen_get_size())
	var m := Vector4(24, 16, 24, 16)    # left, top, right, bottom
	if Settings.is_mobile() and ss.x > 0:
		var sa := DisplayServer.get_display_safe_area()
		var k := vs.x / ss.x
		m.x = maxf(m.x, sa.position.x * k + 8)
		m.y = maxf(m.y, sa.position.y * k + 6)
		m.z = maxf(m.z, (ss.x - sa.end.x) * k + 8)
		m.w = maxf(m.w, (ss.y - sa.end.y) * k + 6)
	for l in [hud_layer]:
		l.offset_left = m.x
		l.offset_top = m.y
		l.offset_right = -m.z
		l.offset_bottom = -m.w

# ------------------------------------------------------------------ HUD

func _build_vignette() -> void:
	vignette = TextureRect.new()
	var gt := GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.05, 1.05)
	var g := Gradient.new()
	g.set_color(0, Color(0.6, 0.0, 0.0, 0.0))
	g.set_color(1, Color(0.6, 0.0, 0.0, 0.85))
	g.add_point(0.55, Color(0.6, 0.0, 0.0, 0.0))
	gt.gradient = g
	vignette.texture = gt
	vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vignette.stretch_mode = TextureRect.STRETCH_SCALE
	vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vignette.modulate.a = 0.0
	root.add_child(vignette)

func _build_stats() -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.PANEL_SOFT, Color(0.42, 0.3, 0.16, 0.45), 1, 10, 12))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 7)
	panel.add_child(v)
	var big := UiTheme.touch()
	for k in [["health", Color(0.86, 0.22, 0.2)], ["hunger", Color(0.9, 0.6, 0.22)],
			["thirst", Color(0.3, 0.62, 0.95)], ["stamina", Color(0.88, 0.86, 0.6)]]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var ic := StatIcon.new()
		ic.kind = k[0]
		ic.color = k[1]
		ic.custom_minimum_size = Vector2(24, 24) if big else Vector2(20, 20)
		row.add_child(ic)
		var pb := ProgressBar.new()
		pb.custom_minimum_size = Vector2(210 if big else 180, 14 if big else 12)
		pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pb.show_percentage = false
		var fill := StyleBoxFlat.new()
		fill.bg_color = k[1]
		fill.set_corner_radius_all(7)
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0, 0, 0, 0.5)
		bg.set_corner_radius_all(7)
		pb.add_theme_stylebox_override("fill", fill)
		pb.add_theme_stylebox_override("background", bg)
		row.add_child(pb)
		var val := Label.new()
		val.custom_minimum_size.x = 34
		val.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		val.add_theme_font_size_override("font_size", 15 if big else 13)
		val.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
		row.add_child(val)
		v.add_child(row)
		stat_rows[k[0]] = [pb, val, row]
	# Current goal, under the stats.
	goal_box = PanelContainer.new()
	goal_box.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.PANEL_SOFT, Color(0.42, 0.3, 0.16, 0.45), 1, 8, 12))
	goal_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	goal_box.position = Vector2(0, 170 if big else 150)
	hud_layer.add_child(goal_box)
	var gh := HBoxContainer.new()
	gh.add_theme_constant_override("separation", 10)
	goal_box.add_child(gh)
	var gi := StatIcon.new()
	gi.kind = "goal"
	gi.color = UiTheme.BRONZE
	gi.custom_minimum_size = Vector2(16, 16)
	gi.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gh.add_child(gi)
	var gv := VBoxContainer.new()
	gv.add_theme_constant_override("separation", 0)
	gh.add_child(gv)
	var gl := Label.new()
	gl.text = "HEDEF"
	gl.add_theme_font_override("font", UiTheme.bold())
	gl.add_theme_font_size_override("font_size", 12)
	gl.add_theme_color_override("font_color", UiTheme.BRONZE)
	gv.add_child(gl)
	goal_title = Label.new()
	goal_title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	goal_title.add_theme_font_size_override("font_size", 17 if big else 15)
	gv.add_child(goal_title)
	# Pickup / message feed below the goal.
	feed = VBoxContainer.new()
	feed.position = Vector2(0, goal_box.position.y + 70)
	feed.add_theme_constant_override("separation", 6)
	feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(feed)

func _build_top() -> void:
	var top := VBoxContainer.new()
	top.anchor_left = 0.5
	top.anchor_right = 0.5
	top.grow_horizontal = Control.GROW_DIRECTION_BOTH
	top.add_theme_constant_override("separation", 6)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(top)
	compass = Compass.new()
	compass.custom_minimum_size = Vector2(460 if UiTheme.touch() else 520, 40)
	compass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(compass)
	var cp := PanelContainer.new()
	cp.add_theme_stylebox_override("panel", UiTheme.pill_box())
	cp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(cp)
	var ch := HBoxContainer.new()
	ch.add_theme_constant_override("separation", 8)
	cp.add_child(ch)
	var sun := StatIcon.new()
	sun.name = "SunIcon"
	sun.kind = "sun"
	sun.color = Color(1.0, 0.82, 0.4)
	sun.custom_minimum_size = Vector2(18, 18)
	sun.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ch.add_child(sun)
	clock_label = Label.new()
	clock_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	clock_label.add_theme_font_size_override("font_size", 15)
	ch.add_child(clock_label)
	fps_label = Label.new()
	fps_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	fps_label.add_theme_font_size_override("font_size", 13)
	fps_label.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	ch.add_child(fps_label)
	compass.markers = [[Vector3(TerrainGen.SETTLEMENT.x, 0, TerrainGen.SETTLEMENT.y), UiTheme.BRONZE_LIGHT, "home"]]
	crosshair = Crosshair.new()
	crosshair.set_anchors_preset(Control.PRESET_CENTER)
	crosshair.custom_minimum_size = Vector2(32, 32)
	crosshair.offset_left = -16
	crosshair.offset_top = -16
	crosshair.offset_right = 16
	crosshair.offset_bottom = 16
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(crosshair)
	root.move_child(crosshair, 1)

func _build_bottom() -> void:
	var big := UiTheme.touch()
	var col := VBoxContainer.new()
	col.anchor_left = 0.5
	col.anchor_right = 0.5
	col.anchor_top = 1.0
	col.anchor_bottom = 1.0
	col.grow_horizontal = Control.GROW_DIRECTION_BOTH
	col.grow_vertical = Control.GROW_DIRECTION_BEGIN
	col.alignment = BoxContainer.ALIGNMENT_END
	col.add_theme_constant_override("separation", 12)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(col)
	# Interaction prompt pill (tap = interact on touch screens).
	prompt_box = PanelContainer.new()
	prompt_box.add_theme_stylebox_override("panel", UiTheme.pill_box(Color(0.06, 0.05, 0.04, 0.78), UiTheme.BRONZE_DARK))
	prompt_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	prompt_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt_box.visible = false
	col.add_child(prompt_box)
	var ph := HBoxContainer.new()
	ph.add_theme_constant_override("separation", 10)
	prompt_box.add_child(ph)
	if big:
		ph.add_child(UiTheme.icon_rect(UiTheme.icon("hand"), 26, UiTheme.BRONZE_LIGHT))
	prompt_key = Label.new()
	prompt_key.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	prompt_key.add_theme_font_override("font", UiTheme.bold())
	prompt_key.add_theme_font_size_override("font_size", 15)
	prompt_key.add_theme_color_override("font_color", Color(0.1, 0.07, 0.04))
	var kb := UiTheme.box(UiTheme.BRONZE_LIGHT, UiTheme.BRONZE_LIGHT, 0, 2, 6)
	kb.content_margin_left = 8
	kb.content_margin_right = 8
	prompt_key.add_theme_stylebox_override("normal", kb)
	prompt_key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ph.add_child(prompt_key)
	prompt_text = Label.new()
	prompt_text.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	prompt_text.add_theme_font_size_override("font_size", 20 if big else 18)
	ph.add_child(prompt_text)
	# Hotbar.
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	hb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(hb)
	var sz := 84.0 if big else 70.0
	for i in HOTBAR:
		var slot := _slot_view({}, sz, str(i + 1) if not big else "")
		slot.mouse_filter = Control.MOUSE_FILTER_STOP if not big else Control.MOUSE_FILTER_IGNORE
		var idx := i
		if not big:
			slot.gui_input.connect(func(e):
				if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
					_hotbar_use(idx))
		hb.add_child(slot)
		hot_slots.append(slot)
		if touch:
			touch.extra_targets.append([slot, func(_p): _hotbar_use(idx)])
	if touch:
		touch.extra_targets.append([prompt_box, func(_p):
			if Game.local_player:
				Game.local_player.interact()])

## Item slot visual: icon, count badge, optional hotkey number.
func _slot_view(s: Dictionary, sz: float, hotkey := "", highlight := false) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(sz, sz)
	var border := UiTheme.BRONZE_LIGHT if highlight else Color(0.4, 0.29, 0.16, 0.8)
	var st := UiTheme.box(UiTheme.SLOT if not highlight else Color(0.3, 0.2, 0.1, 0.95), border, 2 if highlight else 1, 0, 10)
	st.set_content_margin_all(4)
	p.add_theme_stylebox_override("panel", st)
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(holder)
	_fill_slot(p, s, hotkey, highlight)
	return p

func _fill_slot(p: PanelContainer, s: Dictionary, hotkey := "", highlight := false) -> void:
	var holder: Control = p.get_child(0)
	for c in holder.get_children():
		c.queue_free()
	var border := UiTheme.BRONZE_LIGHT if highlight else Color(0.4, 0.29, 0.16, 0.8)
	var st: StyleBoxFlat = p.get_theme_stylebox("panel")
	st.border_color = border
	st.set_border_width_all(2 if highlight else 1)
	st.bg_color = UiTheme.SLOT if not highlight else Color(0.3, 0.2, 0.1, 0.95)
	if not s.is_empty():
		var tex := ItemDB.icon(s.id)
		if tex:
			var ir := UiTheme.icon_rect(tex, 0)
			ir.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			ir.offset_left = 2
			ir.offset_top = 2
			ir.offset_right = -2
			ir.offset_bottom = -2
			holder.add_child(ir)
		else:
			var l := Label.new()
			l.text = ItemDB.item_name(s.id)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			l.add_theme_font_size_override("font_size", 12)
			holder.add_child(l)
		if int(s.n) > 1:
			var n := UiTheme.outlined(Label.new(), 15)
			n.text = str(s.n)
			n.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			n.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
			n.grow_horizontal = Control.GROW_DIRECTION_BEGIN
			n.grow_vertical = Control.GROW_DIRECTION_BEGIN
			n.offset_right = -3
			n.offset_bottom = 0
			holder.add_child(n)
	if hotkey != "":
		var k := Label.new()
		k.text = hotkey
		k.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		k.add_theme_font_size_override("font_size", 12)
		k.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
		k.position = Vector2(3, -2)
		holder.add_child(k)

func _refresh_hotbar() -> void:
	var inv: Inventory = Game.world.my_inventory() if Game.world else null
	if inv == null:
		return
	var p = Game.local_player
	var held: String = p.held if p and is_instance_valid(p) else ""
	for i in HOTBAR:
		var s: Dictionary = inv.slots[i] if i < inv.size else {}
		var hl: bool = not s.is_empty() and s.id == held and held != ""
		_fill_slot(hot_slots[i], s, str(i + 1) if not UiTheme.touch() else "", hl)

func _hotbar_use(i: int) -> void:
	var w: World = Game.world
	var inv: Inventory = w.my_inventory()
	if inv == null or i >= inv.size:
		return
	var s: Dictionary = inv.slots[i]
	if s.is_empty():
		return
	if ItemDB.is_food(s.id):
		w._to_server("request_use", [s.id])
	elif ItemDB.is_equippable(s.id) and Game.local_player:
		Game.local_player.equip(s.id)
		_refresh_hotbar()

func _on_player_down(cause: String) -> void:
	var c := ColorRect.new()
	c.color = Color(0.08, 0.0, 0.0, 1.0)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.modulate.a = 0.0
	root.add_child(c)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	v.grow_horizontal = Control.GROW_DIRECTION_BOTH
	v.grow_vertical = Control.GROW_DIRECTION_BOTH
	v.add_theme_constant_override("separation", 10)
	c.add_child(v)
	var t := UiTheme.title("BAYILDIN", 64)
	t.add_theme_color_override("font_color", Color(0.9, 0.3, 0.25))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	for line in [cause, "Doğma noktasında uyandın."]:
		if line == "":
			continue
		var l := Label.new()
		l.text = tr(line)
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	var tw := c.create_tween()
	tw.tween_property(c, "modulate:a", 1.0, 0.35)
	tw.tween_interval(1.8)
	tw.tween_property(c, "modulate:a", 0.0, 1.2)
	tw.tween_callback(c.queue_free)

# ------------------------------------------------------------------ feed

func _toast(text: String) -> void:
	_feed_pill(text, null)

func _on_gain(id: String, n: int) -> void:
	goals.on_gain(id, n)
	var now := Time.get_ticks_msec() / 1000.0
	if _feed_items.has(id) and is_instance_valid(_feed_items[id][0]) and now - _feed_items[id][2] < 2.5:
		var e: Array = _feed_items[id]
		e[1] += n
		e[2] = now
		var lbl: Label = e[0].get_meta("label")
		lbl.text = "+%d  %s" % [e[1], ItemDB.item_name(id)]
		_fade_later(e[0], true)
		return
	var pill := _feed_pill("+%d  %s" % [n, ItemDB.item_name(id)], ItemDB.icon(id))
	_feed_items[id] = [pill, n, now]

func _feed_pill(text: String, tex: Texture2D) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiTheme.pill_box(Color(0.06, 0.05, 0.04, 0.72)))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	p.add_child(h)
	if tex:
		h.add_child(UiTheme.icon_rect(tex, 30))
	var l := Label.new()
	l.text = text
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.add_theme_font_size_override("font_size", 17 if UiTheme.touch() else 15)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	h.add_child(l)
	p.set_meta("label", l)
	feed.add_child(p)
	while feed.get_child_count() > 5:
		feed.get_child(0).free()
	_fade_later(p, false)
	return p

func _fade_later(p: Control, reset: bool) -> void:
	if p.has_meta("tween"):
		var old: Tween = p.get_meta("tween")
		if old and old.is_valid():
			old.kill()
	p.modulate.a = 1.0
	var tw := p.create_tween()
	tw.tween_interval(3.2)
	tw.tween_property(p, "modulate:a", 0.0, 0.7)
	tw.tween_callback(p.queue_free)
	p.set_meta("tween", tw)

func _on_goal_done(title: String) -> void:
	_feed_pill(tr("Hedef tamamlandı: %s") % title, UiTheme.icon("star"))
	Sfx.play("craft")
	if goals.current().is_empty():
		_feed_pill(tr("Bütün hedefler tamam! Artık Anadolu'da hayatta kalabilirsin."), UiTheme.icon("star"))

# ------------------------------------------------------------------ windows

func _build_windows() -> void:
	dim = ColorRect.new()
	dim.color = Color(0.02, 0.015, 0.01, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.visible = false
	dim.gui_input.connect(func(e):
		if (e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed):
			close_panels())
	win_layer.add_child(dim)
	_build_inventory()
	_build_build_menu()
	_build_pause()
	_build_settings()

func _window(title: String, icon_name: String, frac: Rect2) -> Array:
	var w := PanelContainer.new()
	w.anchor_left = frac.position.x
	w.anchor_top = frac.position.y
	w.anchor_right = frac.end.x
	w.anchor_bottom = frac.end.y
	w.visible = false
	win_layer.add_child(w)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	w.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	v.add_child(head)
	if icon_name != "":
		head.add_child(UiTheme.icon_rect(UiTheme.icon(icon_name), 30, UiTheme.BRONZE))
	var t := UiTheme.title(title, 28)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(t)
	var close := Button.new()
	close.icon = UiTheme.icon("cross")
	close.expand_icon = true
	close.custom_minimum_size = Vector2(56, 56) if UiTheme.touch() else Vector2(44, 44)
	close.focus_mode = Control.FOCUS_NONE
	close.add_theme_constant_override("icon_max_width", 22)
	close.pressed.connect(close_panels)
	head.add_child(close)
	var sep := HSeparator.new()
	sep.add_theme_stylebox_override("separator", _line_style())
	v.add_child(sep)
	return [w, v]

func _line_style() -> StyleBoxLine:
	var l := StyleBoxLine.new()
	l.color = Color(0.45, 0.32, 0.17, 0.5)
	l.thickness = 1
	return l

func _frac(touch_r: Rect2, pc_r: Rect2) -> Rect2:
	return touch_r if UiTheme.touch() else pc_r

func _build_inventory() -> void:
	var r := _window("Envanter", "menuGrid", _frac(Rect2(0.03, 0.04, 0.94, 0.92), Rect2(0.1, 0.08, 0.8, 0.84)))
	inv_win = r[0]
	inv_tabs = TabContainer.new()
	inv_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	r[1].add_child(inv_tabs)
	# Bag
	var bag := HBoxContainer.new()
	bag.name = "Çanta"
	bag.add_theme_constant_override("separation", 20)
	inv_tabs.add_child(bag)
	var gscroll := ScrollContainer.new()
	gscroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	gscroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bag.add_child(gscroll)
	var gv := VBoxContainer.new()
	gv.add_theme_constant_override("separation", 10)
	gscroll.add_child(gv)
	gv.add_child(UiTheme.dim("İlk 6 yuva kısayol çubuğudur."))
	bag_grid = GridContainer.new()
	bag_grid.columns = 8
	bag_grid.add_theme_constant_override("h_separation", 8)
	bag_grid.add_theme_constant_override("v_separation", 8)
	gv.add_child(bag_grid)
	store_col = VBoxContainer.new()
	store_col.add_theme_constant_override("separation", 10)
	store_title = UiTheme.heading("Ortak Depo")
	store_col.add_child(store_title)
	store_col.add_child(UiTheme.dim("Dokun: eşyayı aktar"))
	store_grid = GridContainer.new()
	store_grid.columns = 5
	store_grid.add_theme_constant_override("h_separation", 8)
	store_grid.add_theme_constant_override("v_separation", 8)
	var sscroll := ScrollContainer.new()
	sscroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sscroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sscroll.add_child(store_grid)
	store_col.add_child(sscroll)
	bag.add_child(store_col)
	var dp := PanelContainer.new()
	dp.add_theme_stylebox_override("panel", UiTheme.box(Color(0, 0, 0, 0.25), Color(0.4, 0.29, 0.16, 0.5), 1, 14, 12))
	dp.custom_minimum_size.x = 330 if UiTheme.touch() else 300
	bag.add_child(dp)
	detail_box = VBoxContainer.new()
	detail_box.add_theme_constant_override("separation", 10)
	dp.add_child(detail_box)
	# Crafting
	var cs := ScrollContainer.new()
	cs.name = "Üretim"
	cs.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	inv_tabs.add_child(cs)
	craft_list = VBoxContainer.new()
	craft_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	craft_list.add_theme_constant_override("separation", 8)
	cs.add_child(craft_list)
	# Skills
	var ss := ScrollContainer.new()
	ss.name = "Beceriler"
	ss.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	inv_tabs.add_child(ss)
	skills_box = VBoxContainer.new()
	skills_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	skills_box.add_theme_constant_override("separation", 12)
	ss.add_child(skills_box)
	# Goals
	var gs := ScrollContainer.new()
	gs.name = "Hedefler"
	gs.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	inv_tabs.add_child(gs)
	goals_list = VBoxContainer.new()
	goals_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	goals_list.add_theme_constant_override("separation", 8)
	gs.add_child(goals_list)
	for i in inv_tabs.get_tab_count():
		inv_tabs.set_tab_title(i, tr(inv_tabs.get_child(i).name))
	inv_tabs.tab_changed.connect(func(_t): _refresh_all())

func _refresh_all() -> void:
	_refresh_hotbar()
	if inv_win == null or not inv_win.visible:
		return
	match inv_tabs.current_tab:
		0: _refresh_bag()
		1: _refresh_craft()
		2: _refresh_skills()
		3: _refresh_goals()

func _refresh_bag() -> void:
	var w: World = Game.world
	var inv: Inventory = w.my_inventory()
	for c in bag_grid.get_children():
		c.queue_free()
	var sz := 88.0 if UiTheme.touch() else 74.0
	if inv:
		bag_grid.columns = 8 if root.get_viewport_rect().size.x / root.get_viewport_rect().size.y > 1.9 else 6
		for i in inv.size:
			var idx := i
			var hl := i == selected or i == move_from
			var slot := _slot_view(inv.slots[i], sz, str(i + 1) if i < HOTBAR else "", hl)
			if i < HOTBAR and not hl:
				var st: StyleBoxFlat = slot.get_theme_stylebox("panel")
				st.bg_color = Color(0.2, 0.15, 0.1, 0.95)
			_clickable(slot, func(): _on_bag_slot(idx))
			bag_grid.add_child(slot)
	for c in store_grid.get_children():
		c.queue_free()
	store_col.visible = storage_key != ""
	if storage_key != "" and w.inventories.has(storage_key):
		var st: Inventory = w.inventories[storage_key]
		for i in st.size:
			var idx := i
			var slot := _slot_view(st.slots[i], sz)
			_clickable(slot, func():
				w._to_server("request_transfer", [storage_key, idx, w.inv_key(Game.my_id())]))
			store_grid.add_child(slot)
	_refresh_detail()

func _clickable(c: Control, cb: Callable) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	c.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			cb.call())

func _on_bag_slot(i: int) -> void:
	var w: World = Game.world
	var inv: Inventory = w.my_inventory()
	if move_from >= 0:
		w._to_server("request_swap", [move_from, i])
		move_from = -1
		selected = i
		_refresh_bag()
		return
	if storage_key != "" and not inv.slots[i].is_empty():
		w._to_server("request_transfer", [w.inv_key(Game.my_id()), i, storage_key])
		return
	selected = i if selected != i else -1
	_refresh_bag()

func _refresh_detail() -> void:
	for c in detail_box.get_children():
		c.queue_free()
	var inv: Inventory = Game.world.my_inventory()
	if move_from >= 0:
		detail_box.add_child(UiTheme.heading("Taşı"))
		detail_box.add_child(UiTheme.dim("Hedef yuvaya dokun."))
		detail_box.add_child(UiTheme.button("İptal", func():
			move_from = -1
			_refresh_bag(), "cross"))
		return
	if inv == null or selected < 0 or selected >= inv.size or inv.slots[selected].is_empty():
		detail_box.add_child(UiTheme.dim("Ayrıntılar için bir eşyaya dokun."))
		return
	var s: Dictionary = inv.slots[selected]
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	detail_box.add_child(top)
	top.add_child(UiTheme.icon_rect(ItemDB.icon(s.id), 84))
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(tv)
	var nm := UiTheme.heading(ItemDB.item_name(s.id))
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tv.add_child(nm)
	tv.add_child(UiTheme.dim("x%d" % s.n))
	for line in ItemDB.describe(s.id):
		var l := Label.new()
		l.text = "•  " + line
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		detail_box.add_child(l)
	var w: World = Game.world
	var id: String = s.id
	if ItemDB.is_food(id):
		var verb := "İç" if id == "water_skin" else "Ye"
		detail_box.add_child(UiTheme.button(verb, func(): w._to_server("request_use", [id]), "checkmark", true))
	if ItemDB.is_equippable(id) and Game.local_player:
		var eq: bool = Game.local_player.equip_pref == id
		detail_box.add_child(UiTheme.button("Bırak" if eq else "Kuşan", func():
			Game.local_player.equip("" if eq else id)
			_refresh_bag(), "sword", not eq))
	var sel := selected
	detail_box.add_child(UiTheme.button("Taşı", func():
		move_from = sel
		_refresh_bag(), "arrow_rotate"))

func _refresh_craft() -> void:
	for c in craft_list.get_children():
		c.queue_free()
	var w: World = Game.world
	var inv: Inventory = w.my_inventory()
	var at_fire: bool = Game.local_player != null and w.near_lit_fire(Game.local_player.global_position, 4.0)
	for r in ItemDB.RECIPES:
		var rc: Dictionary = ItemDB.RECIPES[r]
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", UiTheme.box(Color(0, 0, 0, 0.22), Color(0.4, 0.29, 0.16, 0.45), 1, 10, 12))
		craft_list.add_child(row)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 14)
		row.add_child(h)
		h.add_child(UiTheme.icon_rect(ItemDB.icon(r), 64 if UiTheme.touch() else 54))
		var mid := VBoxContainer.new()
		mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(mid)
		var name_l := Label.new()
		name_l.text = ItemDB.item_name(r) + ("  x%d" % rc.out if int(rc.out) > 1 else "")
		name_l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		name_l.add_theme_font_override("font", UiTheme.bold())
		mid.add_child(name_l)
		var chips := HFlowContainer.new()
		chips.add_theme_constant_override("h_separation", 12)
		mid.add_child(chips)
		var ok := inv != null and inv.has_all(rc.cost)
		for k in rc.cost:
			var have := inv.count(k) if inv else 0
			var ch := HBoxContainer.new()
			ch.add_theme_constant_override("separation", 4)
			ch.add_child(UiTheme.icon_rect(ItemDB.icon(k), 26))
			var cl := Label.new()
			cl.text = "%d/%d" % [have, rc.cost[k]]
			cl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			cl.add_theme_font_size_override("font_size", 15)
			cl.add_theme_color_override("font_color", UiTheme.GOOD if have >= int(rc.cost[k]) else UiTheme.BAD)
			ch.add_child(cl)
			chips.add_child(ch)
		if rc.get("needs", "") == "fire":
			var fl := Label.new()
			fl.text = tr("(ateş başında)")
			fl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			fl.add_theme_font_size_override("font_size", 15)
			fl.add_theme_color_override("font_color", UiTheme.GOOD if at_fire else UiTheme.BAD)
			chips.add_child(fl)
			ok = ok and at_fire
		var b := UiTheme.button("Üret", func(): w._to_server("request_craft", [r]), "", true)
		b.disabled = not ok
		b.custom_minimum_size.x = 130
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(b)

func _refresh_skills() -> void:
	if skills_box == null:
		return
	for c in skills_box.get_children():
		c.queue_free()
	var w: World = Game.world
	for k in Skills.SKILLS:
		var xp := float(w.my_skills.get(k, 0.0))
		var lv := Skills.level(w.my_skills, k)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		var n := Label.new()
		n.text = Skills.SKILLS[k]
		n.custom_minimum_size.x = 200
		row.add_child(n)
		var pb := ProgressBar.new()
		pb.show_percentage = false
		pb.custom_minimum_size = Vector2(260, 12)
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pb.value = 100.0 if lv >= Skills.MAX_LEVEL else fmod(xp, Skills.XP_PER_LEVEL) / Skills.XP_PER_LEVEL * 100.0
		var fill := StyleBoxFlat.new()
		fill.bg_color = UiTheme.BRONZE
		fill.set_corner_radius_all(6)
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0, 0, 0, 0.45)
		bg.set_corner_radius_all(6)
		pb.add_theme_stylebox_override("fill", fill)
		pb.add_theme_stylebox_override("background", bg)
		row.add_child(pb)
		var l := Label.new()
		l.text = tr("Seviye %d") % lv
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		l.custom_minimum_size.x = 110
		l.add_theme_color_override("font_color", UiTheme.BRONZE_LIGHT)
		row.add_child(l)
		skills_box.add_child(row)
	skills_box.add_child(UiTheme.dim("Beceriler kullandıkça gelişir: toplama verimi, avlanma ve dövüş hasarı artar."))

func _refresh_goals() -> void:
	for c in goals_list.get_children():
		c.queue_free()
	var inv: Inventory = Game.world.my_inventory()
	var cur := goals.current()
	for g in Goals.LIST:
		var pr := goals.progress(g, inv, Game.world)
		var done: bool = goals.done.has(g[0])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var ic := UiTheme.icon_rect(UiTheme.icon("checkmark" if done else "star"), 26,
			UiTheme.GOOD if done else (UiTheme.BRONZE_LIGHT if g == cur else UiTheme.TEXT_DIM))
		row.add_child(ic)
		var l := Label.new()
		l.text = tr(g[1]) + ("" if done else "  (%d/%d)" % [pr.x, pr.y])
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		l.add_theme_color_override("font_color", UiTheme.TEXT_DIM if done else (UiTheme.BRONZE_LIGHT if g == cur else UiTheme.TEXT))
		row.add_child(l)
		goals_list.add_child(row)

func _build_build_menu() -> void:
	var r := _window("İnşa", "wrench", _frac(Rect2(0.12, 0.16, 0.76, 0.68), Rect2(0.2, 0.2, 0.6, 0.6)))
	build_win = r[0]
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.name = "Cards"
	r[1].add_child(h)

func _refresh_build() -> void:
	var h: HBoxContainer = build_win.get_child(0).get_node("Cards")
	for c in h.get_children():
		c.queue_free()
	var inv: Inventory = Game.world.my_inventory()
	for k in ItemDB.BUILDABLES:
		var d: Dictionary = ItemDB.BUILDABLES[k]
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UiTheme.box(Color(0, 0, 0, 0.25), Color(0.4, 0.29, 0.16, 0.5), 1, 14, 14))
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(card)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 10)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		card.add_child(v)
		var ic := UiTheme.icon_rect(ItemDB.icon(k), 150 if UiTheme.touch() else 128)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(ic)
		var t := UiTheme.heading(tr(d.name))
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(t)
		var chips := HFlowContainer.new()
		chips.alignment = FlowContainer.ALIGNMENT_CENTER
		chips.add_theme_constant_override("h_separation", 10)
		v.add_child(chips)
		for c in d.cost:
			var have := inv.count(c) if inv else 0
			var ch := HBoxContainer.new()
			ch.add_child(UiTheme.icon_rect(ItemDB.icon(c), 26))
			var cl := Label.new()
			cl.text = "%d/%d" % [have, d.cost[c]]
			cl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			cl.add_theme_font_size_override("font_size", 15)
			cl.add_theme_color_override("font_color", UiTheme.GOOD if have >= int(d.cost[c]) else UiTheme.BAD)
			ch.add_child(cl)
			chips.add_child(ch)
		var b := UiTheme.button("Yerleştir", func():
			close_panels()
			if Game.local_player:
				Game.local_player.start_build(k), "", true)
		b.disabled = inv == null or not inv.has_all(d.cost)
		v.add_child(b)

func _build_pause() -> void:
	var r := _window("Duraklatıldı", "pause", _frac(Rect2(0.15, 0.14, 0.7, 0.72), Rect2(0.24, 0.17, 0.52, 0.66)))
	pause_win = r[0]
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 22)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	r[1].add_child(h)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 12)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(left)
	left.add_child(UiTheme.button("Devam", close_panels, "right", true))
	var save := UiTheme.button("Dünyayı Kaydet", func():
		Game.world.save_now(), "save")
	save.disabled = not Game.is_server()
	left.add_child(save)
	left.add_child(UiTheme.button("Ayarlar", func(): _open(settings_win), "cog"))
	left.add_child(UiTheme.dim("Oyun duraklatılınca da dünya çalışmaya devam eder."))
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(sp)
	left.add_child(UiTheme.button(tr("Ana Menüye Dön") + (tr(" (kaydeder)") if Game.is_server() else ""), func():
		get_tree().root.get_node("Main").return_to_menu(), "exitLeft"))
	# Multiplayer card.
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiTheme.box(Color(0, 0, 0, 0.25), Color(0.4, 0.29, 0.16, 0.5), 1, 14, 12))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(card)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 10)
	card.add_child(cv)
	var ch := HBoxContainer.new()
	ch.add_theme_constant_override("separation", 10)
	ch.add_child(UiTheme.icon_rect(UiTheme.icon("multiplayer"), 28, UiTheme.BRONZE))
	ch.add_child(UiTheme.heading("Çok Oyunculu"))
	cv.add_child(ch)
	code_label = UiTheme.dim("")
	code_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	cv.add_child(code_label)
	code_big = UiTheme.title("", 44)
	code_big.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	code_big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(code_big)
	open_btn = UiTheme.button("Çok oyunculuya aç (aynı ağ)", func():
		Net.set_open(true)
		_refresh_code(), "multiplayer", true)
	cv.add_child(open_btn)
	players_label = Label.new()
	players_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	players_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cv.add_child(players_label)

func _refresh_code() -> void:
	if code_label == null:
		return
	open_btn.visible = Game.is_server() and not Net.open
	code_big.visible = Game.is_server() and Net.open
	if Game.is_server() and Net.open:
		code_label.text = tr("Arkadaşların aynı Wi-Fi'da Çok Oyunculu > Katıl ekranına bu kodu yazsın:")
		code_big.text = Net.room_code()
	elif Game.is_server():
		code_label.text = tr("Tek oyunculu oyun. Aynı ağdaki arkadaşların katılabilsin diye açabilirsin.")
	else:
		code_label.text = tr("Bir arkadaşının oyunundasın.")
	var names := []
	var players: Node = Game.world.get_node_or_null("Players")
	if players:
		for p in players.get_children():
			if "display_name" in p:
				names.append(p.display_name)
	players_label.text = tr("Oyuncular (%d/4): %s") % [names.size(), ", ".join(names)]

func _build_settings() -> void:
	var r := _window("Ayarlar", "cog", _frac(Rect2(0.08, 0.06, 0.84, 0.88), Rect2(0.18, 0.1, 0.64, 0.8)))
	settings_win = r[0]
	var sp := SettingsPanel.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sp.language_changed.connect(func():
		sp._build()
		_refresh_code()
		_refresh_all())
	sp.edit_touch_requested.connect(func():
		var before := win_layer.get_child_count()
		TouchControls.open_editor(win_layer)
		var ed: Control = win_layer.get_child(before)
		ed.tree_exited.connect(func():
			if touch:
				touch._place_all()))
	r[1].add_child(sp)

# ------------------------------------------------------------------ open / close

func _open(win: Control) -> void:
	for w in [inv_win, build_win, pause_win, settings_win]:
		w.visible = w == win
	dim.visible = win != null
	_update_mouse()

func any_open() -> bool:
	return dim.visible

func toggle_inventory() -> void:
	if inv_win.visible:
		close_panels()
		return
	storage_key = ""
	selected = -1
	move_from = -1
	_open(inv_win)
	_refresh_all()

func open_storage(key: String) -> void:
	storage_key = key
	selected = -1
	move_from = -1
	_open(inv_win)
	inv_tabs.current_tab = 0
	_refresh_all()

func toggle_build() -> void:
	if build_win.visible:
		close_panels()
		return
	_open(build_win)
	_refresh_build()

func open_pause() -> void:
	_open(pause_win)
	_refresh_code()

func close_panels() -> void:
	storage_key = ""
	move_from = -1
	_open(null)

func _update_mouse() -> void:
	Game.ui_blocking = any_open()
	if Settings.use_touch_ui():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Game.ui_blocking else Input.MOUSE_MODE_CAPTURED

func _notification(what: int) -> void:
	# Android back button / gesture.
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_back()

func _back() -> void:
	if settings_win.visible:
		open_pause()
	elif any_open():
		close_panels()
	elif Game.local_player and Game.local_player.build_type != "":
		Game.local_player.cancel_build()
	else:
		open_pause()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("inventory"):
		toggle_inventory()
	elif event.is_action_pressed("build_menu"):
		if Game.local_player and Game.local_player.build_type != "":
			Game.local_player.cancel_build()
		else:
			toggle_build()
	elif event.is_action_pressed("ui_cancel"):
		_back()
	elif event.is_action_pressed("quick_save") and Game.is_server():
		Game.world.save_now()
	elif event is InputEventKey and event.pressed and not event.echo and not any_open() \
			and event.keycode >= KEY_1 and event.keycode < KEY_1 + HOTBAR:
		_hotbar_use(event.keycode - KEY_1)
	elif event is InputEventMouseButton and event.pressed and not Game.ui_blocking \
			and not Settings.use_touch_ui() and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		_update_mouse()

# ------------------------------------------------------------------ per frame

func _process(delta: float) -> void:
	var p: Player = Game.local_player
	var w: World = Game.world
	if p and is_instance_valid(p):
		for k in stat_rows:
			var v: float = p.stats[k]
			stat_rows[k][0].value = v
			stat_rows[k][1].text = str(int(round(v)))
			var row: Control = stat_rows[k][2]
			row.modulate = Color(1, 0.55, 0.5).lerp(Color.WHITE, 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.008)) \
				if v < 20.0 and k != "stamina" else Color.WHITE
		var hp: float = p.stats.health
		if _last_health >= 0.0 and hp < _last_health - 0.5:
			_hurt = minf(1.0, _hurt + (_last_health - hp) / 25.0 + 0.35)
		_last_health = hp
		_set_prompt(p.target_prompt())
		crosshair.active = prompt_box.visible
		if p.held != hot_slots[0].get_meta("held", "") :
			hot_slots[0].set_meta("held", p.held)
			_refresh_hotbar()
	_hurt = maxf(0.0, _hurt - delta * 1.2)
	var low := 0.0
	if p and is_instance_valid(p) and p.stats.health < 25.0:
		low = 0.25 + 0.15 * sin(Time.get_ticks_msec() * 0.006)
	vignette.modulate.a = maxf(_hurt * 0.8, low)
	var hh := int(w.time_of_day)
	var mm := int(fmod(w.time_of_day, 1.0) * 60.0)
	var role := ""
	if Game.is_server():
		role = (tr("Kod") + " " + Net.room_code()) if Net.open else tr("Tek oyunculu")
	else:
		role = tr("Çok oyunculu")
	clock_label.text = "%02d:%02d  ·  %s" % [hh, mm, role]
	var sun: StatIcon = clock_label.get_parent().get_node("SunIcon")
	var night := hh < 6 or hh >= 20
	var kind := "moon" if night else "sun"
	if sun.kind != kind:
		sun.kind = kind
		sun.color = Color(0.8, 0.85, 1.0) if night else Color(1.0, 0.82, 0.4)
		sun.queue_redraw()
	fps_label.visible = Settings.show_fps
	if Settings.show_fps:
		fps_label.text = "FPS %d" % Engine.get_frames_per_second()
	_goal_t -= delta
	if _goal_t <= 0.0:
		_goal_t = 1.0
		var inv: Inventory = w.my_inventory()
		goals.update(inv, w, _goal_first)
		_goal_first = false
		var g := goals.current()
		goal_box.visible = not g.is_empty()
		if not g.is_empty():
			var pr := goals.progress(g, inv, w)
			goal_title.text = tr(g[1]) + ("  %d/%d" % [pr.x, pr.y] if pr.y > 1 else "")

var _prompt_re := RegEx.create_from_string("\\s*\\[([^\\]]+)\\]\\s*$")

func _set_prompt(t: String) -> void:
	if t == "":
		prompt_box.visible = false
		return
	prompt_box.visible = true
	var m := _prompt_re.search(t) if not t.contains("\n") else null
	if m:
		prompt_key.text = m.get_string(1)
		prompt_key.visible = not UiTheme.touch()
		prompt_text.text = t.substr(0, m.get_start())
	else:
		prompt_key.visible = false
		prompt_text.text = t
