class_name MatchState
extends RefCounted
## Règles d'un match, sans aucune dépendance à l'affichage.
## Toute action passe par buy(), play() et pass_round(), qui refusent les coups
## interdits : le futur mode en ligne pourra réutiliser cette classe telle quelle.

enum Phase { BUY, COMBAT, RESULT, OVER }

const FRONT := 0
const BACK := 1

const WINS_NEEDED := 3
const HAND_SIZE := 6
const OFFER_SIZE := 8
const MAX_KEPT := 3
const START_EMBERS := 5
const MAX_EMBERS := 30
const WIN_INCOME := 12
const LOSS_INCOME: Array[int] = [8, 10]
const KILL_REWARD := 1
const MAX_KILL_REWARD := 3
const SPY_REWARD := 4

const BUY_SECONDS := 25.0
const COMBAT_SECONDS := 40.0
const RESULT_SECONDS := 8.0
const INTRO_SECONDS := 20.0

var players: Array[PlayerState] = []
## boards[joueur] = liste de {"id": String, "row": int}
var boards: Array = [[], []]
var frost: Array[bool] = [false, false]
var phase := Phase.BUY
var round_number := 1
var turn := 0
var starter := 0
var first_passer := -1
var last_result := {}
var _preview: MatchState
var rng := RandomNumberGenerator.new()


## unlocks : spécialités débloquées de chaque joueur.
func _init(seed_value: int = -1, unlocks: Array = [[], []]) -> void:
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	for i in 2:
		var p := PlayerState.new()
		p.embers = START_EMBERS
		p.deck = CardDB.build_deck(unlocks[i])
		players.append(p)
	starter = rng.randi_range(0, 1)
	_start_buy()


func _start_buy() -> void:
	phase = Phase.BUY
	boards = [[], []]
	frost = [false, false]
	first_passer = -1
	for p in players:
		p.hand = []
		p.has_bought = false
		p.passed = false
		p.spent = 0
		p.bought = 0
		p.kills = 0
		p.spies = 0
		p.offer = _draw_offer(p)


## Tirage dans le paquet, sans les exemplaires déjà gardés en main.
func _draw_offer(p: PlayerState) -> Array[String]:
	var pool: Array[String] = p.deck.duplicate()
	for id in p.kept:
		pool.erase(id)
	var offer: Array[String] = []
	for i in mini(OFFER_SIZE, pool.size()):
		offer.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
	offer.sort_custom(func(a: String, b: String) -> bool:
		return CardDB.cost(a) < CardDB.cost(b) if CardDB.cost(a) != CardDB.cost(b) else a < b)
	return offer


func offer_cost(player: int, indices: Array) -> int:
	var total := 0
	for i: int in indices:
		total += CardDB.cost(players[player].offer[i])
	return total


func can_buy(player: int, indices: Array) -> bool:
	var p := players[player]
	if phase != Phase.BUY or p.has_bought:
		return false
	var seen := {}
	for i: int in indices:
		if i < 0 or i >= p.offer.size() or seen.has(i):
			return false
		seen[i] = true
	return p.kept.size() + indices.size() <= HAND_SIZE and offer_cost(player, indices) <= p.embers


## Achète les cartes choisies et complète la main avec des Recrues.
func buy(player: int, indices: Array) -> bool:
	if not can_buy(player, indices):
		return false
	var p := players[player]
	p.spent = offer_cost(player, indices)
	p.embers -= p.spent
	p.bought = indices.size()
	p.hand = p.kept.duplicate()
	p.kept = []
	for i: int in indices:
		p.hand.append(p.offer[i])
	while p.hand.size() < HAND_SIZE:
		p.hand.append(CardDB.RECRUIT)
	p.has_bought = true
	if players[0].has_bought and players[1].has_bought:
		phase = Phase.COMBAT
		turn = starter
	return true


func play(player: int, hand_index: int, row: int) -> bool:
	var p := players[player]
	if phase != Phase.COMBAT or turn != player or p.passed:
		return false
	if hand_index < 0 or hand_index >= p.hand.size() or row not in [FRONT, BACK]:
		return false
	var id: String = p.hand.pop_at(hand_index)
	var foe := 1 - player
	match CardDB.effect(id):
		"frost":
			frost[row] = true
			boards[player].append({"id": id, "row": row})
		"burn":
			var target := strongest_unit(foe)
			if target >= 0:
				boards[foe].remove_at(target)
				p.kills += 1
		"snipe":
			var target := weakest_unit(foe)
			if target >= 0:
				boards[foe].remove_at(target)
				p.kills += 1
			boards[player].append({"id": id, "row": row})
		"spy":
			boards[foe].append({"id": id, "row": row})
			p.spies += 1
		_:
			boards[player].append({"id": id, "row": row})
	_advance(player)
	return true


