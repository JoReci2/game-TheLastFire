extends RefCounted
## Imite un joueur occasionnel, pour régler la difficulté : il dépense tout en commençant par les
## cartes les plus chères, joue ses plus fortes d'abord et passe quand il mène largement.

var me: int


func _init(player: int) -> void:
	me = player


func choose_purchase(state: MatchState) -> Array[int]:
	var picks: Array[int] = []
	for i in range(state.players[me].offer.size() - 1, -1, -1):
		if state.can_buy(me, picks + [i]):
			picks.append(i)
	return picks


func choose_action(state: MatchState) -> Dictionary:
	var foe := state.players[1 - me]
	var hand := state.players[me].hand
	var lead := state.score(me) - state.score(1 - me)
	if (foe.passed and lead > 0) or lead >= 15:
		return {"pass": true}
	var best := 0
	for i in hand.size():
		if CardDB.get_card(hand[i]).power > CardDB.get_card(hand[best]).power:
			best = i
	return {"index": best, "row": MatchState.FRONT}
