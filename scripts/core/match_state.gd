class_name MatchState
extends RefCounted
## Règles d'un match, sans aucune dépendance à l'affichage.
## Toute action passe par ban(), buy(), play(), guess_force() et pass_round(), qui refusent les coups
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

const BUY_SECONDS := 25.0
const COMBAT_SECONDS := 40.0
const RESULT_SECONDS := 8.0
const BAN_SECONDS := 20.0

var players: Array[PlayerState] = []
## boards[joueur] = cartes en jeu : {"uid": int, "id": String, "row": int} et, selon les effets : kept (gardée),
## bonus (reçu des autres), own (dû à son propre bonus), force (remplace la Force de base), as (effet copié),
## frozen (Force figée), hidden, secret, muted (aucun effet), no_buff, safe, targeted, seen, guard et clone_of (uid).
var boards: Array = [[], []]
var phase := Phase.BAN
var round_number := 1
var turn := 0
var starter := 0
var first_passer := -1
var plays := 0                 ## cartes jouées dans la manche
var guess := {}                ## Pinocchio attend une réponse : {"uid": int, "by": joueur}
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
	m.guess = guess.duplicate()
	for key: String in ["phase", "round_number", "turn", "starter", "first_passer", "plays", "_next_uid"]:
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
	plays = 0
	guess = {}
	for p in players:
		p.hand = []
		p.has_bought = false
		p.passed = false
		p.spent = 0
		p.kills = 0
		p.must_play = false
		p.silenced = false
		p.cursed = false
		p.traitor = -1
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
	if phase != Phase.COMBAT or turn != player or p.passed or not guess.is_empty():
		return false
	return hand_index >= 0 and hand_index < p.hand.size() and is_ready(p.hand[hand_index])


## Cthulhu doit avoir été gardé, Hercule se repose une manche.
static func is_ready(card: Dictionary) -> bool:
	return not card.has("blocked") and (card.id != "cthulhu" or card.has("kept"))


func can_pass(player: int) -> bool:
	var p := players[player]
	if phase != Phase.COMBAT or turn != player or p.passed or not guess.is_empty():
		return false
	return not p.must_play or not p.hand.any(is_ready)


## Ce que le joueur doit désigner pour jouer cette carte. Une carte en jeu est désignée par son uid, une carte de la
## main ou de la défausse par sa position. Sans choix possible, la carte se joue directement.
func options(player: int, hand_index: int) -> Array:
	var card: Dictionary = players[player].hand[hand_index]
	if players[player].silenced and card.id != "golem":
		return []
	var list := _options(player, card.id, card)
	if CardDB.get_card(card.id).choice == "hand":
		list.erase(hand_index)
	return list


## me : la carte jouée, en main ou déjà en jeu.
func _options(player: int, effect: String, me: Dictionary) -> Array:
	var foe := 1 - player
	var list := []
	match CardDB.get_card(effect).choice:
		"enemy":
			for unit: Dictionary in boards[foe]:
				if not _can_target(player, foe, unit):
					continue
				if (effect == "reine" and power_of(foe, unit) > 3) or (effect == "loki" and power_of(foe, unit) > 6):
					continue
				list.append(unit.uid)
		"ally":
			for unit: Dictionary in boards[player]:
				if not is_same(unit, me) and _can_target(player, player, unit):
					list.append(unit.uid)
		"any":
			var count := [0, 0]
			for side in 2:
				for unit: Dictionary in boards[side]:
					if not is_same(unit, me) and _can_target(player, side, unit):
						list.append(unit.uid)
						count[side] += 1
			if count[0] == 0 or count[1] == 0:  # il faut une carte de chaque camp
				return []
		"hand":
			if not players[foe].hand.is_empty():
				list = range(players[player].hand.size())
		"discard":
			list = range(players[player].discard.size())
		"mode":  # trop affaiblie, Alice ne peut plus revenir
			list = [0, 1] if CardDB.force(me) > 2 else []
		"number":
			list = range(3, 9)
	return list


