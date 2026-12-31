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
const OFFER_SIZE := 8
const MAX_KEPT := 3
const START_EMBERS := 5
const MAX_EMBERS := 30
const WIN_INCOME := 12
const LOSS_INCOME: Array[int] = [8, 10]
const KILL_REWARD := 1
const RIPOSTE := 0.5           ## part de la Force de la cible que perd l'attaquant
const MAX_KILL_REWARD := 3

const BUY_SECONDS := 25.0
const COMBAT_SECONDS := 40.0
const RESULT_SECONDS := 8.0
const BAN_SECONDS := 20.0

var players: Array[PlayerState] = []
## boards[joueur] = cartes en jeu : {"uid": int, "id": String, "row": int} et, selon les effets : kept (gardée),
## bonus (reçu ou perdu à cause des autres), own (dû à son propre bonus), as (effet copié), frozen (Force figée), hidden,
## muted (aucun effet), no_buff, safe, targeted, seen, guard (uid du protecteur).
var boards: Array = [[], []]
var phase := Phase.BAN
var round_number := 1
var turn := 0
var starter := 0
var first_passer := -1
var attacker := 0              ## uid de la carte qui vient d'arriver à l'avant et peut attaquer, sinon 0
var plays := 0                 ## cartes jouées dans la manche
var last_result := {}
var _next_uid := 1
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


## Copie jetable pour essayer un coup. Ce que « viewer » ignore de la main adverse y est remplacé par des Recrues.
func copy_for(viewer: int, seed_value: int) -> MatchState:
	var m := MatchState.new(seed_value)
	for i in 2:
		m.players[i] = players[i].copy()
	for card in m.players[1 - viewer].hand:
		if not card.has("seen"):
			card.clear()
			card.id = CardDB.RECRUIT
	m.boards = boards.duplicate(true)
	for key: String in ["phase", "round_number", "turn", "starter", "first_passer", "attacker", "plays", "_next_uid"]:
		m.set(key, get(key))
	return m


# --- Élimination et achat ------------------------------------------------------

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
	first_passer = -1
	attacker = 0
	plays = 0
	for p in players:
		p.hand = []
		p.has_bought = false
		p.passed = false
		p.spent = 0
		p.kills = 0
		p.silenced = false
		p.cursed = false
		p.offer = _draw_offer(p)


## Tirage dans le paquet, sans les exemplaires déjà gardés en main.
func _draw_offer(p: PlayerState) -> Array[String]:
	var pool: Array[String] = p.deck.duplicate()
	for card in p.kept:
		pool.erase(card.id)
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
	p.hand = p.kept
	p.kept = []
	for i: int in indices:
		_take(p, p.offer[i])
	while p.hand.size() < HAND_SIZE:
		p.hand.append({"id": CardDB.RECRUIT})
	p.has_bought = true
	if players[0].has_bought and players[1].has_bought:
		phase = Phase.COMBAT
		turn = starter
	return true


## Ajoute un héros à la main ; elle quitte la défausse si elle y était.
func _take(p: PlayerState, id: String) -> void:
	p.discard.erase(id)
	p.hand.append({"id": id})


# --- Jouer -----------------------------------------------------------------------

func can_play(player: int, hand_index: int) -> bool:
	var p := players[player]
	if phase != Phase.COMBAT or turn != player or p.passed or attacker != 0:
		return false
	return hand_index >= 0 and hand_index < p.hand.size()


func can_pass(player: int) -> bool:
	var p := players[player]
	return phase == Phase.COMBAT and turn == player and not p.passed and attacker == 0


## Ce que le joueur doit désigner pour jouer cette carte. Une carte en jeu est désignée par son uid, une carte de la
## main ou de la défausse par sa position. Sans choix possible, la carte se joue directement.
func options(player: int, hand_index: int) -> Array:
	var card: Dictionary = players[player].hand[hand_index]
	if players[player].silenced and card.id != "golem":
		return []
	return _options(player, card.id, {})


## me : la carte jouée, si elle est déjà en jeu.
func _options(player: int, effect: String, me: Dictionary) -> Array:
	var foe := 1 - player
	var list := []
	match CardDB.get_card(effect).choice:
		"enemy":
			for unit: Dictionary in boards[foe]:
				if _can_target(player, foe, unit) and _worth_aiming(effect, foe, unit):
					list.append(unit.uid)
		"ally":
			for unit: Dictionary in boards[player]:
				if not is_same(unit, me) and _can_target(player, player, unit):
					list.append(unit.uid)
		"discard":
			list = range(players[player].discard.size())
		"mode":
			list = [0, 1]
	return list


