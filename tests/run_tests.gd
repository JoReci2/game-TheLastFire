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
	check(CardDB.build_deck([]).size(), 20, "paquet de base")
	check(CardDB.build_deck(["archer", "druide"]).size(), 24, "deux spécialités actives")
	check(MatchState.max_match_seconds() <= 600.0, true, "10 minutes au maximum")


func test_purchase() -> void:
	var m := MatchState.new(3)
	m.players[0].offer.assign(["nain", "humain", "champion"])
	check(m.buy(0, [0, 2]), false, "achat trop cher refusé")
	check(m.buy(0, [0, 0]), false, "même carte deux fois refusée")
	check(m.buy(0, [7]), false, "position inconnue refusée")
	check(m.buy(0, [0, 1]), true, "achat valide")
	check(m.players[0].embers, 0, "braises débitées")
	check(m.players[0].hand, ["nain", "humain", "recrue", "recrue", "recrue", "recrue"] as Array[String], "main complétée")
	check(m.buy(0, []), false, "un seul achat par manche")
	check(m.phase, MatchState.Phase.BUY, "on attend l'autre joueur")
	m.buy(1, [])
	check(m.phase, MatchState.Phase.COMBAT, "le combat commence")


func test_offer_excludes_kept() -> void:
	for s in 50:
		var m := MatchState.new(s)
		m.players[0].deck.assign(CardDB.build_deck(["pyromancien"]))
		m.players[0].kept.assign(["pyromancien", "pyromancien"])
		m._start_buy()
		check("pyromancien" in m.players[0].offer, false, "exemplaires gardés non proposés")


func test_turns() -> void:
	var m := combat(["nain", "nain"], ["humain", "humain"])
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
	m.boards[0] = [{"id": "sentinelle", "row": 0}]
	check(m.score(0), 4, "une Sentinelle seule")
	m.boards[0].append({"id": "elfe_bois", "row": 1})
	check(m.score(0), 8, "Elfe des bois sur l'autre ligne")
	m.boards[0] = [{"id": "sentinelle", "row": 0}, {"id": "elfe_bois", "row": 0}, {"id": "nain", "row": 0}]
	check(m.score(0), 8 + 4 + 8, "Sentinelle avec un Elfe des bois")
	m.boards[0] = [{"id": "etendard", "row": 0}, {"id": "etendard", "row": 0}, {"id": "champion", "row": 0}, {"id": "guerrier", "row": 0}]
	check(m.score(0), 5 + 5 + 12 + 9, "Étendards")
	m.frost = [true, false]
	check(m.score(0), 3 + 3 + 12 + 6, "gel arrondi au-dessus, avant l'Étendard")


func test_druid() -> void:
	var m := combat(["druide", "nain"], ["elfe_noir", "nain"])
	m.boards[0] = [{"id": "nain", "row": 0}]
	m.boards[1] = [{"id": "elfe_noir", "row": 0}, {"id": "elfe_noir", "row": 1}]
	m.play(0, 0, 0)
	check([m.score(0), m.score(1)], [4 + 3, 15], "le Druide gèle sa ligne dans les deux camps")


func test_burn() -> void:
	var m := combat(["pyromancien", "pyromancien", "nain"], ["recrue", "recrue", "recrue"])
	m.boards[1] = [{"id": "champion", "row": 0}, {"id": "nain", "row": 0}]
	m.play(0, 0, 0)
	check(m.boards[1], [{"id": "champion", "row": 0}], "le Pyromancien épargne le Champion")
	check(m.players[0].kills, 1, "prime comptée")
	m.boards[1] = [{"id": "champion", "row": 0}]
	m.turn = 0
	m.play(0, 0, 0)
	check(m.players[0].kills, 1, "pas de prime sans cible")


func test_income_and_streak() -> void:
	var m := combat(["espion", "nain"], ["recrue"])
	m.players[0].embers = 0
	m.players[1].embers = 0
	m.play(0, 0, 0)
	check(m.score(1), 3, "l'Espion renforce l'adversaire")
	m.pass_round(1)
	m.play(0, 0, 0)
	check(m.last_result.winner, 0, "vainqueur")
	check(m.players[0].embers, 16, "victoire + Espion")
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
	var m := combat(["nain"], ["recrue"])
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
	var m := combat(["guerrier", "elfe_bois", "humain", "nain", "recrue", "elfe_noir"], ["recrue"])
	m.play(0, 0, 0)
	m.pass_round(1)
	m.pass_round(0)
	check(m.players[0].kept, ["elfe_noir", "nain", "humain"] as Array[String], "trois cartes gardées, sans Recrue")
	m = combat(["guerrier", "recrue"], ["recrue"])
	m.play(0, 0, 0)
	m.pass_round(1)
	m.pass_round(0)
	check(m.players[0].kept, ["guerrier"] as Array[String], "le Guerrier victorieux revient")
	m.next_round()
	m.buy(0, [])
	check(m.players[0].hand.size(), 6, "la carte gardée compte dans la main")


