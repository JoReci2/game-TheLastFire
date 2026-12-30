extends RefCounted
## Fait jouer un match entier à deux joueurs automatiques.


## Renvoie false si une règle a refusé un coup ou si le match ne finit pas.
static func play(m: MatchState, sides: Array) -> bool:
	for step in 800:
		var ok := true
		match m.phase:
			MatchState.Phase.BAN:
				for i in 2:
					ok = m.ban(i, sides[i].choose_bans(m)) and ok
			MatchState.Phase.BUY:
				for i in 2:
					ok = m.buy(i, sides[i].choose_purchase(m)) and ok
			MatchState.Phase.COMBAT:
				ok = act(m, sides[m.turn])
			MatchState.Phase.RESULT:
				m.next_round()
			MatchState.Phase.OVER:
				return true
		if not ok:
			return false
	return false


static func act(m: MatchState, side: RefCounted) -> bool:
	if not m.guess.is_empty():
		return m.guess_force(m.turn, side.choose_guess(m))
	var a: Dictionary = side.choose_action(m)
	return m.pass_round(m.turn) if a.has("pass") else m.play(m.turn, a.index, a.row, a.choice)
