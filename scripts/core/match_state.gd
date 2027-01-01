class_name MatchState
extends RefCounted
## Règles d'un match, sans aucune dépendance à l'affichage.
## Toute action passe par ban(), buy(), play(), attack() et pass_round(), qui refusent les coups
## interdits : le futur mode en ligne pourra réutiliser cette classe telle quelle.

enum Phase { BAN, BUY, COMBAT, RESULT, OVER }

const FRONT := 0
const BACK := 1

const WINS_NEEDED := 3
const HAND_SIZE := 6
const MAX_KEPT := 3
const START_EMBERS := 8
const START_BONUS := 4          ## braises de plus pour celui qui commence la manche 1, car l'autre répond à chacun de ses coups
const MAX_EMBERS := 30
const WIN_INCOME := 12
const LOSS_INCOME: Array[int] = [8, 10]
const KILL_REWARD := 1
const RIPOSTE := 0.5           ## part de la Force de la cible que perd l'attaquant
const MAX_KILL_REWARD := 3

const BUY_SECONDS := 25.0
const COMBAT_SECONDS := 40.0
const RESULT_SECONDS := 8.0
const BAN_SECONDS := 30.0

var players: Array[PlayerState] = []
## boards[joueur] = pièces en jeu : {"uid": int, "id": String, "row": int} et, selon les cas : bonus (Force perdue au
## combat, négatif) et promoted (Pion promu).
var boards: Array = [[], []]
var phase := Phase.BAN
var round_number := 1
var turn := 0
var starter := 0
var first_passer := -1
var attacker := 0              ## uid de la pièce qui vient d'arriver et peut attaquer, sinon 0
var strikes := 0               ## attaques qu'il lui reste
var mated := -1                ## joueur dont le Roi est tombé dans la manche, ou -1
var last_result := {}
var swings: Array[Dictionary] = []  ## coups de la manche : {"side", "id", "uid", "gap" (écart de Force gagné, attaque comprise)}
var _move := {}                ## coup en cours, avec l'écart d'avant dans "gap"
var _tracking := true          ## faux pour les copies de l'ordinateur, qui n'ont pas besoin de ce suivi
var _next_uid := 1
var rng := RandomNumberGenerator.new()


## decks : le camp de chaque joueur (voir CardDB.DECKS).
func _init(seed_value: int = -1, decks: Array = [CardDB.ALLIANCE, CardDB.SHADOW]) -> void:
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	for deck: String in decks:
		var p := PlayerState.new()
		p.embers = START_EMBERS
		p.deck_id = deck
		players.append(p)
	starter = rng.randi_range(0, 1)


## Copie jetable pour imaginer la suite. « foe_hand » remplace la main adverse, que « viewer » ignore.
func copy_for(viewer: int, foe_hand: Array[Dictionary]) -> MatchState:
	var m := MatchState.new(0, [])
	for i in 2:
		m.players.append(players[i].copy())
	m.players[1 - viewer].hand = foe_hand.duplicate()
	m.boards = boards.duplicate(true)
	m.phase = phase
	m.turn = turn
	m.starter = starter
	m.first_passer = first_passer
	m.attacker = attacker
	m.strikes = strikes
	m.mated = mated
	m._next_uid = _next_uid
	m._tracking = false
	return m


# --- Retrait et achat ------------------------------------------------------------

func can_ban(player: int, id: String) -> bool:
	return phase == Phase.BAN and not players[player].has_banned and (id == "" or id in CardDB.nobles())


## Retire un type de pièce à l'adversaire pour tout le match, ou rien avec "". Les deux choix se révèlent ensemble.
func ban(player: int, id: String) -> bool:
	if not can_ban(player, id):
		return false
	players[player].has_banned = true
	players[1 - player].removed = id
	if players[0].has_banned and players[1].has_banned:
		_start_buy()
	return true


func _start_buy() -> void:
	phase = Phase.BUY
	boards = [[], []]
	first_passer = -1
	attacker = 0
	strikes = 0
	mated = -1
	swings = []
	if round_number == 1:
		players[starter].embers += START_BONUS
	for p in players:
		p.hand = []
		p.fallen = []
		p.has_bought = false
		p.passed = false
		p.spent = 0
		p.kills = 0
		p.carried = p.kept.size()
		p.offer = available(p)


## Toute l'armée, sans le type retiré, les pièces déjà gardées en main et celles capturées à la manche d'avant.
static func available(p: PlayerState) -> Array[String]:
	var army := CardDB.army()
	for card in p.kept:
		army.erase(card.id)
	for id in p.captured:
		army.erase(id)
	return army.filter(func(id: String) -> bool: return id != p.removed)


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


## Achète les pièces choisies et complète la main avec des Pions.
func buy(player: int, indices: Array) -> bool:
	if not can_buy(player, indices):
		return false
	var p := players[player]
	p.spent = offer_cost(player, indices)
	p.embers -= p.spent
	p.hand = p.kept
	p.kept = []
	for i: int in indices:
		p.hand.append({"id": p.offer[i]})
	while p.hand.size() < HAND_SIZE:
		p.hand.append({"id": CardDB.PAWN})
	p.has_bought = true
	if players[0].has_bought and players[1].has_bought:
		phase = Phase.COMBAT
		turn = starter
	return true


