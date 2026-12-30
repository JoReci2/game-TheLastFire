class_name CardDB
extends RefCounted
## Toutes les cartes du jeu. Pour rééquilibrer une carte, c'est ici.

const RECRUIT := "recrue"
const MAX_BANS := 2  ## cartes que chaque joueur peut retirer du deck adverse

const ALLIANCE := "alliance"
const SHADOW := "ombre"

## Les deux decks : 14 cartes, un exemplaire de chacune.
const DECKS := {
	"alliance": {"name": "L'Alliance", "side": "Les gentils : humains et nains", "cards": [
		"humain", "guerrier", "archer", "marchand", "milicien", "chevalier", "capitaine",
		"nain", "etendard", "champion", "gardien", "forgeron", "rempart", "canonnier"]},
	"ombre": {"name": "L'Ombre", "side": "Les méchants : elfes noirs et elfes des bois", "cards": [
		"elfe_noir", "espion", "pyromancien", "empoisonneur", "voleur", "sacrificateur", "enjoleuse",
		"elfe_bois", "sentinelle", "druide", "chanteuse", "dryade", "embusque", "semeuse"]},
}

## Chaque effet est appliqué dans MatchState, à la pose (_apply_card) ou au calcul de la puissance (unit_power).
const CARDS := {
	"recrue": {"name": "Recrue", "race": "", "cost": 0, "power": 2, "effect": "",
		"text": ""},
	"humain": {"name": "Humain", "race": "humain", "cost": 2, "power": 6, "effect": "",
		"text": ""},
	"guerrier": {"name": "Guerrier", "race": "humain", "cost": 3, "power": 7, "effect": "veteran",
		"text": "Revient en main si vous gagnez la manche."},
	"archer": {"name": "Archer", "race": "humain", "cost": 3, "power": 4, "effect": "snipe",
		"text": "Détruit l'unité adverse la plus faible."},
	"marchand": {"name": "Marchand", "race": "humain", "cost": 2, "power": 5, "effect": "trade",
		"text": "Rapporte 2 braises après la manche."},
	"milicien": {"name": "Milicien", "race": "humain", "cost": 2, "power": 4, "effect": "rally",
		"text": "Arrive avec une Recrue sur sa ligne."},
	"chevalier": {"name": "Chevalier", "race": "humain", "cost": 4, "power": 7, "effect": "comeback",
		"text": "+4 si vous êtes mené quand il arrive."},
	"capitaine": {"name": "Capitaine", "race": "humain", "cost": 3, "power": 6, "effect": "kinship",
		"text": "+2 par autre humain sur sa ligne."},
	"nain": {"name": "Nain", "race": "nain", "cost": 3, "power": 8, "effect": "",
		"text": ""},
	"etendard": {"name": "Porte-étendard", "race": "nain", "cost": 3, "power": 4, "effect": "banner",
		"text": "+1 aux autres unités de sa ligne."},
	"champion": {"name": "Champion", "race": "nain", "cost": 5, "power": 12, "effect": "hero",
		"text": "Insensible à tous les effets."},
	"gardien": {"name": "Gardien", "race": "nain", "cost": 3, "power": 7, "effect": "guard",
		"text": "Protège sa ligne du gel et de la destruction."},
	"forgeron": {"name": "Forgeron", "race": "nain", "cost": 3, "power": 5, "effect": "forge",
		"text": "+3 à votre unité la plus forte de sa ligne."},
	"rempart": {"name": "Rempart", "race": "nain", "cost": 3, "power": 5, "effect": "solo",
		"text": "+5 s'il est seul sur sa ligne."},
	"canonnier": {"name": "Canonnier", "race": "nain", "cost": 4, "power": 7, "effect": "barrage",
		"text": "-1 à chaque unité de la ligne d'en face."},
	"elfe_bois": {"name": "Elfe des bois", "race": "elfe_bois", "cost": 1, "power": 4, "effect": "",
		"text": ""},
	"sentinelle": {"name": "Sentinelle", "race": "elfe_bois", "cost": 3, "power": 4, "effect": "bond",
		"text": "Doublée si un autre elfe des bois est sur sa ligne."},
	"druide": {"name": "Druide", "race": "elfe_bois", "cost": 3, "power": 5, "effect": "frost",
		"text": "Gèle sa ligne : moitié de puissance dans les deux camps."},
	"chanteuse": {"name": "Chanteuse", "race": "elfe_bois", "cost": 2, "power": 5, "effect": "choir",
		"text": "+1 à vos autres elfes des bois, sur les deux lignes."},
	"dryade": {"name": "Dryade", "race": "elfe_bois", "cost": 3, "power": 6, "effect": "grow",
		"text": "+1 à chaque carte que vous jouez ensuite."},
	"embusque": {"name": "Embusqué", "race": "elfe_bois", "cost": 3, "power": 5, "effect": "ambush",
		"text": "+5 si l'adversaire a déjà passé."},
	"semeuse": {"name": "Semeuse", "race": "elfe_bois", "cost": 2, "power": 4, "effect": "seed",
		"text": "Ajoute un Elfe des bois à vos cartes gardées."},
	"elfe_noir": {"name": "Elfe noir", "race": "elfe_noir", "cost": 4, "power": 11, "effect": "",
		"text": ""},
	"espion": {"name": "Espion", "race": "elfe_noir", "cost": 1, "power": 3, "effect": "spy",
		"text": "Posé chez l'adversaire : +4 braises après la manche."},
	"pyromancien": {"name": "Pyromancien", "race": "elfe_noir", "cost": 4, "power": 0, "effect": "burn",
		"text": "Sort : détruit l'unité adverse la plus forte."},
	"empoisonneur": {"name": "Empoisonneur", "race": "elfe_noir", "cost": 3, "power": 6, "effect": "poison",
		"text": "-3 à l'unité adverse la plus forte."},
	"voleur": {"name": "Voleur", "race": "elfe_noir", "cost": 2, "power": 4, "effect": "steal",
		"text": "Vole 2 braises à l'adversaire après la manche."},
	"sacrificateur": {"name": "Sacrificateur", "race": "elfe_noir", "cost": 3, "power": 11, "effect": "sacrifice",
		"text": "Détruit votre autre unité la plus faible."},
	"enjoleuse": {"name": "Enjôleuse", "race": "elfe_noir", "cost": 4, "power": 4, "effect": "charm",
		"text": "Prend le contrôle de l'unité adverse la plus faible."},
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


static func other_deck(deck: String) -> String:
	return SHADOW if deck == ALLIANCE else ALLIANCE


static func deck_cards(deck: String) -> Array[String]:
	var list: Array[String] = []
	list.assign(DECKS[deck].cards)
	return list
