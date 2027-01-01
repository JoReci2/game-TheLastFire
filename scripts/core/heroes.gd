class_name Heroes
extends RefCounted
## Les 40 héros de légende. Ils ne sont plus des cartes : leur logo représente un joueur ou un adversaire du parcours.

const CAMPS := {
	"alliance": {
		"van_helsing": "Van Helsing",
		"quasimodo": "Quasimodo",
		"nemo": "Capitaine Nemo",
		"dartagnan": "D'Artagnan",
		"monte_cristo": "Monte-Cristo",
		"lupin": "Arsène Lupin",
		"holmes": "Sherlock Holmes",
		"cyrano": "Cyrano",
		"quichotte": "Don Quichotte",
		"alice": "Alice",
		"pinocchio": "Pinocchio",
		"chat_botte": "Le Chat botté",
		"chaperon": "Chaperon rouge",
		"arthur": "Roi Arthur",
		"merlin": "Merlin",
		"robin": "Robin des Bois",
		"golem": "Golem",
		"wukong": "Sun Wukong",
		"mulan": "Mulan",
		"hercule": "Hercule",
	},
	"ombre": {
		"dracula": "Dracula",
		"creature": "La Créature",
		"jekyll": "Jekyll",
		"carmilla": "Carmilla",
		"fantome": "Le Fantôme",
		"cthulhu": "Cthulhu",
		"dorian": "Dorian Gray",
		"invisible": "L'Homme invisible",
		"cavalier": "Cavalier sans tête",
		"milady": "Milady",
		"moriarty": "Moriarty",
		"silver": "Long John Silver",
		"reine": "Reine de cœur",
		"chapelier": "Chapelier fou",
		"sorciere": "Sorcière de l'Ouest",
		"morgane": "Morgane",
		"baba_yaga": "Baba Yaga",
		"meduse": "Méduse",
		"loki": "Loki",
		"anubis": "Anubis",
	},
}


## Les héros d'un camp.
static func of_camp(camp: String) -> Array[String]:
	var list: Array[String] = []
	list.assign(CAMPS[camp].keys())
	return list


## Le camp d'un héros, ou "" si ce n'en est pas un.
static func camp_of(id: String) -> String:
	for camp: String in CAMPS:
		if CAMPS[camp].has(id):
			return camp
	return ""


static func title(id: String) -> String:
	return CAMPS[camp_of(id)][id]
