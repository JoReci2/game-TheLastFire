extends RefCounted
## Imite un joueur occasionnel, pour régler la difficulté : il dépense tout en commençant par les
## cartes les plus chères, joue ses plus fortes d'abord et passe quand il mène largement.

var me: int


func _init(player: int) -> void:
	me = player


## Il retire la pièce la plus chère.
func choose_ban(_state: MatchState) -> String:
	return CardDB.QUEEN


func choose_purchase(state: MatchState) -> Array[int]:
	var picks: Array[int] = []
	var offer := state.players[me].offer
	var order := range(offer.size())
	order.sort_custom(func(a: int, b: int) -> bool: return CardDB.cost(offer[a]) > CardDB.cost(offer[b]))
	for i: int in order:
		if state.can_buy(me, picks + [i]):
			picks.append(i)
	return picks


func choose_action(state: MatchState) -> Dictionary:
	if state.attacker != 0:
		return {"prey": _choose_prey(state)}
	var foe := state.players[1 - me]
	var hand := state.players[me].hand
	var lead := state.score(me) - state.score(1 - me)
	var best := -1
	for i in hand.size():
		if state.can_play(me, i) and (best < 0 or CardDB.force(hand[i].id) > CardDB.force(hand[best].id)):
			best = i
	if best < 0 or (state.can_pass(me) and ((foe.passed and lead > 0) or lead >= 15)):
		return {"pass": true}
	var row := MatchState.BACK if hand[best].id in [CardDB.KING, CardDB.BISHOP] else MatchState.FRONT
	return {"index": best, "row": row}


## Il attaque la plus forte carte qu'il peut éliminer, sinon la plus forte.
func _choose_prey(state: MatchState) -> int:
	var mine: int = _power(state, state.attacker)
	var list := state.preys(me)
	list.sort_custom(func(a: int, b: int) -> bool: return _power(state, a) > _power(state, b))
	var easy := list.filter(func(uid: int) -> bool: return _power(state, uid) <= mine)
	return list[0] if easy.is_empty() else easy[0]


static func _power(state: MatchState, uid: int) -> int:
	var found := state._find(uid)
	return state.power_of(found.side, found.unit)