# --- Jouer -----------------------------------------------------------------------

func can_play(player: int, hand_index: int) -> bool:
	var p := players[player]
	if phase != Phase.COMBAT or turn != player or p.passed or attacker != 0:
		return false
	return hand_index >= 0 and hand_index < p.hand.size()


func can_pass(player: int) -> bool:
	return phase == Phase.COMBAT and turn == player and not players[player].passed and attacker == 0


## Une pièce attaque en arrivant à l'avant. Le Fou attaque aussi depuis l'arrière.
static func charges(id: String, row: int) -> bool:
	return row == FRONT or id == CardDB.BISHOP


## Pose une pièce. Si elle peut attaquer, le tour continue jusqu'à attack().
func play(player: int, hand_index: int, row: int) -> bool:
	if not can_play(player, hand_index) or row not in [FRONT, BACK]:
		return false
	var p := players[player]
	var id: String = p.hand[hand_index].id
	if _tracking:
		_move = {"side": player, "id": id, "uid": _next_uid, "gap": score(player) - score(1 - player)}
	p.hand.remove_at(hand_index)
	var unit := {"uid": _uid(), "id": id, "row": row}
	boards[player].append(unit)
	if charges(id, row) and not boards[1 - player].is_empty():
		attacker = unit.uid
		strikes = 2 if id == CardDB.QUEEN else 1
	else:
		_after(player)
	return true


# --- Attaquer ----------------------------------------------------------------------

## Les pièces adverses que peut viser celle qui vient d'arriver. Une Tour à l'avant prend toutes les attaques ; sinon
## l'avant abrite l'arrière, sauf contre un Cavalier.
func preys(player: int) -> Array[int]:
	var mine := _find(attacker)
	return reach(player, "" if mine.is_empty() else mine.unit.id)


## Les pièces adverses qu'un type de pièce pourrait viser.
func reach(player: int, id: String) -> Array[int]:
	var front := []
	var walls := []
	var all: Array = boards[1 - player]
	for unit: Dictionary in all:
		if unit.row == FRONT:
			front.append(unit)
			if unit.id == CardDB.ROOK:
				walls.append(unit)
	var targets := all
	if not walls.is_empty():
		targets = walls
	elif not front.is_empty() and id != CardDB.KNIGHT:
		targets = front
	var list: Array[int] = []
	for unit: Dictionary in targets:
		list.append(unit.uid)
	return list


## La pièce qui vient d'arriver attaque « prey », ou renonce avec 0. Le tour se termine quand elle n'a plus d'attaque.
func attack(player: int, prey: int) -> bool:
	if phase != Phase.COMBAT or turn != player or attacker == 0 or (prey != 0 and prey not in preys(player)):
		return false
	if prey != 0:
		_fight(player, prey)
		strikes -= 1
		if strikes > 0 and mated < 0 and not _find(attacker).is_empty() and not boards[1 - player].is_empty():
			return true
	attacker = 0
	strikes = 0
	_after(player)
	return true


## Ce que donnerait une attaque : {"left": Force restante de la cible, "loss": Force perdue par l'attaquant}.
func forecast(player: int, prey: int) -> Dictionary:
	var unit: Dictionary = _find(attacker).unit
	var target: Dictionary = _find(prey).unit
	return {"left": maxi(0, power_of(1 - player, target) - power_of(player, unit)),
		"loss": mini(power_of(player, unit), _riposte(player, unit, target))}


func _riposte(player: int, unit: Dictionary, target: Dictionary) -> int:
	if unit.id == CardDB.BISHOP and unit.row == BACK:
		return 0
	return floori(power_of(1 - player, target) * RIPOSTE)


## La cible perd la Force de l'attaquant, qui perd une part de la Force qu'elle avait avant le coup.
func _fight(player: int, prey: int) -> void:
	var foe := 1 - player
	var unit: Dictionary = _find(attacker).unit
	var target: Dictionary = _find(prey).unit
	var blow := power_of(player, unit)
	var riposte := _riposte(player, unit, target)
	_hurt(target, blow)
	_hurt(unit, riposte)
	var fallen := [power_of(foe, target) <= 0, power_of(player, unit) <= 0]
	if fallen[0]:
		_eliminate(foe, target)
	if fallen[1]:
		_eliminate(player, unit)
	elif fallen[0] and unit.id == CardDB.PAWN and not unit.has("promoted"):
		unit.promoted = true
		unit.erase("bonus")


func _hurt(unit: Dictionary, amount: int) -> void:
	if amount > 0:
		unit.bonus = unit.get("bonus", 0) - amount


func _eliminate(side: int, unit: Dictionary) -> void:
	for i in boards[side].size():
		if is_same(boards[side][i], unit):
			boards[side].remove_at(i)
			break
	players[side].fallen.append(unit.id)
	players[1 - side].kills += 1
	players[1 - side].hunted += 1
	if unit.id == CardDB.KING and mated < 0:  # si deux Rois tombent ensemble, celui qui attaquait gagne
		mated = side


