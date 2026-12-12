extends Node
## Session-wide state and helpers. Holds references to the running world.

signal notify(text: String)
signal player_down(cause: String)   ## local player passed out (HUD shows a screen)
signal item_gained(id: String, n: int)   ## local player picked up / crafted items

var world: Node = null          ## World node while in-game
var local_player: Node = null   ## Player controlled on this machine
var ui_blocking := false        ## True while an inventory/menu panel is open

func is_server() -> bool:
	return multiplayer.multiplayer_peer == null or multiplayer.is_server()

func my_id() -> int:
	return multiplayer.get_unique_id() if multiplayer.multiplayer_peer else 1

## Shows a message. `text` is a translation key (Turkish source string);
## `args` fill its %s/%d placeholders and are translated too when they are keys.
func toast(text: String, args := []) -> void:
	var t := tr(text)
	if not args.is_empty():
		var a := []
		for x in args:
			a.append(tr(x) if x is String else x)
		t = t % a
	notify.emit(t)

## True when the game runs a test or screenshot mode (no story popups).
func automation() -> bool:
	for a in user_args():
		if a in ["--smoke", "--shots", "--ui-shots", "--fx-shots", "--mp-client", "--icons", "--menu-shots", "--reel", "--village-shots"]:
			return true
	return false

func user_args() -> PackedStringArray:
	return OS.get_cmdline_user_args()

func arg_value(key: String, default := "") -> String:
	var a := user_args()
	var i := a.find(key)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else default
