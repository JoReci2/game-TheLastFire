extends SceneTree
## Équilibre entre l'Alliance et l'Ombre, entre deux ordinateurs.
## godot --headless -s res://tests/balance.gd -- <matchs> <niveau 0-2> [cartes retirées d'office, séparées par des virgules]
## Sans carte imposée, chaque ordinateur choisit ses éliminations ; « hasard » les tire au sort ; « detail » les tire
## au sort et affiche le taux de victoire de chaque deck selon la carte retirée.

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var count := int(args[0]) if args.size() > 0 else 500
	var level := int(args[1]) if args.size() > 1 else 2
	var mode := args[2] if args.size() > 2 else ""
	var forced: Array = mode.split(",") if mode not in ["", "hasard", "detail"] else []
	var draw := RandomNumberGenerator.new()
	draw.seed = 7
	var wins := 0
	var first := 0
	var without := {}
	for s in count:
		var m := MatchState.new(s)
		var ais := [AiPlayer.new(0, s, level), AiPlayer.new(1, s + 100000, level)]
		for i in 2:
			var pool := CardDB.deck_cards(m.players[1 - i].deck_id)
			var bans: Array = forced.filter(func(id: String) -> bool: return id in pool)
			if mode in ["hasard", "detail"]:
				while bans.size() < CardDB.MAX_BANS:
					bans.append(pool.pop_at(draw.randi_range(0, pool.size() - 1)))
			elif bans.is_empty():
				bans = ais[i].choose_bans(m)
			m.ban(i, bans)
		var first_winner := -1
		while m.phase != MatchState.Phase.OVER:
			match m.phase:
				MatchState.Phase.BUY:
					for i in 2:
						m.buy(i, ais[i].choose_purchase(m))
				MatchState.Phase.COMBAT:
					var a: Dictionary = ais[m.turn].choose_action(m)
					if a.has("pass"):
						m.pass_round(m.turn)
					else:
						m.play(m.turn, a.index, a.row)
				MatchState.Phase.RESULT:
					m.next_round()
			if first_winner < 0 and not m.last_result.is_empty():
				first_winner = m.last_result.winner
		var winner: int = m.last_result.winner
		wins += 1 if winner == 0 else 0
		first += 1 if winner == first_winner else 0
		for i in 2:
			for id in m.players[i].removed:
				var tally: Array = without.get_or_add(id, [0, 0])
				tally[0] += 1
				tally[1] += 1 if winner == i else 0
	print("%s %s : l'Alliance gagne %.1f %%   (vainqueur de la manche 1 : %.0f %%)" % [AiPlayer.LEVELS[level].name, mode, 100.0 * wins / count, 100.0 * first / count])
	if mode == "detail":
		for deck: String in CardDB.DECKS:
			for id in CardDB.deck_cards(deck):
				print("  %s sans %-14s %.0f %%" % [CardDB.DECKS[deck].name, id, 100.0 * without[id][1] / without[id][0]])
	quit()
