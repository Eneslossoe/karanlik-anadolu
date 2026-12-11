class_name UiTheme
extends RefCounted
## Shared look for menus, HUD and panels: dark leather windows with bronze
## ornamental frames (Kenney Fantasy UI Borders, CC0), wooden buttons and
## bars (Kenney UI Pack RPG Expansion, CC0), Cinzel titles and Alegreya Sans
## text (SIL OFL). Also small widget helpers used across the UI.

const BRONZE := Color(0.86, 0.63, 0.31)
const BRONZE_LIGHT := Color(1.0, 0.82, 0.52)
const BRONZE_DARK := Color(0.5, 0.34, 0.16)
const TEXT := Color(0.95, 0.91, 0.83)
const TEXT_DIM := Color(0.7, 0.64, 0.55)
const PANEL := Color(0.075, 0.062, 0.05, 0.94)
const PANEL_SOFT := Color(0.06, 0.05, 0.04, 0.62)
const SLOT := Color(0.14, 0.11, 0.085, 0.92)
const GOOD := Color(0.55, 0.85, 0.45)
const BAD := Color(0.95, 0.42, 0.35)

static var _theme: Theme
static var _bold: Font
static var _body: Font
static var _title: Font
static var _tex_cache := {}

const RPG := "res://assets/ui/rpg/%s.png"
const DARK_TEXT := Color(0.24, 0.15, 0.07)

static func touch() -> bool:
	return Settings.use_touch_ui()

static func font_size() -> int:
	return 22 if touch() else 18

static func _font(path: String) -> Font:
	if ResourceLoader.exists(path):
		return load(path)
	return ThemeDB.fallback_font

## Body text: Alegreya Sans (OFL). Bold: Alegreya Sans Bold. Titles: Cinzel (OFL).
static func body() -> Font:
	if _body == null:
		_body = _font("res://assets/ui/fonts/AlegreyaSans-Medium.ttf")
	return _body

static func bold() -> Font:
	if _bold == null:
		_bold = _font("res://assets/ui/fonts/AlegreyaSans-Bold.ttf")
	return _bold

static func title_font() -> Font:
	if _title == null:
		_title = _font("res://assets/ui/fonts/Cinzel-Bold.ttf")
	return _title

static func tex(name: String) -> Texture2D:
	if not _tex_cache.has(name):
		var p := RPG % name
		_tex_cache[name] = load(p) if ResourceLoader.exists(p) else null
	return _tex_cache[name]

## 9-slice box from one of the RPG textures (Kenney CC0).
static func tex_box(name: String, margin: float, pad_x: float, pad_y: float, modulate := Color.WHITE) -> StyleBox:
	var t := tex(name)
	if t == null:
		return box(PANEL, BRONZE_DARK, 1, int(pad_x))
	var s := StyleBoxTexture.new()
	s.texture = t
	s.texture_margin_left = margin
	s.texture_margin_right = margin
	s.texture_margin_top = margin
	s.texture_margin_bottom = margin
	s.content_margin_left = pad_x
	s.content_margin_right = pad_x
	s.content_margin_top = pad_y
	s.content_margin_bottom = pad_y
	s.modulate_color = modulate
	return s

static func _btn_box(name: String, pad: int, modulate := Color.WHITE) -> StyleBox:
	var s := tex_box(name, 18, pad + 10, pad * 0.55 + 2, modulate) as StyleBox
	if s is StyleBoxTexture:
		s.texture_margin_bottom = 22
		s.content_margin_bottom = pad * 0.55 + 6
	return s

