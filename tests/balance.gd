extends SceneTree
## Équilibre entre l'Alliance et l'Ombre, entre deux ordinateurs.
## godot --headless -s res://tests/balance.gd -- <matchs> <niveau 0-2> [detail] [première graine]
## « detail » affiche pour chaque carte combien de fois elle est jouée et l'effet mesuré sur la manche : le taux de
## manches gagnées par son camp quand il la joue, comparé au taux moyen de ce camp.

const Runner := preload("res://tests/match_runner.gd")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var count := int(args[0]) if args.size() > 0 else 500
	var level := int(args[1]) if args.size() > 1 else 2
	var detail := args.size() > 2 and args[2] == "detail"
	var first_seed := int(args[3]) if args.size() > 3 else 0
	var wins := 0
	var snowball := 0
	var rounds := 0
	var round_wins := 0
	var stats := {}
	for s in range(first_seed, first_seed + count):
		var m := MatchState.new(s)
		var ais := [AiPlayer.new(0, s, level), AiPlayer.new(1, s + 100000, level)]
		var first_winner := -1
		var used := [{}, {}]
		while m.phase != MatchState.Phase.OVER:
			match m.phase:
				MatchState.Phase.BAN:
					for i in 2:
						m.ban(i, ais[i].choose_bans(m))
				MatchState.Phase.BUY:
					for i in 2:
						m.buy(i, ais[i].choose_purchase(m))
				MatchState.Phase.COMBAT:
					var side := m.turn
					var hand := m.players[side].hand.duplicate()
					Runner.act(m, ais[side])
					for card: Dictionary in hand:
						if not m.players[side].hand.any(func(c: Dictionary) -> bool: return is_same(c, card)) and m.phase == MatchState.Phase.COMBAT:
							used[side][card.id] = true
				MatchState.Phase.RESULT:
					m.next_round()
			if m.phase in [MatchState.Phase.RESULT, MatchState.Phase.OVER]:
				var winner: int = m.last_result.winner
				first_winner = winner if first_winner < 0 else first_winner
				rounds += 1
				round_wins += 1 if winner == 0 else 0
				for i in 2:
					for id: String in used[i]:
						if id in m.players[i].deck:
							var tally: Array = stats.get_or_add(id, [0, 0])
							tally[0] += 1
							tally[1] += 1 if winner == i else 0
				used = [{}, {}]
		wins += 1 if m.last_result.winner == 0 else 0
		snowball += 1 if m.last_result.winner == first_winner else 0
	print("%s : l'Alliance gagne %.1f %%   (vainqueur de la manche 1 : %.0f %%, %.1f manches par match)" % [
		AiPlayer.LEVELS[level].name, 100.0 * wins / count, 100.0 * snowball / count, float(rounds) / count])
	if detail:
		for deck: String in CardDB.DECKS:
			var average := 100.0 * round_wins / rounds
			if deck == CardDB.SHADOW:
				average = 100 - average
			var ids := CardDB.deck_cards(deck).filter(func(id: String) -> bool: return stats.has(id))
			ids.sort_custom(func(a: String, b: String) -> bool: return float(stats[a][1]) / stats[a][0] > float(stats[b][1]) / stats[b][0])
			for id: String in ids:
				print("  %-13s coût %d  jouée %5d fois  %+.0f points" % [id, CardDB.cost(id), stats[id][0], 100.0 * stats[id][1] / stats[id][0] - average])
	quit()