## Les cartes sur lesquelles l'effet agit vraiment.
func _worth_aiming(effect: String, side: int, unit: Dictionary) -> bool:
	match effect:
		"reine":
			return power_of(side, unit) <= 3
		"chapelier":
			return power_of(side, unit) > 3
		"carmilla", "milady":
			return CardDB.get_card(_buff(unit)).kind == "buff" if _buff(unit) != "" else false
	return true


## choice : une valeur de options(), ou null quand il n'y a rien à désigner.
## Une carte posée à l'avant peut ensuite attaquer : le tour continue alors jusqu'à attack().
func play(player: int, hand_index: int, row: int, choice: Variant = null) -> bool:
	if not can_play(player, hand_index) or row not in [FRONT, BACK]:
		return false
	var possible := options(player, hand_index)
	if possible.is_empty() != (choice == null) or (choice != null and choice not in possible):
		return false
	var p := players[player]
	var card: Dictionary = p.hand.pop_at(hand_index)
	var unit := {"uid": _uid(), "id": card.id, "row": row}
	for key: String in ["seen", "kept", "bonus"]:
		if card.has(key):
			unit[key] = card[key]
	for ally: Dictionary in boards[player]:
		if _buff(ally) == "pinocchio" and not ally.has("frozen"):
			ally.own = ally.get("own", 0) + 1
	boards[player].append(unit)
	_receive(player, unit)
	if not unit.has("muted"):
		_arrive(player, unit, choice)
	plays += 1
	if row == FRONT and _index(player, unit) >= 0 and power_of(player, unit) > 0 and not preys(player).is_empty():
		attacker = unit.uid
	else:
		_after(player)
	return true


# --- Attaquer ----------------------------------------------------------------------

## Les cartes adverses qu'on peut attaquer. L'avant abrite l'arrière ; une attaque compte comme un effet adverse.
func preys(player: int) -> Array[int]:
	var foe := 1 - player
	var sheltered: bool = boards[foe].any(func(u: Dictionary) -> bool: return u.row == FRONT)
	var list: Array[int] = []
	for unit: Dictionary in boards[foe]:
		if (unit.row == FRONT or not sheltered) and _can_target(player, foe, unit) and _buff(unit) != "dorian" and power_of(foe, unit) > 0:
			list.append(unit.uid)
	return list


## La carte qui vient d'arriver attaque « prey », ou renonce avec 0. Le tour se termine ensuite.
func attack(player: int, prey: int) -> bool:
	if phase != Phase.COMBAT or turn != player or attacker == 0 or (prey != 0 and prey not in preys(player)):
		return false
	if prey != 0:
		_fight(player, prey)
	attacker = 0
	_after(player)
	return true


## Ce que donnerait une attaque : {"left": Force restante de la cible, "loss": Force perdue par l'attaquant}.
func forecast(player: int, prey: int) -> Dictionary:
	var trial := copy_for(player, 0)
	trial._fight(player, prey)
	var target := trial._find(prey)
	var mine := trial._find(attacker)
	return {"left": 0 if target.is_empty() else trial.power_of(target.side, target.unit),
		"loss": _found_power(attacker) - (0 if mine.is_empty() else trial.power_of(player, mine.unit))}


## La cible perd la Force de l'attaquant, qui perd une part de la Force qu'elle avait avant le coup.
func _fight(player: int, prey: int) -> void:
	var foe := 1 - player
	var unit: Dictionary = _find(attacker).unit
	var target: Dictionary = _aim(player, prey).unit
	var blow := power_of(player, unit)
	var riposte := floori(power_of(foe, target) * RIPOSTE)
	_change(foe, target, -blow)
	_change(player, unit, -riposte)
	var fallen := [power_of(foe, target) <= 0, power_of(player, unit) <= 0]
	if fallen[0]:
		_eliminate(foe, target, player)
	if fallen[1]:
		_eliminate(player, unit, foe)


func _uid() -> int:
	_next_uid += 1
	return _next_uid - 1


## Ce que l'adversaire a préparé pour la prochaine carte : le Fantôme puis Moriarty.
func _receive(player: int, unit: Dictionary) -> void:
	var p := players[player]
	if p.silenced:
		p.silenced = false
		if unit.id != "golem":
			unit.muted = true
	if p.cursed:
		p.cursed = false
		if unit.id != "golem" and (unit.id != "invisible" or unit.has("muted")):
			_change(player, unit, -3)


