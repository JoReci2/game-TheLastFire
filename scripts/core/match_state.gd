class_name MatchState
extends RefCounted
## Règles d'un match, sans aucune dépendance à l'affichage.
## Toute action passe par ban(), buy(), play() et pass_round(), qui refusent les coups
## interdits : le futur mode en ligne pourra réutiliser cette classe telle quelle.

enum Phase { BAN, BUY, COMBAT, RESULT, OVER }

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
const TRADE_REWARD := 2
const THEFT := 2

const BUY_SECONDS := 25.0
const COMBAT_SECONDS := 40.0
const RESULT_SECONDS := 8.0
const BAN_SECONDS := 20.0

var players: Array[PlayerState] = []
## boards[joueur] = liste de {"id": String, "row": int}
var boards: Array = [[], []]
var frost: Array[bool] = [false, false]
var phase := Phase.BAN
var round_number := 1
var turn := 0
var starter := 0
var first_passer := -1
var last_result := {}
var _preview: MatchState
var rng := RandomNumberGenerator.new()


## decks : le deck de chaque joueur (voir CardDB.DECKS).
func _init(seed_value: int = -1, decks: Array = [CardDB.ALLIANCE, CardDB.SHADOW]) -> void:
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	for i in 2:
		var p := PlayerState.new()
		p.embers = START_EMBERS
		p.deck_id = decks[i]
		p.deck = CardDB.deck_cards(decks[i])
		players.append(p)
	starter = rng.randi_range(0, 1)


func can_ban(player: int, ids: Array) -> bool:
	if phase != Phase.BAN or players[player].has_banned or ids.size() > CardDB.MAX_BANS:
		return false
	var seen := {}
	for id: String in ids:
		if id not in CardDB.DECKS[players[1 - player].deck_id].cards or seen.has(id):
			return false
		seen[id] = true
	return true


## Retire jusqu'à 2 cartes du deck adverse pour tout le match. Les deux choix se révèlent ensemble.
func ban(player: int, ids: Array) -> bool:
	if not can_ban(player, ids):
		return false
	players[player].has_banned = true
	players[1 - player].removed.assign(ids)
	if players[0].has_banned and players[1].has_banned:
		for p in players:
			for id in p.removed:
				p.deck.erase(id)
		_start_buy()
	return true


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
		p.trades = 0
		p.thefts = 0
		p.seeds = 0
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
	_apply_card(player, p.hand.pop_at(hand_index), row)
	_advance(player)
	return true


## Pose une carte et applique son effet immédiat. Les effets permanents sont dans unit_power().
func _apply_card(player: int, id: String, row: int) -> void:
	var p := players[player]
	var foe := 1 - player
	var effect := CardDB.effect(id)
	var unit := {"id": id, "row": row}
	for ally: Dictionary in boards[player]:
		if CardDB.effect(ally.id) == "grow":
			_add_bonus(ally, 1)
	match effect:
		"burn":
			_destroy(player, _pick_unit(foe, 1, true))
			return
		"spy":
			boards[foe].append(unit)
			p.spies += 1
			return
		"frost":
			frost[row] = true
		"snipe":
			_destroy(player, _pick_unit(foe, -1, true))
		"trade":
			p.trades += 1
		"steal":
			p.thefts += 1
		"seed":
			p.seeds += 1
		"comeback":
			if score(player) < score(foe):
				_add_bonus(unit, 4)
		"ambush":
			if players[foe].passed:
				_add_bonus(unit, 5)
		"forge":
			var target := _pick_unit(player, 1, false, row)
			if target >= 0:
				_add_bonus(boards[player][target], 3)
		"barrage":
			for enemy: Dictionary in boards[foe]:
				if enemy.row == row and CardDB.effect(enemy.id) != "hero":
					_add_bonus(enemy, -1)
		"poison":
			var target := _pick_unit(foe, 1, false)
			if target >= 0:
				_add_bonus(boards[foe][target], -3)
		"sacrifice":
			var target := _pick_unit(player, -1, false)
			if target >= 0:
				boards[player].remove_at(target)
		"charm":
			var target := _pick_unit(foe, -1, false)
			if target >= 0:
				boards[player].append(boards[foe].pop_at(target))
	boards[player].append(unit)
	if effect == "rally":
		boards[player].append({"id": CardDB.RECRUIT, "row": row})


