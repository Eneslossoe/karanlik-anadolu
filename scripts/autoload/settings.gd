extends Node
## Graphics presets for mobile and PC, language, audio, key bindings and the
## touch button layout. Saved to user://settings.cfg.

signal changed

const PATH := "user://settings.cfg"

const PRESETS := {
	"mobile_low":  {"label": "Mobil - Düşük", "render_scale": 0.6, "msaa": 0, "shadow": 1024,
		"shadow_dist": 40.0, "ssao": false, "ssr": false, "glow": false, "vol_fog": false,
		"sdfgi": false, "view_dist": 160.0, "grass": 0.25, "fsr": false},
	"mobile_med":  {"label": "Mobil - Orta", "render_scale": 0.75, "msaa": 0, "shadow": 2048,
		"shadow_dist": 60.0, "ssao": false, "ssr": false, "glow": true, "vol_fog": false,
		"sdfgi": false, "view_dist": 220.0, "grass": 0.5, "fsr": false},
	"mobile_high": {"label": "Mobil - Yüksek", "render_scale": 0.9, "msaa": 1, "shadow": 2048,
		"shadow_dist": 80.0, "ssao": false, "ssr": false, "glow": true, "vol_fog": false,
		"sdfgi": false, "view_dist": 280.0, "grass": 0.7, "fsr": false},
	"pc_med":      {"label": "PC - Orta", "render_scale": 1.0, "msaa": 1, "shadow": 2048,
		"shadow_dist": 90.0, "ssao": true, "ssr": false, "glow": true, "vol_fog": false,
		"sdfgi": false, "view_dist": 320.0, "grass": 0.75, "fsr": false},
	"pc_high":     {"label": "PC - Yüksek", "render_scale": 1.0, "msaa": 2, "shadow": 4096,
		"shadow_dist": 130.0, "ssao": true, "ssr": true, "glow": true, "vol_fog": true,
		"sdfgi": false, "view_dist": 450.0, "grass": 1.0, "fsr": false},
	"pc_ultra":    {"label": "PC - Ultra", "render_scale": 1.0, "msaa": 2, "shadow": 8192,
		"shadow_dist": 180.0, "ssao": true, "ssr": true, "glow": true, "vol_fog": true,
		"sdfgi": true, "view_dist": 600.0, "grass": 1.0, "fsr": false},
}

## Rebindable actions and their default keys (physical keycodes).
const DEFAULT_KEYS := {
	"move_forward": [KEY_W, KEY_UP], "move_back": [KEY_S, KEY_DOWN],
	"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
	"jump": [KEY_SPACE], "sprint": [KEY_SHIFT], "crouch": [KEY_C], "interact": [KEY_E],
	"attack": [KEY_F], "toggle_camera": [KEY_V], "inventory": [KEY_TAB, KEY_I],
	"build_menu": [KEY_B], "rotate_build": [KEY_R], "quick_save": [KEY_F5],
}
## Order and labels for the controls screen.
const ACTION_LABELS := {
	"move_forward": "İleri", "move_back": "Geri", "move_left": "Sol", "move_right": "Sağ",
	"jump": "Zıpla", "sprint": "Koş", "crouch": "Eğil", "interact": "Etkileşim",
	"attack": "Saldır", "toggle_camera": "Kamera (FPP/TPP)", "inventory": "Envanter",
	"build_menu": "İnşa menüsü", "rotate_build": "Yapıyı döndür", "quick_save": "Hızlı kayıt",
}
const LANGUAGES := {"tr": "Türkçe", "en": "English"}

var preset := ""
var language := ""
var look := "m"                 ## "m" / "f" character body
var vol_master := 0.9
var vol_music := 0.6
var vol_sfx := 0.9
var invert_y := false
var keys := {}                  ## action -> Array[int] overrides of DEFAULT_KEYS
var touch_layout := {}          ## button id -> {"x","y"} anchor fractions (0..1)
var touch_scale := 1.0
var touch_opacity := 0.8
var last_slot := ""
var mouse_sensitivity := 0.0025
var touch_sensitivity := 0.006
var force_touch_ui := false
var player_name := ""
var background := "gatherer"
var last_ip := "127.0.0.1"
var show_fps := false
var auto_sprint := true
const TOUCH_LAYOUT_VERSION := 2

func _ready() -> void:
	_immersive()
	load_settings()
	if preset == "" or not PRESETS.has(preset) or (is_mobile() and not preset.begins_with("mobile")):
		preset = "mobile_med" if is_mobile() else "pc_high"
	if language == "" or not LANGUAGES.has(language):
		language = "tr" if OS.get_locale_language() == "tr" else "en"
	set_language(language)
	apply_keys()
	_setup_audio()

func set_language(l: String) -> void:
	language = l
	TranslationServer.set_locale(l)

# ------------------------------------------------------------------ keys

func key_list(action: String) -> Array:
	return keys.get(action, DEFAULT_KEYS.get(action, []))

func apply_keys() -> void:
	for act in DEFAULT_KEYS:
		if not InputMap.has_action(act):
			InputMap.add_action(act, 0.2)
		for e in InputMap.action_get_events(act):
			if e is InputEventKey:
				InputMap.action_erase_event(act, e)
		for k in key_list(act):
			var e := InputEventKey.new()
			e.physical_keycode = k
			InputMap.action_add_event(act, e)
	for pair in [["primary", MOUSE_BUTTON_LEFT], ["secondary", MOUSE_BUTTON_RIGHT]]:
		if not InputMap.has_action(pair[0]):
			InputMap.add_action(pair[0])
			var m := InputEventMouseButton.new()
			m.button_index = pair[1]
			InputMap.action_add_event(pair[0], m)

