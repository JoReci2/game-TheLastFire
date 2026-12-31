class_name AiPlayer
extends RefCounted
## Adversaire automatique. Il ne consulte jamais la main ni les achats de l'humain :
## seulement le plateau, le nombre de cartes et les braises dépensées, qui sont publics.

enum Level { EASY, NORMAL, HARD, LEGEND }

## budget : part des braises qu'il ose dépenser. noise : imprécision de ses achats.
## mistakes : fréquence des coups joués sans réfléchir. sharp : connaît la vraie valeur des cartes. Il ne triche à aucun niveau.
const LEVELS := {
	Level.EASY: {"name": "Facile", "budget": 0.65, "noise": 20.0, "mistakes": 0.88},
	Level.NORMAL: {"name": "Normal", "budget": 0.8, "noise": 12.0, "mistakes": 0.6},
	Level.HARD: {"name": "Difficile", "budget": 1.0, "noise": 1.0, "mistakes": 0.12},
	Level.LEGEND: {"name": "Légende", "budget": 1.0, "noise": 1.0, "mistakes": 0.0, "sharp": true},
}

## Les styles changent ses goûts, pas son habileté. budget : part de ses braises hors manche décisive. front, back : attrait
## de chaque ligne. strong, debuff : attrait à l'achat de la Force et des malus. quit : avance à partir de laquelle il passe.
enum Manner { BALANCED, BOLD, THRIFTY, TRICKSTER }
const STYLES := {
	Manner.BALANCED: {"name": "Équilibré", "hint": "s'adapte à la situation.", "budget": 1.0, "front": 0.0, "back": 0.0, "strong": 0.0, "debuff": 0.0, "quit": 1.1},
	Manner.BOLD: {"name": "Agressif", "hint": "joue à l'avant et attaque dès qu'il peut.", "budget": 1.0, "front": 1.5, "back": 0.0, "strong": 0.4, "debuff": 0.0, "quit": 1.4},
	Manner.THRIFTY: {"name": "Économe", "hint": "dépense peu, puis achète une grosse main.", "budget": 0.85, "front": 0.0, "back": 0.0, "strong": 0.0, "debuff": 0.0, "quit": 0.95},
	Manner.TRICKSTER: {"name": "Piégeur", "hint": "cherche les malus et s'abrite à l'arrière.", "budget": 1.0, "front": 0.0, "back": 0.6, "strong": 0.0, "debuff": 2.0, "quit": 1.1},
}

var me: int
var level: Dictionary
var style: Dictionary
var rng := RandomNumberGenerator.new()


func _init(player: int, seed_value: int = -1, difficulty: Level = Level.HARD, manner: Manner = Manner.BALANCED) -> void:
	me = player
	level = LEVELS[difficulty]
	style = STYLES[manner]
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()


## Ce que perd un camp privé de cette carte, d'après des matchs simulés : 8 pour la plus précieuse, 2 pour les autres.
const THREATS := {"golem": 7, "lupin": 6, "merlin": 6, "quasimodo": 5, "hercule": 5, "monte_cristo": 4, "chaperon": 4, "cyrano": 4,
	"anubis": 6, "loki": 6, "invisible": 6, "carmilla": 6, "cthulhu": 8, "fantome": 5, "dracula": 5, "moriarty": 4, "jekyll": 4, "creature": 4}
## Part de hasard à tous les niveaux, pour ne pas retirer toujours les mêmes cartes.
const BAN_WHIM := 7.0


## Cartes à retirer du deck adverse : les plus utiles, avec plus ou moins de discernement.
func choose_bans(state: MatchState) -> Array[String]:
	var scored: Array = []
	for id in CardDB.deck_cards(state.players[1 - me].deck_id):
		scored.append([THREATS.get(id, 2) + rng.randf() * (level.noise + BAN_WHIM), id])
	scored.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var bans: Array[String] = []
	for entry: Array in scored.slice(0, CardDB.MAX_BANS):
		bans.append(entry[1])
	return bans


## Renvoie les positions des cartes à acheter.
func choose_purchase(state: MatchState) -> Array[int]:
	var p := state.players[me]
	var budget := ceili(p.embers * level.budget)
	var decisive := maxi(p.wins, state.players[1 - me].wins) >= MatchState.WINS_NEEDED - 1
	if not decisive and state.round_number > 1:
		budget = ceili(budget * style.budget)
	# Avec peu de braises, il économise parfois pour la manche suivante.
	if not decisive and state.round_number > 1 and p.embers < 12 and rng.randf() < 0.4:
		budget = 3
	var slots := MatchState.HAND_SIZE - p.kept.size()
	var values: Array[float] = []
	for id in p.offer:
		var card := CardDB.get_card(id)
		values.append(_buy_value(id) + rng.randf() * level.noise + card.power * style.strong + (style.debuff if card.kind == "debuff" else 0.0))
	var best: Array[int] = []
	var best_value := -1.0
	for mask in 1 << p.offer.size():
		var cost := 0
		var value := 0.0
		var chosen: Array[int] = []
		for i in p.offer.size():
			if mask & (1 << i):
				chosen.append(i)
				cost += CardDB.cost(p.offer[i])
				value += values[i]
		if chosen.size() <= slots and cost <= budget and value > best_value:
			best_value = value
			best = chosen
	return best


