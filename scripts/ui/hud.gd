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
var npc_win: PanelContainer
var npc_box: VBoxContainer
var npc_title: Label
var village_box: VBoxContainer
var fire_box: VBoxContainer
var hot_row: HBoxContainer
var goal_kind: Label
var goal_lines: Label
var npc_id := ""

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
	var extra := []             ## same, rebuilt by the HUD (quest targets)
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
		for m in markers + extra:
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
	_build_boss_bar()
	_build_foe_bar()
	_build_windows()
	Game.notify.connect(_toast)
	Game.item_gained.connect(_on_gain)
	Game.player_down.connect(_on_player_down)
	Game.world.inventory_changed.connect(func(_k):
		_refresh_all()
		if npc_win and npc_win.visible:
			_refresh_npc())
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
	panel.add_theme_stylebox_override("panel", UiTheme.tex_box("hud", 18, 16, 12))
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
		var pb := _bar(k[1], Vector2(210 if big else 180, 18 if big else 16))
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
	goal_box.add_theme_stylebox_override("panel", UiTheme.tex_box("hud", 18, 14, 10))
	goal_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	goal_box.position = Vector2(0, 186 if big else 164)
	goal_box.custom_minimum_size.x = 300 if big else 270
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
	goal_kind = Label.new()
	goal_kind.text = "HEDEF"
	goal_kind.add_theme_font_override("font", UiTheme.title_font())
	goal_kind.add_theme_font_size_override("font_size", 13)
	goal_kind.add_theme_color_override("font_color", UiTheme.BRONZE)
	gv.add_child(goal_kind)
	goal_title = Label.new()
	goal_title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	goal_title.add_theme_font_override("font", UiTheme.bold())
	goal_title.add_theme_font_size_override("font_size", 18 if big else 16)
	gv.add_child(goal_title)
	goal_lines = Label.new()
	goal_lines.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	goal_lines.add_theme_font_size_override("font_size", 15 if big else 14)
	goal_lines.add_theme_color_override("font_color", UiTheme.TEXT_DIM)
	goal_lines.visible = false
	gv.add_child(goal_lines)
	# Pickup / message feed below the goal.
	feed = VBoxContainer.new()
	feed.position = Vector2(0, goal_box.position.y + 110)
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
	compass.markers = [[Vector3(TerrainGen.SETTLEMENT.x, 0, TerrainGen.SETTLEMENT.y), Color(0.75, 0.7, 0.6), "ruins"],
		[Vector3(TerrainGen.NOMAD.x, 0, TerrainGen.NOMAD.y), Color(1.0, 0.78, 0.25), "camp"]]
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
	hb.add_theme_constant_override("separation", 4)
	hb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hbp := PanelContainer.new()
	hbp.add_theme_stylebox_override("panel", UiTheme.tex_box("hud", 18, 8, 8))
	hbp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	hbp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbp.add_child(hb)
	col.add_child(hbp)
	hot_row = hb
	var sz := 84.0 if big else 70.0
	for i in HOTBAR:
		var slot := _slot_view({}, sz, str(i + 1) if not big else "")
		slot.mouse_filter = Control.MOUSE_FILTER_STOP if not big else Control.MOUSE_FILTER_IGNORE
		var idx := i
		if not big:
			slot.gui_input.connect(func(e):
				if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
					_hotbar_use(idx))
			_drag_slot(slot, "", idx)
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
	p.add_theme_stylebox_override("panel", UiTheme.slot_box(highlight))
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(holder)
	_fill_slot(p, s, hotkey, highlight)
	return p

func _fill_slot(p: PanelContainer, s: Dictionary, hotkey := "", highlight := false) -> void:
	var holder: Control = p.get_child(0)
	for c in holder.get_children():
		c.queue_free()
	if not p.has_meta("hl") or p.get_meta("hl") != highlight:
		p.set_meta("hl", highlight)
		p.add_theme_stylebox_override("panel", UiTheme.slot_box(highlight))
	if not s.is_empty():
		var tex := ItemDB.icon(s.id)
		if tex:
			var ir := UiTheme.icon_rect(tex, 0)
			ir.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			ir.offset_left = 3
			ir.offset_top = 3
			ir.offset_right = -3
			ir.offset_bottom = -3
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
		if s.has("d"):
			var f := clampf(float(s.d) / float(ItemDB.ITEMS.get(s.id, {}).get("dur", 1)), 0.0, 1.0)
			var bg := ColorRect.new()
			bg.color = Color(0, 0, 0, 0.55)
			bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bg.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
			bg.offset_left = 5
			bg.offset_right = -5
			bg.offset_top = -9
			bg.offset_bottom = -5
			holder.add_child(bg)
			var fg := ColorRect.new()
			fg.color = UiTheme.GOOD if f > 0.5 else (Color(0.95, 0.75, 0.2) if f > 0.2 else UiTheme.BAD)
			fg.mouse_filter = Control.MOUSE_FILTER_IGNORE
			fg.anchor_right = f
			fg.anchor_bottom = 1.0
			bg.add_child(fg)
	if hotkey != "":
		var k := UiTheme.outlined(Label.new(), 13)
		k.text = hotkey
		k.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		k.add_theme_color_override("font_color", UiTheme.BRONZE_LIGHT)
		k.position = Vector2(4, 0)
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

# ------------------------------------------------------------------ story

## Cinematic title in the upper third (cave names, chapter titles).
var _banner_busy := false
var _banner_queue := []

## Big centred title card. Banners that arrive while one is showing wait their turn.
func show_banner(title: String, sub := "") -> void:
	if _banner_busy:
		if _banner_queue.size() < 4:
			_banner_queue.append([title, sub, Time.get_ticks_msec()])
		return
	_banner_busy = true
	var v := VBoxContainer.new()
	v.anchor_left = 0.0
	v.anchor_right = 1.0
	v.anchor_top = 0.3
	v.anchor_bottom = 0.3
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 4)
	root.add_child(v)
	var t := UiTheme.title(title, 46)
	t.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.outlined(t, 46)
	v.add_child(t)
	if sub != "":
		var l := Label.new()
		l.text = sub
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UiTheme.outlined(l, 22)
		v.add_child(l)
	v.modulate.a = 0.0
	var tw := v.create_tween()
	tw.tween_property(v, "modulate:a", 1.0, 0.8)
	tw.tween_interval(3.2)
	tw.tween_property(v, "modulate:a", 0.0, 1.2)
	tw.tween_callback(v.queue_free)
	tw.tween_callback(_next_banner)

func _next_banner() -> void:
	_banner_busy = false
	# Drop banners that waited too long: they no longer match what's on screen.
	while not _banner_queue.is_empty():
		var b: Array = _banner_queue.pop_front()
		if Time.get_ticks_msec() - int(b[2]) < 4000:
			show_banner(b[0], b[1])
			return

