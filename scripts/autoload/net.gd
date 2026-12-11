extends Node
## ENet host/join, player registration and handshake. 1 host + 3 clients.
## Gameplay RPCs live on World; this only gets peers into the session.
##
## Same-network play: an open host answers UDP discovery queries on
## DISCOVERY_PORT, and has a room code that encodes its LAN IPv4 address
## (7 chars, with a 3-bit checksum), so joining by code needs no broadcast.

signal joined(snapshot: Dictionary)
signal failed(reason: String)
signal server_lost
signal lan_games_changed(games: Array)

const PORT := 24565
const MAX_CLIENTS := 3
const PROTOCOL := 2
const DISCOVERY_PORT := 24566
const CODE_ALPHABET := "23456789ABCDEFGHJKLMNPQRSTUVWXYZ"
const DISC_QUERY := "KARANLIK_ANADOLU?"

var open := false          ## host accepts other players (multiplayer session)
var world_name := ""
var lan_games := []        ## [{name, players, max, code, ip, port, t}]
var _disc_server: PacketPeerUDP
var _disc_client: PacketPeerUDP
var _scan_t := 0.0

var players := {}  ## host: peer_id -> {"name", "background"}
var _host_profile := {}

func _ready() -> void:
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(func(): _fail("Sunucuya bağlanılamadı."))
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.server_disconnected.connect(_on_server_lost)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.peer_connected.connect(_relax_timeout)

## Building the world blocks the main thread for a few seconds on slow phones;
## ENet's default (about 5 s) would drop the connection meanwhile.
func _relax_timeout(id: int) -> void:
	var mp := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if mp == null:
		return
	var p := mp.get_peer(id)
	if p:
		p.set_timeout(64, 30000, 60000)

## Starts a session. `open_to_lan` false = single player (joins are refused,
## can be opened later with set_open()).
func host(pname: String, background: String, look := "m", open_to_lan := false, port := PORT) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_CLIENTS)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	players = {1: {"name": pname, "background": background, "look": look}}
	set_open(open_to_lan)
	return OK

func set_open(v: bool) -> void:
	open = v
	if v and _disc_server == null:
		_disc_server = PacketPeerUDP.new()
		if _disc_server.bind(DISCOVERY_PORT) != OK:
			push_warning("LAN discovery port %d busy; joining by code still works." % DISCOVERY_PORT)
			_disc_server = null
	elif not v and _disc_server:
		_disc_server.close()
		_disc_server = null

func join(ip: String, pname: String, background: String, look := "m", port := PORT) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip, port)
	if err != OK:
		return err
	_host_profile = {"name": pname, "background": background, "look": look}
	multiplayer.multiplayer_peer = peer
	return OK

## Join by room code ("ABC-DEFG"). Returns ERR_INVALID_DATA for a bad code.
func join_code(code: String, pname: String, background: String, look := "m") -> Error:
	var ip := decode_code(code)
	if ip == "":
		return ERR_INVALID_DATA
	return join(ip, pname, background, look)

func leave() -> void:
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	players.clear()
	set_open(false)

# ------------------------------------------------------------------ room codes

## Best LAN IPv4 of this device (private ranges first), else loopback.
static func lan_ip() -> String:
	var best := ""
	var score := -1
	for a in IP.get_local_addresses():
		if a.count(".") != 3 or a.begins_with("169.254"):
			continue
		var sc := 0
		if a.begins_with("192.168."):
			sc = 3
		elif a.begins_with("10."):
			sc = 2
		elif a.begins_with("172."):
			var b := int(a.split(".")[1])
			sc = 2 if b >= 16 and b <= 31 else 1
		elif not a.begins_with("127."):
			sc = 1
		if sc > score:
			score = sc
			best = a
	return best if best != "" else "127.0.0.1"

static func encode_ip(ip: String) -> String:
	var o := ip.split(".")
	if o.size() != 4:
		return ""
	var v := 0
	var chk := 0
	for x in o:
		v = (v << 8) | (int(x) & 255)
		chk += int(x)
	v = (v << 3) | (chk % 8)  # 35 bits -> 7 base32 chars
	var out := ""
	for i in 7:
		out = CODE_ALPHABET[v & 31] + out
		v >>= 5
	return out.substr(0, 3) + "-" + out.substr(3)

static func decode_code(code: String) -> String:
	var c := code.to_upper().replace("-", "").replace(" ", "")
	if c.length() != 7:
		return ""
	var v := 0
	for ch in c:
		var d := CODE_ALPHABET.find(ch)
		if d < 0:
			return ""
		v = (v << 5) | d
	var chk := v & 7
	v >>= 3
	var o := [(v >> 24) & 255, (v >> 16) & 255, (v >> 8) & 255, v & 255]
	if (o[0] + o[1] + o[2] + o[3]) % 8 != chk:
		return ""
	return "%d.%d.%d.%d" % o

