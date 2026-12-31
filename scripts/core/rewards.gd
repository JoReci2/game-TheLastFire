class_name Rewards
extends RefCounted
## Récompenses de niveau, uniquement visuelles : une par niveau, de 2 à 20, plus deux couleurs de logo tous les 5 niveaux.
## Elles ne changent ni les cartes, ni les braises, ni les règles. Leur dessin est dans reward_art.gd.

const KINDS := {"title": "Titre", "frame": "Cadre", "back": "Dos de carte", "color": "Couleur"}

const LIST: Array[Dictionary] = [
	{"level": 2, "kind": "title", "id": "porte_flamme", "name": "Porte-flamme"},
	{"level": 3, "kind": "frame", "id": "encre", "name": "Encre"},
	{"level": 4, "kind": "back", "id": "ciel", "name": "Ciel"},
	{"level": 5, "kind": "title", "id": "stratege", "name": "Stratège"},
	{"level": 6, "kind": "frame", "id": "ruban", "name": "Ruban"},
	{"level": 7, "kind": "back", "id": "lune", "name": "Lune"},
	{"level": 8, "kind": "title", "id": "legende", "name": "Âme de légende"},
	{"level": 9, "kind": "frame", "id": "rempart", "name": "Rempart"},
	{"level": 10, "kind": "back", "id": "vagues", "name": "Vagues"},
	{"level": 11, "kind": "title", "id": "alliance", "name": "Garde de l'Alliance"},
	{"level": 12, "kind": "frame", "id": "etoiles", "name": "Étoiles"},
	{"level": 13, "kind": "back", "id": "toile", "name": "Toile"},
	{"level": 14, "kind": "title", "id": "ombre", "name": "Seigneur de l'Ombre"},
	{"level": 15, "kind": "frame", "id": "couronne", "name": "Couronne"},
	{"level": 16, "kind": "back", "id": "blason", "name": "Blason"},
	{"level": 17, "kind": "title", "id": "braises", "name": "Maître des braises"},
	{"level": 18, "kind": "frame", "id": "brasier", "name": "Brasier"},
	{"level": 19, "kind": "back", "id": "flamme", "name": "Flamme"},
	{"level": 20, "kind": "title", "id": "derniere_flamme", "name": "Dernière flamme"},
]


## Couleurs du logo du joueur, deux à chaque palier. Leurs teintes sont dans reward_art.gd.
const COLORS: Array[Dictionary] = [
	{"level": 5, "kind": "color", "id": "givre", "name": "Givre"},
	{"level": 5, "kind": "color", "id": "braise", "name": "Braise"},
	{"level": 10, "kind": "color", "id": "emeraude", "name": "Émeraude"},
	{"level": 10, "kind": "color", "id": "amethyste", "name": "Améthyste"},
	{"level": 15, "kind": "color", "id": "sable", "name": "Sable"},
	{"level": 15, "kind": "color", "id": "minuit", "name": "Minuit"},
	{"level": 20, "kind": "color", "id": "or", "name": "Or"},
	{"level": 20, "kind": "color", "id": "aurore", "name": "Aurore"},
]


## La récompense demandée, ou un dictionnaire vide.
static func find(kind: String, id: String) -> Dictionary:
	for reward in of_kind(kind):
		if reward.id == id:
			return reward
	return {}


static func of_kind(kind: String) -> Array[Dictionary]:
	return (LIST + COLORS).filter(func(r: Dictionary) -> bool: return r.kind == kind)


## Les récompenses obtenues en passant du niveau `before` au niveau `after`.
static func between(before: int, after: int) -> Array[Dictionary]:
	return (LIST + COLORS).filter(func(r: Dictionary) -> bool: return r.level > before and r.level <= after)


## Les récompenses du prochain niveau qui en donne, ou une liste vide quand tout est obtenu.
static func next(level: int) -> Array[Dictionary]:
	for reward in LIST:
		if reward.level > level:
			return between(reward.level - 1, reward.level)
	return []


## « Titre « Stratège » et 2 couleurs »
static func describe(rewards: Array[Dictionary]) -> String:
	var parts: Array[String] = []
	var colors := 0
	for reward in rewards:
		if reward.kind == "color":
			colors += 1
		else:
			parts.append("%s « %s »" % [KINDS[reward.kind], reward.name])
	if colors > 0:
		parts.append("%d couleurs" % colors)
	return " et ".join(parts)


## Ce que porte l'ordinateur : au hasard, parfois un peu en avance sur le joueur pour montrer la suite.
static func random_gear(level: int) -> Dictionary:
	var gear := {}
	for kind: String in KINDS:
		var ids: Array[String] = [""]
		for reward in of_kind(kind):
			if reward.level <= level + 3:
				ids.append(reward.id)
		gear[kind] = ids.pick_random()
	return gear
