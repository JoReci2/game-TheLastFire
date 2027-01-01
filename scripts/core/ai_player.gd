class_name AiPlayer
extends RefCounted
## Adversaire automatique. Il ne consulte jamais la main ni les achats de l'humain :
## seulement le plateau, le nombre de cartes et les braises dépensées, qui sont publics.

enum Level { EASY, NORMAL, HARD, LEGEND }

## budget : part des braises qu'il ose dépenser. noise : imprécision de ses achats.
## mistakes : fréquence des coups joués sans réfléchir. thought : fins de manche imaginées pour chaque coup possible. Il ne triche à aucun niveau.
const LEVELS := {
	Level.EASY: {"name": "Facile", "budget": 0.8, "noise": 16.0, "mistakes": 0.55, "thought": 2},
	Level.NORMAL: {"name": "Normal", "budget": 0.9, "noise": 9.0, "mistakes": 0.22, "thought": 3},
	Level.HARD: {"name": "Difficile", "budget": 1.0, "noise": 4.0, "mistakes": 0.05, "thought": 6},
	Level.LEGEND: {"name": "Légende", "budget": 1.0, "noise": 3.0, "mistakes": 0.0, "thought": 40},
}

## Les styles changent ses goûts, pas son habileté. budget : part de ses braises hors manche décisive. front, back : attrait
## de chaque ligne. strong, light : attrait à l'achat de la Force et des petites pièces (Fous et Cavaliers).
enum Manner { BALANCED, BOLD, THRIFTY, TRICKSTER }
const STYLES := {
	Manner.BALANCED: {"name": "Équilibré", "hint": "s'adapte à la situation.", "budget": 1.0, "front": 0.0, "back": 0.0, "strong": 0.0, "light": 0.0},
	Manner.BOLD: {"name": "Agressif", "hint": "joue à l'avant et attaque dès qu'il peut.", "budget": 1.0, "front": 1.5, "back": 0.0, "strong": 0.4, "light": 0.0},
	Manner.THRIFTY: {"name": "Économe", "hint": "dépense peu, puis achète une grosse main.", "budget": 0.85, "front": 0.0, "back": 0.0, "strong": 0.0, "light": 0.0},
	Manner.TRICKSTER: {"name": "Piégeur", "hint": "joue ses Fous et ses Cavaliers, et s'abrite à l'arrière.", "budget": 1.0, "front": 0.0, "back": 0.6, "strong": 0.0, "light": 3.0},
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


## Type de pièce à retirer à l'adversaire. Tous se valent à peu près en simulation : il en change d'un match à l'autre.
func choose_ban(_state: MatchState) -> String:
	var types := CardDB.nobles()
	return types[rng.randi_range(0, types.size() - 1)]


## Ce qu'une pièce apporte en moyenne, par rapport au Pion gratuit qu'elle remplace.
const VALUES := {"roi": 9.0, "dame": 12.0, "tour": 7.5, "fou": 6.0, "cavalier": 6.0}


## Renvoie les positions des pièces à acheter.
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
		values.append(VALUES[id] + rng.randf() * level.noise + CardDB.force(id) * style.strong + (style.light if id in [CardDB.BISHOP, CardDB.KNIGHT] else 0.0))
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


## Ce que vaut une braise économisée, en part de manche.
const EMBER := 0.03
## Une partie imaginée s'arrête là, au cas où.
const LONGEST := 60


## Une main possible pour l'adversaire, d'après ce qui est public : le type retiré, ses pièces déjà jouées ou capturées,
## le nombre de cartes qu'il a gardées et les braises qu'il a dépensées.
func _guess(state: MatchState) -> Array[Dictionary]:
	var foe := state.players[1 - me]
	var out := foe.captured + foe.fallen
	for unit: Dictionary in state.boards[1 - me]:
		out.append(unit.id)
	var budget := foe.spent + foe.carried * 3
	for id: String in foe.fallen:
		budget -= CardDB.cost(id)
	for unit: Dictionary in state.boards[1 - me]:
		budget -= CardDB.cost(unit.id)
	var pool := CardDB.army()
	for id: String in out:
		pool.erase(id)
	var hand: Array[Dictionary] = []
	while not pool.is_empty() and hand.size() < foe.hand.size():
		var at := rng.randi_range(0, pool.size() - 1)
		var id := pool[at]
		pool.remove_at(at)
		if id != foe.removed and CardDB.cost(id) <= budget:
			hand.append({"id": id})
			budget -= CardDB.cost(id)
	while hand.size() < foe.hand.size():
		hand.append({"id": CardDB.PAWN})
	return hand


## Tous les coups de la position : {"pass": true}, {"index", "row", "prey" (première cible, ou 0)}, ou {"prey"} seul quand
## une pièce vient d'arriver.
func _moves(state: MatchState) -> Array[Dictionary]:
	var moves: Array[Dictionary] = []
	if state.attacker != 0:
		for uid in state.preys(me):
			moves.append({"prey": uid})
		moves.append({"prey": 0})
		return moves
	moves.append({"pass": true})
	var known := {}
	var hand := state.players[me].hand
	for i in hand.size():
		var id: String = hand[i].id
		if known.has(id):  # deux pièces identiques se valent
			continue
		known[id] = true
		for row: int in [MatchState.FRONT, MatchState.BACK]:
			if MatchState.charges(id, row):
				for uid in state.reach(me, id):
					moves.append({"index": i, "row": row, "prey": uid})
			if row == MatchState.BACK or state.boards[1 - me].is_empty() or id == CardDB.KING:
				moves.append({"index": i, "row": row, "prey": 0})
	return moves


func _apply(state: MatchState, move: Dictionary) -> void:
	var side := state.turn
	if move.has("pass"):
		state.pass_round(side)
		return
	if move.has("index"):
		state.play(side, move.index, move.row)
	if state.attacker != 0:
		state.attack(side, move.prey)
	while state.attacker != 0 and state.turn == side and state.phase == MatchState.Phase.COMBAT:  # deuxième attaque de la Dame
		state.attack(side, _quick_prey(state, side))


## La cible qui rapporte le plus tout de suite, ou 0.
func _quick_prey(state: MatchState, side: int) -> int:
	var unit: Dictionary = state._find(state.attacker).unit
	var best := 0
	var best_gain := 0
	for uid in state.preys(side):
		var target: Dictionary = state._find(uid).unit
		var gain := _trade(state.power_of(side, unit), state.power_of(1 - side, target), target.id)
		if gain > best_gain:
			best_gain = gain
			best = uid
	return best


## Ce qu'un coup fait gagner. Un Roi éliminé emporte aussi la Force qu'il donnait.
static func _trade(mine: int, theirs: int, target: String) -> int:
	return mini(mine, theirs) - mini(mine, theirs / 2) + (4 if target == CardDB.KING and mine >= theirs else 0)


## Un coup plausible et vite trouvé, pour les deux camps d'une partie imaginée : le meilleur de trois tirés au hasard.
func _quick_move(state: MatchState) -> Dictionary:
	var side := state.turn
	var gap := state.score(side) - state.score(1 - side)
	if state.players[1 - side].passed and gap > 0:
		return {"pass": true}
	if rng.randf() < (0.3 if gap > 6 or gap < -14 else 0.04):
		return {"pass": true}
	var hand := state.players[side].hand
	var command := CardDB.COMMAND if state.has_king(side) else 0
	var best := {}
	var best_gain := -INF
	for n in 3:
		var index := rng.randi_range(0, hand.size() - 1)
		var id: String = hand[index].id
		var back := 0.85 if id in [CardDB.KING, CardDB.BISHOP] else (0.1 if id == CardDB.ROOK else 0.25)
		var row := MatchState.BACK if rng.randf() < back else MatchState.FRONT
		var force := CardDB.force(id)
		var gain := force - CardDB.cost(id) * 0.6
		var prey := 0
		if MatchState.charges(id, row):
			var preys := state.reach(side, id)
			if not preys.is_empty():
				prey = preys[rng.randi_range(0, preys.size() - 1)]
				var target: Dictionary = state._find(prey).unit
				gain += _trade(force + command, state.power_of(1 - side, target), target.id)
		if id == CardDB.KING:
			gain += state.boards[side].size() * CardDB.COMMAND
		if gain > best_gain:
			best_gain = gain
			best = {"index": index, "row": row, "prey": prey}
	return best


## Joue la manche jusqu'au bout et renvoie ce qu'elle vaut pour lui : 1 si elle est gagnée, plus ce qui reste pour la suite.
func _play_out(state: MatchState) -> float:
	for step in LONGEST:
		if state.phase != MatchState.Phase.COMBAT:
			break
		_apply(state, _quick_move(state))
	if state.phase == MatchState.Phase.COMBAT:
		return 0.5
	var value := 1.0 if state.last_result.winner == me else 0.0
	for side in 2:
		var p := state.players[side]
		var wealth := float(mini(MatchState.MAX_KILL_REWARD, p.kills))
		for card in p.hand:
			wealth += CardDB.cost(card.id)
		for id in p.fallen:
			wealth -= CardDB.cost(id) * 0.35
		value += wealth * EMBER * (1 if side == me else -1)
	return value


## Renvoie {"pass": true}, {"index": int, "row": int}, ou {"prey": int} quand sa pièce peut attaquer.
## Il imagine des fins de manche pour chacun de ses coups, et joue celui qui réussit le mieux.
func choose_action(state: MatchState) -> Dictionary:
	var foe := state.players[1 - me]
	if state.attacker == 0 and foe.passed and state.score(me) > state.score(1 - me):
		return {"pass": true}
	var moves := _moves(state)
	if rng.randf() < level.mistakes:
		if state.attacker == 0 and state.score(me) <= state.score(1 - me):
			moves.pop_front()  # même distrait, il ne passe pas quand il est mené
		return _first_step(moves[rng.randi_range(0, moves.size() - 1)])
	var totals: Array[float] = []
	for move in moves:
		var taste := 0.0
		if move.has("row"):
			taste = style.front if move.row == MatchState.FRONT else style.back
		totals.append((taste * 0.03 + rng.randf() * 0.001) * level.thought)
	for n: int in level.thought:
		var guess := _guess(state)
		for i in moves.size():
			var trial := state.copy_for(me, guess)
			_apply(trial, moves[i])
			totals[i] += _play_out(trial)
	return _first_step(moves[totals.find(totals.max())])


## Poser une pièce, puis choisir sa cible, sont deux actions : la cible se redécide une fois la pièce posée.
static func _first_step(move: Dictionary) -> Dictionary:
	return {"index": move.index, "row": move.row} if move.has("index") else move
