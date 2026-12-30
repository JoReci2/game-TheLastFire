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


## Valeur d'une carte par rapport à la Recrue gratuite qu'elle remplace.
func _buy_value(id: String) -> float:
	var gain: float = CardDB.get_card(id).power - CardDB.get_card(CardDB.RECRUIT).power
	match CardDB.effect(id):
		"spy": return 2.0
		"burn": return 8.0
		"snipe", "charm": return gain + 4.0
		"bond", "frost", "banner", "forge", "kinship", "barrage", "poison": return gain + 3.0
		"trade", "steal", "solo", "comeback", "grow", "ambush", "choir", "rally": return gain + 2.0
		"veteran", "seed": return gain + 1.0
		"sacrifice": return gain - 2.0
	return gain


## Renvoie {"pass": true} ou {"index": int, "row": int}.
func choose_action(state: MatchState) -> Dictionary:
	var foe := 1 - me
	var p := state.players[me]
	var lead := state.score(me) - state.score(foe)
	if state.players[foe].passed and lead > 0:
		return {"pass": true}
	if rng.randf() < level.mistakes:
		return _careless_action(state, lead)
	var moves: Array[Dictionary] = []
	var potential := 0
	for i in p.hand.size():
		var move := _best_row(state, i)
		moves.append(move)
		potential += maxi(0, move.gain)

	if state.players[foe].passed:
		if lead + potential <= 0:
			return {"pass": true}
		var winning := moves.filter(func(m: Dictionary) -> bool: return lead + m.gain > 0)
		if winning.is_empty():
			moves.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.gain > b.gain)
			return moves[0] if moves[0].gain > 0 else {"pass": true}
		winning.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.cost < b.cost)
		return winning[0]

	var threat := state.players[foe].hand.size() * (3.0 + 0.22 * state.players[foe].spent)
	var last_chance := state.players[foe].wins >= MatchState.WINS_NEEDED - 1
	if lead > threat * 1.1:
		return {"pass": true}
	# Il n'abandonne une manche d'entrée que s'il a économisé à l'achat.
	var invested := p.spent > 3 and MatchState.HAND_SIZE - p.hand.size() < 2
	if not invested and lead < 0 and lead + potential < threat * 0.45 and not last_chance and rng.randf() < 0.7:
		return {"pass": true}
	for m in moves:
		if CardDB.effect(p.hand[m.index]) == "spy":
			return m
	var useful := moves.filter(func(m: Dictionary) -> bool: return m.gain > 0)
	# Il garde ses cartes à cible tant qu'aucune cible n'en vaut la peine.
	var patient := useful.filter(func(m: Dictionary) -> bool: return m.gain >= _worthwhile_gain(p.hand[m.index]))
	if not patient.is_empty():
		useful = patient
	if useful.is_empty():
		return {"pass": true}
	# Il commence par ses petites cartes, sans être totalement prévisible.
	useful.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.gain < b.gain)
	return useful[rng.randi_range(0, mini(2, useful.size() - 1))]


## Un coup de débutant : une carte au hasard, ou un passe trop tôt dès qu'il mène.
func _careless_action(state: MatchState, lead: int) -> Dictionary:
	if lead > 0 and rng.randf() < 0.35:
		return {"pass": true}
	return _best_row(state, rng.randi_range(0, state.players[me].hand.size() - 1))


func _worthwhile_gain(id: String) -> int:
	var power: int = CardDB.get_card(id).power
	match CardDB.effect(id):
		"frost", "burn": return 8
		"snipe", "barrage": return power + 2
		"forge", "poison", "charm": return power + 3
		"comeback": return power + 4
		"ambush": return power + 5
	return 1


func _best_row(state: MatchState, index: int) -> Dictionary:
	var id := state.players[me].hand[index]
	var best := {}
	for row in [MatchState.FRONT, MatchState.BACK]:
		var gain := state.gain_of(me, id, row)
		if best.is_empty() or gain > best.gain or (gain == best.gain and rng.randf() < 0.5):
			best = {"index": index, "row": row, "gain": gain, "cost": CardDB.cost(id)}
	return best
