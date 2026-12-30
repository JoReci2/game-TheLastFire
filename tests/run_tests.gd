extends SceneTree
## Tests des règles : godot --headless -s res://tests/run_tests.gd

var failures := 0
var checks := 0


func _initialize() -> void:
	for method in get_method_list():
		if method.name.begins_with("test_"):
			call(method.name)
	print("%d vérifications, %d échec(s)" % [checks, failures])
	quit(1 if failures > 0 else 0)


func check(actual: Variant, expected: Variant, label: String) -> void:
	checks += 1
	if actual != expected:
		failures += 1
		printerr("ÉCHEC %s : attendu %s, obtenu %s" % [label, expected, actual])


## Prépare un combat avec des mains imposées ; le joueur 0 commence.
func combat(a: Array, b: Array) -> MatchState:
	var m := MatchState.new(1)
	m.starter = 0
	m.buy(0, [])
	m.buy(1, [])
	m.players[0].hand.assign(a)
	m.players[1].hand.assign(b)
	return m


func test_deck_and_duration() -> void:
	check(CardDB.starter_deck().size(), 20, "paquet de 20 cartes")
	check(MatchState.max_match_seconds() <= 600.0, true, "10 minutes au maximum")


func test_purchase() -> void:
	var m := MatchState.new(3)
	m.players[0].offer.assign(["garde", "lancier", "champion"])
	check(m.buy(0, [0, 2]), false, "achat trop cher refusé")
	check(m.buy(0, [0, 0]), false, "même carte deux fois refusée")
	check(m.buy(0, [7]), false, "position inconnue refusée")
	check(m.buy(0, [0, 1]), true, "achat valide")
	check(m.players[0].embers, 0, "braises débitées")
	check(m.players[0].hand, ["garde", "lancier", "recrue", "recrue", "recrue", "recrue"] as Array[String], "main complétée")
	check(m.buy(0, []), false, "un seul achat par manche")
	check(m.phase, MatchState.Phase.BUY, "on attend l'autre joueur")
	m.buy(1, [])
	check(m.phase, MatchState.Phase.COMBAT, "le combat commence")


func test_offer_excludes_kept() -> void:
	for s in 50:
		var m := MatchState.new(s)
		m.players[0].kept.assign(["brasier"])
		m._start_buy()
		check("brasier" in m.players[0].offer, false, "carte unique gardée non proposée")


func test_turns() -> void:
	var m := combat(["garde", "garde"], ["lancier", "lancier"])
	check(m.play(1, 0, 0), false, "pas son tour")
	check(m.play(0, 5, 0), false, "carte absente")
	check(m.play(0, 0, 2), false, "ligne inconnue")
	check(m.play(0, 0, 0), true, "coup valide")
	check(m.turn, 1, "au tour de l'autre")
	m.pass_round(1)
	check(m.turn, 0, "l'autre continue après un passe")
	m.play(0, 0, 0)
	check(m.phase, MatchState.Phase.RESULT, "main vide = passe automatique")


func test_bond_banner_frost() -> void:
	var m := combat([], [])
	m.boards[0] = [{"id": "freres", "row": 0}]
	check(m.score(0), 4, "un Frère seul")
	m.boards[0].append({"id": "freres", "row": 1})
	check(m.score(0), 8, "Frères sur deux lignes")
	m.boards[0] = [{"id": "freres", "row": 0}, {"id": "freres", "row": 0}, {"id": "freres", "row": 0}]
	check(m.score(0), 24, "trois Frères")
	m.boards[0] = [{"id": "etendard", "row": 0}, {"id": "etendard", "row": 0}, {"id": "champion", "row": 0}, {"id": "veteran", "row": 0}]
	check(m.score(0), 6 + 6 + 12 + 9, "Étendards")
	m.frost = [true, false]
	check(m.score(0), 4 + 4 + 12 + 6, "Givre arrondi au-dessus, avant l'Étendard")


func test_frost_hits_both() -> void:
	var m := combat(["givre", "garde"], ["colosse", "garde"])
	m.boards[0] = [{"id": "garde", "row": 0}]
	m.boards[1] = [{"id": "colosse", "row": 0}, {"id": "colosse", "row": 1}]
	m.play(0, 0, 0)
	check([m.score(0), m.score(1)], [4, 15], "Givre dans les deux camps")


