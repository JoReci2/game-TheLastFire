class_name Progress
extends RefCounted
## Préférences et résultats du joueur, conservés d'un match à l'autre.
## Toutes les cartes sont disponibles dès le premier match : les niveaux ne donnent que des récompenses visuelles.

const DEFAULT_PATH := "user://progression.json"

enum Mode { TRAINING, CASUAL, RANKED }  ## Entraînement, Décontracté, Compétitif
const XP_MODES: Array[Mode] = [Mode.TRAINING, Mode.CASUAL]  ## modes qui rapportent de l'expérience
const XP_WIN := 100
const XP_LOSS := 40
const XP_FIRST_LEVEL := 100  ## pour passer du niveau 1 au niveau 2
const XP_LEVEL_STEP := 50    ## chaque niveau demande un peu plus que le précédent
const XP_MAX := 1_000_000_000

var path: String
var level := AiPlayer.Level.EASY  ## difficulté choisie
var timed := true   ## matchs avec chrono
var look := ""      ## héros (ou sa tenue) qui représente le joueur, ou "" pour suivre le camp tiré au sort
var gear := {"title": "", "frame": "", "back": ""}  ## récompenses portées, "" pour aucune
var played := 0
var won := 0
var xp := 0          ## expérience totale, dont se déduit le niveau du joueur
var music := 6      ## volumes de 0 à 10
var effects := 8
var muted := false


func _init(save_path := DEFAULT_PATH) -> void:
	path = save_path
	_load()


## Enregistre un match terminé et renvoie l'expérience gagnée.
func record_match(victory: bool, mode: Mode) -> int:
	played += 1
	if victory:
		won += 1
	var gain := 0
	if mode in XP_MODES:
		gain = XP_WIN if victory else XP_LOSS
		xp = mini(xp + gain, XP_MAX)
	save()
	return gain


## Niveau du joueur pour une expérience totale : {"level", "into" (déjà acquis dans ce niveau), "needed" (pour le suivant)}.
static func level_at(total: int) -> Dictionary:
	var reached := 1
	var needed := XP_FIRST_LEVEL
	while total >= needed:
		total -= needed
		reached += 1
		needed += XP_LEVEL_STEP
	return {"level": reached, "into": total, "needed": needed}


func set_level(value: int) -> void:
	level = value as AiPlayer.Level
	save()


func set_timed(value: bool) -> void:
	timed = value
	save()


func set_look(id: String) -> void:
	look = _look(id)
	save()


## Niveau du joueur, à ne pas confondre avec `level`, la difficulté.
func player_level() -> int:
	return level_at(xp).level


func set_gear(kind: String, id: String) -> void:
	gear[kind] = _reward(kind, id)
	save()


func set_sound(music_volume: int, effects_volume: int, silent: bool) -> void:
	music = clampi(music_volume, 0, 10)
	effects = clampi(effects_volume, 0, 10)
	muted = silent
	save()


func save() -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_warning("Progression non sauvegardée : %s" % error_string(FileAccess.get_open_error()))
		return
	file.store_string(JSON.stringify({"version": 7, "level": level, "timed": timed, "look": look, "gear": gear, "played": played, "won": won, "xp": xp,
		"music": music, "effects": effects, "muted": muted}))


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
	timed = not (data.get("timed", true) is bool) or data.get("timed", true)
	played = maxi(0, _number(data, "played"))
	won = maxi(0, _number(data, "won"))
	# Une sauvegarde d'avant l'expérience compte les matchs déjà joués, tous à l'entraînement.
	xp = clampi(_number(data, "xp", won * XP_WIN + maxi(0, played - won) * XP_LOSS), 0, XP_MAX)
	look = _look(data.get("look", ""))  # après l'expérience, dont dépendent les tenues
	var worn: Variant = data.get("gear")
	if worn is Dictionary:
		for kind: String in gear:
			gear[kind] = _reward(kind, worn.get(kind, ""))
	music = clampi(_number(data, "music", music), 0, 10)
	effects = clampi(_number(data, "effects", effects), 0, 10)
	muted = data.get("muted", false) is bool and data.get("muted", false)


func _number(data: Dictionary, key: String, default := 0) -> int:
	var value: Variant = data.get(key, default)
	return int(value) if value is float or value is int else default


## L'identifiant d'un héros existant ou d'une tenue déjà obtenue, sinon "". Une tenue trop avancée rend son héros.
func _look(id: Variant) -> String:
	if id is String and not Rewards.outfit(id).is_empty():
		var outfit := Rewards.outfit(id)
		return id if outfit.level <= player_level() else outfit.hero
	return id if id is String and CardDB.CARDS.has(id) and CardDB.is_hero(id) else ""


## L'identifiant d'une récompense déjà obtenue, sinon "".
func _reward(kind: String, id: Variant) -> String:
	if not id is String:
		return ""
	var reward := Rewards.find(kind, id)
	return id if not reward.is_empty() and reward.level <= player_level() else ""
