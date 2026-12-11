extends Node
## Graphics presets for mobile and PC, input preferences. Saved to user://settings.cfg.

signal changed

const PATH := "user://settings.cfg"

const PRESETS := {
	"mobile_low":  {"label": "Mobil - Düşük", "render_scale": 0.6, "msaa": 0, "shadow": 1024,
		"shadow_dist": 40.0, "ssao": false, "ssr": false, "glow": false, "vol_fog": false,
		"sdfgi": false, "view_dist": 160.0, "grass": 0.25, "fsr": false},
	"mobile_med":  {"label": "Mobil - Orta", "render_scale": 0.75, "msaa": 0, "shadow": 2048,
		"shadow_dist": 60.0, "ssao": false, "ssr": false, "glow": true, "vol_fog": false,
		"sdfgi": false, "view_dist": 220.0, "grass": 0.5, "fsr": false},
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

var preset := ""
var mouse_sensitivity := 0.0025
var touch_sensitivity := 0.006
var force_touch_ui := false
var player_name := ""
var background := "gatherer"
var last_ip := "127.0.0.1"

func _ready() -> void:
	load_settings()
	if preset == "" or not PRESETS.has(preset):
		preset = "mobile_med" if is_mobile() else "pc_high"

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