func test_archer() -> void:
	var m := combat(["archer", "archer", "nain"], ["recrue", "recrue", "recrue"])
	m.boards[1] = [{"id": "champion", "row": 0}, {"id": "nain", "row": 0}, {"id": "recrue", "row": 1}]
	m.play(0, 0, 0)
	check(m.boards[1], [{"id": "champion", "row": 0}, {"id": "nain", "row": 0}], "l'Archer vise la plus faible")
	check([m.boards[0].size(), m.players[0].kills], [1, 1], "l'Archer reste sur le plateau")
	m.boards[1] = [{"id": "champion", "row": 0}]
	m.turn = 0
	m.play(0, 0, 0)
	check([m.boards[1].size(), m.players[0].kills], [1, 1], "le Champion résiste à l'Archer")


func test_progress() -> void:
	var path := "user://test_progression.json"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var p := Progress.new(path)
	check([p.unlocked.size(), p.pending], [0, 0], "départ sans spécialité")
	check(p.unlock("archer"), false, "rien à débloquer sans victoire")
	p.record_match(false)
	check(p.pending, 0, "une défaite ne débloque rien")
	p.record_match(true)
	check(p.unlock("humain"), false, "une race n'est pas une spécialité")
	check(p.unlock("archer"), true, "déblocage après une victoire")
	check(p.unlock("guerrier"), false, "un seul déblocage par victoire")
	var again := Progress.new(path)
	check([again.unlocked, again.played, again.won], [["archer"] as Array[String], 2, 1], "progression relue")
	for i in 30:
		again.record_match(true)
	check(again.pending, 23, "pas plus de déblocages que de spécialités")
	for bad: String in ["{oups", "[]", '{"unlocked": ["dragon", 3, "archer", "archer"], "pending": "x"}']:
		FileAccess.open(path, FileAccess.WRITE).store_string(bad)
		check(Progress.new(path).unlocked.size() <= 1, true, "fichier abîmé toléré")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func test_active_specialties() -> void:
	var path := "user://test_actives.json"
	var p := Progress.new(path)
	p.reset()
	for id: String in ["archer", "guerrier", "marchand", "druide"]:
		p.record_match(true)
		p.unlock(id)
	check(p.active, ["archer", "guerrier", "druide"] as Array[String], "deux actives par clan au plus")
	check(p.toggle("marchand"), false, "clan complet")
	check(p.toggle("rempart"), false, "spécialité verrouillée")
	p.toggle("archer")
	check(p.level, AiPlayer.Level.EASY, "niveau Facile par défaut")
	p.set_level(AiPlayer.Level.HARD)
	check(Progress.new(path).level, AiPlayer.Level.HARD, "niveau relu")
	check(p.toggle("marchand"), true, "échange de spécialité")
	check(Progress.new(path).active, ["guerrier", "druide", "marchand"] as Array[String], "choix relu")
	FileAccess.open(path, FileAccess.WRITE).store_string('{"version": 1, "unlocked": ["archer", "espion"], "pending": 1, "played": 4, "won": 3}')
	p = Progress.new(path)
	check([p.active, p.pending], [["archer", "espion"] as Array[String], 1], "sauvegarde 0.2 reprise")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var draw := RandomNumberGenerator.new()
	for s in 50:
		draw.seed = s
		var loadout := Progress.random_loadout(8, draw)
		var elves := loadout.filter(func(id: String) -> bool: return CardDB.get_card(id).race == "elfe_bois")
		check([loadout.size(), elves.size()], [8, 2], "paquet adverse valide")


## Pose une carte face à un plateau donné et renvoie [score du joueur, score adverse].
func scores_after(id: String, mine: Array, theirs: Array) -> Array:
	var m := combat([id, "recrue"], ["recrue", "recrue"])
	m.boards = [mine, theirs]
	m.play(0, 0, 0)
	return [m.score(0), m.score(1)]


