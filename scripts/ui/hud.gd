extends CanvasLayer
## In-game UI: survival bars, crosshair, prompt, notifications, inventory +
## crafting + skills, shared storage transfer, build menu, pause menu.

var code_label: Label
var open_btn: Button
var bars := {}
var prompt: Label
var clock: Label
var toasts: VBoxContainer
var inv_panel: PanelContainer
var inv_grid: GridContainer
var store_grid: GridContainer
var store_box: VBoxContainer
var store_title: Label
var craft_box: VBoxContainer
var skills_label: Label
var build_panel: PanelContainer
var pause_panel: PanelContainer
var touch: Control
var storage_key := ""

func _ready() -> void:
	layer = 10
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiTheme.get_theme()
	add_child(root)
	_build_hud(root)
	_build_inventory(root)
	_build_build_menu(root)
	_build_pause(root)
	if Settings.use_touch_ui():
		touch = preload("res://scripts/ui/touch_controls.gd").new()
		touch.hud = self
		root.add_child(touch)
	Game.notify.connect(_toast)
	Game.world.inventory_changed.connect(func(_k): _refresh_inventory())
	Game.world.skills_changed.connect(_refresh_skills)
	_update_mouse()

func _build_hud(root: Control) -> void:
	var box := VBoxContainer.new()
	box.position = Vector2(20, 0)
	box.anchor_top = 1.0
	box.anchor_bottom = 1.0
	box.offset_top = -150
	box.add_theme_constant_override("separation", 6)
	root.add_child(box)
	for k in [["health", "Sağlık", Color(0.75, 0.15, 0.12)], ["hunger", "Açlık", Color(0.8, 0.55, 0.2)],
			["thirst", "Susuzluk", Color(0.25, 0.5, 0.85)], ["stamina", "Dayanıklılık", Color(0.85, 0.85, 0.75)]]:
		var row := HBoxContainer.new()
		var l := Label.new()
		l.text = k[1]
		l.custom_minimum_size.x = 120
		row.add_child(l)
		var pb := ProgressBar.new()
		pb.custom_minimum_size = Vector2(220, 18)
		pb.show_percentage = false
		var fill := StyleBoxFlat.new()
		fill.bg_color = k[2]
		fill.set_corner_radius_all(3)
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0, 0, 0, 0.55)
		bg.set_corner_radius_all(3)
		pb.add_theme_stylebox_override("fill", fill)
		pb.add_theme_stylebox_override("background", bg)
		row.add_child(pb)
		box.add_child(row)
		bars[k[0]] = pb
	var cross := Label.new()
	cross.text = "·"
	cross.add_theme_font_size_override("font_size", 34)
	cross.set_anchors_preset(Control.PRESET_CENTER)
	cross.offset_left = -5
	cross.offset_top = -24
	root.add_child(cross)
	prompt = Label.new()
	prompt.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	prompt.set_anchors_preset(Control.PRESET_CENTER)
	prompt.offset_left = -400
	prompt.offset_right = 400
	prompt.offset_top = 30
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.add_theme_color_override("font_outline_color", Color.BLACK)
	prompt.add_theme_constant_override("outline_size", 6)
	root.add_child(prompt)
	clock = Label.new()
	clock.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	clock.position = Vector2(20, 16)
	clock.add_theme_color_override("font_outline_color", Color.BLACK)
	clock.add_theme_constant_override("outline_size", 5)
	root.add_child(clock)
	toasts = VBoxContainer.new()
	toasts.anchor_left = 1.0
	toasts.anchor_right = 1.0
	toasts.offset_left = -480
	toasts.offset_right = -20
	toasts.offset_top = 16
	toasts.alignment = BoxContainer.ALIGNMENT_BEGIN
	toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(toasts)

func _centered_panel(root: Control, size: Vector2) -> PanelContainer:
	var p := PanelContainer.new()
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.offset_left = -size.x / 2
	p.offset_right = size.x / 2
	p.offset_top = -size.y / 2
	p.offset_bottom = size.y / 2
	p.visible = false
	root.add_child(p)
	return p

func _build_inventory(root: Control) -> void:
	inv_panel = _centered_panel(root, Vector2(1180, 640))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 24)
	inv_panel.add_child(h)
	var left := VBoxContainer.new()
	h.add_child(left)
	var t := Label.new()
	t.text = "Envanter  (yemek: tıkla = ye)"
	left.add_child(t)
	inv_grid = GridContainer.new()
	inv_grid.columns = 6
	left.add_child(inv_grid)
	store_box = VBoxContainer.new()
	h.add_child(store_box)
	store_title = Label.new()
	store_title.text = "Ortak Depo (tıkla = aktar)"
	store_box.add_child(store_title)
	store_grid = GridContainer.new()
	store_grid.columns = 6
	store_box.add_child(store_grid)
	var right := VBoxContainer.new()
	right.custom_minimum_size.x = 330
	h.add_child(right)
	craft_box = VBoxContainer.new()
	right.add_child(craft_box)
	skills_label = Label.new()
	right.add_child(skills_label)
	var close := Button.new()
	close.text = "Kapat [Tab]"
	close.pressed.connect(close_panels)
	right.add_child(close)

