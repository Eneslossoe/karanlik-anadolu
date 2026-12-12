extends Node
## Sound effects, ambience and music (all CC0, see docs/ASSETS.md).
## play(id) for UI / own-player sounds, play_at(id, pos) for 3D sounds,
## ambience + music are driven by World via set_ambience() / music_*().

const DIR := "res://assets/audio/"
## id -> files (one is picked at random). Missing files are skipped silently.
const SOUNDS := {
	"click": ["ui/click1.ogg", "ui/click2.ogg"],
	"open": ["ui/open.ogg"],
	"close": ["ui/close.ogg"],
	"step_grass": ["steps/grass1.ogg", "steps/grass2.ogg", "steps/grass3.ogg", "steps/grass4.ogg"],
	"step_stone": ["steps/stone1.ogg", "steps/stone2.ogg", "steps/stone3.ogg", "steps/stone4.ogg"],
	"chop": ["sfx/chop1.ogg"],
	"mine": ["sfx/mine1.ogg", "sfx/mine2.ogg", "sfx/mine3.ogg"],
	"gather": ["sfx/gather1.ogg", "sfx/gather2.ogg"],
	"tree_fall": ["sfx/tree_fall.ogg"],
	"pickup": ["sfx/pickup1.ogg", "sfx/pickup2.ogg"],
	"craft": ["sfx/craft1.ogg", "sfx/craft2.ogg"],
	"build": ["sfx/build1.ogg", "sfx/build2.ogg"],
	"eat": ["sfx/eat1.ogg", "sfx/eat2.ogg"],
	"drink": ["sfx/drink.ogg"],
	"swing": ["sfx/swing1.ogg", "sfx/swing2.ogg", "sfx/swing3.ogg"],
	"hit_animal": ["sfx/hit1.ogg", "sfx/hit2.ogg", "sfx/hit3.ogg"],
	"hurt": ["sfx/hurt1.ogg", "sfx/hurt2.ogg"],
	"slash": ["sfx/slash1.ogg", "sfx/slash2.ogg", "sfx/slash3.ogg", "sfx/slash4.ogg"],
	"block": ["sfx/block1.ogg", "sfx/block2.ogg", "sfx/block3.ogg"],
	"parry": ["sfx/parry1.ogg", "sfx/parry2.ogg"],
	"jump": ["sfx/jump.ogg"],
	"land": ["sfx/land.ogg"],
	"fire_ignite": ["sfx/ignite.ogg"],
}
const LOOPS := {"fire": "amb/fire.ogg", "river": "amb/river.ogg", "birds": "amb/birds.ogg",
	"wind": "amb/wind.ogg"}
const MUSIC := ["music/exploration.ogg", "music/harvest_season.ogg", "music/ancient_fairytale.ogg",
	"music/beautiful_forest.ogg"]
const MENU_MUSIC := "music/meditation.ogg"

var _cache := {}
var _music: AudioStreamPlayer
var _amb := {}            ## loop id -> AudioStreamPlayer
var _music_gap := 30.0
var _in_game := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_music = AudioStreamPlayer.new()
	_music.bus = "Music"
	_music.finished.connect(func(): _music_gap = randf_range(40.0, 90.0))
	add_child(_music)
	for id in LOOPS:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		p.volume_db = -80.0
		var s := _load(LOOPS[id])
		if s:
			if s is AudioStreamOggVorbis:
				s.loop = true
			p.stream = s
		add_child(p)
		_amb[id] = p
	# UI click on every button, everywhere.
	get_tree().node_added.connect(func(n):
		if n is BaseButton and not n.has_meta("silent"):
			n.pressed.connect(func(): play("click", -6.0)))

func _load(path: String) -> AudioStream:
	if _cache.has(path):
		return _cache[path]
	var full := DIR + path
	var s: AudioStream = load(full) if ResourceLoader.exists(full) else null
	_cache[path] = s
	return s

func _pick(id: String) -> AudioStream:
	var l: Array = SOUNDS.get(id, [])
	if l.is_empty():
		return null
	for k in 3:
		var s := _load(l[randi() % l.size()])
		if s:
			return s
	return null

func play(id: String, db := 0.0) -> void:
	var s := _pick(id)
	if s == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.bus = "SFX"
	p.volume_db = db
	p.pitch_scale = randf_range(0.94, 1.06)
	p.finished.connect(p.queue_free)
	add_child(p)
	p.play()

func play_at(id: String, pos: Vector3, db := 0.0) -> void:
	var s := _pick(id)
	if s == null or Game.world == null or not is_instance_valid(Game.world):
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.bus = "SFX"
	p.volume_db = db
	p.unit_size = 6.0
	p.max_distance = 45.0
	p.pitch_scale = randf_range(0.92, 1.08)
	p.finished.connect(p.queue_free)
	Game.world.add_child(p)
	p.global_position = pos
	p.play()

## Fades ambience loops toward target linear volumes (0..1), e.g. from World.
func set_ambience(levels: Dictionary, delta: float) -> void:
	for id in _amb:
		var p: AudioStreamPlayer = _amb[id]
		if p.stream == null:
			continue
		var want: float = levels.get(id, 0.0)
		var cur := db_to_linear(p.volume_db)
		var v := move_toward(cur, want, delta * 0.5)
		p.volume_db = linear_to_db(maxf(v, 0.0001))
		if v > 0.001 and not p.playing:
			p.play(randf() * maxf(0.0, p.stream.get_length() - 1.0))
		elif v <= 0.001 and p.playing:
			p.stop()

func stop_ambience() -> void:
	for id in _amb:
		_amb[id].stop()
		_amb[id].volume_db = -80.0

func music_menu() -> void:
	_in_game = false
	_play_music(MENU_MUSIC)

func music_game() -> void:
	_in_game = true
	_music.stop()
	_music_gap = 8.0

func _play_music(path: String) -> void:
	var s := _load(path)
	if s == null:
		return
	if s is AudioStreamOggVorbis:
		s.loop = not _in_game
	elif s is AudioStreamMP3:
		s.loop = not _in_game
	_music.stream = s
	_music.play()

func _process(delta: float) -> void:
	if _in_game and not _music.playing:
		_music_gap -= delta
		if _music_gap <= 0.0:
			_music_gap = 999.0
			_play_music(MUSIC[randi() % MUSIC.size()])
