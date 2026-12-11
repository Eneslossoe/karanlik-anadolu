class_name MainMenu
extends Control
## Title screen: New game, Continue, Multiplayer (host / join by code or LAN
## list), Settings (language, graphics, audio, controls, touch layout).
## Emits requests; Main starts the session.

signal new_game(slot: String)
signal continue_game(slot: String)
signal host_game(slot: String)
signal join_game(address: String)   ## room code or IP

const BG := "res://assets/ui/menu_bg.jpg"

var status: Label
var _content: PanelContainer
var _page := ""
var _rebinding := ""
var _rebind_btn: Button
var _lan_box: VBoxContainer

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	# Parent is a plain Node, so size to the viewport explicitly.
	_fit()
	get_viewport().size_changed.connect(_fit)
	theme = UiTheme.get_theme()
	_build()

func _fit() -> void:
	position = Vector2.ZERO
	size = get_viewport_rect().size

func _build() -> void:
	for c in get_children():
		c.queue_free()
	var bg := ColorRect.new()
	bg.color = Color(0.07, 0.055, 0.04)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	if ResourceLoader.exists(BG):
		var img := TextureRect.new()
		img.texture = load(BG)
		img.set_anchors_preset(Control.PRESET_FULL_RECT)
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		add_child(img)
	# Darken the left side for the menu column.
	var shade := TextureRect.new()
	var gt := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(0.03, 0.02, 0.01, 0.92))
	g.set_color(1, Color(0.03, 0.02, 0.01, 0.15))
	gt.gradient = g
	gt.fill_to = Vector2(1, 0)
	shade.texture = gt
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(shade)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 36)
	add_child(margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 36)
	margin.add_child(row)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 360
	left.add_theme_constant_override("separation", 12)
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(left)
	var t := UiTheme.title("KARANLIK ANADOLU", 46)
	left.add_child(t)
	left.add_child(UiTheme.dim("MÖ 1200 — Hitit'in çöküşünden sonra"))
	var sp := Control.new()
	sp.custom_minimum_size.y = 18
	left.add_child(sp)
	var infos := SaveManager.list_infos()
	_menu_button(left, "Yeni Oyun", func(): _show("new"))
	var cont := _menu_button(left, "Oyuna Devam Et", func(): _show("continue"))
	cont.disabled = infos.is_empty()
	_menu_button(left, "Çok Oyunculu", func(): _show("multi"))
	_menu_button(left, "Ayarlar", func(): _show("settings"))
	_menu_button(left, "Çıkış", func(): get_tree().quit())
	status = Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.add_theme_color_override("font_color", Color(1.0, 0.75, 0.45))
	left.add_child(status)
	var ver := UiTheme.dim("v%s · %s" % [ProjectSettings.get_setting("application/config/version", "0.2"),
		tr("Prototip")])
	left.add_child(ver)
	_content = PanelContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.visible = false
	row.add_child(_content)
	if _page != "":
		_show(_page)

func _menu_button(parent: Control, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 64 if Settings.use_touch_ui() else 52
	b.add_theme_font_size_override("font_size", UiTheme.font_size() + 4)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

func set_status(t: String) -> void:
	if status:
		status.text = t

func _show(page: String) -> void:
	_page = page
	Net.stop_scan()
	for c in _content.get_children():
		c.queue_free()
	_content.visible = true
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_content.add_child(scroll)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 12)
	scroll.add_child(v)
	match page:
		"new": _page_new(v)
		"continue": _page_continue(v)
		"multi": _page_multi(v)
		"settings": _page_settings(v)

# ------------------------------------------------------------------ pages

func _page_new(v: VBoxContainer) -> void:
	v.add_child(UiTheme.title("Yeni Oyun"))
	var name_e := _line(v, "Dünya adı", SaveManager.free_slot(tr("Anadolu")))
	_character_box(v)
	var go := Button.new()
	go.text = "Başla"
	go.custom_minimum_size.y = 56
	go.pressed.connect(func():
		new_game.emit(SaveManager.free_slot(name_e.text)))
	v.add_child(go)

func _page_continue(v: VBoxContainer) -> void:
	v.add_child(UiTheme.title("Oyuna Devam Et"))
	var infos := SaveManager.list_infos()
	if infos.is_empty():
		v.add_child(UiTheme.dim("Kayıtlı oyun yok."))
		return
	for i in infos.size():
		var info: Dictionary = infos[i]
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		var play := Button.new()
		play.text = "%s\n%s · %s" % [info.slot, info.saved_at.replace("T", " ").left(16),
			tr("%d oyuncu") % info.players]
		play.alignment = HORIZONTAL_ALIGNMENT_LEFT
		play.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		play.custom_minimum_size.y = 64
		play.pressed.connect(func(): continue_game.emit(info.slot))
		h.add_child(play)
		var host := Button.new()
		host.text = "Ağda Aç"
		host.tooltip_text = tr("Bu dünyayı çok oyunculu olarak başlat")
		host.pressed.connect(func(): host_game.emit(info.slot))
		h.add_child(host)
		var del := Button.new()
		del.text = "Sil"
		del.pressed.connect(func():
			if del.text == tr("Emin misin?"):
				SaveManager.delete_slot(info.slot)
				_build()
				_show("continue")
			else:
				del.text = tr("Emin misin?"))
		h.add_child(del)
		v.add_child(h)
	_character_box(v)