func _slot_button(s: Dictionary, cb: Callable) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(92, 76) if not Settings.use_touch_ui() else Vector2(104, 88)
	b.clip_text = true
	b.focus_mode = Control.FOCUS_NONE
	if s.is_empty():
		b.text = ""
		b.disabled = true
	else:
		b.text = "%s\nx%d" % [ItemDB.item_name(s.id), s.n]
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		var c: Color = ItemDB.ITEMS.get(s.id, {}).get("color", Color.GRAY)
		var st := StyleBoxFlat.new()
		st.bg_color = c.darkened(0.45)
		st.border_color = c
		st.set_border_width_all(2)
		st.set_corner_radius_all(4)
		b.add_theme_stylebox_override("normal", st)
		b.add_theme_font_size_override("font_size", 14 if not Settings.use_touch_ui() else 17)
		b.pressed.connect(cb)
	return b

func _refresh_inventory() -> void:
	if inv_panel == null or not inv_panel.visible:
		return
	var w: World = Game.world
	for c in inv_grid.get_children():
		c.queue_free()
	var inv: Inventory = w.my_inventory()
	if inv:
		for i in inv.size:
			var s: Dictionary = inv.slots[i]
			var idx := i
			inv_grid.add_child(_slot_button(s, func(): _on_inv_slot(idx)))
	for c in store_grid.get_children():
		c.queue_free()
	store_box.visible = storage_key != ""
	if storage_key != "" and w.inventories.has(storage_key):
		var st: Inventory = w.inventories[storage_key]
		for i in st.size:
			var idx := i
			store_grid.add_child(_slot_button(st.slots[i], func():
				w._to_server("request_transfer", [storage_key, idx, w.inv_key(Game.my_id())])))
	for c in craft_box.get_children():
		c.queue_free()
	var ct := Label.new()
	ct.text = "Üretim"
	craft_box.add_child(ct)
	for r in ItemDB.RECIPES:
		var b := Button.new()
		var rc: Dictionary = ItemDB.RECIPES[r]
		b.text = "%s\n%s" % [ItemDB.item_name(r), ItemDB.cost_text(rc.cost)]
		if rc.get("needs", "") == "fire":
			b.text += "  " + tr("(ateş başında)")
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		b.disabled = inv == null or not inv.has_all(rc.cost)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func(): w._to_server("request_craft", [r]))
		craft_box.add_child(b)
	_refresh_skills()

func _on_inv_slot(i: int) -> void:
	var w: World = Game.world
	var inv: Inventory = w.my_inventory()
	var s: Dictionary = inv.slots[i]
	if s.is_empty():
		return
	if storage_key != "":
		w._to_server("request_transfer", [w.inv_key(Game.my_id()), i, storage_key])
	elif ItemDB.is_food(s.id):
		w._to_server("request_use", [s.id])

func _refresh_skills() -> void:
	if skills_label == null:
		return
	var w: World = Game.world
	var lines := [tr("Beceriler")]
	for k in Skills.SKILLS:
		lines.append("  %s: %d" % [tr(Skills.SKILLS[k]), Skills.level(w.my_skills, k)])
	skills_label.text = "\n".join(lines)

func _build_build_menu(root: Control) -> void:
	build_panel = _centered_panel(root, Vector2(460, 360))
	var v := VBoxContainer.new()
	build_panel.add_child(v)
	var t := Label.new()
	t.text = "İnşa"
	v.add_child(t)
	for k in ItemDB.BUILDABLES:
		var b := Button.new()
		var d: Dictionary = ItemDB.BUILDABLES[k]
		b.text = "%s  —  %s" % [tr(d.name), ItemDB.cost_text(d.cost)]
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func():
			close_panels()
			if Game.local_player:
				Game.local_player.start_build(k))
		v.add_child(b)
	var c := Button.new()
	c.text = "Kapat [B]"
	c.pressed.connect(close_panels)
	v.add_child(c)