## Ce qu'une carte apporte en moyenne, par rapport à la Recrue gratuite qu'elle remplace.
const VALUES := {
	"dracula": 7, "van_helsing": 5, "creature": 4, "jekyll": 4, "carmilla": 5, "fantome": 4, "cthulhu": 7, "dorian": 3,
	"invisible": 2, "cavalier": 6, "quasimodo": 3, "nemo": 4, "dartagnan": 4, "milady": 2, "monte_cristo": 3, "lupin": 4,
	"holmes": 2, "moriarty": 5, "silver": 6, "cyrano": 5, "quichotte": 4, "alice": 6, "reine": 7, "chapelier": 5,
	"sorciere": 7, "pinocchio": 3, "chat_botte": 4, "chaperon": 4, "arthur": 6, "merlin": 5, "morgane": 4, "robin": 8,
	"baba_yaga": 6, "golem": 6, "wukong": 5, "mulan": 5, "meduse": 3, "hercule": 9, "loki": 8, "anubis": 6}


## Corrections de VALUES d'après des matchs où chaque carte est retirée tour à tour. Réservées au niveau Légende.
const SHARP_VALUES := {"lupin": 7, "golem": 8, "anubis": 8, "cthulhu": 9, "quasimodo": 5, "invisible": 4, "robin": 5, "arthur": 4,
	"baba_yaga": 4, "jekyll": 2}


func _buy_value(id: String) -> float:
	return SHARP_VALUES.get(id, VALUES[id]) if level.has("sharp") else VALUES[id]


## Force moyenne d'une carte que l'adversaire garde cachée.
const HIDDEN_GUESS := 5.0
## Force probable d'une carte de la main adverse, quand elle est inconnue.
const UNKNOWN_CARD := 4.5


## Avance vue par ce joueur : les cartes cachées sont estimées, le bonus de Mulan est attendu.
func _lead(state: MatchState) -> float:
	var total := 0.0
	for side in 2:
		var sum := float(state.score(side, me))
		for unit: Dictionary in state.boards[side]:
			if state.mulan_waits(unit):
				sum += 4
			if side != me and unit.has("hidden"):
				sum += HIDDEN_GUESS
		total += sum if side == me else -sum
	return total


## Ce que valent les cartes en main et les pièges posés, en plus du plateau.
func _prospects(state: MatchState) -> float:
	var foe := state.players[1 - me]
	var total := 0.0
	for card in state.players[me].hand:
		total += CardDB.force(card) * 0.7
	for card in foe.hand:
		total -= (CardDB.force(card) if card.has("seen") else UNKNOWN_CARD) * 0.7
	if not foe.passed and not foe.hand.is_empty():
		total += (2.0 if foe.silenced else 0.0)
	for side in 2:
		var sum := 0.0
		for unit: Dictionary in state.boards[side]:
			sum += _promise(state, side, unit)
		total += sum if side == me else -sum
	return total


## Ce qu'une carte en jeu rapportera plus tard à son camp, en Force.
func _promise(state: MatchState, side: int, unit: Dictionary) -> float:
	var rival := state.players[1 - side]
	var coming := 0.0 if rival.passed else rival.hand.size() * 0.6  # toutes les cartes ne seront pas jouées
	var value := 0.0
	if side != me and unit.has("hidden"):  # il ne sait pas ce que c'est
		return 0.0
	match state._buff(unit):
		"moriarty": value += coming
		"silver": value += MatchState.TREASURE * 0.7
		"baba_yaga": value += CardDB.cost("baba_yaga") * 0.7
	value -= unit.get("bites", 0) * minf(coming, state.power_of(side, unit))
	return value


## Essaie une carte de toutes les façons utiles et garde la meilleure : {"index", "row", "choice", "gain", "worth", "cost"}.
func _best_move(state: MatchState, index: int) -> Dictionary:
	var card := state.players[me].hand[index]
	var id: String = card.id
	var before := _lead(state)
	var base := _prospects(state) - CardDB.force(card) * 0.7
	var risk := _risk(state)
	var best := {}
	for row: int in [MatchState.FRONT, MatchState.BACK]:
		var choices := state.options(me, index, row)
		if choices.is_empty():
			choices = [null]
		for choice: Variant in choices:
			var trial := state.copy_for(me, rng.randi())
			trial.play(me, index, row, choice)
			if trial.attacker != 0:
				trial.attack(me, _best_prey(trial))
			if trial.phase != MatchState.Phase.COMBAT:  # la manche est finie : le résultat est connu
				trial.phase = MatchState.Phase.COMBAT
			var gain := _lead(trial) - before
			var worth: float = gain + _prospects(trial) - base - _risk(trial) + risk + rng.randf() * 0.4 + (style.front if row == MatchState.FRONT else style.back)
			if best.is_empty() or worth > best.worth:
				best = {"index": index, "row": row, "choice": choice, "gain": gain, "worth": worth, "cost": CardDB.cost(id)}
	return best


