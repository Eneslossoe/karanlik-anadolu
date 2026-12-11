class_name SettingsPanel
extends TabContainer
## Settings tabs shared by the main menu and the in-game pause menu:
## General (language, graphics, FPS), Audio, Controls (key rebinding), Touch.

signal language_changed
signal edit_touch_requested

var _rebinding := ""
var _rebind_btn: Button

func _ready() -> void:
	_build()

func _build() -> void:
	for c in get_children():
		c.queue_free()
	# General
	var gen := _tab("Genel")
	var lang := OptionButton.new()
	var lk := Settings.LANGUAGES.keys()
	for i in lk.size():
		lang.add_item(Settings.LANGUAGES[lk[i]])
		if lk[i] == Settings.language:
			lang.select(i)
	lang.item_selected.connect(func(i):
		Settings.set_language(lk[i])
		Settings.save_settings()
		language_changed.emit())
	_row(gen, "Dil / Language", lang)
	var gfx := OptionButton.new()
	var pk: Array = Settings.PRESETS.keys().filter(func(k): return String(k).begins_with("mobile") == Settings.is_mobile() or not Settings.is_mobile())
	for i in pk.size():
		gfx.add_item(tr(Settings.PRESETS[pk[i]].label))
		if pk[i] == Settings.preset:
			gfx.select(i)
	gfx.item_selected.connect(func(i): Settings.set_preset(pk[i]))
	_row(gen, "Grafik kalitesi", gfx)
	if Settings.is_mobile():
		gen.add_child(UiTheme.dim("Telefonlarda Mobil - Orta önerilir. Isınma ya da takılma olursa Mobil - Düşük seç."))
	_check(gen, "FPS göster", Settings.show_fps, func(on): Settings.show_fps = on)
	var dif := OptionButton.new()
	for i in Settings.DIFFICULTY.size():
		dif.add_item(tr(Settings.DIFFICULTY[i]))
	dif.select(Settings.difficulty)
	dif.item_selected.connect(func(i):
		Settings.difficulty = i
		Settings.save_settings())
	_row(gen, "Zorluk", dif)
	gen.add_child(UiTheme.dim("Zor: düşmanlar daha sert vurur, açlık ve susuzluk daha hızlı artar, can daha yavaş dolar."))
	# Audio
	var au := _tab("Ses")
	_slider(au, "Genel ses", Settings.vol_master, func(x): Settings.vol_master = x)
	_slider(au, "Müzik", Settings.vol_music, func(x): Settings.vol_music = x)
	_slider(au, "Efektler", Settings.vol_sfx, func(x): Settings.vol_sfx = x)
	# Controls
	var ct := _tab("Kontroller")
	_slider(ct, "Fare hassasiyeti", Settings.mouse_sensitivity / 0.005, func(x):
		Settings.mouse_sensitivity = maxf(0.0003, x * 0.005))
	_check(ct, "Dikey ekseni ters çevir", Settings.invert_y, func(on): Settings.invert_y = on)
	ct.add_child(UiTheme.dim("Bir tuşu değiştirmek için düğmesine bas, sonra yeni tuşa bas (Esc: iptal)."))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	for act in Settings.ACTION_LABELS:
		var l := Label.new()
		l.text = Settings.ACTION_LABELS[act]
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(l)
		var b := Button.new()
		b.text = Settings.key_text(act)
		b.custom_minimum_size.x = 220
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func():
			_rebinding = act
			_rebind_btn = b
			b.text = tr("Bir tuşa bas..."))
		grid.add_child(b)
	ct.add_child(grid)
	ct.add_child(UiTheme.button("Varsayılan tuşlar", func():
		Settings.reset_keys()
		_rebuild_keep_tab()))
	# Touch
	var tc := _tab("Dokunmatik")
	var en := CheckButton.new()
	en.text = "Dokunmatik kontrolleri göster"
	en.button_pressed = Settings.use_touch_ui()
	en.disabled = Settings.is_mobile()
	en.toggled.connect(func(on):
		Settings.force_touch_ui = on
		Settings.save_settings())
	tc.add_child(en)
	_slider(tc, "Bakış hassasiyeti", Settings.touch_sensitivity / 0.012, func(x):
		Settings.touch_sensitivity = maxf(0.001, x * 0.012))
	_slider(tc, "Buton boyutu", (Settings.touch_scale - 0.6) / 1.0, func(x):
		Settings.touch_scale = 0.6 + x * 1.0)
	_slider(tc, "Buton saydamlığı", Settings.touch_opacity, func(x):
		Settings.touch_opacity = clampf(x, 0.2, 1.0))
	_check(tc, "Joystick'i sonuna kadar itince koş", Settings.auto_sprint, func(on): Settings.auto_sprint = on)
	tc.add_child(UiTheme.button("Buton yerleşimini düzenle", func(): edit_touch_requested.emit(), "wrench"))

func _rebuild_keep_tab() -> void:
	var cur := current_tab
	_build()
	await get_tree().process_frame
	current_tab = cur

func _tab(title: String) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.name = title
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var m := MarginContainer.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 12)
	sc.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	m.add_child(v)
	add_child(sc)
	set_tab_title(get_tab_count() - 1, tr(title))
	return v

func _check(parent: Control, text: String, value: bool, cb: Callable) -> void:
	var c := CheckButton.new()
	c.text = text
	c.button_pressed = value
	c.focus_mode = Control.FOCUS_NONE
	c.toggled.connect(func(on):
		cb.call(on)
		Settings.save_settings())
	parent.add_child(c)

func _slider(parent: Control, label: String, value: float, cb: Callable) -> void:
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.01
	s.value = clampf(value, 0.0, 1.0)
	s.custom_minimum_size.x = 260
	s.focus_mode = Control.FOCUS_NONE
	s.value_changed.connect(func(x):
		cb.call(x)
		Settings.apply_audio()
		Settings.save_settings())
	_row(parent, label, s)

func _row(parent: Control, label: String, ctl: Control) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	var l := Label.new()
	l.text = label
	l.custom_minimum_size.x = 230
	h.add_child(l)
	ctl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(ctl)
	parent.add_child(h)

func _input(event: InputEvent) -> void:
	if _rebinding == "" or not (event is InputEventKey) or not event.pressed:
		return
	get_viewport().set_input_as_handled()
	if event.physical_keycode != KEY_ESCAPE:
		Settings.rebind(_rebinding, event.physical_keycode)
	_rebinding = ""
	_rebuild_keep_tab()
