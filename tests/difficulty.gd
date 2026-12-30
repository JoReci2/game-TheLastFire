extends SceneTree
## Taux de victoire d'un joueur occasionnel contre chaque niveau.
## godot --headless -s res://tests/difficulty.gd -- <matchs> <niveau 0-2> <spécialités de chaque côté 0-8>

const Casual := preload("res://tests/casual_player.gd")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var count := int(args[0])
	var draw := RandomNumberGenerator.new()
	draw.seed = 11
	var wins := 0
	for s in count:
		var m := MatchState.new(s, [Progress.random_loadout(int(args[2]), draw), Progress.random_loadout(int(args[2]), draw)])
		var sides := [Casual.new(0), AiPlayer.new(1, s, int(args[1]))]
		while m.phase != MatchState.Phase.OVER:
			match m.phase:
				MatchState.Phase.BUY:
					for i in 2:
						m.buy(i, sides[i].choose_purchase(m))
				MatchState.Phase.COMBAT:
					var a: Dictionary = sides[m.turn].choose_action(m)
					if a.has("pass"):
						m.pass_round(m.turn)
					else:
						m.play(m.turn, a.index, a.row)
				MatchState.Phase.RESULT:
					m.next_round()
		wins += 1 if m.players[0].wins >= MatchState.WINS_NEEDED else 0
	print("%s, %s spécialités : le joueur occasionnel gagne %.0f %%" % [AiPlayer.LEVELS[int(args[1])].name, args[2], 100.0 * wins / count])
	quit()
