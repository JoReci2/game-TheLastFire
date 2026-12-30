class_name Progress
extends RefCounted
## Progression du joueur, conservée d'un match à l'autre.
## Chaque match gagné donne un déblocage à dépenser dans la spécialité de son choix.

const DEFAULT_PATH := "user://progression.json"

var path: String
var unlocked: Array[String] = []
var active: Array[String] = []  ## spécialités jouées, 2 par clan au plus
var pending := 0
var level := AiPlayer.Level.EASY  ## difficulté choisie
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
	if can_activate(id):
		active.append(id)
	save()
	return true


func set_level(value: int) -> void:
	level = value as AiPlayer.Level
	save()


## Débloquer élargit le choix ; seules les spécialités actives entrent dans le paquet.
func can_activate(id: String) -> bool:
	return id in unlocked and id not in active and active_in(CardDB.get_card(id).race).size() < CardDB.MAX_ACTIVE


func active_in(race: String) -> Array:
	return active.filter(func(id: String) -> bool: return CardDB.get_card(id).race == race)


func unlocked_in(race: String) -> Array:
	return unlocked.filter(func(id: String) -> bool: return CardDB.get_card(id).race == race)


func toggle(id: String) -> bool:
	if id in active:
		active.erase(id)
	elif can_activate(id):
		active.append(id)
	else:
		return false
	save()
	return true


func reset() -> void:
	unlocked = []
	active = []
	pending = 0
	played = 0
	won = 0
	save()


func save() -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_warning("Progression non sauvegardée : %s" % error_string(FileAccess.get_open_error()))
		return
	file.store_string(JSON.stringify({"version": 2, "level": level, "unlocked": unlocked, "active": active, "pending": pending, "played": played, "won": won}))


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
	# Les sauvegardes de la version 0.2 n'ont pas de choix : on active ce qui était débloqué.
	var chosen: Variant = data.get("active", unlocked)
	if chosen is Array:
		for id: Variant in chosen:
			if id is String and can_activate(id):
				active.append(id)
	pending = clampi(_number(data, "pending"), 0, remaining())
	level = clampi(_number(data, "level"), 0, AiPlayer.LEVELS.size() - 1) as AiPlayer.Level
	played = maxi(0, _number(data, "played"))
	won = maxi(0, _number(data, "won"))


func _number(data: Dictionary, key: String) -> int:
	var value: Variant = data.get(key, 0)
	return int(value) if value is float or value is int else 0


## Des spécialités tirées au hasard, 2 par clan au plus, pour un adversaire du même niveau.
static func random_loadout(count: int, rng: RandomNumberGenerator) -> Array[String]:
	var pool := CardDB.all_specialties()
	var picked: Array[String] = []
	var per_race := {}
	while picked.size() < count and not pool.is_empty():
		var id: String = pool.pop_at(rng.randi_range(0, pool.size() - 1))
		var race: String = CardDB.get_card(id).race
		if per_race.get(race, 0) < CardDB.MAX_ACTIVE:
			per_race[race] = per_race.get(race, 0) + 1
			picked.append(id)
	return picked
