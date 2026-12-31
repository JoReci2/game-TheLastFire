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

## « choice » : ce que le joueur désigne en posant la carte. enemy, ally ou any : une carte en jeu ; hand : une carte
## de sa main ; discard : une carte de sa défausse ; mode : un des deux effets ; number : une Force.
## Chaque effet est appliqué dans MatchState, à l'arrivée (_arrive) ou au calcul de la Force (power_of).
const CARDS := {
	"recrue": {"name": "Recrue", "family": "", "cost": 0, "power": 2, "choice": "", "buff": "", "debuff": ""},
	"clone": {"name": "Clone", "family": "", "cost": 0, "power": 3, "choice": "", "buff": "", "debuff": "Disparaît si Wukong est ciblé."},

	"dracula": {"name": "Dracula", "family": "horreur", "cost": 3, "power": 5, "choice": "enemy",
		"buff": "Vole 2 Force à une carte adverse.", "debuff": "-3 s'il est joué en premier dans la manche."},
	"van_helsing": {"name": "Van Helsing", "family": "horreur", "cost": 2, "power": 4, "choice": "",
		"buff": "+4 si l'adversaire a une carte Horreur.", "debuff": "-1 sinon."},
	"creature": {"name": "La Créature", "family": "horreur", "cost": 2, "power": 4, "choice": "",
		"buff": "+1 par carte dans votre défausse (max 4).", "debuff": "Ne reçoit aucun bonus allié."},
	"jekyll": {"name": "Jekyll", "family": "horreur", "cost": 2, "power": 3, "choice": "",
		"buff": "Gardé d'une manche à l'autre, devient Hyde : Force 9.", "debuff": "Hyde retire 2 aux autres cartes de sa ligne."},
	"carmilla": {"name": "Carmilla", "family": "horreur", "cost": 3, "power": 4, "choice": "enemy",
		"buff": "Copie le bonus d'une carte adverse.", "debuff": "Copie aussi son malus."},
	"fantome": {"name": "Le Fantôme", "family": "horreur", "cost": 2, "power": 5, "choice": "",
		"buff": "Bloque l'effet de la prochaine carte adverse.", "debuff": "-2 si sa ligne compte 3 cartes ou plus."},
	"cthulhu": {"name": "Cthulhu", "family": "horreur", "cost": 3, "power": 10, "choice": "",
		"buff": "-1 à toutes les cartes adverses.", "debuff": "Jouable seulement s'il a été gardé une manche."},
	"dorian": {"name": "Dorian Gray", "family": "horreur", "cost": 2, "power": 6, "choice": "",
		"buff": "Sa Force ne peut pas être réduite.", "debuff": "Votre autre carte la plus forte perd 2."},
	"invisible": {"name": "L'Homme invisible", "family": "horreur", "cost": 1, "power": 4, "choice": "",
		"buff": "Face cachée jusqu'à la fin de la manche.", "debuff": "Ne profite d'aucun bonus."},
	"cavalier": {"name": "Cavalier sans tête", "family": "horreur", "cost": 3, "power": 6, "choice": "",
		"buff": "Retire 3 à la carte adverse la plus forte.", "debuff": "Au hasard en cas d'égalité."},

	"quasimodo": {"name": "Quasimodo", "family": "aventure", "cost": 1, "power": 5, "choice": "ally",
		"buff": "Protège une carte alliée.", "debuff": "Subit les effets à sa place."},
	"nemo": {"name": "Capitaine Nemo", "family": "aventure", "cost": 2, "power": 5, "choice": "",
		"buff": "Intouchable pendant 1 tour.", "debuff": "Seulement s'il a été gardé une manche."},
	"dartagnan": {"name": "D'Artagnan", "family": "aventure", "cost": 2, "power": 3, "choice": "",
		"buff": "+2 par autre carte Aventure alliée (max 6).", "debuff": "-1 s'il n'y en a aucune."},
	"milady": {"name": "Milady", "family": "aventure", "cost": 2, "power": 4, "choice": "enemy",
		"buff": "Annule le bonus d'une carte adverse.", "debuff": "-3 si d'Artagnan est en jeu."},
	"monte_cristo": {"name": "Monte-Cristo", "family": "aventure", "cost": 2, "power": 3, "choice": "",
		"buff": "+4 si vous avez perdu la manche d'avant.", "debuff": "-1 si vous l'avez gagnée."},
	"lupin": {"name": "Arsène Lupin", "family": "aventure", "cost": 2, "power": 3, "choice": "hand",
		"buff": "Vole une carte au hasard dans la main adverse.", "debuff": "Lui donne une des vôtres, au choix."},
	"holmes": {"name": "Sherlock Holmes", "family": "aventure", "cost": 1, "power": 4, "choice": "",
		"buff": "Révèle 2 cartes de la main adverse.", "debuff": "Révèle une des vôtres."},
	"moriarty": {"name": "Moriarty", "family": "aventure", "cost": 2, "power": 4, "choice": "",
		"buff": "La prochaine carte adverse perd 3.", "debuff": "-2 si Holmes est en jeu."},
	"silver": {"name": "Long John Silver", "family": "aventure", "cost": 4, "power": 7, "choice": "",
		"buff": "Vous piochez 1 carte.", "debuff": "Change de camp si vous passez juste après."},
	"cyrano": {"name": "Cyrano", "family": "aventure", "cost": 1, "power": 4, "choice": "ally",
		"buff": "+4 à une carte alliée.", "debuff": "Tombe à 1 après usage."},
	"quichotte": {"name": "Don Quichotte", "family": "aventure", "cost": 2, "power": 3, "choice": "",
		"buff": "+5 face à une carte de Force 8 ou plus.", "debuff": "-2 s'il n'y en a pas."},

	"alice": {"name": "Alice", "family": "conte", "cost": 3, "power": 5, "choice": "mode",
		"buff": "Au choix : +3, ou retour en main.", "debuff": "Perd 2 Force si elle revient."},
	"reine": {"name": "Reine de cœur", "family": "conte", "cost": 4, "power": 7, "choice": "enemy",
		"buff": "Élimine une carte de Force 3 ou moins.", "debuff": "Vise vos cartes à défaut d'autre cible."},
	"chapelier": {"name": "Chapelier fou", "family": "conte", "cost": 2, "power": 3, "choice": "any",
		"buff": "Échange la Force de deux cartes.", "debuff": "La 2e est tirée au hasard dans l'autre camp."},
	"sorciere": {"name": "Sorcière de l'Ouest", "family": "conte", "cost": 2, "power": 5, "choice": "",
		"buff": "-1 à 3 cartes de la ligne d'en face.", "debuff": "Éliminée si elle perd 3 d'un coup."},
	"pinocchio": {"name": "Pinocchio", "family": "conte", "cost": 2, "power": 3, "choice": "number",
		"buff": "Choisissez en secret une Force de 3 à 8.", "debuff": "Tombe à 0 si l'adversaire la devine."},
	"chat_botte": {"name": "Le Chat botté", "family": "conte", "cost": 1, "power": 2, "choice": "ally",
		"buff": "+3 à une carte alliée.", "debuff": "Défausse votre carte en main la plus faible."},
	"chaperon": {"name": "Chaperon rouge", "family": "conte", "cost": 1, "power": 3, "choice": "",
		"buff": "+5 la première fois qu'elle est ciblée.", "debuff": "-1 tant qu'elle ne l'est pas."},

	"arthur": {"name": "Roi Arthur", "family": "legende", "cost": 3, "power": 5, "choice": "",
		"buff": "+1 à toutes vos autres cartes.", "debuff": "-1 à celles-ci s'il est éliminé."},
	"merlin": {"name": "Merlin", "family": "legende", "cost": 2, "power": 3, "choice": "",
		"buff": "+2 à 2 cartes de votre main.", "debuff": "Interdit de passer au tour suivant."},
	"morgane": {"name": "Morgane", "family": "legende", "cost": 2, "power": 4, "choice": "enemy",
		"buff": "-2 à une carte adverse.", "debuff": "-2 aussi à une carte de votre main."},
	"robin": {"name": "Robin des Bois", "family": "legende", "cost": 3, "power": 4, "choice": "",
		"buff": "Prend 3 à la carte la plus forte, pour votre plus faible.", "debuff": "Même si c'est la vôtre."},
	"baba_yaga": {"name": "Baba Yaga", "family": "legende", "cost": 2, "power": 5, "choice": "",
		"buff": "Au hasard : +4, ou piochez 1 carte.", "debuff": "Défausse votre carte en main la plus faible."},
	"golem": {"name": "Golem", "family": "legende", "cost": 3, "power": 8, "choice": "",
		"buff": "Immunisé contre les effets adverses.", "debuff": "Ne reçoit aucun bonus."},
	"wukong": {"name": "Sun Wukong", "family": "legende", "cost": 2, "power": 4, "choice": "",
		"buff": "Crée un clone de Force 3.", "debuff": "Le clone disparaît si Wukong est ciblé."},
	"mulan": {"name": "Mulan", "family": "legende", "cost": 2, "power": 3, "choice": "",
		"buff": "+4 à la fin de la manche.", "debuff": "Sauf si elle a été ciblée ou révélée."},
	"meduse": {"name": "Méduse", "family": "legende", "cost": 2, "power": 4, "choice": "enemy",
		"buff": "Fige une carte adverse : plus rien ne la change.", "debuff": "Méduse est figée aussi."},
	"hercule": {"name": "Hercule", "family": "legende", "cost": 5, "power": 8, "choice": "",
		"buff": "+1 par carte adverse en jeu (max 3).", "debuff": "Revient en main, bloqué la manche suivante."},
	"loki": {"name": "Loki", "family": "legende", "cost": 2, "power": 4, "choice": "enemy",
		"buff": "Échange sa place avec une carte adverse de Force 6 ou moins.", "debuff": "L'adversaire garde Loki."},
	"anubis": {"name": "Anubis", "family": "legende", "cost": 3, "power": 4, "choice": "discard",
		"buff": "Reprend en main une carte de votre défausse.", "debuff": "Votre autre carte la plus forte perd 2."},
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
