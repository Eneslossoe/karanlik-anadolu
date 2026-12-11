class_name UiTheme
extends RefCounted
## Shared look for menus, HUD and panels: dark earthen glass panels, bronze
## accents, rounded corners. Also small widget helpers used across the UI.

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
static var _bold: FontVariation

static func touch() -> bool:
	return Settings.use_touch_ui()

static func font_size() -> int:
	return 22 if touch() else 18

static func bold() -> FontVariation:
	if _bold == null:
		_bold = FontVariation.new()
		_bold.base_font = ThemeDB.fallback_font
		_bold.variation_embolden = 0.7
	return _bold

static func get_theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	var fs := font_size()
	t.default_font_size = fs
	t.set_color("font_color", "Label", TEXT)
	for c in ["Button", "OptionButton", "CheckButton", "CheckBox"]:
		t.set_color("font_color", c, TEXT)
		t.set_color("font_hover_color", c, BRONZE_LIGHT)
		t.set_color("font_pressed_color", c, BRONZE_LIGHT)
		t.set_color("font_focus_color", c, TEXT)
		t.set_color("font_hover_pressed_color", c, BRONZE_LIGHT)
		t.set_color("font_disabled_color", c, Color(0.48, 0.44, 0.38))
	t.set_font("font", "Button", bold())
	t.set_font("font", "TabContainer", bold())
	var pad := 16 if touch() else 11
	t.set_stylebox("normal", "Button", box(Color(0.15, 0.115, 0.085, 0.95), Color(0.42, 0.29, 0.15), 1, pad))
	t.set_stylebox("hover", "Button", box(Color(0.22, 0.16, 0.1, 0.97), BRONZE, 1, pad))
	t.set_stylebox("pressed", "Button", box(Color(0.3, 0.2, 0.1, 0.98), BRONZE_LIGHT, 2, pad))
	t.set_stylebox("hover_pressed", "Button", box(Color(0.3, 0.2, 0.1, 0.98), BRONZE_LIGHT, 2, pad))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_stylebox("disabled", "Button", box(Color(0.11, 0.095, 0.08, 0.75), Color(0.25, 0.21, 0.17), 1, pad))
	t.set_stylebox("panel", "PanelContainer", panel_box())
	t.set_stylebox("panel", "Panel", panel_box())
	t.set_stylebox("normal", "LineEdit", box(Color(0.04, 0.035, 0.03, 0.95), Color(0.38, 0.27, 0.15), 1, pad))
	t.set_stylebox("focus", "LineEdit", box(Color(0.04, 0.035, 0.03, 0.95), BRONZE, 2, pad))
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_color("font_placeholder_color", "LineEdit", Color(0.5, 0.46, 0.4))
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		t.set_stylebox(st, "OptionButton", t.get_stylebox(st if st != "focus" else "normal", "Button"))
		t.set_stylebox(st, "CheckButton", StyleBoxEmpty.new())
	t.set_stylebox("panel", "PopupMenu", box(Color(0.1, 0.08, 0.06, 0.98), BRONZE_DARK, 1, 8))
	t.set_color("font_color", "PopupMenu", TEXT)
	t.set_color("font_hover_color", "PopupMenu", BRONZE_LIGHT)
	t.set_stylebox("hover", "PopupMenu", box(Color(0.28, 0.19, 0.1), BRONZE_DARK, 0, 6))
	t.set_constant("v_separation", "PopupMenu", 14 if touch() else 8)
	t.set_stylebox("panel", "TabContainer", box(Color(0, 0, 0, 0.18), Color(0.3, 0.22, 0.13, 0.6), 1, 14))
	t.set_stylebox("tab_selected", "TabContainer", _tab(Color(0.26, 0.18, 0.1, 0.98), BRONZE, pad))
	t.set_stylebox("tab_unselected", "TabContainer", _tab(Color(0.1, 0.08, 0.06, 0.8), Color(0, 0, 0, 0), pad))
	t.set_stylebox("tab_hovered", "TabContainer", _tab(Color(0.18, 0.13, 0.09, 0.95), BRONZE_DARK, pad))
	t.set_color("font_selected_color", "TabContainer", BRONZE_LIGHT)
	t.set_color("font_unselected_color", "TabContainer", TEXT_DIM)
	t.set_color("font_hovered_color", "TabContainer", TEXT)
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
	var knob := _circle_tex(28 if touch() else 20, BRONZE_LIGHT)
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

static func panel_box() -> StyleBoxFlat:
	var s := box(PANEL, Color(0.42, 0.3, 0.16, 0.85), 1, 18, 14)
	s.shadow_color = Color(0, 0, 0, 0.45)
	s.shadow_size = 18
	return s

static func pill_box(bg := PANEL_SOFT, border := Color(0.42, 0.3, 0.16, 0.6)) -> StyleBoxFlat:
	var s := box(bg, border, 1, 8, 999)
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	return s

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
	b.add_theme_stylebox_override("normal", box(Color(0.62, 0.4, 0.16), BRONZE_LIGHT, 1, pad))
	b.add_theme_stylebox_override("hover", box(Color(0.72, 0.48, 0.2), BRONZE_LIGHT, 1, pad))
	b.add_theme_stylebox_override("pressed", box(Color(0.5, 0.32, 0.12), BRONZE_LIGHT, 2, pad))
	b.add_theme_stylebox_override("hover_pressed", box(Color(0.5, 0.32, 0.12), BRONZE_LIGHT, 2, pad))
	b.add_theme_color_override("font_color", Color(1, 0.97, 0.9))
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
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
	l.add_theme_font_override("font", bold())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", BRONZE)
	return l

static func heading(text: String) -> Label:
	var l := title(text, font_size() + 2)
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