## Parchment card with a story text and one button (intro, ending).
func show_story(title: String, paragraphs: Array, button: String, on_close := Callable()) -> void:
	var dim2 := ColorRect.new()
	dim2.color = Color(0, 0, 0, 0.78)
	dim2.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim2)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiTheme.card_box(30))
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	card.custom_minimum_size = Vector2(760 if UiTheme.touch() else 680, 0)
	dim2.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	card.add_child(v)
	var t := UiTheme.title(tr(title), 38)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	for ptext in paragraphs:
		var l := Label.new()
		l.text = tr(ptext)
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(620, 0)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	var b := UiTheme.button(button, func():
		dim2.queue_free()
		Game.ui_blocking = any_open()
		_update_mouse()
		if on_close.is_valid():
			on_close.call(), "", true)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.custom_minimum_size = Vector2(240, 0)
	v.add_child(b)
	Game.ui_blocking = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	dim2.modulate.a = 0.0
	dim2.create_tween().tween_property(dim2, "modulate:a", 1.0, 0.6)

var boss_box: VBoxContainer
var boss_name: Label
var boss_bar: TextureProgressBar
var foe_box: VBoxContainer
var foe_name: Label
var foe_bar: TextureProgressBar
var lock_marker: LockMarker
var combat_label: Label
var _combat_tw: Tween

## Four chevrons around the enemy you are locked on to.
class LockMarker extends Control:
	func _draw() -> void:
		var c := size * 0.5
		var r := 26.0
		var t := Time.get_ticks_msec() * 0.004
		r += sin(t) * 2.5
		for i in 4:
			var ang := i * PI * 0.5 + PI * 0.25
			var dir := Vector2(cos(ang), sin(ang))
			var tip := c + dir * r
			var side := dir.orthogonal() * 7.0
			var back := tip + dir * 10.0
			draw_colored_polygon(PackedVector2Array([tip, back + side, back - side]), Color(1.0, 0.86, 0.45, 0.95))
			draw_polyline(PackedVector2Array([tip, back + side, back - side, tip]), Color(0, 0, 0, 0.7), 1.5, true)

func _build_boss_bar() -> void:
	boss_box = VBoxContainer.new()
	boss_box.anchor_left = 0.5
	boss_box.anchor_right = 0.5
	boss_box.anchor_top = 0.0
	boss_box.offset_top = 112
	boss_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_box.add_theme_constant_override("separation", 2)
	boss_box.visible = false
	hud_layer.add_child(boss_box)
	boss_name = UiTheme.title("", 26)
	boss_name.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.outlined(boss_name, 26)
	boss_box.add_child(boss_name)
	boss_bar = _bar(Color(0.78, 0.16, 0.12), Vector2(520, 20))
	boss_box.add_child(boss_bar)

func _update_boss_bar() -> void:
	if boss_box == null or Game.world == null:
		return
	var b: Dictionary = Game.world.boss_view()
	boss_box.visible = not b.is_empty()
	if boss_box.visible:
		boss_name.text = tr(b.name)
		boss_bar.max_value = b.max
		boss_bar.value = b.hp
	_update_foe(not b.is_empty())

func _build_foe_bar() -> void:
	foe_box = VBoxContainer.new()
	foe_box.anchor_left = 0.5
	foe_box.anchor_right = 0.5
	foe_box.offset_top = 112
	foe_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	foe_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foe_box.add_theme_constant_override("separation", 1)
	foe_box.visible = false
	hud_layer.add_child(foe_box)
	foe_name = Label.new()
	foe_name.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	foe_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.outlined(foe_name, 20)
	foe_box.add_child(foe_name)
	foe_bar = _bar(Color(0.72, 0.2, 0.14), Vector2(300, 12))
	foe_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	foe_box.add_child(foe_bar)
	lock_marker = LockMarker.new()
	lock_marker.size = Vector2(80, 80)
	lock_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lock_marker.visible = false
	hud_layer.add_child(lock_marker)
	combat_label = Label.new()
	combat_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	combat_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	combat_label.set_anchors_preset(Control.PRESET_CENTER)
	combat_label.anchor_top = 0.5
	combat_label.anchor_bottom = 0.5
	combat_label.offset_left = -400
	combat_label.offset_right = 400
	combat_label.offset_top = 60
	combat_label.offset_bottom = 110
	UiTheme.outlined(combat_label, 34 if UiTheme.touch() else 30)
	combat_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	combat_label.modulate.a = 0.0
	hud_layer.add_child(combat_label)

## Health of the enemy you fight (locked on, or last struck) and the lock marker.
func _update_foe(boss_shown: bool) -> void:
	var p: Player = Game.local_player
	if foe_box == null or p == null or not is_instance_valid(p) or p.combat == null:
		return
	var id: int = p.combat.focus_id()
	var an: Animals = Game.world.animals
	var ok: bool = id >= 0 and an.animals.has(id) and an.animals[id].state != "dead"
	var t: String = an.animals[id].t if ok else ""
	foe_box.visible = ok and not (boss_shown and Animals.TYPES[t].get("boss", false))
	if foe_box.visible:
		foe_name.text = tr(Animals.TYPES[t].name)
		foe_bar.max_value = 1.0
		foe_bar.value = an.hp_frac(id)
	lock_marker.visible = false
	if p.combat.lock_id >= 0 and ok and p.cam:
		var h := float(Animals.TYPES[t].get("height", 1.6)) * 0.6
		var wp: Vector3 = an.nodes[id].global_position + Vector3(0, h, 0)
		if not p.cam.is_position_behind(wp):
			lock_marker.global_position = p.cam.unproject_position(wp) - lock_marker.size * 0.5
			lock_marker.visible = true
			lock_marker.queue_redraw()

