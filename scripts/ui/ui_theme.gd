class_name UiTheme
extends RefCounted
## Shared look for menus and HUD panels: dark earthen panels, bronze accents.

const BRONZE := Color(0.85, 0.62, 0.3)
const BRONZE_DARK := Color(0.55, 0.36, 0.16)
const TEXT := Color(0.93, 0.88, 0.78)
const TEXT_DIM := Color(0.68, 0.62, 0.52)
const PANEL := Color(0.08, 0.065, 0.05, 0.86)

static var _theme: Theme

static func font_size() -> int:
	return 22 if Settings.use_touch_ui() else 17

static func get_theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	var fs := font_size()
	t.default_font_size = fs
	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", Color(1, 0.92, 0.75))
	t.set_color("font_pressed_color", "Button", Color(1, 0.85, 0.55))
	t.set_color("font_disabled_color", "Button", Color(0.5, 0.46, 0.4))
	t.set_color("font_focus_color", "Button", Color(1, 0.92, 0.75))
	var pad := 14 if Settings.use_touch_ui() else 10
	t.set_stylebox("normal", "Button", _box(Color(0.16, 0.12, 0.09, 0.92), BRONZE_DARK, 2, pad))
	t.set_stylebox("hover", "Button", _box(Color(0.24, 0.17, 0.11, 0.95), BRONZE, 2, pad))
	t.set_stylebox("pressed", "Button", _box(Color(0.32, 0.21, 0.11, 0.98), BRONZE, 2, pad))
	t.set_stylebox("focus", "Button", _box(Color(0, 0, 0, 0), BRONZE, 2, pad))
	t.set_stylebox("disabled", "Button", _box(Color(0.12, 0.1, 0.08, 0.7), Color(0.3, 0.25, 0.2), 1, pad))
	t.set_stylebox("panel", "PanelContainer", _box(PANEL, Color(0.35, 0.25, 0.14, 0.9), 2, 18))
	t.set_stylebox("panel", "Panel", _box(PANEL, Color(0.35, 0.25, 0.14, 0.9), 2, 18))
	t.set_stylebox("normal", "LineEdit", _box(Color(0.05, 0.04, 0.03, 0.9), BRONZE_DARK, 1, pad))
	t.set_stylebox("focus", "LineEdit", _box(Color(0.05, 0.04, 0.03, 0.9), BRONZE, 2, pad))
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_stylebox("normal", "OptionButton", _box(Color(0.16, 0.12, 0.09, 0.92), BRONZE_DARK, 2, pad))
	t.set_stylebox("hover", "OptionButton", _box(Color(0.24, 0.17, 0.11, 0.95), BRONZE, 2, pad))
	t.set_stylebox("pressed", "OptionButton", _box(Color(0.32, 0.21, 0.11, 0.98), BRONZE, 2, pad))
	t.set_stylebox("panel", "TabContainer", _box(PANEL, Color(0.35, 0.25, 0.14, 0.9), 2, 16))
	t.set_stylebox("tab_selected", "TabContainer", _box(Color(0.3, 0.2, 0.1, 0.95), BRONZE, 2, pad))
	t.set_stylebox("tab_unselected", "TabContainer", _box(Color(0.12, 0.09, 0.07, 0.9), BRONZE_DARK, 1, pad))
	t.set_stylebox("tab_hovered", "TabContainer", _box(Color(0.2, 0.14, 0.09, 0.95), BRONZE, 1, pad))
	t.set_color("font_selected_color", "TabContainer", Color(1, 0.9, 0.7))
	t.set_color("font_unselected_color", "TabContainer", TEXT_DIM)
	var grab := StyleBoxFlat.new()
	grab.bg_color = BRONZE
	grab.set_corner_radius_all(8)
	t.set_stylebox("grabber_area", "HSlider", grab)
	t.set_stylebox("grabber_area_highlight", "HSlider", grab)
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.2, 0.15, 0.1)
	track.set_corner_radius_all(8)
	track.content_margin_top = 6
	track.content_margin_bottom = 6
	t.set_stylebox("slider", "HSlider", track)
	_theme = t
	return t

static func _box(bg: Color, border: Color, bw: int, pad: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(6)
	s.content_margin_left = pad + 4
	s.content_margin_right = pad + 4
	s.content_margin_top = pad * 0.6
	s.content_margin_bottom = pad * 0.6
	return s

static func title(text: String, size := 30) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", BRONZE)
	return l

static func dim(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", TEXT_DIM)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l