func _uid() -> int:
	_next_uid += 1
	return _next_uid - 1


## {"side": int, "unit": Dictionary}, ou {} si la pièce n'est plus en jeu.
func _find(uid: int) -> Dictionary:
	for side in 2:
		for unit: Dictionary in boards[side]:
			if unit.uid == uid:
				return {"side": side, "unit": unit}
	return {}


# --- Fin de tour et de manche ----------------------------------------------------------

func pass_round(player: int) -> bool:
	if not can_pass(player):
		return false
	_mark_passed(player)
	_after(player)
	return true


func _mark_passed(player: int) -> void:
	players[player].passed = true
	if first_passer < 0:
		first_passer = player


func _after(player: int) -> void:
	if not _move.is_empty():
		_move.gap = score(_move.side) - score(1 - _move.side) - _move.gap
		swings.append(_move)
		_move = {}
	if mated >= 0:
		_finish_round()
		return
	for i in 2:
		if players[i].hand.is_empty() and not players[i].passed:
			_mark_passed(i)
	if players[0].passed and players[1].passed:
		_finish_round()
	else:
		turn = player if players[1 - player].passed else 1 - player


## Force d'une pièce en jeu : sa base, ce qu'elle a perdu au combat, puis l'ordre du Roi.
func power_of(side: int, unit: Dictionary) -> int:
	return _power(unit, has_king(side))


static func _power(unit: Dictionary, commanded: bool) -> int:
	var id: String = unit.id
	var power: int = (CardDB.PROMOTED if unit.has("promoted") else CardDB.CARDS[id].power) + unit.get("bonus", 0)
	if commanded and id != CardDB.KING:
		power += CardDB.COMMAND
	return maxi(0, power)


func has_king(side: int) -> bool:
	for unit: Dictionary in boards[side]:
		if unit.id == CardDB.KING:
			return true
	return false


func row_score(player: int, row: int) -> int:
	var total := 0
	var commanded := has_king(player)
	for unit: Dictionary in boards[player]:
		if unit.row == row:
			total += _power(unit, commanded)
	return total


func score(player: int) -> int:
	var total := 0
	var commanded := has_king(player)
	for unit: Dictionary in boards[player]:
		total += _power(unit, commanded)
	return total


func _round_winner() -> int:
	if mated >= 0:
		return 1 - mated
	if score(0) != score(1):
		return 0 if score(0) > score(1) else 1
	if players[0].spent != players[1].spent:
		return 0 if players[0].spent < players[1].spent else 1
	return first_passer


## Le coup qui a mis mat, sinon celui du vainqueur qui a le plus changé l'écart de Force, ou {}.
func _key_move(winner: int) -> Dictionary:
	if mated >= 0:
		return {} if swings.is_empty() else swings[-1]
	var best := {}
	for move in swings:
		if move.side == winner and move.gap > (0 if best.is_empty() else best.gap):
			best = move
	return best


func _finish_round() -> void:
	attacker = 0
	strikes = 0
	var winner := _round_winner()
	if not _tracking:  # copie : seul le vainqueur compte
		last_result = {"winner": winner}
		phase = Phase.RESULT
		return
	last_result = {
		"winner": winner,
		"scores": [score(0), score(1)],
		"tie": mated < 0 and score(0) == score(1),
		"mate": mated >= 0,
		"income": [{}, {}],
		"key": _key_move(winner),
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
		p.embers = mini(MAX_EMBERS, p.embers + base + kill_income)
		last_result.income[i] = {"base": base, "kills": kill_income}
		p.captured = p.fallen.filter(CardDB.is_noble)
		_keep_cards(p)
	starter = winner
	phase = Phase.OVER if players[winner].wins >= WINS_NEEDED else Phase.RESULT


## Les meilleures pièces non jouées restent en main. Les autres retournent dans l'armée, où il faudra les racheter.
func _keep_cards(p: PlayerState) -> void:
	p.kept = []
	p.spare = []
	var left := p.hand.filter(func(c: Dictionary) -> bool: return CardDB.is_noble(c.id))
	left.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return CardDB.cost(a.id) > CardDB.cost(b.id))
	for card: Dictionary in left:
		(p.kept if p.kept.size() < MAX_KEPT else p.spare).append({"id": card.id, "kept": true})


## Entre deux manches, le joueur peut garder une pièce non jouée à la place d'une autre.
func swap_kept(player: int, kept_index: int, spare_index: int) -> bool:
	var p := players[player]
	if phase != Phase.RESULT or kept_index < 0 or kept_index >= p.kept.size() or spare_index < 0 or spare_index >= p.spare.size():
		return false
	var out := p.kept[kept_index]
	p.kept[kept_index] = p.spare[spare_index]
	p.spare[spare_index] = out
	return true


func next_round() -> bool:
	if phase != Phase.RESULT:
		return false
	round_number += 1
	_start_buy()
	return true


## Durée maximale garantie par les chronos.
static func max_match_seconds() -> float:
	var rounds := WINS_NEEDED * 2 - 1
	return BAN_SECONDS + rounds * (BUY_SECONDS + 2.0 * COMBAT_SECONDS + RESULT_SECONDS)
