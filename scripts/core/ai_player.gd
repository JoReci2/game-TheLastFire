class_name AiPlayer
extends RefCounted
## Adversaire automatique. Il ne consulte jamais la main ni les achats de l'humain :
## seulement le plateau, le nombre de cartes et les braises dépensées, qui sont publics.

enum Level { EASY, NORMAL, HARD }

## budget : part des braises qu'il ose dépenser. noise : imprécision de ses achats.
## mistakes : fréquence des coups joués sans réfléchir. Il ne triche à aucun niveau.
const LEVELS := {
	Level.EASY: {"name": "Facile", "budget": 0.45, "noise": 8.0, "mistakes": 0.65},
	Level.NORMAL: {"name": "Normal", "budget": 0.65, "noise": 6.0, "mistakes": 0.4},
	Level.HARD: {"name": "Difficile", "budget": 1.0, "noise": 1.0, "mistakes": 0.0},
}

var me: int
var level: Dictionary
var rng := RandomNumberGenerator.new()


func _init(player: int, seed_value: int = -1, difficulty: Level = Level.HARD) -> void:
	me = player
	level = LEVELS[difficulty]
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()


## Cartes à retirer du deck adverse : les plus utiles, avec plus ou moins de discernement.
func choose_bans(state: MatchState) -> Array[String]:
	var scored: Array = []
	for id in CardDB.deck_cards(state.players[1 - me].deck_id):
		scored.append([_buy_value(id) + rng.randf() * (level.noise + 2.0), id])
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
	# Avec peu de braises, il économise parfois pour la manche suivante.
	if not decisive and state.round_number > 1 and p.embers < 12 and rng.randf() < 0.4:
		budget = 3
	var slots := MatchState.HAND_SIZE - p.kept.size()
	var values: Array[float] = []
	for id in p.offer:
		values.append(_buy_value(id) + rng.randf() * level.noise)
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
	"dracula": 6, "van_helsing": 5, "creature": 4, "jekyll": 4, "carmilla": 4, "fantome": 4, "cthulhu": 7, "dorian": 3,
	"invisible": 2, "cavalier": 7, "quasimodo": 3, "nemo": 3, "dartagnan": 4, "milady": 2, "monte_cristo": 3, "lupin": 4,
	"holmes": 2, "moriarty": 5, "silver": 9, "cyrano": 3, "quichotte": 4, "alice": 6, "reine": 7, "chapelier": 5,
	"sorciere": 6, "pinocchio": 3, "chat_botte": 2, "chaperon": 1, "arthur": 6, "merlin": 5, "morgane": 3, "robin": 8,
	"baba_yaga": 4, "golem": 6, "wukong": 5, "mulan": 5, "meduse": 3, "hercule": 10, "loki": 8, "anubis": 6}


func _buy_value(id: String) -> float:
	return VALUES[id]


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
			if side != me and (unit.has("hidden") or unit.has("secret")):
				sum += HIDDEN_GUESS
			elif side == me and unit.has("secret"):
				sum += HIDDEN_GUESS - state.power_of(side, unit)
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
		total += (2.0 if foe.silenced else 0.0) + (3.0 if foe.cursed else 0.0)
	return total


## Essaie une carte de toutes les façons utiles et garde la meilleure : {"index", "row", "choice", "gain", "worth", "cost"}.
func _best_move(state: MatchState, index: int) -> Dictionary:
	var card := state.players[me].hand[index]
	var id: String = card.id
	var choices := state.options(me, index)
	if choices.is_empty():
		choices = [null]
	elif id == "pinocchio":  # le secret se tire au sort : autant ne pas être prévisible
		choices = [_secret_number()]
	var before := _lead(state)
	var base := _prospects(state) - CardDB.force(card) * 0.7
	var best := {}
	for row in _rows(state, card):
		for choice: Variant in choices:
			var trial := state.copy_for(me, rng.randi())
			trial.play(me, index, row, choice)
			if trial.phase != MatchState.Phase.COMBAT:  # la manche est finie : le résultat est connu
				trial.phase = MatchState.Phase.COMBAT
			var gain := _lead(trial) - before
			var worth := gain + _prospects(trial) - base + rng.randf() * 0.4
			if best.is_empty() or worth > best.worth:
				best = {"index": index, "row": row, "choice": choice, "gain": gain, "worth": worth, "cost": CardDB.cost(id)}
	return best


## Les lignes à essayer : la moins remplie, ou les deux quand l'effet de la carte en dépend.
func _rows(state: MatchState, card: Dictionary) -> Array[int]:
	if card.id == "sorciere" or card.id == "fantome" or (card.id == "jekyll" and card.has("kept")):
		return [MatchState.FRONT, MatchState.BACK]
	var count := [0, 0]
	for unit: Dictionary in state.boards[me]:
		count[unit.row] += 2 if unit.id == "fantome" else 1
	if count[0] == count[1]:
		return [rng.randi_range(0, 1)]
	return [MatchState.FRONT if count[0] < count[1] else MatchState.BACK]


## Les grands nombres rapportent plus mais se devinent mieux : 5 à 8, avec un peu plus de petits.
func _secret_number() -> int:
	return [5, 5, 6, 6, 6, 7, 7, 8, 8][rng.randi_range(0, 8)]


## La Force que l'ordinateur accuse Pinocchio d'avoir choisie.
func choose_guess(_state: MatchState) -> int:
	return [5, 6, 6, 7, 7, 7, 8, 8, 8, 8][rng.randi_range(0, 9)]


## Renvoie {"pass": true} ou {"index": int, "row": int, "choice": Variant}.
func choose_action(state: MatchState) -> Dictionary:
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
	if lead > threat * 1.1 and may_pass:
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
	var choices := state.options(me, index)
	var choice: Variant = null if choices.is_empty() else choices[rng.randi_range(0, choices.size() - 1)]
	return {"index": index, "row": rng.randi_range(0, 1), "choice": choice}


func _wants_to_wait(card: Dictionary) -> bool:
	return card.id == "jekyll" and not card.has("kept")


## Intérêt à partir duquel un effet mérite d'être joué maintenant.
func _worthwhile(card: Dictionary) -> float:
	match card.id:
		"dracula", "cthulhu", "sorciere": return CardDB.force(card) + 2.0
		"cavalier", "chapelier", "loki": return CardDB.force(card) + 3.0
		"reine", "carmilla", "milady", "cyrano", "chat_botte", "meduse", "monte_cristo", "van_helsing": return CardDB.force(card) + 1.0
		"robin": return CardDB.force(card) + 5.0
		"quichotte": return 6.0
		"dartagnan": return 6.0
	return 0.5