## Short combat feedback under the crosshair ("Savuşturma!", "Bloklandı" ...).
func combat_text(text: String, color: Color) -> void:
	if combat_label == null:
		return
	combat_label.text = text
	combat_label.add_theme_color_override("font_color", color)
	combat_label.modulate.a = 1.0
	combat_label.scale = Vector2.ONE * 1.25
	combat_label.pivot_offset = Vector2(400, 25)
	if _combat_tw and _combat_tw.is_valid():
		_combat_tw.kill()
	_combat_tw = combat_label.create_tween()
	_combat_tw.tween_property(combat_label, "scale", Vector2.ONE, 0.12)
	_combat_tw.tween_interval(0.55)
	_combat_tw.tween_property(combat_label, "modulate:a", 0.0, 0.35)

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
	_build_npc()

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
	close.custom_minimum_size = Vector2(60, 60) if UiTheme.touch() else Vector2(46, 46)
	close.focus_mode = Control.FOCUS_NONE
	for st in ["normal", "hover", "pressed", "hover_pressed"]:
		var sb := UiTheme.tex_box("round", 0, 14, 14,
			Color(1.0, 0.92, 0.82) if st == "hover" else (Color(0.8, 0.72, 0.64) if st == "pressed" else Color(0.9, 0.82, 0.74)))
		if sb is StyleBoxTexture:
			(sb as StyleBoxTexture).axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
		close.add_theme_stylebox_override(st, sb)
	close.add_theme_constant_override("icon_max_width", 28 if UiTheme.touch() else 22)
	close.add_theme_color_override("icon_normal_color", Color(0.25, 0.14, 0.06))
	close.add_theme_color_override("icon_hover_color", Color(0.25, 0.14, 0.06))
	close.add_theme_color_override("icon_pressed_color", Color(0.25, 0.14, 0.06))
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
	var r := _window("Envanter", "menuGrid", _frac(Rect2(0.03, 0.04, 0.94, 0.92), Rect2(0.08, 0.07, 0.84, 0.86)))
	inv_win = r[0]
	inv_tabs = TabContainer.new()
	inv_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	r[1].add_child(inv_tabs)
	# Bag: hotbar row, bag grid | storage or fire | details
	var bag := HBoxContainer.new()
	bag.name = "Çanta"
	bag.add_theme_constant_override("separation", 18)
	inv_tabs.add_child(bag)
	var gscroll := ScrollContainer.new()
	gscroll.name = "BagScroll"
	gscroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	bag.add_child(gscroll)
	var gv := VBoxContainer.new()
	gv.add_theme_constant_override("separation", 8)
	gscroll.add_child(gv)
	gv.add_child(_section("Kısayol Çubuğu", "Eşyaları sürükleyip bırak."))
	var hg := GridContainer.new()
	hg.name = "HotGrid"
	hg.columns = HOTBAR
	hg.add_theme_constant_override("h_separation", 6)
	gv.add_child(hg)
	gv.add_child(_section("Çanta", ""))
	bag_grid = GridContainer.new()
	bag_grid.columns = 6
	bag_grid.add_theme_constant_override("h_separation", 6)
	bag_grid.add_theme_constant_override("v_separation", 6)
	gv.add_child(bag_grid)
	store_col = VBoxContainer.new()
	store_col.add_theme_constant_override("separation", 8)
	store_col.custom_minimum_size.x = 280
	store_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	store_title = UiTheme.heading("Ortak Depo")
	store_col.add_child(store_title)
	fire_box = VBoxContainer.new()
	fire_box.add_theme_constant_override("separation", 8)
	store_col.add_child(fire_box)
	store_grid = GridContainer.new()
	store_grid.columns = 5
	store_grid.add_theme_constant_override("h_separation", 6)
	store_grid.add_theme_constant_override("v_separation", 6)
	var sscroll := ScrollContainer.new()
	sscroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sscroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sscroll.add_child(store_grid)
	store_col.add_child(sscroll)
	bag.add_child(store_col)
	var dp := PanelContainer.new()
	dp.add_theme_stylebox_override("panel", UiTheme.tex_box("parchment", 24, 18, 16))
	dp.custom_minimum_size.x = 330 if UiTheme.touch() else 300
	dp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dp.size_flags_stretch_ratio = 0.6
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
	# Village
	var vs := ScrollContainer.new()
	vs.name = "Köy"
	vs.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	inv_tabs.add_child(vs)
	village_box = VBoxContainer.new()
	village_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	village_box.add_theme_constant_override("separation", 10)
	vs.add_child(village_box)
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
	for t in inv_tabs.get_tab_count():
		inv_tabs.set_tab_title(t, tr(inv_tabs.get_child(t).name))
	inv_tabs.tab_changed.connect(func(_t): _refresh_all())

## Small engraved section label with an optional hint on the right.
func _section(text: String, hint: String) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", UiTheme.title_font())
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_color_override("font_color", UiTheme.BRONZE)
	h.add_child(l)
	if hint != "":
		var d := UiTheme.dim(hint)
		d.add_theme_font_size_override("font_size", 14)
		d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		d.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(d)
	return h

## Textured stat / progress bar (Kenney bar, tinted per stat).
func _bar(color: Color, sz: Vector2) -> TextureProgressBar:
	var pb := TextureProgressBar.new()
	pb.texture_under = UiTheme.tex("bar_back")
	pb.texture_progress = UiTheme.tex("bar_fill")
	pb.tint_progress = color
	pb.tint_under = Color(0.85, 0.8, 0.72, 1.0)
	pb.nine_patch_stretch = true
	pb.stretch_margin_left = 9
	pb.stretch_margin_right = 9
	pb.stretch_margin_top = 6
	pb.stretch_margin_bottom = 6
	pb.custom_minimum_size = sz
	pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pb.max_value = 100.0
	pb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return pb

func _refresh_all() -> void:
	_refresh_hotbar()
	if inv_win == null or not inv_win.visible:
		return
	match inv_tabs.current_tab:
		0: _refresh_bag()
		1: _refresh_craft()
		2: _refresh_village()
		3: _refresh_skills()
		4: _refresh_goals()

func _refresh_bag() -> void:
	var w: World = Game.world
	var inv: Inventory = w.my_inventory()
	var hg: GridContainer = bag_grid.get_parent().get_node("HotGrid")
	for c in hg.get_children() + bag_grid.get_children():
		c.queue_free()
	var sz := 100.0 if UiTheme.touch() else 82.0
	if storage_key != "":
		sz = 86.0 if UiTheme.touch() else 72.0
	var mine := w.inv_key(Game.my_id())
	(bag_grid.get_parent().get_parent() as Control).custom_minimum_size.x = (sz + 6) * 6 + 14
	if inv:
		bag_grid.columns = 6
		for i in inv.size:
			var idx := i
			var hl := i == selected
			var slot := _slot_view(inv.slots[i], sz, str(i + 1) if i < HOTBAR else "", hl)
			_clickable(slot, func(): _on_bag_slot(idx))
			_drag_slot(slot, mine, i)
			(hg if i < HOTBAR else bag_grid).add_child(slot)
	for c in store_grid.get_children():
		c.queue_free()
	store_col.visible = storage_key != ""
	fire_box.visible = storage_key.begins_with("f:")
	if storage_key != "" and w.inventories.has(storage_key):
		var st: Inventory = w.inventories[storage_key]
		store_grid.columns = 2 if storage_key.begins_with("f:") else 5
		var big_slot := sz * 1.15 if storage_key.begins_with("f:") else sz
		for i in st.size:
			var idx := i
			var slot := _slot_view(st.slots[i], big_slot)
			_clickable(slot, func():
				w._to_server("request_transfer", [storage_key, idx, mine]))
			_drag_slot(slot, storage_key, i)
			store_grid.add_child(slot)
		if storage_key.begins_with("f:"):
			_refresh_fire()
	_refresh_detail()

