class_name CardDB
extends RefCounted
## Toutes les cartes du jeu : les pièces d'un jeu d'échecs. Pour rééquilibrer une pièce, c'est ici.

const PAWN := "pion"
const KNIGHT := "cavalier"
const BISHOP := "fou"
const ROOK := "tour"
const QUEEN := "dame"
const KING := "roi"

const COMMAND := 2       ## Force donnée par le Roi à chacune des autres pièces de son camp
const PROMOTED := 6      ## Force d'un Pion promu

const ALLIANCE := "alliance"
const SHADOW := "ombre"

## Les deux camps ont exactement la même armée : seul le dessin change.
const DECKS := {
	"alliance": {"name": "L'Alliance", "side": "Les pièces blanches, dans la lumière du jour"},
	"ombre": {"name": "L'Ombre", "side": "Les pièces noires, sous la pleine lune"},
}

## Chaque type de pièce a un pouvoir : son nom, « skill », et son effet, « text ». « count » : exemplaires dans une armée.
## Les effets sont dans MatchState : power_of (Roi, promotion), preys (Tour, Cavalier), play (Fou, Dame) et _fight (Fou, Pion).
const CARDS := {
	"roi": {"name": "Roi", "count": 1, "cost": 4, "power": 6,
		"skill": "Commandement", "text": "+2 à vos autres pièces. S'il tombe, vous perdez la manche."},
	"dame": {"name": "Dame", "count": 1, "cost": 5, "power": 6,
		"skill": "Double assaut", "text": "Attaque deux fois."},
	"tour": {"name": "Tour", "count": 2, "cost": 3, "power": 5,
		"skill": "Rempart", "text": "À l'avant, l'ennemi doit l'attaquer en premier."},
	"fou": {"name": "Fou", "count": 2, "cost": 2, "power": 4,
		"skill": "Diagonale", "text": "Posé à votre arrière, il attaque quand même, sans riposte."},
	"cavalier": {"name": "Cavalier", "count": 2, "cost": 2, "power": 5,
		"skill": "Saut", "text": "Saute l'avant ennemi : peut attaquer les pièces de derrière."},
	"pion": {"name": "Pion", "count": 8, "cost": 0, "power": 2,
		"skill": "Promotion", "text": "S'il élimine une pièce, sa Force passe à 6."},
}


static func get_card(id: String) -> Dictionary:
	return CARDS[id]


static func cost(id: String) -> int:
	return CARDS[id].cost


static func force(id: String) -> int:
	return CARDS[id].power


## Une pièce qui s'achète : toutes, sauf les pions.
static func is_noble(id: String) -> bool:
	return id != PAWN


## Les types de pièce qu'on peut acheter, ou retirer à l'adversaire.
static func nobles() -> Array[String]:
	var list: Array[String] = []
	list.assign(CARDS.keys().filter(is_noble))
	return list


## Les 8 pièces nobles d'une armée, avec leurs doubles.
static func army() -> Array[String]:
	var list: Array[String] = []
	for id in nobles():
		for i: int in CARDS[id].count:
			list.append(id)
	return list


static func other_deck(deck: String) -> String:
	return SHADOW if deck == ALLIANCE else ALLIANCE