## Effet d'une carte à son arrivée. Les effets permanents sont dans power_of().
func _arrive(player: int, unit: Dictionary, choice: Variant) -> void:
	var p := players[player]
	var foe := 1 - player
	match effect_of(unit):
		"dracula":
			_hurt(player, choice, -3)
		"morgane":
			_hurt(player, choice, -2)
		"cavalier":
			_hurt(player, _strongest(player, foe), -3)
		"cthulhu":
			for enemy: Dictionary in boards[foe]:
				if _can_target(player, foe, enemy):
					_change(foe, enemy, -1)
		"sorciere":
			var targets: Array = boards[foe].filter(func(u: Dictionary) -> bool: return u.row == unit.row and _can_target(player, foe, u))
			targets.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return power_of(foe, a) > power_of(foe, b))
			for enemy: Dictionary in targets.slice(0, 3):
				_change(foe, enemy, -1)
		"chapelier":
			var hit := _aim(player, choice)
			if not hit.is_empty():
				_change(foe, hit.unit, mini(0, 3 - power_of(foe, hit.unit)))
		"reine":
			var hit := _aim(player, choice)
			if not hit.is_empty() and power_of(foe, hit.unit) <= 3:
				_eliminate(foe, hit.unit, player)
		"milady":
			var hit := _aim(player, choice)
			if not hit.is_empty():
				hit.unit.no_buff = true
				hit.unit.erase("own")
		"meduse":
			var hit := _aim(player, choice)
			if not hit.is_empty():
				hit.unit.frozen = power_of(foe, hit.unit)
		"fantome":
			players[foe].silenced = true
		"moriarty":
			players[foe].cursed = true
		"holmes":
			_reveal(players[foe], 2)
		"lupin":
			var hand := players[foe].hand
			if not hand.is_empty():
				var lost: Dictionary = hand.pop_at(rng.randi_range(0, hand.size() - 1))
				_to_discard(lost.id)
		"carmilla":
			var hit := _aim(player, choice)
			if not hit.is_empty() and effect_of(hit.unit) != "carmilla":
				unit["as"] = effect_of(hit.unit)
				_arrive(player, unit, _auto_choice(player, unit))
		"loki":
			var best := _strongest(player, foe)
			if best >= 0:
				unit.own = maxi(0, _found_power(best) - power_of(player, unit))
		"invisible":
			unit.hidden = true
		"quasimodo":
			var hit := _aim(player, choice)
			if not hit.is_empty():
				hit.unit.guard = unit.uid
		"nemo":
			unit.safe = true
		"monte_cristo":
			if not last_result.is_empty() and last_result.winner != player:
				unit.own = 4
		"silver":
			_draw(player)
		"cyrano":
			_help(player, choice, 4)
		"chat_botte":
			_help(player, choice, 3)
		"quichotte":
			for enemy: Dictionary in boards[foe]:
				if not enemy.has("hidden") and power_of(foe, enemy) >= 8:
					unit.own = 5
		"alice":
			if choice == 1:
				_draw(player)
			else:
				unit.own = 3
		"baba_yaga":
			if rng.randf() < 0.5:
				unit.own = 4
			else:
				_draw(player)
		"merlin":
			var pupils := p.hand.duplicate()
			pupils.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _keep_value(a) > _keep_value(b))
			for card: Dictionary in pupils.slice(0, 2):
				card.bonus = card.get("bonus", 0) + 2
		"robin":
			var poor: Array = boards[player].filter(func(u: Dictionary) -> bool: return not is_same(u, unit) and _can_target(player, player, u))
			poor.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return power_of(player, a) < power_of(player, b))
			for ally: Dictionary in poor.slice(0, 2):
				_change(player, ally, 2)
		"wukong":
			boards[player].append({"uid": _uid(), "id": CardDB.CLONE, "row": unit.row})
		"anubis":
			if choice != null and choice < p.discard.size():
				_take(p, p.discard[choice])


func _hurt(player: int, target: Variant, amount: int) -> void:
	var hit := _aim(player, target)
	if not hit.is_empty():
		_change(hit.side, hit.unit, amount)


func _help(player: int, target: Variant, amount: int) -> void:
	_hurt(player, target, amount)