## Tap (release without dragging) runs cb; a drag moves the item instead.
func _clickable(c: Control, cb: Callable) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	c.gui_input.connect(func(e):
		if e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT \
				and not c.get_viewport().gui_is_dragging():
			cb.call())

## Drag & drop between any two slots (bag, hotbar, storage, fire).
## key "" = the player's own bag (HUD hotbar).
func _drag_slot(slot: Control, key: String, i: int) -> void:
	slot.set_drag_forwarding(func(_at: Vector2) -> Variant:
		var k: String = key if key != "" else Game.world.inv_key(Game.my_id())
		var inv: Inventory = Game.world.inventories.get(k)
		if inv == null or i >= inv.size or inv.slots[i].is_empty():
			return null
		var prev := UiTheme.icon_rect(ItemDB.icon(inv.slots[i].id), slot.size.x * 0.9)
		prev.modulate.a = 0.85
		var holder := Control.new()
		holder.add_child(prev)
		prev.position = -prev.custom_minimum_size * 0.5
		slot.set_drag_preview(holder)
		Sfx.play("click")
		return {"slot_key": k, "slot_i": i},
	func(_at: Vector2, data: Variant) -> bool:
		return data is Dictionary and data.has("slot_key"),
	func(_at: Vector2, data: Variant) -> void:
		var k: String = key if key != "" else Game.world.inv_key(Game.my_id())
		if data.slot_key == k and data.slot_i == i:
			return
		Game.world._to_server("request_move", [data.slot_key, data.slot_i, k, i])
		selected = i if k == Game.world.inv_key(Game.my_id()) else -1
		Sfx.play("pickup"))

func _on_bag_slot(i: int) -> void:
	var w: World = Game.world
	var inv: Inventory = w.my_inventory()
	if storage_key != "" and not inv.slots[i].is_empty():
		w._to_server("request_transfer", [w.inv_key(Game.my_id()), i, storage_key])
		return
	selected = i if selected != i else -1
	_refresh_bag()

func _refresh_detail() -> void:
	for c in detail_box.get_children():
		c.queue_free()
	var inv: Inventory = Game.world.my_inventory()
	if inv == null or selected < 0 or selected >= inv.size or inv.slots[selected].is_empty():
		var hint := UiTheme.dim("Ayrıntılar için bir eşyaya dokun. Yerini değiştirmek için sürükle.")
		hint.add_theme_color_override("font_color", UiTheme.DARK_TEXT)
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		detail_box.add_child(hint)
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
	nm.add_theme_color_override("font_color", UiTheme.DARK_TEXT)
	tv.add_child(nm)
	var cnt := UiTheme.dim("x%d" % s.n)
	cnt.add_theme_color_override("font_color", Color(UiTheme.DARK_TEXT, 0.75))
	tv.add_child(cnt)
	for line in ItemDB.describe(s.id):
		var l := Label.new()
		l.text = "•  " + line
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		l.add_theme_color_override("font_color", UiTheme.DARK_TEXT)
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
	if selected >= HOTBAR and (ItemDB.is_equippable(id) or ItemDB.is_food(id)):
		var sel := selected
		detail_box.add_child(UiTheme.button("Kısayola koy", func():
			var free := -1
			for k in HOTBAR:
				if inv.slots[k].is_empty():
					free = k
					break
			w._to_server("request_move", [w.inv_key(Game.my_id()), sel, w.inv_key(Game.my_id()), maxi(free, 0)]), "arrow_up"))

func _refresh_craft() -> void:
	for c in craft_list.get_children():
		c.queue_free()
	var w: World = Game.world
	var inv: Inventory = w.my_inventory()
	var at_fire: bool = Game.local_player != null and w.near_lit_fire(Game.local_player.global_position, 4.0)
	for r in ItemDB.RECIPES:
		var rc: Dictionary = ItemDB.RECIPES[r]
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", UiTheme.card_box(10))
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
		var need_st: String = rc.get("needs", "")
		if need_st != "":
			var here: bool = at_fire if need_st == "fire" else (Game.local_player != null \
				and w.near_station(need_st, Game.local_player.global_position))
			if need_st == "fire" and not here and Game.local_player:
				here = w.near_station("fire", Game.local_player.global_position)
			var fl := Label.new()
			fl.text = "(" + tr("ateş başında" if need_st == "fire" else ItemDB.STATIONS[need_st]) + ")"
			fl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			fl.add_theme_font_size_override("font_size", 15)
			fl.add_theme_color_override("font_color", UiTheme.GOOD if here else UiTheme.BAD)
			chips.add_child(fl)
			ok = ok and here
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
		var pb := _bar(UiTheme.BRONZE, Vector2(260, 18))
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.value = 100.0 if lv >= Skills.MAX_LEVEL else fmod(xp, Skills.XP_PER_LEVEL) / Skills.XP_PER_LEVEL * 100.0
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
	var r := _window("İnşa", "wrench", _frac(Rect2(0.05, 0.06, 0.9, 0.88), Rect2(0.14, 0.1, 0.72, 0.8)))
	build_win = r[0]
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	r[1].add_child(sc)
	var g := GridContainer.new()
	g.name = "Cards"
	g.columns = 4
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 12)
	sc.add_child(g)