## choice : une valeur de options(), ou null quand il n'y a rien à désigner.
func play(player: int, hand_index: int, row: int, choice: Variant = null) -> bool:
	if not can_play(player, hand_index) or row not in [FRONT, BACK]:
		return false
	var possible := options(player, hand_index)
	if possible.is_empty() != (choice == null) or (choice != null and choice not in possible):
		return false
	var p := players[player]
	var card: Dictionary = p.hand.pop_at(hand_index)
	if CardDB.get_card(card.id).choice == "hand" and choice != null and choice > hand_index:
		choice -= 1
	p.must_play = false
	p.traitor = -1
	var unit := {"uid": _uid(), "id": card.id, "row": row}
	for key: String in ["seen", "kept", "bonus"]:
		if card.has(key):
			unit[key] = card[key]
	boards[player].append(unit)
	_receive(player, unit)
	if not unit.has("muted"):
		_arrive(player, unit, choice)
	plays += 1
	_after(player)
	return true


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
	if _find(unit.uid).is_empty():  # la Sorcière peut tomber dès son arrivée
		return
	var p := players[player]
	var foe := 1 - player
	match effect_of(unit):
		"dracula":
			if plays == 0:
				_change(player, unit, -3)
			var hit := _aim(player, choice)
			if not hit.is_empty():
				var before := power_of(hit.side, hit.unit)
				_change(hit.side, hit.unit, -2)
				unit.own = before - power_of(hit.side, hit.unit) if not _find(hit.unit.uid).is_empty() else mini(before, 2)
		"jekyll":
			if unit.has("kept"):
				_hyde(player, unit)
		"carmilla":
			var hit := _aim(player, choice)
			if not hit.is_empty() and effect_of(hit.unit) not in ["", CardDB.CLONE, "carmilla"]:
				unit["as"] = effect_of(hit.unit)
				_arrive(player, unit, _auto_choice(player, unit))
		"fantome":
			players[foe].silenced = true
		"cthulhu":
			for enemy: Dictionary in boards[foe].duplicate():
				if _can_target(player, foe, enemy):
					_change(foe, enemy, -1)
		"dorian":
			_weaken_best(player, unit)
		"invisible":
			unit.hidden = true
		"cavalier":
			var hit := _aim(player, _strongest(player, foe, true))
			if not hit.is_empty():
				_change(hit.side, hit.unit, -3)
		"quasimodo":
			var hit := _aim(player, choice)
			if not hit.is_empty():
				hit.unit.guard = unit.uid
		"nemo":
			if unit.has("kept"):
				unit.safe = true
		"milady":
			var hit := _aim(player, choice)
			if not hit.is_empty():
				hit.unit.no_buff = true
				hit.unit.erase("own")
		"monte_cristo":
			if not last_result.is_empty():
				if last_result.winner == player:
					_change(player, unit, -1)
				else:
					unit.own = 4
		"lupin":
			if choice != null and not players[foe].hand.is_empty():
				var given: Dictionary = p.hand.pop_at(choice)
				var stolen: Dictionary = players[foe].hand.pop_at(rng.randi_range(0, players[foe].hand.size() - 1))
				for card: Dictionary in [given, stolen]:
					card.seen = true
				p.hand.append(stolen)
				players[foe].hand.append(given)
		"holmes":
			_reveal(players[foe], 2)
			_reveal(p, 1)
		"moriarty":
			players[foe].cursed = true
		"silver":
			_draw(player)
			p.traitor = unit.uid
		"cyrano":
			var hit := _aim(player, choice)
			if not hit.is_empty():
				_change(hit.side, hit.unit, 4, unit)
				unit.force = 1
		"quichotte":
			var giant := false
			for enemy: Dictionary in boards[foe]:
				giant = giant or (not enemy.has("hidden") and power_of(foe, enemy) >= 8)
			if giant:
				unit.own = 5
			else:
				_change(player, unit, -2)
		"alice":
			if choice == 1:
				boards[player].remove_at(_index(player, unit))
				p.hand.append({"id": unit.id, "bonus": unit.get("bonus", 0) - 2, "seen": true})
			else:
				unit.own = 3
		"reine":
			if choice == null:
				var weakest := _weakest(player, player, unit)
				if weakest >= 0 and power_of(player, _find(weakest).unit) <= 3:
					choice = weakest
			var hit := _aim(player, choice)
			if not hit.is_empty() and (power_of(hit.side, hit.unit) <= 3 or hit.unit.uid != choice):
				_eliminate(hit.side, hit.unit, player)
		"chapelier":
			_swap_forces(player, unit, choice)
		"sorciere":
			var targets: Array = boards[foe].filter(func(u: Dictionary) -> bool: return u.row == unit.row and _can_target(player, foe, u))
			targets.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return power_of(foe, a) > power_of(foe, b))
			for enemy: Dictionary in targets.slice(0, 3):
				_change(foe, enemy, -1)
		"pinocchio":
			unit.force = choice
			unit.secret = choice
			guess = {"uid": unit.uid, "by": player}
		"chat_botte":
			var hit := _aim(player, choice)
			if not hit.is_empty():
				_change(hit.side, hit.unit, 3, unit)
			_discard_weakest(p)
		"merlin":
			var pupils := p.hand.filter(func(c: Dictionary) -> bool: return c.id not in ["golem", "creature", "invisible"])
			pupils.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _keep_value(a) > _keep_value(b))
			for card: Dictionary in pupils.slice(0, 2):
				card.bonus = card.get("bonus", 0) + 2
			p.must_play = true
		"morgane":
			var hit := _aim(player, choice)
			if not hit.is_empty():
				_change(hit.side, hit.unit, -2)
			if not p.hand.is_empty():
				var card := p.hand[rng.randi_range(0, p.hand.size() - 1)]
				card.bonus = card.get("bonus", 0) - 2
		"robin":
			_rob(player, unit)
		"baba_yaga":
			if rng.randf() < 0.5:
				unit.own = 4
			else:
				_draw(player)
			_discard_weakest(p)
		"wukong":
			boards[player].append({"uid": _uid(), "id": CardDB.CLONE, "row": unit.row, "clone_of": unit.uid})
		"meduse":
			var hit := _aim(player, choice)
			if not hit.is_empty():
				hit.unit.frozen = power_of(hit.side, hit.unit)
				unit.frozen = power_of(player, unit)
		"loki":
			var hit := _aim(player, choice)
			if not hit.is_empty() and hit.side == foe:
				boards[foe][_index(foe, hit.unit)] = unit
				boards[player][_index(player, unit)] = hit.unit
				var row: int = unit.row
				unit.row = hit.unit.row
				hit.unit.row = row
		"anubis":
			if choice != null and choice < p.discard.size():
				_take(p, p.discard[choice])
			_weaken_best(player, unit)


