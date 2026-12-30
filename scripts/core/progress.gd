class_name Progress
extends RefCounted
## Progression du joueur, conservée d'un match à l'autre.
## Chaque match gagné donne un déblocage à dépenser dans la spécialité de son choix.

const DEFAULT_PATH := "user://progression.json"

var path: String
var unlocked: Array[String] = []
var pending := 0
var played := 0
var won := 0


func _init(save_path := DEFAULT_PATH) -> void:
	path = save_path
	_load()


func remaining() -> int:
	return CardDB.all_specialties().size() - unlocked.size()


func record_match(victory: bool) -> void:
	played += 1
	if victory:
		won += 1
		pending = mini(pending + 1, remaining())
	save()


func unlock(id: String) -> bool:
	if pending <= 0 or id in unlocked or id not in CardDB.all_specialties():
		return false
	unlocked.append(id)
	pending -= 1
	save()
	return true


func reset() -> void:
	unlocked = []
	pending = 0
	played = 0
	won = 0
	save()


func save() -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_warning("Progression non sauvegardée : %s" % error_string(FileAccess.get_open_error()))
		return
	file.store_string(JSON.stringify({"version": 1, "unlocked": unlocked, "pending": pending, "played": played, "won": won}))


## Un fichier absent ou abîmé donne simplement une nouvelle progression.
func _load() -> void:
	if not FileAccess.file_exists(path):
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		push_warning("Fichier de progression illisible, nouvelle progression.")
		return
	var data: Dictionary = json.data
	var saved: Variant = data.get("unlocked", [])
	if saved is Array:
		for id: Variant in saved:
			if id is String and id in CardDB.all_specialties() and id not in unlocked:
				unlocked.append(id)
	pending = clampi(_number(data, "pending"), 0, remaining())
	played = maxi(0, _number(data, "played"))
	won = maxi(0, _number(data, "won"))


func _number(data: Dictionary, key: String) -> int:
	var value: Variant = data.get(key, 0)
	return int(value) if value is float or value is int else 0


## Autant de spécialités que le joueur, tirées au hasard : l'adversaire reste au même niveau.
static func random_unlocks(count: int, rng: RandomNumberGenerator) -> Array[String]:
	var pool := CardDB.all_specialties()
	var picked: Array[String] = []
	for i in mini(count, pool.size()):
		picked.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
	return picked