func _refresh_build() -> void:
	var g: GridContainer = build_win.find_child("Cards", true, false)
	for c in g.get_children():
		c.queue_free()
	var inv: Inventory = Game.world.my_inventory()
	var v_state: Dictionary = Game.world.village
	for k in ItemDB.BUILDABLES:
		var d: Dictionary = ItemDB.BUILDABLES[k]
		var known := Quests.unlocked(v_state, k)
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UiTheme.card_box(10))
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.add_child(card)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 6)
		card.add_child(v)
		var ic := UiTheme.icon_rect(ItemDB.icon(k), 96 if UiTheme.touch() else 88)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		if not known:
			ic.modulate = Color(0.25, 0.22, 0.2, 0.9)
		v.add_child(ic)
		var t := UiTheme.heading(tr(d.name))
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(t)
		if not known:
			var l := UiTheme.dim("Göçer obasında öğrenilir")
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.add_theme_font_size_override("font_size", 14)
			v.add_child(l)
			continue
		var blueprint: bool = d.has("work")
		if blueprint:
			var bl := UiTheme.dim(tr("Temel ücretsiz · %d aşama, çekiçle") % int(d.work))
			bl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			bl.add_theme_font_size_override("font_size", 13)
			v.add_child(bl)
		if Dynasty.WORK.has(k):
			var jl := UiTheme.dim(tr("%s · %d işçi") % [tr(Dynasty.WORK[k].job), int(Dynasty.WORK[k].slots)])
			jl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			jl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			jl.add_theme_font_size_override("font_size", 13)
			jl.add_theme_color_override("font_color", UiTheme.BRONZE_LIGHT)
			v.add_child(jl)
		var chips := HFlowContainer.new()
		chips.alignment = FlowContainer.ALIGNMENT_CENTER
		chips.add_theme_constant_override("h_separation", 10)
		v.add_child(chips)
		for c in d.cost:
			var have := inv.count(c) if inv else 0
			var ch := HBoxContainer.new()
			ch.add_child(UiTheme.icon_rect(ItemDB.icon(c), 24))
			var cl := Label.new()
			cl.text = "%d/%d" % [have, d.cost[c]]
			cl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			cl.add_theme_font_size_override("font_size", 14)
			cl.add_theme_color_override("font_color", UiTheme.TEXT_DIM if blueprint else (UiTheme.GOOD if have >= int(d.cost[c]) else UiTheme.BAD))
			if blueprint:
				cl.text = str(d.cost[c])
			ch.add_child(cl)
			chips.add_child(ch)
		var b := UiTheme.button("Temeli at" if blueprint else "Yerleştir", func():
			close_panels()
			if Game.local_player:
				Game.local_player.start_build(k), "", true)
		b.disabled = inv == null or (not blueprint and not inv.has_all(d.cost))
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
	card.add_theme_stylebox_override("panel", UiTheme.card_box(14))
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
	for w in [inv_win, build_win, pause_win, settings_win, npc_win]:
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
	store_title.text = tr("Kamp Ateşi") if key.begins_with("f:") else tr("Ortak Depo")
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
	npc_id = ""
	_open(null)

func open_fire(sid: int) -> void:
	open_storage("f:%d" % sid)

func on_structure_changed(sid: int) -> void:
	if inv_win.visible and storage_key == "f:%d" % sid:
		_refresh_fire()

func on_village_changed() -> void:
	if npc_win.visible:
		_refresh_npc()
	if inv_win.visible and inv_tabs.current_tab == 2:
		_refresh_village()
	_goal_t = 0.0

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
	elif npc_win.visible:
		close_panels()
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
	_update_boss_bar()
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
	var day := int(w.village.get("day", 1))
	clock_label.text = "%02d:%02d  ·  %s %d · %s  ·  %s" % [hh, mm, tr("Gün"), day, tr(Farming.season_name(day)), role]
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
		var q := Quests.main_quest(w.village)
		goal_box.visible = not g.is_empty() or not q.is_empty()
		goal_lines.visible = false
		if not g.is_empty():
			goal_kind.text = tr("HEDEF")
			var pr := goals.progress(g, inv, w)
			goal_title.text = tr(g[1]) + ("  %d/%d" % [pr.x, pr.y] if pr.y > 1 else "")
		elif not q.is_empty():
			goal_kind.text = tr("GÖREV") + "  ·  " + tr("Obabaşı Tarhun")
			goal_title.text = tr(q.title)
			var lines := []
			for line in Quests.progress(q, w.village, inv, w.structures):
				lines.append("%s %d/%d" % [line[0], mini(line[1], line[2]), line[2]])
			if Quests.ready(q, w.village, inv, w.structures):
				lines = [tr("Hazır! Obabaşına dön.")]
			goal_lines.text = "  ·  ".join(lines)
			goal_lines.visible = true
		# The cave the current main quest sends the player to.
		compass.extra = []
		if not q.is_empty() and w.caves != null:
			var kills: Dictionary = q.get("need", {}).get("kills", {})
			for cid in Caves.ORDER:
				if kills.has(Caves.CAVES[cid].boss) and w.caves.mouths.has(cid):
					compass.extra.append([w.caves.mouths[cid].p, Color(0.85, 0.3, 0.9), "cave"])
		var vc: Variant = w.village_center()
		if vc != null and compass.markers.size() < 3:
			compass.markers.append([vc, UiTheme.GOOD, "village"])
		elif vc != null:
			compass.markers[2][0] = vc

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

# ------------------------------------------------------------------ campfire

func _refresh_fire() -> void:
	for c in fire_box.get_children():
		c.queue_free()
	var sid := int(storage_key.substr(2))
	var s: Dictionary = Game.world.structures.get(sid, {})
	if s.is_empty():
		return
	var st: Dictionary = s.state
	var lit: bool = st.get("lit", false)
	var head := Label.new()
	head.text = tr("Ateş yanıyor") if lit else tr("Ateş sönük")
	head.add_theme_color_override("font_color", Color(1.0, 0.7, 0.3) if lit else UiTheme.TEXT_DIM)
	head.add_theme_font_override("font", UiTheme.bold())
	fire_box.add_child(head)
	var fuel := float(st.get("fuel", 0.0))
	var fr := HBoxContainer.new()
	fr.add_theme_constant_override("separation", 8)
	fr.add_child(UiTheme.icon_rect(ItemDB.icon("wood"), 26))
	var fb := _bar(Color(1.0, 0.55, 0.2), Vector2(170, 18))
	fb.value = fuel / World.FUEL_PER_WOOD * 100.0
	fr.add_child(fb)
	var fl := UiTheme.dim(tr("%d sn") % int(fuel))
	fl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	fl.autowrap_mode = TextServer.AUTOWRAP_OFF
	fr.add_child(fl)
	fire_box.add_child(fr)
	var cr := HBoxContainer.new()
	cr.add_theme_constant_override("separation", 8)
	cr.add_child(UiTheme.icon_rect(ItemDB.icon("cooked_meat"), 26))
	var cb := _bar(Color(0.85, 0.45, 0.3), Vector2(170, 18))
	cb.value = float(st.get("cook", 0.0)) / World.COOK_TIME * 100.0
	cr.add_child(cb)
	fire_box.add_child(cr)
	var hint := UiTheme.dim("Odun yakıttır. Çiğ et koy, kendiliğinden pişer.")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size.x = 220
	hint.add_theme_font_size_override("font_size", 14)
	fire_box.add_child(hint)
	var b := UiTheme.button("Söndür" if lit else "Yak", func():
		Game.world._to_server("request_structure", [sid])
		Sfx.play("fire_ignite"), "", not lit)
	fire_box.add_child(b)

# ------------------------------------------------------------------ people

