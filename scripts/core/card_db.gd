class_name CardDB
extends RefCounted
## Toutes les cartes du jeu. Pour rééquilibrer une carte, c'est ici.

const RECRUIT := "recrue"

## effect : "" (aucun), spy, bond, frost, veteran, banner, burn, hero
const CARDS := {
	"recrue": {"name": "Recrue", "cost": 0, "power": 2, "effect": "", "copies": 0, "text": ""},
	"eclaireur": {"name": "Éclaireur", "cost": 1, "power": 4, "effect": "", "copies": 2, "text": ""},
	"contrebandier": {"name": "Contrebandier", "cost": 1, "power": 5, "effect": "spy", "copies": 1,
		"text": "Se pose chez l'adversaire. +4 braises après la manche."},
	"lancier": {"name": "Lancier", "cost": 2, "power": 6, "effect": "", "copies": 2, "text": ""},
	"freres": {"name": "Frères d'armes", "cost": 2, "power": 4, "effect": "bond", "copies": 3,
		"text": "Puissance doublée si au moins deux sur la ligne."},
	"givre": {"name": "Givre", "cost": 2, "power": 0, "effect": "frost", "copies": 1,
		"text": "Divise par 2 une ligne, dans les deux camps."},
	"garde": {"name": "Garde", "cost": 3, "power": 8, "effect": "", "copies": 2, "text": ""},
	"veteran": {"name": "Vétéran", "cost": 3, "power": 7, "effect": "veteran", "copies": 2,
		"text": "Revient en main si vous gagnez la manche."},
	"etendard": {"name": "Porte-étendard", "cost": 3, "power": 5, "effect": "banner", "copies": 2,
		"text": "+1 aux autres unités de sa ligne."},
	"brasier": {"name": "Brasier", "cost": 3, "power": 0, "effect": "burn", "copies": 1,
		"text": "Détruit l'unité adverse la plus forte."},
	"colosse": {"name": "Colosse", "cost": 4, "power": 10, "effect": "", "copies": 2, "text": ""},
	"champion": {"name": "Champion", "cost": 5, "power": 12, "effect": "hero", "copies": 2,
		"text": "Insensible à tous les effets."},
}


static func get_card(id: String) -> Dictionary:
	return CARDS[id]


static func cost(id: String) -> int:
	return CARDS[id].cost


static func effect(id: String) -> String:
	return CARDS[id].effect


## Un sort agit puis disparaît : il ne reste pas sur le plateau.
static func is_spell(id: String) -> bool:
	return CARDS[id].effect in ["frost", "burn"]


static func starter_deck() -> Array[String]:
	var deck: Array[String] = []
	for id: String in CARDS:
		for i in CARDS[id].copies:
			deck.append(id)
	return deck