## Quand Carmilla copie un effet, ses choix se font seuls.
func _auto_choice(player: int, unit: Dictionary) -> Variant:
	var effect := effect_of(unit)
	var list := _options(player, effect, unit)
	if list.is_empty():
		return null
	match CardDB.get_card(effect).choice:
		"ally":
			list.sort_custom(func(a: int, b: int) -> bool: return _found_power(a) > _found_power(b))
		"discard":
			return list[-1]
	return list[0]


# --- Outils des effets ---------------------------------------------------------------

func effect_of(unit: Dictionary) -> String:
	return unit.get("as", unit.id)


## L'effet dont le bonus est actif, ou "".
func _buff(unit: Dictionary) -> String:
	return "" if unit.has("muted") or unit.has("no_buff") else effect_of(unit)


## {"side": int, "unit": Dictionary}, ou {} si la carte n'est plus en jeu.
func _find(uid: int) -> Dictionary:
	for side in 2:
		for unit: Dictionary in boards[side]:
			if unit.uid == uid:
				return {"side": side, "unit": unit}
	return {}


func _index(side: int, unit: Dictionary) -> int:
	for i in boards[side].size():
		if is_same(boards[side][i], unit):
			return i
	return -1


func _found_power(uid: int) -> int:
	var found := _find(uid)
	return power_of(found.side, found.unit)


## Une carte figée ou cachée n'est atteinte par rien ; le Golem, Nemo et les protégés de Quasimodo ignorent l'adversaire.
func _can_target(by: int, side: int, unit: Dictionary) -> bool:
	if unit.has("frozen") or unit.has("hidden"):
		return false
	return side == by or not (unit.has("safe") or _buff(unit) == "golem" or is_guarded(unit))


func is_guarded(unit: Dictionary) -> bool:
	if not unit.has("guard"):
		return false
	var guardian := _find(unit.guard)
	return not guardian.is_empty() and _buff(guardian.unit) == "quasimodo"


## Vise une carte ; le Chaperon rouge réagit la première fois.
func _aim(by: int, uid: Variant) -> Dictionary:
	if uid == null or uid < 0:
		return {}
	var hit := _find(uid)
	if hit.is_empty() or not _can_target(by, hit.side, hit.unit):
		return {}
	if _buff(hit.unit) == "chaperon" and not hit.unit.has("targeted"):
		hit.unit.own = hit.unit.get("own", 0) + 5
	hit.unit.targeted = true
	return hit


## Change la Force d'une carte en jeu.
func _change(side: int, unit: Dictionary, amount: int) -> void:
	if unit.has("frozen") or (amount < 0 and _buff(unit) == "dorian"):
		return
	# Une Force ne descend pas sous 0 : le malus en trop est oublié.
	unit.bonus = unit.get("bonus", 0) + maxi(amount, -power_of(side, unit))


func _eliminate(side: int, unit: Dictionary, by: int) -> void:
	var at := _index(side, unit)
	if at < 0:
		return
	boards[side].remove_at(at)
	_to_discard(unit.id)
	if by != side:
		players[by].kills += 1


## Un héros rejoint toujours la défausse de son propre deck.
func _to_discard(id: String) -> void:
	for p in players:
		if id in p.deck and id not in p.discard:
			p.discard.append(id)


## uid de la carte la plus forte qu'on peut viser dans un camp, ou -1. Au hasard en cas d'égalité.
func _strongest(by: int, side: int) -> int:
	var best := -1
	var best_power := -1
	var ties := 0
	for unit: Dictionary in boards[side]:
		if not _can_target(by, side, unit):
			continue
		var power := power_of(side, unit)
		ties = ties + 1 if power == best_power else 1
		if power > best_power or (power == best_power and rng.randi_range(1, ties) == 1):
			best_power = power
			best = unit.uid
	return best


## Pioche un héros du deck qui n'est ni en main ni en jeu.
func _draw(player: int) -> void:
	var p := players[player]
	var pool := p.deck.duplicate()
	for card in p.hand + players[1 - player].hand:
		pool.erase(card.id)
	for side in 2:
		for unit: Dictionary in boards[side]:
			pool.erase(unit.id)
	if not pool.is_empty():
		_take(p, pool[rng.randi_range(0, pool.size() - 1)])


func _reveal(p: PlayerState, count: int) -> void:
	var unseen := p.hand.filter(func(c: Dictionary) -> bool: return not c.has("seen"))
	for i in mini(count, unseen.size()):
		unseen.pop_at(rng.randi_range(0, unseen.size() - 1)).seen = true


# --- Fin de tour et de manche ----------------------------------------------------------