## Binds `key` as the primary key of `action`; a key used elsewhere is moved.
func rebind(action: String, key: int) -> void:
	for a in DEFAULT_KEYS:
		if a != action and key in key_list(a):
			var l: Array = key_list(a).duplicate()
			l.erase(key)
			keys[a] = l
	var mine: Array = key_list(action).duplicate()
	mine.erase(key)
	mine.push_front(key)
	keys[action] = mine.slice(0, 2)
	apply_keys()
	save_settings()

func reset_keys() -> void:
	keys.clear()
	apply_keys()
	save_settings()

func key_text(action: String) -> String:
	var parts := []
	for k in key_list(action):
		parts.append(OS.get_keycode_string(k))
	return " / ".join(parts) if not parts.is_empty() else "—"

# ------------------------------------------------------------------ audio

func _setup_audio() -> void:
	for b in ["Music", "SFX"]:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, b)
			AudioServer.set_bus_send(i, "Master")
	apply_audio()

func apply_audio() -> void:
	for pair in [["Master", vol_master], ["Music", vol_music], ["SFX", vol_sfx]]:
		var i := AudioServer.get_bus_index(pair[0])
		if i >= 0:
			AudioServer.set_bus_volume_db(i, linear_to_db(maxf(pair[1], 0.0001)))
			AudioServer.set_bus_mute(i, pair[1] <= 0.001)

## Android: hide the status and navigation bars (Godot 4.4 maps fullscreen to
## immersive mode). Re-applied when the app regains focus, because the system
## brings the bars back after the keyboard or a notification shade.
func _immersive() -> void:
	if OS.get_name() == "Android":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED]:
		_immersive.call_deferred()

static func is_mobile() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")

func use_touch_ui() -> bool:
	return force_touch_ui or is_mobile()

func current() -> Dictionary:
	return PRESETS[preset]

func set_preset(p: String) -> void:
	if PRESETS.has(p):
		preset = p
		save_settings()
		changed.emit()

## Applies the preset to a viewport, environment and sun. Called by World.
func apply(viewport: Viewport, env: Environment, sun: DirectionalLight3D) -> void:
	var c := current()
	viewport.scaling_3d_scale = c.render_scale
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2 if c.fsr \
		else Viewport.SCALING_3D_MODE_BILINEAR
	viewport.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][c.msaa]
	RenderingServer.directional_shadow_atlas_set_size(c.shadow, true)
	if sun:
		sun.directional_shadow_max_distance = c.shadow_dist
	if env:
		env.ssao_enabled = c.ssao
		env.ssr_enabled = c.ssr
		env.glow_enabled = c.glow
		env.volumetric_fog_enabled = c.vol_fog
		env.sdfgi_enabled = c.sdfgi

func save_settings() -> void:
	var cf := ConfigFile.new()
	cf.set_value("graphics", "preset", preset)
	cf.set_value("input", "mouse_sensitivity", mouse_sensitivity)
	cf.set_value("input", "touch_sensitivity", touch_sensitivity)
	cf.set_value("input", "force_touch_ui", force_touch_ui)
	cf.set_value("player", "name", player_name)
	cf.set_value("player", "background", background)
	cf.set_value("net", "last_ip", last_ip)
	cf.set_value("general", "language", language)
	cf.set_value("general", "last_slot", last_slot)
	cf.set_value("player", "look", look)
	cf.set_value("audio", "master", vol_master)
	cf.set_value("audio", "music", vol_music)
	cf.set_value("audio", "sfx", vol_sfx)
	cf.set_value("input", "invert_y", invert_y)
	cf.set_value("input", "keys", keys)
	cf.set_value("touch", "layout", touch_layout)
	cf.set_value("touch", "scale", touch_scale)
	cf.set_value("touch", "opacity", touch_opacity)
	cf.set_value("touch", "layout_version", TOUCH_LAYOUT_VERSION)
	cf.set_value("touch", "auto_sprint", auto_sprint)
	cf.set_value("general", "show_fps", show_fps)
	cf.save(PATH)

func load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(PATH) != OK:
		return
	preset = cf.get_value("graphics", "preset", "")
	mouse_sensitivity = cf.get_value("input", "mouse_sensitivity", mouse_sensitivity)
	touch_sensitivity = cf.get_value("input", "touch_sensitivity", touch_sensitivity)
	force_touch_ui = cf.get_value("input", "force_touch_ui", false)
	player_name = cf.get_value("player", "name", "")
	background = cf.get_value("player", "background", background)
	last_ip = cf.get_value("net", "last_ip", last_ip)
	language = cf.get_value("general", "language", "")
	last_slot = cf.get_value("general", "last_slot", "")
	look = cf.get_value("player", "look", look)
	vol_master = cf.get_value("audio", "master", vol_master)
	vol_music = cf.get_value("audio", "music", vol_music)
	vol_sfx = cf.get_value("audio", "sfx", vol_sfx)
	invert_y = cf.get_value("input", "invert_y", false)
	keys = cf.get_value("input", "keys", {})
	touch_layout = cf.get_value("touch", "layout", {})
	touch_scale = cf.get_value("touch", "scale", 1.0)
	touch_opacity = cf.get_value("touch", "opacity", 0.8)
	auto_sprint = cf.get_value("touch", "auto_sprint", true)
	show_fps = cf.get_value("general", "show_fps", false)
	# Button set changed in v0.3: drop layouts saved for the old buttons.
	if int(cf.get_value("touch", "layout_version", 1)) != TOUCH_LAYOUT_VERSION:
		touch_layout = {}
