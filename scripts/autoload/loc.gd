extends Node
## English translation of the UI. Turkish strings are the source keys, so
## tr("Envanter") is "Envanter" in Turkish and "Inventory" in English.
## Controls translate their text automatically; formatted strings go through tr().

func _ready() -> void:
	var t := Translation.new()
	t.locale = "en"
	for k in LocEn.EN:
		t.add_message(k, LocEn.EN[k])
	TranslationServer.add_translation(t)
	# Turkish is the source language: an identity table keeps Godot from
	# falling back to English (its default fallback locale) for "tr".
	var src := Translation.new()
	src.locale = "tr"
	for k in LocEn.EN:
		src.add_message(k, k)
	TranslationServer.add_translation(src)