func _build_pause(root: Control) -> void:
	pause_panel = _centered_panel(root, Vector2(480, 560))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	pause_panel.add_child(v)
	var t := Label.new()
	t.text = "Duraklat (oyun devam eder)"
	v.add_child(t)
	var resume := Button.new()
	resume.text = "Devam"
	resume.pressed.connect(close_panels)
	v.add_child(resume)
	var save := Button.new()
	save.text = "Dünyayı Kaydet [F5]"
	save.disabled = not Game.is_server()
	save.pressed.connect(func(): Game.world.save_now())
	v.add_child(save)
	# Multiplayer: open a running single-player world to the local network.
	code_label = Label.new()
	code_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	code_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	v.add_child(code_label)
	open_btn = Button.new()
	open_btn.text = "Çok oyunculuya aç (aynı ağ)"
	open_btn.visible = Game.is_server()
	open_btn.pressed.connect(func():
		Net.set_open(true)
		_refresh_code())
	v.add_child(open_btn)
	_refresh_code()
	var gl := Label.new()
	gl.text = "Grafik"
	v.add_child(gl)
	var ob := OptionButton.new()
	var keys := Settings.PRESETS.keys()
	for i in keys.size():
		ob.add_item(tr(Settings.PRESETS[keys[i]].label), i)
		if keys[i] == Settings.preset:
			ob.select(i)
	ob.item_selected.connect(func(i): Settings.set_preset(keys[i]))
	v.add_child(ob)
	for pair in [["Müzik", "vol_music"], ["Efektler", "vol_sfx"]]:
		var h := HBoxContainer.new()
		var l := Label.new()
		l.text = pair[0]
		l.custom_minimum_size.x = 130
		h.add_child(l)
		var sl := HSlider.new()
		sl.max_value = 1.0
		sl.step = 0.01
		sl.value = Settings.get(pair[1])
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sl.value_changed.connect(func(x):
			Settings.set(pair[1], x)
			Settings.apply_audio()
			Settings.save_settings())
		h.add_child(sl)
		v.add_child(h)
	var tc := CheckButton.new()
	tc.text = "Dokunmatik arayüz (yeniden girince)"
	tc.button_pressed = Settings.force_touch_ui
	tc.toggled.connect(func(on):
		Settings.force_touch_ui = on
		Settings.save_settings())
	v.add_child(tc)
	var quit := Button.new()
	quit.text = tr("Ana Menüye Dön") + (tr(" (kaydeder)") if Game.is_server() else "")
	quit.pressed.connect(func(): get_tree().root.get_node("Main").return_to_menu())
	v.add_child(quit)

func _refresh_code() -> void:
	if code_label == null:
		return
	if Game.is_server() and Net.open:
		code_label.text = tr("Oda kodu: %s\nArkadaşların Çok Oyunculu > Katıl ekranına bu kodu yazsın (aynı Wi-Fi).") % Net.room_code()
		open_btn.visible = false
	elif Game.is_server():
		code_label.text = tr("Tek oyunculu oyun.")
	else:
		code_label.text = tr("Bir arkadaşının oyunundasın.")

# ------------------------------------------------------------------ panels

func any_open() -> bool:
	return inv_panel.visible or build_panel.visible or pause_panel.visible

func toggle_inventory() -> void:
	var open := not inv_panel.visible
	close_panels()
	if open:
		storage_key = ""
		inv_panel.visible = true
		_refresh_inventory()
	_update_mouse()

func open_storage(key: String) -> void:
	close_panels()
	storage_key = key
	inv_panel.visible = true
	_refresh_inventory()
	_update_mouse()

func toggle_build() -> void:
	var open := not build_panel.visible
	close_panels()
	build_panel.visible = open
	_update_mouse()

func close_panels() -> void:
	inv_panel.visible = false
	build_panel.visible = false
	pause_panel.visible = false
	storage_key = ""
	_update_mouse()

func _update_mouse() -> void:
	Game.ui_blocking = any_open()
	if Settings.use_touch_ui():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Game.ui_blocking else Input.MOUSE_MODE_CAPTURED

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("inventory"):
		toggle_inventory()
	elif event.is_action_pressed("build_menu"):
		if Game.local_player and Game.local_player.build_type != "":
			Game.local_player.cancel_build()
		else:
			toggle_build()
	elif event.is_action_pressed("ui_cancel"):
		if Game.local_player and Game.local_player.build_type != "":
			Game.local_player.cancel_build()
		elif any_open():
			close_panels()
		else:
			pause_panel.visible = true
			_update_mouse()
	elif event.is_action_pressed("quick_save") and Game.is_server():
		Game.world.save_now()
	elif event is InputEventMouseButton and event.pressed and not Game.ui_blocking \
			and not Settings.use_touch_ui() and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		_update_mouse()

func _process(_delta: float) -> void:
	var p: Player = Game.local_player
	if p and is_instance_valid(p):
		for k in bars:
			bars[k].value = p.stats[k]
		prompt.text = p.target_prompt()
	var w: World = Game.world
	var hh := int(w.time_of_day)
	var mm := int(fmod(w.time_of_day, 1.0) * 60.0)
	var role := tr("İstemci")
	if Game.is_server():
		role = (tr("Host") + "  ·  " + tr("Kod") + " " + Net.room_code()) if Net.open else tr("Tek oyunculu")
	clock.text = "%02d:%02d   %s   FPS %d" % [hh, mm, role, Engine.get_frames_per_second()]

func _toast(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 5)
	toasts.add_child(l)
	while toasts.get_child_count() > 6:
		toasts.get_child(0).free()
	var tw := create_tween()
	tw.tween_interval(3.5)
	tw.tween_property(l, "modulate:a", 0.0, 0.8)
	tw.tween_callback(l.queue_free)
