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
var _lan_box: VBoxContainer

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Parent is a plain Node, so size to the viewport explicitly.
	_fit()
	get_viewport().size_changed.connect(_fit)
	theme = UiTheme.get_theme()
	_build()

func _notification(what: int) -> void:
	# Android back: close the open page; on the start page, quit.
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree():
		if _content and _content.visible:
			_page = ""
			_content.visible = false
			Net.stop_scan()
		else:
			get_tree().quit()

func _fit() -> void:
	position = Vector2.ZERO
	size = get_viewport_rect().size

func _build() -> void:
	for c in get_children():
		c.queue_free()
	var bg := ColorRect.new()
	bg.color = Color(0.07, 0.055, 0.04)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	if ResourceLoader.exists(BG):
		var img := TextureRect.new()
		img.texture = load(BG)
		img.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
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
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(shade)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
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
	_menu_button(left, "Yeni Oyun", func(): _show("new"), "right")
	var cont := _menu_button(left, "Oyuna Devam Et", func(): _show("continue"), "save")
	cont.disabled = infos.is_empty()
	_menu_button(left, "Çok Oyunculu", func(): _show("multi"), "multiplayer")
	_menu_button(left, "Ayarlar", func(): _show("settings"), "cog")
	_menu_button(left, "Çıkış", func(): get_tree().quit(), "exitLeft")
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

func _menu_button(parent: Control, text: String, cb: Callable, icon_name := "") -> Button:
	var b := Button.new()
	b.text = text
	if icon_name != "":
		b.icon = UiTheme.icon(icon_name)
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 28)
		b.add_theme_constant_override("h_separation", 14)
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
	UiTheme.primary(go)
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
	UiTheme.primary(jb)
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
	UiTheme.primary(hb)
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
	var sp := SettingsPanel.new()
	sp.custom_minimum_size.y = 560
	sp.language_changed.connect(_build)
	sp.edit_touch_requested.connect(func(): TouchControls.open_editor(self))
	v.add_child(sp)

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