func test_new_specialties() -> void:
	var nain := {"id": "nain", "row": 0}
	var humain := {"id": "humain", "row": 0}
	var bois := {"id": "elfe_bois", "row": 1}
	var hero := {"id": "champion", "row": 0}
	var p := func(id: String) -> int: return CardDB.get_card(id).power
	check(scores_after("milicien", [], []), [p.call("milicien") + 2, 0], "Milicien et sa Recrue")
	check(scores_after("chevalier", [], []), [p.call("chevalier"), 0], "Chevalier à égalité")
	check(scores_after("chevalier", [], [nain.duplicate()]), [p.call("chevalier") + 4, 8], "Chevalier mené")
	check(scores_after("capitaine", [humain.duplicate(), nain.duplicate()], []), [p.call("capitaine") + 2 + 14, 0], "Capitaine")
	check(scores_after("forgeron", [humain.duplicate(), nain.duplicate(), hero.duplicate()], []), [p.call("forgeron") + 6 + 11 + 12, 0], "Forgeron")
	check(scores_after("rempart", [bois.duplicate()], []), [p.call("rempart") + 5 + 4, 0], "Rempart seul")
	check(scores_after("rempart", [nain.duplicate()], []), [p.call("rempart") + 8, 0], "Rempart accompagné")
	check(scores_after("canonnier", [], [nain.duplicate(), hero.duplicate(), bois.duplicate()]), [p.call("canonnier"), 7 + 12 + 4], "Canonnier")
	check(scores_after("chanteuse", [bois.duplicate(), nain.duplicate()], []), [p.call("chanteuse") + 5 + 8, 0], "Chanteuse")
	check(scores_after("embusque", [], []), [p.call("embusque"), 0], "Embusqué trop tôt")
	check(scores_after("empoisonneur", [], [nain.duplicate(), hero.duplicate()]), [p.call("empoisonneur"), 5 + 12], "Empoisonneur")
	check(scores_after("empoisonneur", [], [{"id": "recrue", "row": 0}]), [p.call("empoisonneur"), 0], "puissance jamais négative")
	check(scores_after("sacrificateur", [bois.duplicate(), nain.duplicate()], []), [p.call("sacrificateur") + 8, 0], "Sacrificateur")
	check(scores_after("enjoleuse", [], [bois.duplicate(), nain.duplicate()]), [p.call("enjoleuse") + 4, 8], "Enjôleuse")
	check(scores_after("pyromancien", [], [{"id": "gardien", "row": 0}, nain.duplicate(), bois.duplicate()]), [0, p.call("gardien") + 8], "le Gardien protège sa ligne")
	check(scores_after("druide", [], [{"id": "gardien", "row": 0}, nain.duplicate()]), [ceili(p.call("druide") / 2.0), p.call("gardien") + 8], "le Gardien protège du gel")


func test_ambush_and_growth() -> void:
	var m := combat(["dryade", "embusque", "recrue"], ["recrue", "recrue"])
	m.play(0, 0, 0)
	m.pass_round(1)
	m.play(0, 0, 1)
	check(m.score(0), CardDB.get_card("dryade").power + 1 + CardDB.get_card("embusque").power + 5, "Embusqué et Dryade")


func test_economy_specialties() -> void:
	var m := combat(["marchand", "semeuse", "recrue"], ["voleur", "recrue"])
	m.players[0].embers = 0
	m.players[1].embers = 0
	m.play(0, 0, 0)
	m.play(1, 0, 0)
	m.play(0, 0, 0)
	m.pass_round(1)
	m.pass_round(0)
	check(m.last_result.winner, 0, "manche gagnée")
	check([m.players[0].embers, m.players[1].embers], [12 + 2 - 2, 8 + 2], "Marchand et Voleur")
	check(m.players[0].kept, ["elfe_bois"] as Array[String], "Semeuse")


## Des matchs entiers entre deux adversaires automatiques, pour détecter blocages et incohérences.
func test_full_matches() -> void:
	var lengths := {}
	var plays := 0
	var rounds := 0
	for s in 200:
		var level := s % 9
		var draw := RandomNumberGenerator.new()
		draw.seed = s
		var m := MatchState.new(s, [Progress.random_loadout(level, draw), Progress.random_loadout(level, draw)])
		var ais := [AiPlayer.new(0, s, s % 3), AiPlayer.new(1, s + 1000, (s / 3) % 3)]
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
