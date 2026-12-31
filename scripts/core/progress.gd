class_name Progress
extends RefCounted
## Préférences et résultats du joueur, conservés d'un match à l'autre.
## Toutes les cartes sont disponibles dès le premier match : les niveaux ne donnent que des récompenses visuelles.

const ANY_MANNER := -1  ## style tiré au sort à chaque match
const DEFAULT_PATH := "user://progression.json"

enum Mode { TRAINING, CASUAL, RANKED }  ## Entraînement, Décontracté, Compétitif
const XP_MODES: Array[Mode] = [Mode.TRAINING, Mode.CASUAL]  ## modes qui rapportent de l'expérience
const XP_WIN := 100
const XP_LEVEL_BONUS: Array[int] = [0, 20, 50, 80]  ## ajouté à une victoire selon la difficulté
const XP_LOSS := 40
const XP_FIRST_LEVEL := 100  ## pour passer du niveau 1 au niveau 2
const XP_LEVEL_STEP := 50    ## chaque niveau demande un peu plus que le précédent
const XP_MAX := 1_000_000_000

var path: String
var level := AiPlayer.Level.EASY  ## difficulté choisie
var timed := true   ## matchs avec chrono
var look := ""      ## héros dont le logo représente le joueur, ou "" tant qu'il n'a pas créé son personnage
var gear := {"title": "", "frame": "", "back": "", "color": ""}  ## récompenses portées, "" pour aucune
var played := 0
var won := 0
var xp := 0          ## expérience totale, dont se déduit le niveau du joueur
var music := 6      ## volumes de 0 à 10
var effects := 8
var muted := false
var fullscreen := false
var manner := ANY_MANNER   ## style de l'adversaire
var challenges: Array[String] = []  ## défis réussis
var by_deck := {"alliance": [0, 0], "ombre": [0, 0]}  ## matchs joués et gagnés avec chaque camp
var journey := 0     ## adversaires battus dans le parcours en cours
var journey_best := 0  ## adversaires déjà battus au moins une fois
var heroes := {}     ## héros joués : nombre de fois


func _init(save_path := DEFAULT_PATH) -> void:
	path = save_path
	_load()


static func win_xp(difficulty: int) -> int:
	return XP_WIN + XP_LEVEL_BONUS[difficulty]


## Enregistre un match terminé et renvoie l'expérience gagnée. « challenge » : le défi réussi, ou "".
## « stage » : l'étape du parcours qui vient d'être jouée, ou -1.
func record_match(victory: bool, mode: Mode, difficulty := 0, deck := "", used: Array[String] = [], challenge := "", stage := -1) -> int:
	played += 1
	if victory:
		won += 1
	if by_deck.has(deck):
		by_deck[deck][0] += 1
		by_deck[deck][1] += 1 if victory else 0
	for id in used:
		heroes[id] = heroes.get(id, 0) + 1
	var gain := 0
	if mode in XP_MODES:
		gain = win_xp(difficulty) if victory else XP_LOSS
		if challenge != "" and challenge not in challenges:
			challenges.append(challenge)
			gain += Challenges.BONUS_XP
		if victory and stage == journey and stage >= 0:
			journey += 1
			if journey > journey_best:
				journey_best = journey
				gain += Journey.bonus(stage)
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


func set_manner(value: int) -> void:
	manner = value
	save()


## Reprend le parcours au premier adversaire. Les bonus déjà gagnés ne se regagnent pas.
func restart_journey() -> void:
	journey = 0
	save()


func set_fullscreen(value: bool) -> void:
	fullscreen = value
	save()


## Les héros les plus joués, du plus au moins fréquent.
func favourites(count: int) -> Array:
	var ids := heroes.keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return heroes[a] > heroes[b])
	return ids.slice(0, count)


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
	file.store_string(JSON.stringify({"version": 10, "level": level, "timed": timed, "look": look, "gear": gear, "played": played, "won": won, "xp": xp,
		"music": music, "effects": effects, "muted": muted, "fullscreen": fullscreen, "manner": manner, "challenges": challenges, "by_deck": by_deck, "journey": journey, "journey_best": journey_best, "heroes": heroes}))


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
	look = _look(data.get("look", ""))
	var worn: Variant = data.get("gear")
	if worn is Dictionary:
		for kind: String in gear:
			gear[kind] = _reward(kind, worn.get(kind, ""))
	music = clampi(_number(data, "music", music), 0, 10)
	effects = clampi(_number(data, "effects", effects), 0, 10)
	muted = data.get("muted", false) is bool and data.get("muted", false)
	fullscreen = data.get("fullscreen", false) is bool and data.get("fullscreen", false)
	manner = clampi(_number(data, "manner", ANY_MANNER), ANY_MANNER, AiPlayer.STYLES.size() - 1)
	var done: Variant = data.get("challenges")
	if done is Array:
		for id: Variant in done:
			if id is String and not Challenges.find(id).is_empty() and id not in challenges:
				challenges.append(id)
	journey_best = clampi(_number(data, "journey_best"), 0, Journey.STAGES.size())
	journey = clampi(_number(data, "journey"), 0, journey_best)
	var sides: Variant = data.get("by_deck")
	if sides is Dictionary:
		for deck: String in by_deck:
			var tally: Variant = sides.get(deck)
			if tally is Array and tally.size() == 2 and tally[0] is float and tally[1] is float:
				by_deck[deck] = [maxi(0, int(tally[0])), clampi(int(tally[1]), 0, maxi(0, int(tally[0])))]
	var counts: Variant = data.get("heroes")
	if counts is Dictionary:
		for id: Variant in counts:
			if id is String and CardDB.CARDS.has(id) and CardDB.is_hero(id):
				heroes[id] = maxi(0, _number(counts, id))


func _number(data: Dictionary, key: String, default := 0) -> int:
	var value: Variant = data.get(key, default)
	return int(value) if value is float or value is int else default


## L'identifiant d'un héros existant, sinon "". Une ancienne tenue (« loki_givre ») donne son héros.
func _look(id: Variant) -> String:
	if not id is String:
		return ""
	for hero: String in [id, id.left(maxi(0, id.rfind("_")))]:
		if CardDB.CARDS.has(hero) and CardDB.is_hero(hero):
			return hero
	return ""


## L'identifiant d'une récompense déjà obtenue, sinon "".
func _reward(kind: String, id: Variant) -> String:
	if not id is String:
		return ""
	var reward := Rewards.find(kind, id)
	return id if not reward.is_empty() and reward.level <= player_level() else ""
