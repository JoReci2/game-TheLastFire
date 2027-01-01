extends SceneTree
## Équilibre des règles entre deux ordinateurs de même niveau, ou de niveaux différents.
## godot --headless -s res://tests/balance.gd -- <matchs> <niveau 0-3> [première graine] [niveau de l'autre joueur]
## Affiche les victoires de celui qui commence, et du joueur privé de chaque type de pièce : tout doit rester proche de 50 %.

const Runner := preload("res://tests/match_runner.gd")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var count := int(args[0]) if args.size() > 0 else 500
	var level := int(args[1]) if args.size() > 1 else 2
	var first_seed := int(args[2]) if args.size() > 2 else 0
	var other := int(args[3]) if args.size() > 3 else level
	var wins := 0
	var starts := 0
	var rounds := 0
	var mates := 0
	var without := {}
	for s in range(first_seed, first_seed + count):
		var m := MatchState.new(s)
		var starter := m.starter
		var ais := [AiPlayer.new(0, s, level), AiPlayer.new(1, s + 100000, other)]
		while m.phase != MatchState.Phase.OVER:
			match m.phase:
				MatchState.Phase.BAN:
					for i in 2:
						m.ban(i, ais[i].choose_ban(m))
				MatchState.Phase.BUY:
					for i in 2:
						m.buy(i, ais[i].choose_purchase(m))
				MatchState.Phase.COMBAT:
					Runner.act(m, ais[m.turn])
				MatchState.Phase.RESULT:
					m.next_round()
			if m.phase in [MatchState.Phase.RESULT, MatchState.Phase.OVER]:
				rounds += 1
				mates += 1 if m.last_result.mate else 0
		var winner: int = m.last_result.winner
		wins += 1 if winner == 0 else 0
		starts += 1 if winner == starter else 0
		if m.players[0].removed != m.players[1].removed:
			for i in 2:
				var tally: Array = without.get_or_add(m.players[i].removed, [0, 0])
				tally[0] += 1
				tally[1] += 1 if winner == i else 0
	print("%s contre %s : %.1f %% pour le premier. Celui qui commence gagne %.1f %%. %.1f manches par match, %.0f %% finies par un mat." % [
		AiPlayer.LEVELS[level].name, AiPlayer.LEVELS[other].name, 100.0 * wins / count, 100.0 * starts / count, float(rounds) / count, 100.0 * mates / rounds])
	for id: String in without:
		print("  privé de %-9s : %.0f %% de victoires (%d matchs)" % [id, 100.0 * without[id][1] / without[id][0], without[id][0]])
	quit()
