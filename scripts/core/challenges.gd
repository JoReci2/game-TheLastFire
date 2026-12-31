class_name Challenges
extends RefCounted
## Les défis : des matchs contre l'ordinateur avec une contrainte. Le premier succès rapporte un bonus d'expérience.
## Les contraintes ne visent que le joueur : elles s'appliquent dans main.gd, pas dans les règles communes.

const BONUS_XP := 100
const MAX_COST := 3        ## Petit budget
const HUNT := 12           ## La chasse
const COMEBACK_EMBERS := 14  ## Dos au mur : la réserve de chacun, comme après deux manches

const ALL: Array[Dictionary] = [
	{"id": "petit_budget", "name": "Petit budget", "text": "Gagnez sans pouvoir acheter de carte à 4 braises ou plus."},
	{"id": "premiere_ligne", "name": "En première ligne", "text": "Gagnez en posant toutes vos cartes à l'avant."},
	{"id": "dos_au_mur", "name": "Dos au mur", "text": "L'adversaire a déjà gagné 2 manches. Renversez le match."},
	{"id": "sans_faute", "name": "Sans faute", "text": "Gagnez 3 manches à 0."},
	{"id": "chasse", "name": "La chasse", "text": "Gagnez en éliminant au moins 12 cartes adverses dans le match."},
	{"id": "maitre", "name": "Face au maître", "text": "Gagnez contre l'ordinateur en Difficile."},
]


static func find(id: String) -> Dictionary:
	for challenge in ALL:
		if challenge.id == id:
			return challenge
	return {}


## Le défi est-il réussi, une fois le match fini ?
static func achieved(id: String, m: MatchState, player: int) -> bool:
	if m.phase != MatchState.Phase.OVER or m.last_result.winner != player:
		return false
	match id:
		"sans_faute":
			return m.players[1 - player].wins == 0
		"chasse":
			return m.players[player].hunted >= HUNT
	return find(id) != {}
