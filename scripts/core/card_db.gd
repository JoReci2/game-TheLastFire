class_name CardDB
extends RefCounted
## Toutes les cartes du jeu. Pour rééquilibrer une carte, c'est ici.

const RECRUIT := "recrue"
const BASE_COPIES := 5
const SPECIALTY_COPIES := 2

## Les 4 races : la carte de base de chacune et ses deux chemins de spécialité.
const RACES := {
	"humain": ["guerrier", "archer"],
	"nain": ["etendard", "champion"],
	"elfe_bois": ["sentinelle", "druide"],
	"elfe_noir": ["espion", "pyromancien"],
}

## effect : "" (aucun), spy, bond, frost, veteran, banner, burn, snipe, hero
const CARDS := {
	"recrue": {"name": "Recrue", "race": "", "cost": 0, "power": 2, "effect": "", "text": ""},
	"humain": {"name": "Humain", "race": "humain", "cost": 2, "power": 6, "effect": "", "text": ""},
	"nain": {"name": "Nain", "race": "nain", "cost": 3, "power": 8, "effect": "", "text": ""},
	"elfe_bois": {"name": "Elfe des bois", "race": "elfe_bois", "cost": 1, "power": 4, "effect": "", "text": ""},
	"elfe_noir": {"name": "Elfe noir", "race": "elfe_noir", "cost": 4, "power": 10, "effect": "", "text": ""},
	"guerrier": {"name": "Guerrier", "race": "humain", "cost": 3, "power": 7, "effect": "veteran",
		"text": "Revient en main si vous gagnez la manche."},
	"archer": {"name": "Archer", "race": "humain", "cost": 3, "power": 4, "effect": "snipe",
		"text": "Détruit l'unité adverse la plus faible."},
	"etendard": {"name": "Porte-étendard", "race": "nain", "cost": 3, "power": 4, "effect": "banner",
		"text": "+1 aux autres unités de sa ligne."},
	"champion": {"name": "Champion", "race": "nain", "cost": 5, "power": 12, "effect": "hero",
		"text": "Insensible à tous les effets."},
	"sentinelle": {"name": "Sentinelle", "race": "elfe_bois", "cost": 3, "power": 4, "effect": "bond",
		"text": "Doublée si un autre elfe des bois est sur sa ligne."},
	"druide": {"name": "Druide", "race": "elfe_bois", "cost": 3, "power": 5, "effect": "frost",
		"text": "Gèle sa ligne : moitié de puissance dans les deux camps."},
	"espion": {"name": "Espion", "race": "elfe_noir", "cost": 1, "power": 3, "effect": "spy",
		"text": "Posé chez l'adversaire : +4 braises après la manche."},
	"pyromancien": {"name": "Pyromancien", "race": "elfe_noir", "cost": 4, "power": 0, "effect": "burn",
		"text": "Sort : détruit l'unité adverse la plus forte."},
}


static func get_card(id: String) -> Dictionary:
	return CARDS[id]


static func cost(id: String) -> int:
	return CARDS[id].cost


static func effect(id: String) -> String:
	return CARDS[id].effect


## Un sort agit puis disparaît : il ne reste pas sur le plateau.
static func is_spell(id: String) -> bool:
	return CARDS[id].effect == "burn"


static func all_specialties() -> Array[String]:
	var list: Array[String] = []
	for race: String in RACES:
		list.append_array(RACES[race])
	return list


## Le paquet de base compte 5 exemplaires de chaque race ; chaque spécialité y ajoute 2 cartes.
static func build_deck(unlocked: Array) -> Array[String]:
	var deck: Array[String] = []
	for race: String in RACES:
		for i in BASE_COPIES:
			deck.append(race)
		for id: String in RACES[race]:
			if id in unlocked:
				for i in SPECIALTY_COPIES:
					deck.append(id)
	return deck
