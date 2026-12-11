extends Node
## Session-wide state and helpers. Holds references to the running world.

signal notify(text: String)

var world: Node = null          ## World node while in-game
var local_player: Node = null   ## Player controlled on this machine
var ui_blocking := false        ## True while an inventory/menu panel is open

func is_server() -> bool:
	return multiplayer.multiplayer_peer == null or multiplayer.is_server()

func my_id() -> int:
	return multiplayer.get_unique_id() if multiplayer.multiplayer_peer else 1

func toast(text: String) -> void:
	notify.emit(text)

func user_args() -> PackedStringArray:
	return OS.get_cmdline_user_args()

func arg_value(key: String, default := "") -> String:
	var a := user_args()
	var i := a.find(key)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else default
