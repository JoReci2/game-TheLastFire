class_name CardDB
extends RefCounted
## Toutes les cartes du jeu. Pour rééquilibrer une carte, c'est ici.

const RECRUIT := "recrue"
const CLONE := "clone"
const MAX_BANS := 2      ## cartes que chaque joueur peut retirer du deck adverse
const HYDE := 9         ## Force de Jekyll quand il a été gardé

const ALLIANCE := "alliance"
const SHADOW := "ombre"

## Les deux decks : 20 héros, un exemplaire de chacun.
const DECKS := {
	"alliance": {"name": "L'Alliance", "side": "Les gentils : justiciers, rêveurs et rois de légende", "cards": [
		"van_helsing", "quasimodo", "nemo", "dartagnan", "monte_cristo", "lupin", "holmes", "cyrano", "quichotte", "alice",
		"pinocchio", "chat_botte", "chaperon", "arthur", "merlin", "robin", "golem", "wukong", "mulan", "hercule"]},
	"ombre": {"name": "L'Ombre", "side": "Les méchants : monstres, traîtres et dieux rusés", "cards": [
		"dracula", "creature", "jekyll", "carmilla", "fantome", "cthulhu", "dorian", "invisible", "cavalier", "milady",
		"moriarty", "silver", "reine", "chapelier", "sorciere", "morgane", "baba_yaga", "meduse", "loki", "anubis"]},
}

const FAMILIES := {"horreur": "Horreur", "aventure": "Aventure", "conte": "Conte", "legende": "Légende", "": ""}