## Quand Carmilla copie un effet, ses choix se font seuls.
func _auto_choice(player: int, unit: Dictionary) -> Variant:
	var effect := effect_of(unit)
	var list := _options(player, effect, unit)
	if list.is_empty():
		return null
	match CardDB.get_card(effect).choice:
		"enemy", "ally", "any":
			list.sort_custom(func(a: int, b: int) -> bool: return _found_power(a) > _found_power(b))
			if CardDB.get_card(effect).choice == "any":
				for uid: int in list:
					if _find(uid).side != player:
						return uid
		"hand":
			return _weakest_card(players[player])
		"discard":
			return list[-1]
		"number":
			return rng.randi_range(5, 8)
	return list[0]


## Hyde apparaît : il blesse les autres cartes de sa ligne.
func _hyde(player: int, unit: Dictionary) -> void:
	for ally: Dictionary in boards[player].duplicate():
		if not is_same(ally, unit) and ally.row == unit.row and _can_target(player, player, ally):
			_change(player, ally, -2)


## Dorian et Anubis : l'autre carte alliée la plus forte perd 2.
func _weaken_best(player: int, unit: Dictionary) -> void:
	var hit := _aim(player, _strongest(player, player, false, unit))
	if not hit.is_empty():
		_change(player, hit.unit, -2)


func _swap_forces(player: int, unit: Dictionary, choice: Variant) -> void:
	if choice == null:
		return
	var other_side := 1 - int(_find(choice).side)
	var pool: Array = boards[other_side].filter(func(u: Dictionary) -> bool:
		return not is_same(u, unit) and _can_target(player, other_side, u))
	if pool.is_empty():
		return
	var a := _aim(player, choice)
	var b := _aim(player, pool[rng.randi_range(0, pool.size() - 1)].uid)
	if a.is_empty() or b.is_empty():
		return
	var gap := power_of(b.side, b.unit) - power_of(a.side, a.unit)
	_change(a.side, a.unit, gap)
	_change(b.side, b.unit, -gap)


func _rob(player: int, unit: Dictionary) -> void:
	var foe := 1 - player
	var rich := _strongest(player, foe, false)
	var own := _strongest(player, player, false, unit)
	if own >= 0 and (rich < 0 or _found_power(own) > _found_power(rich)):
		rich = own
	var from := _aim(player, rich)
	if from.is_empty():
		return
	var before := power_of(from.side, from.unit)
	_change(from.side, from.unit, -3)
	var taken := mini(3, before)
	if not _find(from.unit.uid).is_empty():
		taken = before - power_of(from.side, from.unit)
	var poor := _aim(player, _weakest(player, player, from.unit))
	if not poor.is_empty():
		_change(player, poor.unit, taken, unit)


## L'adversaire de Pinocchio tente de deviner la Force choisie en secret.
func guess_force(player: int, value: int) -> bool:
	if phase != Phase.COMBAT or guess.is_empty() or guess.by == player:
		return false
	var by: int = guess.by
	var found := _find(guess.uid)
	guess = {}
	if not found.is_empty():
		if found.unit.secret == value:
			found.unit.force = 0
		found.unit.erase("secret")
	_advance(by)
	return true


