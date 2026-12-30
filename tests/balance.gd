extends SceneTree
## Mesure l'équilibre : un joueur avec des spécialités contre un joueur sans aucune.
## godot --headless -s res://tests/balance.gd -- <matchs> <spécialités séparées par des virgules | niveau 0-8> [...]

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var count := int(args[0]) if args.size() > 0 else 500
	for what in args.slice(1):
		var draw := RandomNumberGenerator.new()
		draw.seed = 7
		var wins := 0
		var first := 0
		for s in count:
			var extra: Array[String] = []
			extra.assign(what.split(","))
			if what.is_valid_int():
				extra = Progress.random_loadout(int(what), draw)
			var m := MatchState.new(s, [[], extra])
			var ais := [AiPlayer.new(0, s), AiPlayer.new(1, s + 100000)]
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
			var winner: int = 1 if m.players[1].wins >= MatchState.WINS_NEEDED else 0
			wins += winner
			first += 1 if winner == first_winner else 0
		print("%-12s gagne %.1f %%   (vainqueur de la manche 1 : %.0f %%)" % [what, 100.0 * wins / count, 100.0 * first / count])
	quit()
