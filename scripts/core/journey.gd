class_name Journey
extends RefCounted
## Le parcours : huit adversaires à battre dans l'ordre, de plus en plus forts. Une défaite laisse le joueur devant le même
## adversaire. Chacun représente un héros et joue son camp ; le joueur prend l'autre.

const BONUS_XP := 50         ## première victoire contre un adversaire
const LAST_BONUS_XP := 200   ## première victoire contre le dernier

const STAGES: Array[Dictionary] = [
	{"id": "quichotte", "level": AiPlayer.Level.EASY, "manner": AiPlayer.Manner.BOLD},
	{"id": "reine", "level": AiPlayer.Level.EASY, "manner": AiPlayer.Manner.BALANCED},
	{"id": "robin", "level": AiPlayer.Level.NORMAL, "manner": AiPlayer.Manner.THRIFTY},
	{"id": "carmilla", "level": AiPlayer.Level.NORMAL, "manner": AiPlayer.Manner.TRICKSTER},
	{"id": "wukong", "level": AiPlayer.Level.NORMAL, "manner": AiPlayer.Manner.BOLD},
	{"id": "silver", "level": AiPlayer.Level.HARD, "manner": AiPlayer.Manner.THRIFTY},
	{"id": "arthur", "level": AiPlayer.Level.HARD, "manner": AiPlayer.Manner.BALANCED},
	{"id": "dracula", "level": AiPlayer.Level.LEGEND, "manner": AiPlayer.Manner.BALANCED},
]


static func bonus(stage: int) -> int:
	return LAST_BONUS_XP if stage == STAGES.size() - 1 else BONUS_XP


## Le camp du joueur face à cet adversaire.
static func my_deck(stage: int) -> String:
	return CardDB.other_deck(Heroes.camp_of(STAGES[stage].id))
