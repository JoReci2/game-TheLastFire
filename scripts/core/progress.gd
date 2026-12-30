class_name Progress
extends RefCounted
## Préférences et résultats du joueur, conservés d'un match à l'autre.
## Toutes les cartes sont disponibles dès le premier match : rien n'est à débloquer.

const DEFAULT_PATH := "user://progression.json"

var path: String
var level := AiPlayer.Level.EASY  ## difficulté choisie
var deck := CardDB.ALLIANCE       ## deck choisi
var played := 0
var won := 0


func _init(save_path := DEFAULT_PATH) -> void:
	path = save_path
	_load()


func record_match(victory: bool) -> void:
	played += 1
	if victory:
		won += 1
	save()


func set_level(value: int) -> void:
	level = value as AiPlayer.Level
	save()


func set_deck(value: String) -> void:
	deck = value
	save()


func save() -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_warning("Progression non sauvegardée : %s" % error_string(FileAccess.get_open_error()))
		return
	file.store_string(JSON.stringify({"version": 3, "level": level, "deck": deck, "played": played, "won": won}))


## Un fichier absent ou abîmé donne simplement les réglages de départ.
func _load() -> void:
	if not FileAccess.file_exists(path):
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		push_warning("Fichier de progression illisible, réglages de départ.")
		return
	var data: Dictionary = json.data
	level = clampi(_number(data, "level"), 0, AiPlayer.LEVELS.size() - 1) as AiPlayer.Level
	var saved: Variant = data.get("deck", deck)
	if saved is String and CardDB.DECKS.has(saved):
		deck = saved
	played = maxi(0, _number(data, "played"))
	won = maxi(0, _number(data, "won"))


func _number(data: Dictionary, key: String) -> int:
	var value: Variant = data.get(key, 0)
	return int(value) if value is float or value is int else 0