func room_code() -> String:
	return encode_ip(lan_ip())

# ------------------------------------------------------------------ LAN discovery

func start_scan() -> void:
	if _disc_client == null:
		_disc_client = PacketPeerUDP.new()
		_disc_client.set_broadcast_enabled(true)
		_disc_client.bind(0)
	lan_games.clear()
	_scan_t = 0.0
	_send_query()

func stop_scan() -> void:
	if _disc_client:
		_disc_client.close()
		_disc_client = null

func _send_query() -> void:
	var targets := ["255.255.255.255", "127.0.0.1"]
	# Directed /24 broadcasts too: some systems drop the limited broadcast.
	for a in IP.get_local_addresses():
		if a.count(".") == 3 and not a.begins_with("127.") and not a.begins_with("169.254"):
			var o := a.split(".")
			targets.append("%s.%s.%s.255" % [o[0], o[1], o[2]])
	for t in targets:
		_disc_client.set_dest_address(t, DISCOVERY_PORT)
		_disc_client.put_packet(DISC_QUERY.to_utf8_buffer())

func _process(delta: float) -> void:
	if _disc_server:
		while _disc_server.get_available_packet_count() > 0:
			var pkt := _disc_server.get_packet().get_string_from_utf8()
			if pkt == DISC_QUERY and open:
				var info := {"name": world_name, "host": players.get(1, {}).get("name", ""),
					"players": players.size(), "max": MAX_CLIENTS + 1, "code": room_code(),
					"port": PORT, "protocol": PROTOCOL}
				_disc_server.set_dest_address(_disc_server.get_packet_ip(), _disc_server.get_packet_port())
				_disc_server.put_packet(JSON.stringify(info).to_utf8_buffer())
	if _disc_client:
		var changed := false
		while _disc_client.get_available_packet_count() > 0:
			var raw := _disc_client.get_packet().get_string_from_utf8()
			var ip := _disc_client.get_packet_ip()
			var d = JSON.parse_string(raw)
			if d is Dictionary and int(d.get("protocol", 0)) == PROTOCOL:
				d.ip = ip
				d.t = Time.get_ticks_msec()
				var found := false
				for i in lan_games.size():
					if lan_games[i].code == d.code:
						# Prefer a real LAN address over loopback for the same host.
						if lan_games[i].ip.begins_with("127.") or not ip.begins_with("127."):
							lan_games[i] = d
						found = true
				if not found:
					lan_games.append(d)
				changed = true
		_scan_t += delta
		if _scan_t > 1.5:
			_scan_t = 0.0
			var now := Time.get_ticks_msec()
			var before := lan_games.size()
			lan_games = lan_games.filter(func(g): return now - g.t < 4500)
			changed = changed or before != lan_games.size()
			_send_query()
		if changed:
			lan_games_changed.emit(lan_games)

func is_online() -> bool:
	return multiplayer.multiplayer_peer != null and \
		multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED

func _on_connected() -> void:
	_register.rpc_id(1, _host_profile.name, _host_profile.background, _host_profile.look, PROTOCOL)

@rpc("any_peer", "reliable")
func _register(pname: String, background: String, look: String, protocol: int) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	if protocol != PROTOCOL:
		_reject(id, "Sürüm uyuşmuyor.")
		return
	if not open:
		_reject(id, "Bu oyun çok oyunculuya açık değil.")
		return
	if players.size() >= MAX_CLIENTS + 1 or Game.world == null:
		_reject(id, "Sunucu dolu.")
		return
	pname = pname.strip_edges().left(20)
	if pname == "":
		pname = "Gezgin"
	var used := []
	for p in players.values():
		used.append(p.name)
	var base := pname
	var n := 2
	while pname in used:
		pname = "%s%d" % [base, n]
		n += 1
	players[id] = {"name": pname, "background": background, "look": "f" if look == "f" else "m"}
	_welcome.rpc_id(id, Game.world.make_welcome())

func _reject(id: int, reason: String) -> void:
	_rejected.rpc_id(id, reason)
	await get_tree().create_timer(0.5).timeout
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.disconnect_peer(id)

@rpc("authority", "reliable")
func _rejected(reason: String) -> void:
	_fail(reason)

@rpc("authority", "reliable")
func _welcome(snapshot: Dictionary) -> void:
	joined.emit(snapshot)

func _fail(reason: String) -> void:
	leave()
	failed.emit(reason)

func _on_server_lost() -> void:
	leave()
	server_lost.emit()

func _on_peer_disconnected(id: int) -> void:
	if multiplayer.is_server():
		players.erase(id)
		if Game.world:
			Game.world.on_peer_left(id)