func pass_round(player: int) -> bool:
	if not can_pass(player):
		return false
	_mark_passed(player)
	_after(player)
	return true


func _mark_passed(player: int) -> void:
	var p := players[player]
	p.passed = true
	if first_passer < 0:
		first_passer = player


func _after(player: int) -> void:
	for unit: Dictionary in boards[1 - player]:
		unit.erase("safe")
	_advance(player)


func _advance(player: int) -> void:
	for i in 2:  # une main peut aussi se vider pendant le tour de l'autre
		if players[i].hand.is_empty() and not players[i].passed:
			_mark_passed(i)
	if players[0].passed and players[1].passed:
		_finish_round()
	else:
		turn = player if players[1 - player].passed else 1 - player


## Force d'une carte en jeu : base, bonus reçus, puis effets permanents.
func power_of(side: int, unit: Dictionary) -> int:
	if unit.has("frozen"):
		return unit.frozen
	var foe := 1 - side
	var base: int = CardDB.get_card(unit.id).power
	if _buff(unit) == "jekyll" and unit.has("kept"):
		base = CardDB.HYDE
	var power: int = base + unit.get("bonus", 0) + unit.get("own", 0)
	match _buff(unit):
		"creature":
			power += mini(4, players[side].discard.size())
		"van_helsing":
			power += 4 if _has_horror(foe) else 0
		"dartagnan":
			power += mini(6, 2 * _adventurers(side, unit))
		"hercule":
			power += mini(3, boards[foe].size())
	for ally: Dictionary in boards[side]:
		if not is_same(ally, unit) and _buff(ally) == "arthur":
			power += 1
	return maxi(0, power)


func _has_horror(side: int) -> bool:
	return boards[side].any(func(u: Dictionary) -> bool: return not u.has("hidden") and CardDB.get_card(u.id).family == "horreur")


func _adventurers(side: int, except: Dictionary) -> int:
	return boards[side].filter(func(u: Dictionary) -> bool:
		return not is_same(u, except) and CardDB.get_card(u.id).family == "aventure").size()


func unit_power(player: int, index: int) -> int:
	return power_of(player, boards[player][index])


## Total d'une ligne. Pour « viewer », les cartes que l'adversaire lui cache ne comptent pas encore.
func row_score(player: int, row: int, viewer := -1) -> int:
	var total := 0
	for unit: Dictionary in boards[player]:
		if unit.row != row or (viewer == 1 - player and (unit.has("hidden"))):
			continue
		total += power_of(player, unit)
	return total


func score(player: int, viewer := -1) -> int:
	return row_score(player, FRONT, viewer) + row_score(player, BACK, viewer)


## Mulan gagnera 4 à la fin de la manche.
func mulan_waits(unit: Dictionary) -> bool:
	return _buff(unit) == "mulan" and not unit.has("frozen")


func _round_winner() -> int:
	if score(0) != score(1):
		return 0 if score(0) > score(1) else 1
	if players[0].spent != players[1].spent:
		return 0 if players[0].spent < players[1].spent else 1
	return first_passer


func _finish_round() -> void:
	for side in 2:
		for unit: Dictionary in boards[side]:
			unit.erase("hidden")
			if mulan_waits(unit):
				unit.own = unit.get("own", 0) + 4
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
		p.embers = mini(MAX_EMBERS, p.embers + base + kill_income)
		last_result.income[i] = {"base": base, "kills": kill_income}
	for i in 2:
		_keep_cards(i)
	starter = winner
	phase = Phase.OVER if players[winner].wins >= WINS_NEEDED else Phase.RESULT


## Les meilleures cartes non jouées restent en main. Le reste part à la défausse.
func _keep_cards(player: int) -> void:
	var p := players[player]
	for unit: Dictionary in boards[player]:
		_to_discard(unit.id)
	var kept: Array[Dictionary] = []
	var left := p.hand.filter(func(c: Dictionary) -> bool: return CardDB.is_hero(c.id))
	left.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _keep_value(a) > _keep_value(b))
	for card: Dictionary in left:
		if kept.size() < MAX_KEPT:
			card.kept = true
			card.erase("seen")
			kept.append(card)
		else:
			_to_discard(card.id)
	p.kept = kept


## Intérêt d'une carte en main, pour choisir celles qu'on garde ou que Merlin renforce.
static func _keep_value(card: Dictionary) -> float:
	var value: float = CardDB.cost(card.id) + card.get("bonus", 0) * 0.45
	if card.id == "jekyll":
		value += 3
	return value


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