## Part de la prochaine attaque adverse qu'il craint : elle n'est pas certaine.
const FEAR := 0.6


## Ce que l'adversaire peut espérer gagner en attaquant une de ses cartes avec une carte moyenne.
func _risk(state: MatchState) -> float:
	if state.players[1 - me].passed:
		return 0.0
	var worst := 0.0
	var calm := state.players[1 - me].scared > 0  # le Cavalier sans tête retient les prochaines attaques
	for uid in state.preys(1 - me):
		var power := float(state._found_power(uid))
		worst = maxf(worst, minf(power, UNKNOWN_CARD + 0.5) - floorf(power * MatchState.RIPOSTE))
	return worst * FEAR * (0.3 if calm else 1.0)


## La cible qui améliore le plus son avance, ou 0 si aucune attaque n'en vaut la peine.
func _best_prey(state: MatchState) -> int:
	var best := 0
	var best_gain := 0.0
	var before := _lead(state)
	for uid in state.preys(me):
		var trial := state.copy_for(me, 0)
		trial._fight(me, uid)
		var gain := _lead(trial) - before
		if gain > best_gain:
			best_gain = gain
			best = uid
	return best


## Renvoie {"pass": true}, {"index": int, "row": int, "choice": Variant}, ou {"prey": int} quand sa carte peut attaquer.
func choose_action(state: MatchState) -> Dictionary:
	if state.attacker != 0:
		if rng.randf() < level.mistakes:
			var preys := state.preys(me)
			return {"prey": preys[rng.randi_range(0, preys.size() - 1)]}
		return {"prey": _best_prey(state)}
	var foe := 1 - me
	var p := state.players[me]
	var lead := _lead(state)
	var may_pass := state.can_pass(me)
	if state.players[foe].passed and lead > 0 and may_pass:
		return {"pass": true}
	var ready: Array[int] = []
	for i in p.hand.size():
		if state.can_play(me, i):
			ready.append(i)
	if ready.is_empty():
		return {"pass": true}
	if rng.randf() < level.mistakes:
		if lead > 0 and may_pass and rng.randf() < 0.35:
			return {"pass": true}
		return _careless_move(state, ready[rng.randi_range(0, ready.size() - 1)])
	var moves: Array[Dictionary] = []
	var potential := 0.0
	for i in ready:
		var move := _best_move(state, i)
		moves.append(move)
		potential += maxf(0, move.gain)
	var by_worth := func(a: Dictionary, b: Dictionary) -> bool: return a.worth > b.worth

	if state.players[foe].passed:
		if lead + potential <= 0 and may_pass:
			return {"pass": true}
		var winning := moves.filter(func(m: Dictionary) -> bool: return lead + m.gain > 0)
		if winning.is_empty():
			moves.sort_custom(by_worth)
			return moves[0]
		winning.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.cost < b.cost)
		return winning[0]

	var threat := state.players[foe].hand.size() * (3.0 + 0.22 * state.players[foe].spent)
	var last_chance := state.players[foe].wins >= MatchState.WINS_NEEDED - 1
	if lead > threat * style.quit and may_pass:
		return {"pass": true}
	# Il n'abandonne une manche d'entrée que s'il a économisé à l'achat.
	var invested := p.spent > 3 and MatchState.HAND_SIZE - p.hand.size() < 2
	if may_pass and not invested and lead < 0 and lead + potential < threat * 0.45 and not last_chance and rng.randf() < 0.7:
		return {"pass": true}
	# Il garde Jekyll pour la manche suivante, et ses effets tant qu'aucune cible n'en vaut la peine.
	var useful := moves.filter(func(m: Dictionary) -> bool: return m.worth > 0 and not _wants_to_wait(p.hand[m.index]))
	var patient := useful.filter(func(m: Dictionary) -> bool: return m.worth >= _worthwhile(p.hand[m.index]))
	if not patient.is_empty():
		useful = patient
	if useful.is_empty():
		if may_pass:
			return {"pass": true}
		moves.sort_custom(by_worth)
		return moves[0]
	# Il commence par ses petites cartes, sans être totalement prévisible.
	useful.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.worth < b.worth)
	return useful[rng.randi_range(0, mini(2, useful.size() - 1))]


## Un coup de débutant : une cible et une ligne au hasard.
func _careless_move(state: MatchState, index: int) -> Dictionary:
	var row := rng.randi_range(0, 1)
	var choices := state.options(me, index, row)
	var choice: Variant = null if choices.is_empty() else choices[rng.randi_range(0, choices.size() - 1)]
	return {"index": index, "row": row, "choice": choice}


func _wants_to_wait(card: Dictionary) -> bool:
	return card.id == "jekyll" and not card.has("kept")


## Intérêt à partir duquel un effet mérite d'être joué maintenant.
func _worthwhile(card: Dictionary) -> float:
	match card.id:
		"cthulhu", "sorciere", "cyrano", "chat_botte", "robin", "carmilla": return CardDB.force(card) + 2.0
		"dracula", "chapelier", "loki", "reine", "van_helsing", "milady", "morgane": return CardDB.force(card) + 1.0
		"quichotte", "dartagnan": return 6.0
	return 0.5
