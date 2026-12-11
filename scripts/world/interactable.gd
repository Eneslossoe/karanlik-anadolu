class_name Interactable
extends StaticBody3D
## Anything the player can press "interact" on. The World decides what happens,
## so the same node type works for resources, structures, loot, water, beds.

var kind := ""
var ref := -1

func get_prompt() -> String:
	return Game.world.prompt_for(kind, ref) if Game.world else ""

func interact() -> void:
	if Game.world:
		Game.world.local_interact(kind, ref)