func _build_npc() -> void:
	var r := _window("", "", _frac(Rect2(0.06, 0.06, 0.88, 0.88), Rect2(0.17, 0.1, 0.66, 0.8)))
	npc_win = r[0]
	var head: HBoxContainer = r[1].get_child(0)
	npc_title = head.get_child(0)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	r[1].add_child(sc)
	npc_box = VBoxContainer.new()
	npc_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	npc_box.add_theme_constant_override("separation", 12)
	sc.add_child(npc_box)

func open_npc(id: String) -> void:
	if id == "" or not Dynasty.is_person(id):
		return
	npc_id = id
	_open(npc_win)
	_refresh_npc()
	Sfx.play("open")

const ROLE_NAMES := {"elder": "Obanın başı", "trader": "Tüccar", "hunter": "Avcı", "potter": "Çömlekçi",
	"worker": "Oba halkından", "farmer": "Çiftçi", "wanderer": "Göçmen"}
const GREET := {
	"ziti": "Toprak sabırlı olanı doyurur. Tarla sür, buğday ek, suyunu ver; kışa ambarın dolu girsin.",
	"tarhun": "Ateşimize hoş geldin, yabancı. Bu topraklarda tek başına yaşanmaz.",
	"kubaba": "Kervanlar artık uğramıyor. Ne getirirsen alırım, karşılığını da veririm.",
	"pala": "Kurtlar sürüyü inceltiyor. Okun keskinse işimize yararsın.",
	"ninatta": "Kil, ateş ve sabır. Bir çömlek bir köy kadar zor yapılır.",
	"muwa": "Baltam keskin, kolum güçlü. Bir evin olursa yanına gelirim.",
	"tawa": "Yamaçlardaki meyveleri ve lifleri bilirim. Köy kurarsan bana da yer aç.",
	"_wanderer": "Yollar kanla doldu, kentler yandı. Bir çatı ve bir lokma ekmek için çalışırım. Köyünde yer var mı?",
	"_villager": "Köyümüz büyüdükçe karnımız doyuyor. İşimi sen seç, ben hakkını veririm.",
}

func _refresh_npc() -> void:
	if npc_id == "":
		return
	for c in npc_box.get_children():
		c.queue_free()
	var w: World = Game.world
	var p: Dictionary = Dynasty.person(npc_id)
	var v: Dictionary = w.village
	var inv: Inventory = w.my_inventory()
	npc_title.text = tr(p.name)
	var lives_with_us: bool = v.get("villagers", {}).has(npc_id)
	# Who they are + what they say, on parchment.
	var talk := PanelContainer.new()
	talk.add_theme_stylebox_override("panel", UiTheme.tex_box("parchment", 24, 22, 16))
	npc_box.add_child(talk)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 6)
	talk.add_child(tv)
	var role := Label.new()
	var role_t: String = tr(ROLE_NAMES.get(p.role, ""))
	if lives_with_us:
		role_t = tr("Köyünde yaşıyor") + "  ·  " + tr(Dynasty.job_name(v, w.structures, npc_id)) \
			+ "  ·  " + tr("Usta %d") % Dynasty.level(v, npc_id)
	role.text = role_t
	role.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	role.add_theme_font_override("font", UiTheme.title_font())
	role.add_theme_font_size_override("font_size", 15)
	role.add_theme_color_override("font_color", Color(0.45, 0.28, 0.1))
	tv.add_child(role)
	var say := Label.new()
	say.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	say.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	say.add_theme_color_override("font_color", UiTheme.DARK_TEXT)
	say.add_theme_font_size_override("font_size", UiTheme.font_size() + 1)
	tv.add_child(say)
	say.text = "“" + tr(GREET.get(npc_id, GREET["_villager"] if lives_with_us else GREET["_wanderer"])) + "”"
	# Elder: the main story.
	if p.role == "elder":
		var q := Quests.main_quest(v)
		if q.is_empty():
			say.text = "“" + tr("Obamızın dostusun artık. Atalarımızın kılıcı sende emanet.") + "”"
		else:
			say.text = "“" + tr(q.text) + "”"
			_quest_card(q, inv, func(): w._to_server("request_quest", [npc_id, "main"]))
	# Side errand.
	if Quests.SIDE.has(npc_id) and not lives_with_us:
		var sq: Dictionary = Quests.SIDE[npc_id]
		_quest_card(sq, inv, func(): w._to_server("request_quest", [npc_id, "side"]),
			int(v.get("side", {}).get(npc_id, 0)))
	# Recruit.
	if (p.has("recruit_rep") or p.get("role", "") == "wanderer") and not lives_with_us:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UiTheme.card_box(12))
		npc_box.add_child(card)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		card.add_child(h)
		var l := Label.new()
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		var beds := Quests.free_beds(v, w.structures)
		var pref: String = Dynasty.PREFER.get(p.get("job", ""), "")
		var pref_t: String = tr(Dynasty.WORK[pref].job) if pref != "" else tr("Her iş")
		l.text = tr("Köyüne katılabilir (%s). Gerekli itibar %d (sende %d), boş yatak %d.") % [
			pref_t, int(p.get("recruit_rep", 0)), int(v.get("rep", 0)), maxi(beds, 0)]
		h.add_child(l)
		var b := UiTheme.button("Köye davet et", func(): w._to_server("request_quest", [npc_id, "recruit"]), "", true)
		b.disabled = int(v.get("rep", 0)) < int(p.get("recruit_rep", 0)) or beds <= 0
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(b)
	# Trader: a market. Sell what has a price, buy her stock with silver.
	if p.get("role", "") == "trader":
		_market(inv, v)

func _market(inv: Inventory, v: Dictionary) -> void:
	var w: World = Game.world
	var silver := inv.count("silver") if inv else 0
	npc_box.add_child(_section("Pazar", tr("Gümüşün: %d  ·  İtibar: %d") % [silver, int(v.get("rep", 0))]))
	var bargain := 1.0 + 0.04 * Skills.level(w.my_skills, "trade")
	npc_box.add_child(_section("Sat", ""))
	var seen := {}
	if inv:
		for sl in inv.slots:
			if sl.is_empty() or seen.has(sl.id) or not ItemDB.PRICES.has(sl.id) or sl.id == "silver":
				continue
			seen[sl.id] = true
			var id: String = sl.id
			var have := inv.count(id)
			var unit := int(floor(ItemDB.price(id) * bargain))
			_market_row(id, have, tr("%d gümüş") % unit, [
				[tr("Sat 1"), func(): w._to_server("request_market", [id, false, 1]), true],
				[tr("Hepsini sat (%d)") % have, func(): w._to_server("request_market", [id, false, have]), have > 1]])
	if seen.is_empty():
		npc_box.add_child(UiTheme.dim("Satacak bir şeyin yok."))
	npc_box.add_child(_section("Satın al", tr("Tüccar bunları getirebilir.")))
	for id in ItemDB.STOCK:
		var need := int(ItemDB.STOCK_REP.get(id, 0))
		var locked := int(v.get("rep", 0)) < need
		var unit := int(ceil(ItemDB.buy_price(id) / bargain))
		var five := ItemDB.stack_size(id) >= 5
		var item: String = id
		_market_row(id, -1, tr("İtibar %d") % need if locked else tr("%d gümüş") % unit, [
			[tr("Al 1"), func(): w._to_server("request_market", [item, true, 1]), not locked and silver >= unit],
			[tr("Al 5"), func(): w._to_server("request_market", [item, true, 5]), five and not locked and silver >= unit * 5]])