func _page_multi(v: VBoxContainer) -> void:
	v.add_child(UiTheme.title("Çok Oyunculu"))
	v.add_child(UiTheme.dim("Aynı Wi-Fi / yerel ağdaki en fazla 4 oyuncu. Oyunu kuran kişi bir oda kodu alır; diğerleri bu kodla katılır."))
	_character_box(v)
	v.add_child(HSeparator.new())
	v.add_child(UiTheme.title("Oyuna Katıl", 24))
	var h := HBoxContainer.new()
	var code := LineEdit.new()
	code.placeholder_text = tr("Oda kodu (örn. K7M-4QXA)")
	code.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	code.max_length = 9
	code.text_changed.connect(func(t):
		var up: String = t.to_upper()
		if up != t:
			var c := code.caret_column
			code.text = up
			code.caret_column = c)
	h.add_child(code)
	var jb := Button.new()
	jb.text = "Katıl"
	jb.pressed.connect(func(): join_game.emit(code.text.strip_edges()))
	h.add_child(jb)
	v.add_child(h)
	v.add_child(UiTheme.dim("Ağdaki oyunlar (otomatik aranıyor):"))
	_lan_box = VBoxContainer.new()
	v.add_child(_lan_box)
	_refresh_lan([])
	if not Net.lan_games_changed.is_connected(_refresh_lan):
		Net.lan_games_changed.connect(_refresh_lan)
	Net.start_scan()
	var ip_row := HBoxContainer.new()
	var ip := LineEdit.new()
	ip.text = Settings.last_ip
	ip.placeholder_text = "IP"
	ip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ip_row.add_child(ip)
	var ib := Button.new()
	ib.text = "IP ile bağlan"
	ib.pressed.connect(func():
		Settings.last_ip = ip.text.strip_edges()
		Settings.save_settings()
		join_game.emit(Settings.last_ip))
	ip_row.add_child(ib)
	v.add_child(ip_row)
	v.add_child(HSeparator.new())
	v.add_child(UiTheme.title("Oyun Kur", 24))
	var world := OptionButton.new()
	world.add_item(tr("Yeni dünya"))
	var infos := SaveManager.list_infos()
	for info in infos:
		world.add_item(info.slot)
	v.add_child(world)
	var hb := Button.new()
	hb.text = "Oyunu Kur ve Kodu Al"
	hb.custom_minimum_size.y = 56
	hb.pressed.connect(func():
		var slot: String = SaveManager.free_slot(tr("Anadolu")) if world.selected == 0 \
			else infos[world.selected - 1].slot
		host_game.emit(slot))
	v.add_child(hb)

func _refresh_lan(games: Array) -> void:
	if _lan_box == null or not is_instance_valid(_lan_box):
		return
	for c in _lan_box.get_children():
		c.queue_free()
	if games.is_empty():
		_lan_box.add_child(UiTheme.dim("— Henüz oyun bulunamadı —"))
		return
	for g in games:
		var b := Button.new()
		b.text = "%s  ·  %s  ·  %d/%d  ·  %s" % [g.get("name", "?"), g.get("host", "?"),
			int(g.get("players", 0)), int(g.get("max", 4)), g.get("code", "")]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(func(): join_game.emit(g.ip))
		_lan_box.add_child(b)

## Name, body and background, shared by the start pages.
func _character_box(v: VBoxContainer) -> void:
	v.add_child(UiTheme.title("Karakter", 22))
	var name_e := _line(v, "Adın", Settings.player_name if Settings.player_name != "" else tr("Gezgin"))
	name_e.text_changed.connect(func(t):
		Settings.player_name = t.strip_edges()
		Settings.save_settings())
	if Settings.player_name == "":
		Settings.player_name = name_e.text
	var look := OptionButton.new()
	look.add_item(tr("Erkek"))
	look.add_item(tr("Kadın"))
	look.select(1 if Settings.look == "f" else 0)
	look.item_selected.connect(func(i):
		Settings.look = "f" if i == 1 else "m"
		Settings.save_settings())
	_row(v, "Görünüm", look)
	var bgs := Skills.BACKGROUNDS.keys()
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	var group := ButtonGroup.new()
	for k in bgs:
		var d: Dictionary = Skills.BACKGROUNDS[k]
		var b := Button.new()
		b.toggle_mode = true
		b.button_group = group
		b.text = "%s\n%s" % [tr(d.name), tr(d.desc)]
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(220, 84)
		b.button_pressed = k == Settings.background
		b.pressed.connect(func():
			Settings.background = k
			Settings.save_settings())
		grid.add_child(b)
	v.add_child(UiTheme.dim("Geçmiş (başlangıç becerileri; sınıf yok, her şeyi öğrenebilirsin):"))
	v.add_child(grid)