# --- Outils des effets ---------------------------------------------------------------

func effect_of(unit: Dictionary) -> String:
	return unit.get("as", unit.id)


## L'effet dont le bonus est actif, ou "".
func _buff(unit: Dictionary) -> String:
	return "" if unit.has("muted") or unit.has("no_buff") else effect_of(unit)


func _debuff(unit: Dictionary) -> String:
	return "" if unit.has("muted") else effect_of(unit)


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


## Une carte figée ou cachée n'est atteinte par rien ; le Golem et Nemo protégé ignorent l'adversaire.
func _can_target(by: int, side: int, unit: Dictionary) -> bool:
	if unit.has("frozen") or unit.has("hidden") or unit.has("secret"):
		return false
	return side == by or not (unit.has("safe") or _buff(unit) == "golem")


## Vise une carte : Quasimodo s'interpose, puis les cartes sensibles au ciblage réagissent.
func _aim(by: int, uid: Variant) -> Dictionary:
	if uid == null or uid < 0:
		return {}
	var hit := _find(uid)
	if hit.is_empty() or not _can_target(by, hit.side, hit.unit):
		return {}
	if hit.side != by and hit.unit.has("guard"):
		var guardian := _find(hit.unit.guard)
		if not guardian.is_empty() and guardian.side == hit.side and _can_target(by, guardian.side, guardian.unit) \
				and _buff(guardian.unit) == "quasimodo":
			hit = guardian
	var unit: Dictionary = hit.unit
	if _buff(unit) == "chaperon" and not unit.has("targeted"):
		unit.own = unit.get("own", 0) + 5
	unit.targeted = true
	for clone: Dictionary in boards[hit.side].duplicate():
		if clone.get("clone_of", -1) == unit.uid and not clone.has("frozen"):
			boards[hit.side].remove_at(_index(hit.side, clone))
	return hit


## Change la Force d'une carte. from : la carte alliée qui donne le bonus.
func _change(side: int, unit: Dictionary, amount: int, from := {}) -> void:
	if unit.has("frozen") or amount == 0:
		return
	if amount < 0 and _buff(unit) == "dorian":
		return
	if amount > 0 and not from.is_empty() and not is_same(from, unit) and not _takes_bonus(unit):
		return
	# Une Force ne descend pas sous 0 : le malus en trop est oublié.
	var before := power_of(side, unit)
	unit.bonus = unit.get("bonus", 0) + (maxi(amount, -before) if amount < 0 else amount)
	if amount <= -3 and _debuff(unit) == "sorciere" and before - power_of(side, unit) >= 3:
		_eliminate(side, unit, 1 - side)


func _takes_bonus(unit: Dictionary) -> bool:
	return _debuff(unit) not in ["creature", "invisible", "golem"]


func _eliminate(side: int, unit: Dictionary, by: int) -> void:
	var at := _index(side, unit)
	if at < 0:
		return
	boards[side].remove_at(at)
	_to_discard(unit.id)
	if by != side:
		players[by].kills += 1
	if _debuff(unit) == "arthur":
		for ally: Dictionary in boards[side].duplicate():
			_change(side, ally, -1)


## Un héros rejoint toujours la défausse de son propre deck.
func _to_discard(id: String) -> void:
	for p in players:
		if id in p.deck and id not in p.discard:
			p.discard.append(id)


## uid de la carte la plus forte qu'on peut viser dans un camp, ou -1.
func _strongest(by: int, side: int, draw_ties: bool, except := {}) -> int:
	var best := -1
	var best_power := -1
	var ties := 0
	for unit: Dictionary in boards[side]:
		if is_same(unit, except) or not _can_target(by, side, unit):
			continue
		var power := power_of(side, unit)
		ties = ties + 1 if power == best_power else 1
		if power > best_power or (power == best_power and draw_ties and rng.randi_range(1, ties) == 1):
			best_power = power
			best = unit.uid
	return best


func _weakest(by: int, side: int, except: Dictionary) -> int:
	var best := -1
	var best_power := 0
	for unit: Dictionary in boards[side]:
		if is_same(unit, except) or not _can_target(by, side, unit):
			continue
		var power := power_of(side, unit)
		if best < 0 or power < best_power:
			best_power = power
			best = unit.uid
	return best


func _weakest_card(p: PlayerState) -> int:
	var worst := 0
	for i in p.hand.size():
		if _keep_value(p.hand[i]) < _keep_value(p.hand[worst]):
			worst = i
	return worst


