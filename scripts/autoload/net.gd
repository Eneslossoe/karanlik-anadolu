extends Node
## ENet host/join, player registration and handshake. 1 host + 3 clients.
## Gameplay RPCs live on World; this only gets peers into the session.

signal joined(snapshot: Dictionary)
signal failed(reason: String)
signal server_lost

const PORT := 24565
const MAX_CLIENTS := 3
const PROTOCOL := 1

var players := {}  ## host: peer_id -> {"name", "background"}
var _host_profile := {}

func _ready() -> void:
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(func(): _fail("Sunucuya bağlanılamadı."))
	multiplayer.server_disconnected.connect(_on_server_lost)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)

func host(pname: String, background: String, port := PORT) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_CLIENTS)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	players = {1: {"name": pname, "background": background}}
	return OK

func join(ip: String, pname: String, background: String, port := PORT) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip, port)
	if err != OK:
		return err
	_host_profile = {"name": pname, "background": background}
	multiplayer.multiplayer_peer = peer
	return OK

func leave() -> void:
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	players.clear()

func is_online() -> bool:
	return multiplayer.multiplayer_peer != null and \
		multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED

func _on_connected() -> void:
	_register.rpc_id(1, _host_profile.name, _host_profile.background, PROTOCOL)

@rpc("any_peer", "reliable")
func _register(pname: String, background: String, protocol: int) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	if protocol != PROTOCOL:
		_reject(id, "Sürüm uyuşmuyor.")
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
	players[id] = {"name": pname, "background": background}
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