func _add_bonus(unit: Dictionary, amount: int) -> void:
	unit["bonus"] = unit.get("bonus", 0) + amount


func _destroy(by_player: int, target: int) -> void:
	if target >= 0:
		boards[1 - by_player].remove_at(target)
		players[by_player].kills += 1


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


## Un Gardien protège toute sa ligne du gel et de la destruction.
func is_guarded(player: int, row: int) -> bool:
	for unit: Dictionary in boards[player]:
		if unit.row == row and CardDB.effect(unit.id) == "guard":
			return true
	return false


## Position de l'unité la plus forte (direction 1) ou la plus faible (-1) d'un camp, ou -1.
## Les Champions ne sont jamais choisis ; destroying écarte aussi les lignes gardées.
func _pick_unit(player: int, direction: int, destroying: bool, only_row := -1) -> int:
	var best := -1
	var best_power := 0
	for i in boards[player].size():
		var unit: Dictionary = boards[player][i]
		if CardDB.effect(unit.id) == "hero" or (only_row >= 0 and unit.row != only_row):
			continue
		if destroying and is_guarded(player, unit.row):
			continue
		var power := unit_power(player, i)
		if best < 0 or power * direction > best_power * direction:
			best_power = power
			best = i
	return best


## Ordre : bonus propres à la carte, puis doublement, puis gel (arrondi au-dessus), puis bonus des alliés.
func unit_power(player: int, index: int) -> int:
	var unit: Dictionary = boards[player][index]
	var card := CardDB.get_card(unit.id)
	var power: int = card.power + unit.get("bonus", 0)
	if card.effect == "hero":
		return power
	var kin := 0
	var others := 0
	var support := 0
	for i in boards[player].size():
		if i == index:
			continue
		var ally: Dictionary = boards[player][i]
		var ally_card := CardDB.get_card(ally.id)
		if ally_card.effect == "choir" and card.race == ally_card.race:
			support += 1
		if ally.row != unit.row:
			continue
		others += 1
		if ally_card.race == card.race:
			kin += 1
		if ally_card.effect == "banner":
			support += 1
	match card.effect:
		"kinship": power += 2 * kin
		"solo": power += 5 if others == 0 else 0
		"bond": power *= 2 if kin > 0 else 1
	power = maxi(0, power)
	if frost[unit.row] and not is_guarded(player, unit.row):
		power = ceili(power / 2.0)
	return power + support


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
		var trade_income := p.trades * TRADE_REWARD
		p.embers = mini(MAX_EMBERS, p.embers + base + kill_income + spy_income + trade_income)
		p.kept = _cards_to_keep(i, i == winner)
		last_result.income[i] = {"base": base, "kills": kill_income, "spies": spy_income, "trades": trade_income, "theft": 0}
	# Les vols ont lieu en même temps, une fois les gains versés.
	var stolen: Array[int] = []
	for i in 2:
		stolen.append(mini(players[i].thefts * THEFT, players[1 - i].embers))
	for i in 2:
		var balance := stolen[i] - stolen[1 - i]
		players[i].embers = mini(MAX_EMBERS, players[i].embers + balance)
		last_result.income[i].theft = balance
	starter = winner
	phase = Phase.OVER if players[winner].wins >= WINS_NEEDED else Phase.RESULT


## Garde les cartes achetées non jouées, les plus chères d'abord, puis les Guerriers victorieux
## et enfin les Elfes des bois des Semeuses.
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
	for i in players[player].seeds:
		kept.append("elfe_bois")
	return kept.slice(0, MAX_KEPT)


func next_round() -> bool:
	if phase != Phase.RESULT:
		return false
	round_number += 1
	_start_buy()
	return true


## Écart de puissance que rapporterait une carte, sans la jouer.
func gain_of(player: int, id: String, row: int) -> int:
	if _preview == null:
		_preview = MatchState.new(0)
	_preview.boards = boards.duplicate(true)
	_preview.frost = frost.duplicate()
	for i in 2:
		_preview.players[i].passed = players[i].passed
	_preview._apply_card(player, id, row)
	return _preview.score(player) - _preview.score(1 - player) - score(player) + score(1 - player)


## Durée maximale garantie par les chronos.
static func max_match_seconds() -> float:
	var rounds := WINS_NEEDED * 2 - 1
	return BAN_SECONDS + rounds * (BUY_SECONDS + 2.0 * COMBAT_SECONDS + RESULT_SECONDS)