func _discard_weakest(p: PlayerState) -> void:
	if not p.hand.is_empty():
		_to_discard(p.hand.pop_at(_weakest_card(p)).id)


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

## forced : le chrono est écoulé, même Merlin n'empêche plus de passer.
func pass_round(player: int, forced := false) -> bool:
	if not can_pass(player) and not (forced and phase == Phase.COMBAT and turn == player and guess.is_empty() and not players[player].passed):
		return false
	var silver := _find(players[player].traitor)
	if not silver.is_empty() and silver.side == player and not silver.unit.has("frozen") and _debuff(silver.unit) == "silver":
		boards[player].remove_at(_index(player, silver.unit))
		boards[1 - player].append(silver.unit)
	_mark_passed(player)
	_after(player)
	return true


func _mark_passed(player: int) -> void:
	var p := players[player]
	p.passed = true
	p.traitor = -1
	if first_passer < 0:
		first_passer = player


func _after(player: int) -> void:
	for unit: Dictionary in boards[1 - player]:
		unit.erase("safe")
	if guess.is_empty():
		_advance(player)
	else:
		turn = 1 - player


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
	var base: int = unit.get("force", CardDB.get_card(unit.id).power)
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
	match _debuff(unit):
		"van_helsing":
			power -= 0 if _has_horror(foe) else 1
		"dartagnan":
			power -= 1 if _adventurers(side, unit) == 0 else 0
		"fantome":
			power -= 2 if boards[side].filter(func(u: Dictionary) -> bool: return u.row == unit.row).size() >= 3 else 0
		"milady":
			power -= 3 if _in_play("dartagnan") else 0
		"moriarty":
			power -= 2 if _in_play("holmes") else 0
		"chaperon":
			power -= 0 if unit.has("targeted") else 1
	if _takes_bonus(unit):
		for ally: Dictionary in boards[side]:
			if not is_same(ally, unit) and _buff(ally) == "arthur":
				power += 1
	return maxi(0, power)


func _has_horror(side: int) -> bool:
	return boards[side].any(func(u: Dictionary) -> bool: return not u.has("hidden") and CardDB.get_card(u.id).family == "horreur")


func _adventurers(side: int, except: Dictionary) -> int:
	return boards[side].filter(func(u: Dictionary) -> bool:
		return not is_same(u, except) and CardDB.get_card(u.id).family == "aventure").size()


func _in_play(id: String) -> bool:
	return boards[0].any(func(u: Dictionary) -> bool: return u.id == id) or boards[1].any(func(u: Dictionary) -> bool: return u.id == id)


func unit_power(player: int, index: int) -> int:
	return power_of(player, boards[player][index])


## Total d'une ligne. Pour « viewer », les cartes que l'adversaire lui cache ne comptent pas encore.
func row_score(player: int, row: int, viewer := -1) -> int:
	var total := 0
	for unit: Dictionary in boards[player]:
		if unit.row != row or (viewer == 1 - player and (unit.has("hidden") or unit.has("secret"))):
			continue
		total += power_of(player, unit)
	return total


func score(player: int, viewer := -1) -> int:
	return row_score(player, FRONT, viewer) + row_score(player, BACK, viewer)


## Mulan gagnera 4 à la fin de la manche.
func mulan_waits(unit: Dictionary) -> bool:
	return _buff(unit) == "mulan" and not (unit.has("targeted") or unit.has("seen") or unit.has("frozen"))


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


## Hercule revient en main, bloqué, puis les meilleures cartes non jouées complètent. Le reste part à la défausse.
func _keep_cards(player: int) -> void:
	var p := players[player]
	var kept: Array[Dictionary] = []
	for unit: Dictionary in boards[player]:
		if _debuff(unit) == "hercule" and kept.size() < MAX_KEPT:
			kept.append({"id": unit.id, "kept": true, "blocked": true})
		else:
			_to_discard(unit.id)
	var left := p.hand.filter(func(c: Dictionary) -> bool: return CardDB.is_hero(c.id))
	left.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _keep_value(a) > _keep_value(b))
	for card: Dictionary in left:
		if kept.size() < MAX_KEPT:
			card.kept = true
			card.erase("seen")
			card.erase("blocked")
			kept.append(card)
		else:
			_to_discard(card.id)
	p.kept = kept


## Intérêt d'une carte en main, pour choisir celles qu'on garde, qu'on défausse ou que Merlin renforce.
static func _keep_value(card: Dictionary) -> float:
	var value: float = CardDB.cost(card.id) + card.get("bonus", 0) * 0.45
	if card.id in ["cthulhu", "jekyll"]:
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