func test_burn() -> void:
	var m := combat(["brasier", "brasier", "garde"], ["recrue", "recrue", "recrue"])
	m.boards[1] = [{"id": "champion", "row": 0}, {"id": "garde", "row": 0}]
	m.play(0, 0, 0)
	check(m.boards[1], [{"id": "champion", "row": 0}], "le Brasier épargne le Champion")
	check(m.players[0].kills, 1, "prime comptée")
	m.boards[1] = [{"id": "champion", "row": 0}]
	m.turn = 0
	m.play(0, 0, 0)
	check(m.players[0].kills, 1, "pas de prime sans cible")


func test_income_and_streak() -> void:
	var m := combat(["contrebandier", "garde"], ["recrue"])
	m.players[0].embers = 0
	m.players[1].embers = 0
	m.play(0, 0, 0)
	check(m.score(1), 5, "le Contrebandier renforce l'adversaire")
	m.pass_round(1)
	m.play(0, 0, 0)
	check(m.last_result.winner, 0, "vainqueur")
	check(m.players[0].embers, 16, "victoire + Contrebandier")
	check(m.players[1].embers, 8, "première défaite")
	m.next_round()
	check(m.starter, 0, "le vainqueur commence")
	m.buy(0, [])
	m.buy(1, [])
	m.play(0, 0, 0)
	m.pass_round(1)
	m.pass_round(0)
	check(m.players[1].embers, 18, "deuxième défaite de suite")


func test_ember_cap() -> void:
	var m := combat(["garde"], ["recrue"])
	m.players[0].embers = 25
	m.play(0, 0, 0)
	m.pass_round(1)
	check(m.players[0].embers, 30, "réserve plafonnée")


func test_tie_breakers() -> void:
	var m := combat(["recrue"], ["recrue"])
	m.players[0].spent = 4
	m.players[1].spent = 2
	m.play(0, 0, 0)
	m.play(1, 0, 0)
	check(m.last_result.winner, 1, "égalité : le moins dépensier")
	m = combat(["recrue", "recrue"], ["recrue", "recrue"])
	m.play(0, 0, 0)
	m.play(1, 0, 0)
	m.pass_round(0)
	m.pass_round(1)
	check(m.last_result.winner, 0, "égalité : le premier à passer")


func test_kept_cards() -> void:
	var m := combat(["veteran", "eclaireur", "lancier", "garde", "recrue", "colosse"], ["recrue"])
	m.play(0, 0, 0)
	m.pass_round(1)
	m.pass_round(0)
	check(m.players[0].kept, ["colosse", "garde", "lancier"] as Array[String], "trois cartes gardées, sans Recrue")
	m = combat(["veteran", "recrue"], ["recrue"])
	m.play(0, 0, 0)
	m.pass_round(1)
	m.pass_round(0)
	check(m.players[0].kept, ["veteran"] as Array[String], "le Vétéran victorieux revient")
	m.next_round()
	m.buy(0, [])
	check(m.players[0].hand.size(), 6, "la carte gardée compte dans la main")


## Des matchs entiers entre deux adversaires automatiques, pour détecter blocages et incohérences.
func test_full_matches() -> void:
	var lengths := {}
	var plays := 0
	var rounds := 0
	for s in 200:
		var m := MatchState.new(s)
		var ais := [AiPlayer.new(0, s), AiPlayer.new(1, s + 1000)]
		var steps := 0
		while m.phase != MatchState.Phase.OVER and steps < 500:
			steps += 1
			match m.phase:
				MatchState.Phase.BUY:
					for i in 2:
						if not m.buy(i, ais[i].choose_purchase(m)):
							check(false, true, "achat de l'IA refusé")
				MatchState.Phase.COMBAT:
					var t := m.turn
					var a: Dictionary = ais[t].choose_action(m)
					var ok: bool = m.pass_round(t) if a.has("pass") else m.play(t, a.index, a.row)
					plays += 0 if a.has("pass") else 1
					if not ok:
						check(false, true, "coup de l'IA refusé")
						break
				MatchState.Phase.RESULT:
					m.next_round()
		check(m.phase, MatchState.Phase.OVER, "match %d terminé" % s)
		check(m.round_number <= 5, true, "5 manches au plus")
		rounds += m.round_number
		lengths[m.round_number] = lengths.get(m.round_number, 0) + 1
	print("200 matchs IA contre IA : manches %s, %.1f cartes par manche" % [lengths, float(plays) / rounds])