## Chaque héros a un seul effet, « text ». « kind » : buff aide son camp, debuff gêne l'adversaire. Aucune carte ne pénalise
## celui qui la joue.
## « choice » : ce que le joueur désigne en posant la carte. enemy ou ally : une carte en jeu ; discard : une carte de sa
## défausse ; mode : un des deux effets d'Alice.
## Chaque effet est appliqué dans MatchState, à l'arrivée (_arrive) ou au calcul de la Force (power_of).
const CARDS := {
	"recrue": {"name": "Recrue", "family": "", "cost": 0, "power": 2, "choice": "", "kind": "", "text": ""},
	"clone": {"name": "Clone", "family": "", "cost": 0, "power": 3, "choice": "", "kind": "", "text": ""},

	"dracula": {"name": "Dracula", "family": "horreur", "cost": 3, "power": 5, "choice": "enemy",
		"kind": "debuff", "text": "-3 à une carte adverse."},
	"van_helsing": {"name": "Van Helsing", "family": "horreur", "cost": 2, "power": 4, "choice": "",
		"kind": "buff", "text": "+4 si l'adversaire a une carte Horreur en jeu."},
	"creature": {"name": "La Créature", "family": "horreur", "cost": 2, "power": 3, "choice": "",
		"kind": "buff", "text": "+1 par carte dans votre défausse (max 4)."},
	"jekyll": {"name": "Jekyll", "family": "horreur", "cost": 2, "power": 3, "choice": "",
		"kind": "buff", "text": "Gardé d'une manche à l'autre, devient Hyde : Force 9."},
	"carmilla": {"name": "Carmilla", "family": "horreur", "cost": 2, "power": 4, "choice": "enemy",
		"kind": "buff", "text": "Copie le bonus d'une carte adverse."},
	"fantome": {"name": "Le Fantôme", "family": "horreur", "cost": 2, "power": 5, "choice": "",
		"kind": "debuff", "text": "Annule l'effet de la prochaine carte adverse."},
	"cthulhu": {"name": "Cthulhu", "family": "horreur", "cost": 4, "power": 10, "choice": "",
		"kind": "debuff", "text": "-1 à toutes les cartes adverses."},
	"dorian": {"name": "Dorian Gray", "family": "horreur", "cost": 2, "power": 6, "choice": "",
		"kind": "buff", "text": "Sa Force ne peut pas être réduite."},
	"invisible": {"name": "L'Homme invisible", "family": "horreur", "cost": 1, "power": 4, "choice": "",
		"kind": "buff", "text": "Face cachée et hors d'atteinte jusqu'à la fin de la manche."},
	"cavalier": {"name": "Cavalier sans tête", "family": "horreur", "cost": 3, "power": 6, "choice": "",
		"kind": "debuff", "text": "-3 à la carte adverse la plus forte."},

	"quasimodo": {"name": "Quasimodo", "family": "aventure", "cost": 1, "power": 5, "choice": "ally",
		"kind": "buff", "text": "Tant qu'il est en jeu, protège une autre de vos cartes des effets adverses."},
	"nemo": {"name": "Capitaine Nemo", "family": "aventure", "cost": 1, "power": 5, "choice": "",
		"kind": "buff", "text": "Intouchable pendant 1 tour."},
	"dartagnan": {"name": "D'Artagnan", "family": "aventure", "cost": 2, "power": 3, "choice": "",
		"kind": "buff", "text": "+2 par autre carte Aventure de votre camp (max 6)."},
	"milady": {"name": "Milady", "family": "aventure", "cost": 2, "power": 4, "choice": "enemy",
		"kind": "debuff", "text": "Annule le bonus d'une carte adverse."},
	"monte_cristo": {"name": "Monte-Cristo", "family": "aventure", "cost": 2, "power": 3, "choice": "",
		"kind": "buff", "text": "+4 si vous avez perdu la manche d'avant."},
	"lupin": {"name": "Arsène Lupin", "family": "aventure", "cost": 3, "power": 3, "choice": "",
		"kind": "debuff", "text": "L'adversaire perd une carte de sa main, au hasard."},
	"holmes": {"name": "Sherlock Holmes", "family": "aventure", "cost": 1, "power": 4, "choice": "",
		"kind": "debuff", "text": "Révèle 2 cartes de la main adverse."},
	"moriarty": {"name": "Moriarty", "family": "aventure", "cost": 2, "power": 4, "choice": "",
		"kind": "debuff", "text": "-3 à la prochaine carte adverse."},
	"silver": {"name": "Long John Silver", "family": "aventure", "cost": 3, "power": 7, "choice": "",
		"kind": "buff", "text": "Vous piochez 1 carte."},
	"cyrano": {"name": "Cyrano", "family": "aventure", "cost": 2, "power": 3, "choice": "ally",
		"kind": "buff", "text": "+4 à une autre de vos cartes."},
	"quichotte": {"name": "Don Quichotte", "family": "aventure", "cost": 2, "power": 3, "choice": "",
		"kind": "buff", "text": "+5 si l'adversaire a une carte de Force 8 ou plus."},

	"alice": {"name": "Alice", "family": "conte", "cost": 3, "power": 5, "choice": "mode",
		"kind": "buff", "text": "Au choix : +3, ou piochez 1 carte."},
	"reine": {"name": "Reine de cœur", "family": "conte", "cost": 4, "power": 7, "choice": "enemy",
		"kind": "debuff", "text": "Élimine une carte de Force 3 ou moins."},
	"chapelier": {"name": "Chapelier fou", "family": "conte", "cost": 2, "power": 3, "choice": "enemy",
		"kind": "debuff", "text": "Ramène la Force d'une carte adverse à 3."},
	"sorciere": {"name": "Sorcière de l'Ouest", "family": "conte", "cost": 3, "power": 6, "choice": "",
		"kind": "debuff", "text": "-1 à 3 cartes de la ligne d'en face."},
	"pinocchio": {"name": "Pinocchio", "family": "conte", "cost": 2, "power": 3, "choice": "",
		"kind": "buff", "text": "+1 à chaque carte que vous jouez après lui."},
	"chat_botte": {"name": "Le Chat botté", "family": "conte", "cost": 2, "power": 2, "choice": "ally",
		"kind": "buff", "text": "+3 à une autre de vos cartes."},
	"chaperon": {"name": "Chaperon rouge", "family": "conte", "cost": 1, "power": 3, "choice": "",
		"kind": "buff", "text": "+5 la première fois qu'un effet la cible."},

	"arthur": {"name": "Roi Arthur", "family": "legende", "cost": 3, "power": 5, "choice": "",
		"kind": "buff", "text": "+1 à toutes vos autres cartes."},
	"merlin": {"name": "Merlin", "family": "legende", "cost": 2, "power": 3, "choice": "",
		"kind": "buff", "text": "+2 à 2 cartes de votre main."},
	"morgane": {"name": "Morgane", "family": "legende", "cost": 2, "power": 4, "choice": "enemy",
		"kind": "debuff", "text": "-2 à une carte adverse."},
	"robin": {"name": "Robin des Bois", "family": "legende", "cost": 3, "power": 4, "choice": "",
		"kind": "buff", "text": "+2 à vos 2 autres cartes les plus faibles."},
	"baba_yaga": {"name": "Baba Yaga", "family": "legende", "cost": 3, "power": 5, "choice": "",
		"kind": "buff", "text": "Au hasard : +4, ou piochez 1 carte."},
	"golem": {"name": "Golem", "family": "legende", "cost": 3, "power": 8, "choice": "",
		"kind": "buff", "text": "Immunisé contre les effets adverses."},
	"wukong": {"name": "Sun Wukong", "family": "legende", "cost": 3, "power": 4, "choice": "",
		"kind": "buff", "text": "Crée un clone de Force 3."},
	"mulan": {"name": "Mulan", "family": "legende", "cost": 2, "power": 3, "choice": "",
		"kind": "buff", "text": "+4 à la fin de la manche."},
	"meduse": {"name": "Méduse", "family": "legende", "cost": 1, "power": 3, "choice": "enemy",
		"kind": "debuff", "text": "Fige une carte adverse : sa Force ne change plus."},
	"hercule": {"name": "Hercule", "family": "legende", "cost": 5, "power": 8, "choice": "",
		"kind": "buff", "text": "+1 par carte adverse en jeu (max 3)."},
	"loki": {"name": "Loki", "family": "legende", "cost": 2, "power": 4, "choice": "",
		"kind": "buff", "text": "Prend la Force de la carte adverse la plus forte."},
	"anubis": {"name": "Anubis", "family": "legende", "cost": 3, "power": 4, "choice": "discard",
		"kind": "buff", "text": "Reprend en main une carte de votre défausse."},
}


static func get_card(id: String) -> Dictionary:
	return CARDS[id]


static func cost(id: String) -> int:
	return CARDS[id].cost


## Un héros peut être gardé, défaussé et repris ; pas une Recrue ni un clone.
static func is_hero(id: String) -> bool:
	return CARDS[id].family != ""


## Force d'une carte hors du plateau : {"id", "kept", "bonus"}.
static func force(card: Dictionary) -> int:
	var base: int = HYDE if card.id == "jekyll" and card.has("kept") else CARDS[card.id].power
	return maxi(0, base + card.get("bonus", 0))


static func title(card: Dictionary) -> String:
	return "Mister Hyde" if card.id == "jekyll" and card.has("kept") else CARDS[card.id].name


static func other_deck(deck: String) -> String:
	return SHADOW if deck == ALLIANCE else ALLIANCE


static func deck_cards(deck: String) -> Array[String]:
	var list: Array[String] = []
	list.assign(DECKS[deck].cards)
	return list


## Le deck d'origine d'un héros, même s'il a changé de camp pendant la manche.
static func deck_of(id: String) -> String:
	if id == CLONE:
		id = "wukong"
	for deck: String in DECKS:
		if id in DECKS[deck].cards:
			return deck
	return ""
