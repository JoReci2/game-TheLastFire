extends RefCounted
## Imite un joueur occasionnel, pour régler la difficulté : il dépense tout en commençant par les
## cartes les plus chères, joue ses plus fortes d'abord et passe quand il mène largement.

var me: int


func _init(player: int) -> void:
	me = player


## Il retire les deux cartes les plus chères.
func choose_bans(state: MatchState) -> Array[String]:
	var cards := CardDB.deck_cards(state.players[1 - me].deck_id)
	cards.sort_custom(func(a: String, b: String) -> bool: return CardDB.cost(a) > CardDB.cost(b))
	return cards.slice(0, CardDB.MAX_BANS)


func choose_purchase(state: MatchState) -> Array[int]:
	var picks: Array[int] = []
	for i in range(state.players[me].offer.size() - 1, -1, -1):
		if state.can_buy(me, picks + [i]):
			picks.append(i)
	return picks


func choose_action(state: MatchState) -> Dictionary:
	if state.attacker != 0:
		return {"prey": _choose_prey(state)}
	var foe := state.players[1 - me]
	var hand := state.players[me].hand
	var lead := state.score(me, me) - state.score(1 - me, me)
	var best := -1
	for i in hand.size():
		if state.can_play(me, i) and (best < 0 or CardDB.force(hand[i]) > CardDB.force(hand[best])):
			best = i
	if best < 0 or (state.can_pass(me) and ((foe.passed and lead > 0) or lead >= 15)):
		return {"pass": true}
	var row := MatchState.BACK if CardDB.is_support(hand[best].id) else MatchState.FRONT
	var choices := state.options(me, best, row)
	return {"index": best, "row": row, "choice": null if choices.is_empty() else choices.back()}


## Il attaque la plus forte carte qu'il peut éliminer, sinon la plus forte.
func _choose_prey(state: MatchState) -> int:
	var mine: int = state._found_power(state.attacker)
	var list := state.preys(me)
	list.sort_custom(func(a: int, b: int) -> bool: return state._found_power(a) > state._found_power(b))
	var easy := list.filter(func(uid: int) -> bool: return state._found_power(uid) <= mine)
	return list[0] if easy.is_empty() else easy[0]