static func get_theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	var fs := font_size()
	t.default_font = body()
	t.default_font_size = fs
	t.set_color("font_color", "Label", TEXT)
	for c in ["Button", "OptionButton", "CheckButton", "CheckBox"]:
		t.set_color("font_color", c, Color(1.0, 0.95, 0.86))
		t.set_color("font_hover_color", c, Color(1.0, 0.98, 0.9))
		t.set_color("font_pressed_color", c, BRONZE_LIGHT)
		t.set_color("font_focus_color", c, TEXT)
		t.set_color("font_hover_pressed_color", c, BRONZE_LIGHT)
		t.set_color("font_disabled_color", c, Color(0.62, 0.55, 0.46))
		t.set_color("font_outline_color", c, Color(0.16, 0.09, 0.04, 0.9))
		t.set_constant("outline_size", c, 4)
	t.set_font("font", "Button", bold())
	t.set_font("font", "TabContainer", bold())
	var pad := 16 if touch() else 11
	t.set_stylebox("normal", "Button", _btn_box("btn", pad, Color(0.82, 0.74, 0.66)))
	t.set_stylebox("hover", "Button", _btn_box("btn", pad, Color(1.0, 0.92, 0.82)))
	t.set_stylebox("pressed", "Button", _btn_box("btn_pressed", pad, Color(0.9, 0.82, 0.72)))
	t.set_stylebox("hover_pressed", "Button", _btn_box("btn_pressed", pad, Color(0.95, 0.86, 0.76)))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_stylebox("disabled", "Button", _btn_box("btn", pad, Color(0.42, 0.38, 0.34, 0.9)))
	t.set_stylebox("panel", "PanelContainer", panel_box())
	t.set_stylebox("panel", "Panel", panel_box())
	t.set_stylebox("normal", "LineEdit", tex_box("inset_wood", 16, pad + 6, pad * 0.6, Color(0.45, 0.38, 0.32)))
	t.set_stylebox("focus", "LineEdit", tex_box("inset_wood", 16, pad + 6, pad * 0.6, Color(0.6, 0.5, 0.4)))
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_color("font_placeholder_color", "LineEdit", Color(0.62, 0.56, 0.48))
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		t.set_stylebox(st, "OptionButton", t.get_stylebox(st if st != "focus" else "normal", "Button"))
		t.set_stylebox(st, "CheckButton", StyleBoxEmpty.new())
	t.set_stylebox("panel", "PopupMenu", tex_box("window", 24, 14, 12))
	t.set_color("font_color", "PopupMenu", TEXT)
	t.set_color("font_hover_color", "PopupMenu", BRONZE_LIGHT)
	t.set_stylebox("hover", "PopupMenu", box(Color(0.28, 0.19, 0.1), BRONZE_DARK, 0, 6))
	t.set_constant("v_separation", "PopupMenu", 14 if touch() else 8)
	t.set_stylebox("panel", "TabContainer", tex_box("card", 22, 18, 14))
	t.set_stylebox("tab_selected", "TabContainer", _btn_box("btn", pad - 2, Color(1.0, 0.9, 0.78)))
	t.set_stylebox("tab_unselected", "TabContainer", _btn_box("btn", pad - 2, Color(0.45, 0.4, 0.36)))
	t.set_stylebox("tab_hovered", "TabContainer", _btn_box("btn", pad - 2, Color(0.7, 0.62, 0.54)))
	t.set_constant("side_margin", "TabContainer", 4)
	t.set_color("font_selected_color", "TabContainer", Color(1.0, 0.96, 0.86))
	t.set_color("font_unselected_color", "TabContainer", Color(0.85, 0.78, 0.68))
	t.set_color("font_hovered_color", "TabContainer", TEXT)
	t.set_color("font_outline_color", "TabContainer", Color(0.16, 0.09, 0.04, 0.9))
	t.set_constant("outline_size", "TabContainer", 4)
	var grab := StyleBoxFlat.new()
	grab.bg_color = BRONZE
	grab.set_corner_radius_all(8)
	t.set_stylebox("grabber_area", "HSlider", grab)
	t.set_stylebox("grabber_area_highlight", "HSlider", grab)
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.2, 0.15, 0.1)
	track.set_corner_radius_all(8)
	track.content_margin_top = 7 if touch() else 5
	track.content_margin_bottom = 7 if touch() else 5
	t.set_stylebox("slider", "HSlider", track)
	var knob: Texture2D = tex("round") if tex("round") else _circle_tex(28 if touch() else 20, BRONZE_LIGHT)
	t.set_icon("grabber", "HSlider", knob)
	t.set_icon("grabber_highlight", "HSlider", knob)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.5, 0.36, 0.2, 0.7)
	sb.set_corner_radius_all(6)
	t.set_stylebox("grabber", "VScrollBar", sb)
	t.set_stylebox("grabber_highlight", "VScrollBar", sb)
	t.set_stylebox("grabber_pressed", "VScrollBar", sb)
	var sbg := StyleBoxFlat.new()
	sbg.bg_color = Color(0, 0, 0, 0.25)
	sbg.set_corner_radius_all(6)
	sbg.content_margin_left = 6 if touch() else 4
	sbg.content_margin_right = 6 if touch() else 4
	t.set_stylebox("scroll", "VScrollBar", sbg)
	_theme = t
	return t