func pass_round(player: int) -> bool:
	if phase != Phase.COMBAT or turn != player or players[player].passed:
		return false
	_mark_passed(player)
	_advance(player)
	return true


func _mark_passed(player: int) -> void:
	players[player].passed = true
	if first_passer < 0:
		first_passer = player


func _advance(player: int) -> void:
	if players[player].hand.is_empty() and not players[player].passed:
		_mark_passed(player)
	if players[0].passed and players[1].passed:
		_finish_round()
	elif not players[1 - player].passed:
		turn = 1 - player


## Position de l'unité la plus forte d'un camp, ou -1. Les Champions sont protégés.
func strongest_unit(player: int) -> int:
	return _pick_unit(player, 1)


func weakest_unit(player: int) -> int:
	return _pick_unit(player, -1)


func _pick_unit(player: int, direction: int) -> int:
	var best := -1
	var best_power := 0
	for i in boards[player].size():
		if CardDB.effect(boards[player][i].id) == "hero":
			continue
		var power := unit_power(player, i)
		if best < 0 or power * direction > best_power * direction:
			best_power = power
			best = i
	return best


## Ordre des effets : Sentinelles, puis gel (arrondi au-dessus), puis Étendards.
func unit_power(player: int, index: int) -> int:
	var unit: Dictionary = boards[player][index]
	var power: int = CardDB.get_card(unit.id).power
	var effect := CardDB.effect(unit.id)
	if effect == "hero":
		return power
	var kin := 0
	var banners := 0
	for i in boards[player].size():
		if boards[player][i].row != unit.row:
			continue
		if CardDB.get_card(boards[player][i].id).race == CardDB.get_card(unit.id).race:
			kin += 1
		if i != index and CardDB.effect(boards[player][i].id) == "banner":
			banners += 1
	if effect == "bond" and kin >= 2:
		power *= 2
	if frost[unit.row]:
		power = ceili(power / 2.0)
	return power + banners


func row_score(player: int, row: int) -> int:
	var total := 0
	for i in boards[player].size():
		if boards[player][i].row == row:
			total += unit_power(player, i)
	return total


func score(player: int) -> int:
	return row_score(player, FRONT) + row_score(player, BACK)


func _round_winner() -> int:
	if score(0) != score(1):
		return 0 if score(0) > score(1) else 1
	if players[0].spent != players[1].spent:
		return 0 if players[0].spent < players[1].spent else 1
	return first_passer


func _finish_round() -> void:
	var winner := _round_winner()
	last_result = {
		"winner": winner,
		"scores": [score(0), score(1)],
		"tie": score(0) == score(1),
		"income": [{}, {}],
	}
	for i in 2:
		var p := players[i]
		var base := WIN_INCOME
		if i == winner:
			p.wins += 1
			p.loss_streak = 0
		else:
			base = LOSS_INCOME[mini(p.loss_streak, LOSS_INCOME.size() - 1)]
			p.loss_streak += 1
		var kill_income := mini(p.kills * KILL_REWARD, MAX_KILL_REWARD)
		var spy_income := p.spies * SPY_REWARD
		p.embers = mini(MAX_EMBERS, p.embers + base + kill_income + spy_income)
		p.kept = _cards_to_keep(i, i == winner)
		last_result.income[i] = {"base": base, "kills": kill_income, "spies": spy_income}
	starter = winner
	phase = Phase.OVER if players[winner].wins >= WINS_NEEDED else Phase.RESULT


## Garde les cartes achetées non jouées, les plus chères d'abord, puis les Guerriers victorieux.
func _cards_to_keep(player: int, won: bool) -> Array[String]:
	var kept: Array[String] = []
	for id in players[player].hand:
		if id != CardDB.RECRUIT:
			kept.append(id)
	kept.sort_custom(func(a: String, b: String) -> bool: return CardDB.cost(a) > CardDB.cost(b))
	if won:
		for unit: Dictionary in boards[player]:
			if CardDB.effect(unit.id) == "veteran":
				kept.append(unit.id)
	return kept.slice(0, MAX_KEPT)


func next_round() -> bool:
	if phase != Phase.RESULT:
		return false
	round_number += 1
	_start_buy()
	return true


## Copie du plateau seul, pour évaluer un coup sans le jouer.
func preview() -> MatchState:
	var copy: MatchState = MatchState.new(0, [[], []]) if _preview == null else _preview
	_preview = copy
	copy.phase = Phase.COMBAT
	copy.first_passer = -1
	for p in copy.players:
		p.passed = false
	copy.boards = boards.duplicate(true)
	copy.frost = frost.duplicate()
	return copy


## Durée maximale garantie par les chronos.
static func max_match_seconds() -> float:
	var rounds := WINS_NEEDED * 2 - 1
	return INTRO_SECONDS + rounds * (BUY_SECONDS + 2.0 * COMBAT_SECONDS + RESULT_SECONDS)