func _page_settings(v: VBoxContainer) -> void:
	v.add_child(UiTheme.title("Ayarlar"))
	var tabs := TabContainer.new()
	tabs.custom_minimum_size.y = 520
	v.add_child(tabs)
	# General
	var gen := _tab(tabs, "Genel")
	var lang := OptionButton.new()
	var lk := Settings.LANGUAGES.keys()
	for i in lk.size():
		lang.add_item(Settings.LANGUAGES[lk[i]])
		if lk[i] == Settings.language:
			lang.select(i)
	lang.item_selected.connect(func(i):
		Settings.set_language(lk[i])
		Settings.save_settings()
		_build())
	_row(gen, "Dil / Language", lang)
	var gfx := OptionButton.new()
	var pk := Settings.PRESETS.keys()
	for i in pk.size():
		gfx.add_item(tr(Settings.PRESETS[pk[i]].label))
		if pk[i] == Settings.preset:
			gfx.select(i)
	gfx.item_selected.connect(func(i): Settings.set_preset(pk[i]))
	_row(gen, "Grafik kalitesi", gfx)
	# Audio
	var au := _tab(tabs, "Ses")
	_slider(au, "Genel ses", Settings.vol_master, func(x): Settings.vol_master = x)
	_slider(au, "Müzik", Settings.vol_music, func(x): Settings.vol_music = x)
	_slider(au, "Efektler", Settings.vol_sfx, func(x): Settings.vol_sfx = x)
	# Controls
	var ct := _tab(tabs, "Kontroller")
	_slider(ct, "Fare hassasiyeti", Settings.mouse_sensitivity / 0.005, func(x):
		Settings.mouse_sensitivity = maxf(0.0003, x * 0.005))
	var inv := CheckButton.new()
	inv.text = "Dikey ekseni ters çevir"
	inv.button_pressed = Settings.invert_y
	inv.toggled.connect(func(on):
		Settings.invert_y = on
		Settings.save_settings())
	ct.add_child(inv)
	ct.add_child(UiTheme.dim("Bir tuşu değiştirmek için düğmesine bas, sonra yeni tuşa bas (Esc: iptal)."))
	var grid := GridContainer.new()
	grid.columns = 2
	for act in Settings.ACTION_LABELS:
		var l := Label.new()
		l.text = Settings.ACTION_LABELS[act]
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(l)
		var b := Button.new()
		b.text = Settings.key_text(act)
		b.custom_minimum_size.x = 200
		b.pressed.connect(func():
			_rebinding = act
			_rebind_btn = b
			b.text = tr("Bir tuşa bas..."))
		grid.add_child(b)
	ct.add_child(grid)
	var rk := Button.new()
	rk.text = "Varsayılan tuşlar"
	rk.pressed.connect(func():
		Settings.reset_keys()
		_show("settings"))
	ct.add_child(rk)
	# Touch
	var tc := _tab(tabs, "Dokunmatik")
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
	var ed := Button.new()
	ed.text = "Buton yerleşimini düzenle"
	ed.pressed.connect(open_touch_editor)
	tc.add_child(ed)

func _tab(tabs: TabContainer, title: String) -> VBoxContainer:
	var m := MarginContainer.new()
	m.name = title
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 12)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	m.add_child(v)
	tabs.add_child(m)
	tabs.set_tab_title(tabs.get_tab_count() - 1, tr(title))
	return v

func _slider(parent: Control, label: String, value: float, cb: Callable) -> void:
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.01
	s.value = clampf(value, 0.0, 1.0)
	s.custom_minimum_size.x = 260
	s.value_changed.connect(func(x):
		cb.call(x)
		Settings.apply_audio()
		Settings.save_settings())
	_row(parent, label, s)

func _line(parent: Control, label: String, value: String) -> LineEdit:
	var e := LineEdit.new()
	e.text = value
	_row(parent, label, e)
	return e

func _row(parent: Control, label: String, ctl: Control) -> void:
	var h := HBoxContainer.new()
	var l := Label.new()
	l.text = label
	l.custom_minimum_size.x = 210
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
	_show("settings")

## Full-screen editor for the touch buttons (works with mouse too).
func open_touch_editor() -> void:
	var layer := Control.new()
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(layer)
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.04, 0.03, 0.85)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var tcs: Control = preload("res://scripts/ui/touch_controls.gd").new()
	layer.add_child(tcs)
	tcs.set_edit_mode(true)
	var bar := HBoxContainer.new()
	bar.set_anchors_preset(Control.PRESET_CENTER)
	bar.add_theme_constant_override("separation", 10)
	layer.add_child(bar)
	var info := Label.new()
	info.text = "Butonları sürükleyerek yerleştir."
	bar.add_child(info)
	for pair in [["Kaydet", func():
			tcs.save_layout()
			layer.queue_free()],
		["Varsayılan", func(): tcs.reset_layout()],
		["İptal", func(): layer.queue_free()]]:
		var b := Button.new()
		b.text = pair[0]
		b.pressed.connect(pair[1])
		bar.add_child(b)
	bar.position = Vector2(size.x * 0.5 - 330, size.y * 0.42)