static func box(bg: Color, border: Color, bw: int, pad: int, radius := 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad + 6
	s.content_margin_right = pad + 6
	s.content_margin_top = pad * 0.6
	s.content_margin_bottom = pad * 0.6
	s.anti_aliasing = true
	return s

## Window: dark leather with a bronze ornamental frame.
static func panel_box() -> StyleBox:
	return tex_box("window", 26, 30, 24)

## Inner card (recipe rows, build cards, detail panes).
static func card_box(pad := 14.0) -> StyleBox:
	return tex_box("card", 22, pad + 6, pad)

## Small HUD frames (stats, clock, prompt, feed).
static func pill_box(_bg := PANEL_SOFT, _border := Color(0.42, 0.3, 0.16, 0.6)) -> StyleBox:
	return tex_box("hud", 18, 22, 9)

## Item slot frames.
static func slot_box(highlight := false) -> StyleBox:
	return tex_box("slot_hl" if highlight else "slot", 16, 5, 5)

static func _tab(bg: Color, line: Color, pad: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = line
	s.border_width_bottom = 3
	s.corner_radius_top_left = 8
	s.corner_radius_top_right = 8
	s.content_margin_left = pad + 8
	s.content_margin_right = pad + 8
	s.content_margin_top = pad * 0.55
	s.content_margin_bottom = pad * 0.55
	return s

static func _circle_tex(d: int, c: Color) -> ImageTexture:
	var img := Image.create(d, d, false, Image.FORMAT_RGBA8)
	var r := d * 0.5
	for y in d:
		for x in d:
			var dist := Vector2(x + 0.5 - r, y + 0.5 - r).length()
			img.set_pixel(x, y, Color(c, clampf(r - dist, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)

## Primary (call to action) button style.
static func primary(b: Button) -> Button:
	var pad := 16 if touch() else 11
	b.add_theme_stylebox_override("normal", _btn_box("btn_primary", pad))
	b.add_theme_stylebox_override("hover", _btn_box("btn_primary", pad, Color(1.08, 1.05, 1.0)))
	b.add_theme_stylebox_override("pressed", _btn_box("btn_primary_pressed", pad))
	b.add_theme_stylebox_override("hover_pressed", _btn_box("btn_primary_pressed", pad))
	b.add_theme_stylebox_override("disabled", _btn_box("btn_primary", pad, Color(0.55, 0.52, 0.48, 0.85)))
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, DARK_TEXT)
	b.add_theme_color_override("font_disabled_color", Color(0.3, 0.26, 0.22))
	b.add_theme_constant_override("outline_size", 0)
	return b

static func button(text: String, cb: Callable, icon_name := "", is_primary := false) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	if icon_name != "":
		b.icon = icon(icon_name)
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 30 if touch() else 24)
	if is_primary:
		primary(b)
	b.pressed.connect(cb)
	return b

static func icon(name: String) -> Texture2D:
	var p := "res://assets/ui/icons/%s.png" % name
	return load(p) if ResourceLoader.exists(p) else null

static func icon_rect(tex: Texture2D, sz: float, tint := Color.WHITE) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(sz, sz)
	r.modulate = tint
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

static func title(text: String, size := 30) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", title_font())
	l.add_theme_color_override("font_outline_color", Color(0.1, 0.06, 0.03, 0.9))
	l.add_theme_constant_override("outline_size", 5)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", BRONZE)
	return l

static func heading(text: String) -> Label:
	var l := title(text, font_size())
	l.add_theme_color_override("font_color", BRONZE_LIGHT)
	return l

static func dim(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", TEXT_DIM)
	l.add_theme_font_size_override("font_size", font_size() - 2)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

static func outlined(l: Label, size := 0) -> Label:
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 6)
	if size > 0:
		l.add_theme_font_size_override("font_size", size)
	return l