func _market_row(id: String, have: int, price_t: String, buttons: Array) -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiTheme.card_box(8))
	npc_box.add_child(card)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	card.add_child(h)
	h.add_child(UiTheme.icon_rect(ItemDB.icon(id), 40))
	var l := Label.new()
	l.text = ItemDB.item_name(id) + (("  x%d" % have) if have > 0 else "")
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.clip_text = true
	h.add_child(l)
	var pl := Label.new()
	pl.text = price_t
	pl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	pl.add_theme_color_override("font_color", UiTheme.BRONZE_LIGHT)
	h.add_child(pl)
	for bd in buttons:
		var b := UiTheme.button(bd[0], bd[1], "", false)
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		b.disabled = not bd[2]
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(b)

## Icon + count; count green/red when `ok_color` decides it.
func _chip(id: String, n: int, ok: bool, neutral := false) -> Control:
	var ch := HBoxContainer.new()
	ch.add_theme_constant_override("separation", 4)
	ch.add_child(UiTheme.icon_rect(ItemDB.icon(id), 34))
	var l := Label.new()
	l.text = "%d %s" % [n, ItemDB.item_name(id)]
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_color_override("font_color", UiTheme.TEXT if neutral else (UiTheme.GOOD if ok else UiTheme.BAD))
	ch.add_child(l)
	return ch

func _quest_card(q: Dictionary, inv: Inventory, on_turn_in: Callable, times := -1) -> void:
	var w: World = Game.world
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiTheme.card_box(12))
	npc_box.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	card.add_child(v)
	var t := Label.new()
	t.text = tr(q.title) + ("" if times <= 0 else "  ·  " + tr("%d kez yapıldı") % times)
	t.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	t.add_theme_font_override("font", UiTheme.title_font())
	t.add_theme_color_override("font_color", UiTheme.BRONZE_LIGHT)
	v.add_child(t)
	if times >= 0:
		var d := Label.new()
		d.text = tr(q.text)
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		v.add_child(d)
	for line in Quests.progress(q, w.village, inv, w.structures):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var done: bool = line[1] >= line[2]
		row.add_child(UiTheme.icon_rect(UiTheme.icon("checkmark" if done else "star"), 20,
			UiTheme.GOOD if done else UiTheme.TEXT_DIM))
		var l := Label.new()
		l.text = "%s  %d/%d" % [line[0], mini(line[1], line[2]), line[2]]
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		l.add_theme_color_override("font_color", UiTheme.GOOD if done else UiTheme.TEXT)
		row.add_child(l)
		v.add_child(row)
	var rw: Dictionary = q.get("reward", {})
	var rr := HFlowContainer.new()
	rr.add_theme_constant_override("h_separation", 12)
	var rl := UiTheme.dim("Ödül:")
	rl.autowrap_mode = TextServer.AUTOWRAP_OFF
	rr.add_child(rl)
	for k in rw.get("items", {}):
		rr.add_child(_chip(k, int(rw.items[k]), true, true))
	if rw.has("unlock"):
		for b in ItemDB.BUILDABLES:
			if ItemDB.BUILDABLES[b].get("unlock", "") == rw.unlock:
				rr.add_child(_chip(b, 1, true, true))
	if rw.has("villager"):
		var vl := Label.new()
		vl.text = tr("%s köyüne gelir") % tr(Quests.PEOPLE[rw.villager].name)
		vl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		rr.add_child(vl)
	if rw.has("rep"):
		var pl := Label.new()
		pl.text = tr("+%d itibar") % int(rw.rep)
		pl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		pl.add_theme_color_override("font_color", UiTheme.BRONZE_LIGHT)
		rr.add_child(pl)
	v.add_child(rr)
	var b := UiTheme.button("Teslim et", on_turn_in, "checkmark", true)
	b.disabled = not Quests.ready(q, w.village, inv, w.structures)
	b.size_flags_horizontal = Control.SIZE_SHRINK_END
	v.add_child(b)

# ------------------------------------------------------------------ village tab

func _refresh_village() -> void:
	if village_box == null:
		return
	for c in village_box.get_children():
		c.queue_free()
	var w: World = Game.world
	var v: Dictionary = w.village
	var st: Dictionary = w.structures
	var store_key: String = w._village_storage() if Game.is_server() else _guess_store()
	var store: Inventory = w.inventories.get(store_key) if store_key != "" else null
	var day := int(v.get("day", 1))
	var mood := Dynasty.mood(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	village_box.add_child(top)
	for e in [[tr("Gün"), "%d · %s" % [day, tr(Farming.season_name(day))]],
			[tr("Köylü"), "%d / %d" % [v.get("villagers", {}).size(), Quests.houses(st) * 2]],
			[tr("Ruh hali"), "%s %d" % [tr(Dynasty.mood_text(mood)), mood]],
			[tr("Depodaki gümüş"), str(store.count("silver") if store else 0)]]:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UiTheme.card_box(12))
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(card)
		var cv := VBoxContainer.new()
		card.add_child(cv)
		var k := UiTheme.dim(e[0])
		k.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		cv.add_child(k)
		var n := UiTheme.title(e[1], 24)
		n.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		cv.add_child(n)
	var mb := _bar(UiTheme.GOOD if mood >= 55 else (UiTheme.BRONZE if mood >= 35 else UiTheme.BAD), Vector2(260, 14))
	mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mb.value = mood
	village_box.add_child(mb)
	var warns := []
	if v.get("hungry", false):
		warns.append("Köylüler aç! Ortak depoya yiyecek koy, yoksa çalışmazlar.")
	if store == null and not v.get("villagers", {}).is_empty():
		warns.append("Köyün ortak deposu yok: köylüler ürettiklerini koyacak yer bulamıyor.")
	if not Dynasty.has_well(st) and not v.get("villagers", {}).is_empty():
		warns.append("Kuyu yok: köylüler su tulumu içiyor, mutfak çorba yapamıyor.")
	if Farming.season(day) == 3:
		warns.append("Kış: her ev için gece 3 odun yakılır. Ateşten uzakta kürk pelerinsiz üşürsün.")
	if mood < 40:
		warns.append("Köylüler huzursuz: vergi ödemiyorlar. Çeşitli yiyecek, kuyu ve bira ruh halini yükseltir.")
	for t in warns:
		var hl := Label.new()
		hl.text = tr(t)
		hl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		hl.add_theme_color_override("font_color", UiTheme.BAD)
		hl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		village_box.add_child(hl)
	# Villagers and their jobs.
	village_box.add_child(_section("Köylüler", tr("İşlerini seç; ürettikleri ortak depoya gider.")))
	if v.get("villagers", {}).is_empty():
		var e := UiTheme.dim("Henüz kimse köyünde yaşamıyor. Ev kur: göçmenler gelir, obadakiler itibarınla katılır.")
		e.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		village_box.add_child(e)
	for id in v.get("villagers", {}):
		var p: Dictionary = Dynasty.person(id)
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", UiTheme.card_box(10))
		village_box.add_child(row)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		row.add_child(h)
		var nl := Label.new()
		nl.text = tr(p.get("name", id))
		nl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		nl.add_theme_font_override("font", UiTheme.bold())
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(nl)
		var lv := UiTheme.dim(tr("Usta %d") % Dynasty.level(v, id))
		lv.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		lv.autowrap_mode = TextServer.AUTOWRAP_OFF
		lv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(lv)
		var job_t := tr(Dynasty.job_name(v, st, id))
		var sid := int(v.get("work", {}).get(id, -1))
		if st.has(sid):
			job_t += " · " + tr(ItemDB.BUILDABLES[st[sid].t].name)
		var vid: String = id
		var b := UiTheme.button(job_t + "  ▸", func():
			w._to_server("request_assign", [vid, Dynasty.next_job(w.village, w.structures, vid)]), "", false)
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		b.custom_minimum_size.x = 250
		h.add_child(b)
	# Workplaces.
	var wps := Dynasty.workplaces(st)
	village_box.add_child(_section("İş yerleri", tr("İnşa menüsünden kur, köylü ata.")))
	if wps.is_empty():
		var e2 := UiTheme.dim("Henüz iş yeri yok. Odunluk, taşçı ocağı, toplayıcı ve avcı kulübesiyle başla; atölye, mutfak, tabakhane ve tunç ocağı ürünleri işler.")
		e2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		village_box.add_child(e2)
	for wsid in wps:
		var t: String = st[wsid].t
		var def: Dictionary = Dynasty.WORK[t]
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", UiTheme.card_box(10))
		village_box.add_child(row)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		row.add_child(h)
		h.add_child(UiTheme.icon_rect(ItemDB.icon(t), 40))
		var nl := Label.new()
		nl.text = "%s  (%d/%d)" % [tr(ItemDB.BUILDABLES[t].name), Dynasty.workers_at(v, wsid).size(), int(def.slots)]
		nl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		nl.custom_minimum_size.x = 220
		h.add_child(nl)
		var chips := HFlowContainer.new()
		chips.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chips.add_theme_constant_override("h_separation", 10)
		h.add_child(chips)
		for m in def.get("make", []):
			for k in m.items:
				chips.add_child(_chip(k, int(m.items[k]), true, true))
		for c in def.get("convert", []):
			var out_id: String = c[0]
			if Dynasty.KITCHEN.has(out_id):
				out_id = Dynasty.KITCHEN[out_id].out.keys()[0]
			chips.add_child(UiTheme.icon_rect(ItemDB.icon(out_id), 30))
		if def.get("farm", false):
			chips.add_child(_chip("grain", 5, true, true))
		if def.has("tool"):
			var tl := UiTheme.dim(tr("Depoda %s varsa +%%50") % ItemDB.item_name(def.tool[def.tool.size() - 1]))
			tl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			tl.add_theme_font_size_override("font_size", 13)
			tl.autowrap_mode = TextServer.AUTOWRAP_OFF
			chips.add_child(tl)
	# Blueprints in progress.
	var bps := []
	for bsid in st:
		if ItemDB.BUILDABLES[st[bsid].t].has("work") and not Quests.complete(st[bsid]):
			bps.append(bsid)
	if not bps.is_empty():
		village_box.add_child(_section("Yapım halinde", tr("Çekiçle vur, malzeme çantandan ya da yakındaki depodan gelir.")))
		for bsid in bps:
			var bt: String = st[bsid].t
			var bl := Label.new()
			bl.text = "%s — %d/%d · %s %s" % [tr(ItemDB.BUILDABLES[bt].name), int(st[bsid].state.build),
				int(ItemDB.BUILDABLES[bt].work), tr("sıradaki:"), ItemDB.cost_text(w.stage_cost(bt, int(st[bsid].state.build)))]
			bl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			village_box.add_child(bl)
	# Storage at a glance.
	if store:
		village_box.add_child(_section("Ortak depo", ""))
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 14)
		village_box.add_child(flow)
		var food := 0
		for f in Quests.FOOD:
			food += store.count(f)
		flow.add_child(_chip("flatbread", food, food >= v.get("villagers", {}).size() * 2, false))
		for k in ["wood", "stone", "plank", "rope", "hide", "leather", "copper_ore", "bronze", "beer"]:
			if store.count(k) > 0:
				flow.add_child(_chip(k, store.count(k), true, true))
	village_box.add_child(_section("Savunma", ""))
	var dl := UiTheme.dim("Haydutlar geceleri ortak depoya saldırır. Çit ve taş duvarla yollarını kes, depoyu köyün ortasına koy.")
	dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	village_box.add_child(dl)

## Client: the storage nearest the village (same rule as the host).
func _guess_store() -> String:
	var w: World = Game.world
	var c: Variant = w.village_center()
	if c == null:
		return ""
	var best := ""
	var bd := 60.0
	for sid in w.structures:
		if w.structures[sid].t == "storage":
			var d: float = w.structures[sid].p.distance_to(c)
			if d < bd and w.inventories.has("s:%d" % sid):
				bd = d
				best = "s:%d" % sid
	return best

func open_village() -> void:
	_open(inv_win)
	inv_tabs.current_tab = 2
	_refresh_all()
	Sfx.play("open")

var _cold_label: Label

## Winter: "Üşüyorsun" warning under the status bars.
func set_cold(on: bool) -> void:
	if _cold_label == null:
		if not on:
			return
		_cold_label = UiTheme.outlined(Label.new(), 18)
		_cold_label.text = tr("Üşüyorsun! Ateşe, eve git ya da kürk pelerin edin.")
		_cold_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		_cold_label.add_theme_color_override("font_color", Color(0.65, 0.85, 1.0))
		_cold_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
		_cold_label.offset_top = 150
		_cold_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
		add_child(_cold_label)
	_cold_label.visible = on
