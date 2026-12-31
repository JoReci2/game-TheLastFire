extends SceneTree
## Tests des règles : godot --headless -s res://tests/run_tests.gd

const Runner := preload("res://tests/match_runner.gd")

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


## Prépare un combat avec des mains imposées (identifiants ou cartes complètes) ; le joueur 0 (Alliance) commence.
func combat(a: Array, b: Array) -> MatchState:
	var m := MatchState.new(1)
	m.ban(0, [])
	m.ban(1, [])
	m.starter = 0
	m.buy(0, [])
	m.buy(1, [])
	var hands := [a, b]
	for i in 2:
		m.players[i].hand.assign(hands[i].map(func(c: Variant) -> Dictionary: return c if c is Dictionary else {"id": c}))
	return m


## Ajoute une carte en jeu sans déclencher son effet.
func put(m: MatchState, side: int, id: String, row := 0, extra := {}) -> Dictionary:
	var unit := {"uid": m._uid(), "id": id, "row": row}
	unit.merge(extra)
	m.boards[side].append(unit)
	return unit


## Pose une carte pour le joueur 0 ou 1, qui a encore une Recrue en main, comme son adversaire.
func duel(side: int, id: String, mine: Array, theirs: Array, target := -1, card := {}, row := 0) -> MatchState:
	var hand := [card.merged({"id": id}), CardDB.RECRUIT]
	var m := combat(hand if side == 0 else ["recrue"], hand if side == 1 else ["recrue"])
	m.plays = 1
	for other: String in mine:
		put(m, side, other)
	for other: String in theirs:
		put(m, 1 - side, other)
	m.turn = side
	var all: Array = (m.boards[side] + m.boards[1 - side]).map(func(u: Dictionary) -> int: return u.uid)
	check(m.play(side, 0, row, all[target] if target >= 0 else null), true, "%s se joue" % id)
	return m


## Les Forces en jeu : [camp qui joue, camp adverse].
func forces(m: MatchState, side: int) -> Array:
	return [side, 1 - side].map(func(s: int) -> Array:
		return m.boards[s].map(func(u: Dictionary) -> int: return m.power_of(s, u)))


func test_deck_and_duration() -> void:
	var seen := {}
	for id: String in CardDB.DECKS:
		check(CardDB.deck_cards(id).size(), 20, "20 héros par deck")
		for card in CardDB.deck_cards(id):
			seen[card] = true
	check(seen.size(), 40, "40 héros différents")
	check(seen.size() + 2, CardDB.CARDS.size(), "toutes les cartes servent")
	check(MatchState.max_match_seconds() <= 600.0, true, "10 minutes au maximum")


func test_purchase() -> void:
	var m := MatchState.new(3)
	m.ban(0, [])
	m.ban(1, [])
	m.players[0].embers = 5
	m.players[0].offer.assign(["golem", "lupin", "hercule"])
	check(m.buy(0, [0, 2]), false, "achat trop cher refusé")
	check(m.buy(0, [0, 0]), false, "même carte deux fois refusée")
	check(m.buy(0, [7]), false, "position inconnue refusée")
	check(m.buy(0, [0, 1]), true, "achat valide")
	check(m.players[0].embers, 5 - CardDB.cost("golem") - CardDB.cost("lupin"), "braises débitées")
	check(m.players[0].hand.map(func(c: Dictionary) -> String: return c.id), ["golem", "lupin", "recrue", "recrue", "recrue", "recrue"], "main complétée")
	check(m.buy(0, []), false, "un seul achat par manche")
	check(m.phase, MatchState.Phase.BUY, "on attend l'autre joueur")
	m.buy(1, [])
	check(m.phase, MatchState.Phase.COMBAT, "le combat commence")


func test_offer_excludes_kept() -> void:
	for s in 50:
		var m := MatchState.new(s)
		m.players[0].kept.assign([{"id": "golem"}, {"id": "arthur"}])
		m._start_buy()
		check("golem" in m.players[0].offer or "arthur" in m.players[0].offer, false, "cartes gardées non proposées")


func test_turns() -> void:
	var m := combat(["golem", "golem"], ["recrue", "recrue"])
	check(m.play(1, 0, 0), false, "pas son tour")
	check(m.play(0, 5, 0), false, "carte absente")
	check(m.play(0, 0, 2), false, "ligne inconnue")
	check(m.play(0, 0, 0, 3), false, "choix inutile refusé")
	check(m.play(0, 0, 1), true, "coup valide")
	check(m.row_score(0, 1), 8, "la carte est sur sa ligne")
	check(m.turn, 1, "au tour de l'autre")
	m.pass_round(1)
	check(m.turn, 0, "l'autre continue après un passe")
	m.play(0, 0, 0)
	check(m.phase, MatchState.Phase.RESULT, "main vide = passe automatique")


func test_choice_is_required() -> void:
	var m := combat(["recrue"], ["dracula", "recrue"])
	var victim := put(m, 0, "arthur")
	m.turn = 1
	check(m.play(1, 0, 0), false, "cible obligatoire")
	check(m.play(1, 0, 0, 999), false, "cible inconnue refusée")
	check(m.play(1, 0, 0, victim.uid), true, "cible valide")


func test_income_streak_and_ties() -> void:
	var m := combat(["golem"], ["recrue"])
	m.players[0].embers = 25
	m.players[1].embers = 0
	m.play(0, 0, 0)
	m.pass_round(1)
	check([m.last_result.winner, m.players[0].embers, m.players[1].embers], [0, 30, 8], "victoire plafonnée, première défaite")
	m.next_round()
	check(m.starter, 0, "le vainqueur commence")
	m.buy(0, [])
	m.buy(1, [])
	m.play(0, 0, 0)
	m.pass_round(1)
	m.pass_round(0)
	check(m.players[1].embers, 18, "deuxième défaite de suite")
	m = combat(["recrue"], ["recrue"])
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


func test_kept_and_discard() -> void:
	var m := combat(["golem", "holmes", "mulan", "arthur", "robin", "recrue"], ["recrue"])
	m.play(0, 0, 0)
	m.pass_round(1)
	m.pass_round(0)
	check(m.players[0].kept.size(), 3, "trois cartes gardées, sans Recrue")
	check(m.players[0].kept.all(func(c: Dictionary) -> bool: return c.has("kept") and c.id != "holmes"), true, "les plus chères, marquées gardées")
	check(m.players[0].discard, ["golem", "holmes"] as Array[String], "le reste part à la défausse")
	m.next_round()
	m.players[0].embers = 30
	m.players[0].offer.assign(["golem"])
	m.buy(0, [0])
	check([m.players[0].hand.size(), m.players[0].discard], [6, ["holmes"] as Array[String]], "une carte rachetée quitte la défausse")


func test_bans() -> void:
	var m := MatchState.new(1)
	check(m.buy(0, []), false, "pas d'achat avant l'élimination")
	check(m.ban(0, ["golem"]), false, "on ne retire pas ses propres cartes")
	check(m.ban(0, ["loki", "loki"]), false, "même carte deux fois refusée")
	check(m.ban(0, ["loki", "reine", "silver"]), false, "deux cartes au plus")
	check(m.ban(0, ["loki", "reine"]), true, "élimination valide")
	check(m.ban(0, []), false, "une seule élimination")
	check([m.phase, m.players[1].deck.size()], [MatchState.Phase.BAN, 20], "on attend l'autre joueur")
	check(m.ban(1, ["golem"]), true, "une seule carte retirée")
	check(m.phase, MatchState.Phase.BUY, "l'achat commence")
	check([m.players[0].deck.size(), m.players[1].deck.size()], [19, 18], "cartes retirées")
	for i in 20:
		m._start_buy()
		check("loki" in m.players[1].offer or "golem" in m.players[0].offer, false, "carte retirée jamais proposée")
	for id: String in CardDB.DECKS:
		for level: int in AiPlayer.LEVELS:
			var n := MatchState.new(1, [id, CardDB.other_deck(id)])
			check(n.can_ban(0, AiPlayer.new(0, 3, level).choose_bans(n)), true, "élimination de l'IA valide")


func test_progress() -> void:
	var path := "user://test_progression.json"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var p := Progress.new(path)
	check(p.level, AiPlayer.Level.EASY, "réglages de départ")
	p.record_match(false)
	p.record_match(true)
	p.set_level(AiPlayer.Level.HARD)
	var again := Progress.new(path)
	check([again.level, again.played, again.won], [AiPlayer.Level.HARD, 2, 1], "réglages relus")
	check([again.music, again.effects, again.muted], [6, 8, false], "volumes de départ")
	again.set_sound(0, 12, true)
	again = Progress.new(path)
	check([again.music, again.effects, again.muted], [0, 10, true], "volumes conservés et bornés")
	FileAccess.open(path, FileAccess.WRITE).store_string('{"version": 2, "level": 1, "unlocked": ["archer"], "active": ["archer"], "pending": 1, "played": 4, "won": 3}')
	p = Progress.new(path)
	check([p.music, p.effects, p.muted], [6, 8, false], "ancien fichier sans volumes")
	check([p.level, p.played, p.won], [AiPlayer.Level.NORMAL, 4, 3], "sauvegarde 0.4 reprise")
	for bad: String in ["{oups", "[]", '{"level": "x", "won": []}']:
		FileAccess.open(path, FileAccess.WRITE).store_string(bad)
		check(Progress.new(path).level, AiPlayer.Level.EASY, "fichier abîmé toléré")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


# --- Horreur -----------------------------------------------------------------------

func test_horror() -> void:
	check(forces(duel(1, "dracula", [], ["golem", "arthur"], 1), 1), [[7], [8, 3]], "Dracula vole 2")
	var m := combat(["recrue"], ["dracula", "recrue"])
	m.turn = 1
	m.play(1, 0, 0)
	check(m.score(1), 2, "Dracula joué en premier")
	check(forces(duel(0, "van_helsing", [], ["dracula"]), 0)[0], [8], "Van Helsing face à l'Horreur")
	check(forces(duel(0, "van_helsing", [], ["loki"]), 0)[0], [3], "Van Helsing sans Horreur")
	m = duel(1, "creature", [], [])
	check(m.score(1), 4, "la Créature sans défausse")
	m.players[1].discard.assign(["loki", "reine", "silver", "milady", "dorian"])
	check(m.score(1), 8, "la Créature plafonne à +4")
	check(forces(duel(1, "jekyll", ["loki"], []), 1)[0], [4, 3], "Jekyll")
	check(forces(duel(1, "jekyll", ["loki"], [], -1, {"kept": true}), 1)[0], [2, 9], "Hyde blesse sa ligne")
	check(forces(duel(1, "jekyll", ["loki"], [], -1, {"kept": true}, 1), 1)[0], [4, 9], "Hyde épargne l'autre ligne")
	check(forces(duel(1, "carmilla", [], ["hercule", "recrue"], 0), 1)[0], [6], "Carmilla copie Hercule")
	check(forces(duel(1, "carmilla", ["loki"], ["quichotte"], 1), 1)[0], [4, 2], "Carmilla copie un malus")
	check(forces(duel(1, "fantome", ["loki"], []), 1)[0], [4, 5], "le Fantôme")
	check(forces(duel(1, "fantome", ["loki", "loki"], []), 1)[0], [4, 4, 3], "le Fantôme en foule")
	m = duel(1, "fantome", [], [])
	m.players[0].hand[0].id = "wukong"
	check([m.play(0, 0, 0), m.boards[0].size()], [true, 1], "effet bloqué par le Fantôme")
	m = combat(["recrue"], ["cthulhu", {"id": "cthulhu", "kept": true}])
	m.turn = 1
	check([m.can_play(1, 0), m.can_play(1, 1)], [false, true], "Cthulhu doit avoir été gardé")
	check(forces(duel(1, "cthulhu", [], ["golem", "robin", "recrue"], -1, {"kept": true}), 1), [[10], [8, 3, 1]], "Cthulhu")
	check(forces(duel(1, "dorian", ["loki", "silver"], []), 1)[0], [4, 5, 6], "Dorian Gray")
	check(forces(duel(1, "cavalier", [], ["golem", "robin", "lupin"]), 1)[1], [8, 1, 3], "le Cavalier évite le Golem")


func test_invisible() -> void:
	var m := duel(1, "invisible", ["loki"], ["van_helsing"])
	check([m.score(1), m.score(1, 0)], [8, 4], "l'Homme invisible est caché à l'adversaire")
	check(m.score(0), 3, "Van Helsing ne le voit pas")
	m.pass_round(0)
	m.pass_round(1)
	check(m.last_result.scores, [8, 8], "il est révélé à la fin")


# --- Aventure ------------------------------------------------------------------------

func test_adventure() -> void:
	var m := duel(0, "quasimodo", ["robin"], [], 0)
	m.players[1].hand.assign([{"id": "dracula"}, {"id": "recrue"}])
	m.play(1, 0, 0, m.boards[0][0].uid)
	check(forces(m, 0), [[4, 3], [7]], "Quasimodo subit à sa place")
	m = duel(0, "nemo", [], [], -1, {"kept": true})
	m.players[1].hand.assign([{"id": "cavalier"}, {"id": "cavalier"}, {"id": "recrue"}])
	m.play(1, 0, 0)
	check(m.score(0), 5, "Nemo intouchable un tour")
	m.play(0, 0, 0)
	m.play(1, 0, 0)
	check(m.score(0), 2 + 2, "Nemo touché ensuite")
	check(forces(duel(0, "dartagnan", ["lupin", "nemo", "robin"], []), 0)[0][-1], 7, "d'Artagnan entouré")
	check(m.score(0, 1), 4, "rien de caché ici")
	check(forces(duel(0, "dartagnan", ["robin"], []), 0)[0][-1], 2, "d'Artagnan seul")
	check(forces(duel(1, "milady", [], ["dartagnan", "lupin"], 0), 1), [[1], [3, 3]], "Milady et d'Artagnan")
	check(forces(duel(1, "milady", [], ["golem"]), 1)[0], [4], "Milady sans cible")
	m = duel(0, "monte_cristo", [], [])
	check(m.score(0), 3, "Monte-Cristo à la manche 1")
	for case: Array in [[1, 7], [0, 2]]:
		m = combat(["monte_cristo", "recrue"], ["recrue"])
		m.last_result = {"winner": case[0]}
		m.play(0, 0, 0)
		check(m.score(0), case[1], "Monte-Cristo ensuite")
	m = combat(["lupin", "recrue", "robin"], ["loki"])
	check(m.options(0, 0), [1, 2], "Lupin donne une autre carte")
	m.play(0, 0, 0, 1)
	check([m.players[0].hand.map(func(c: Dictionary) -> String: return c.id), m.players[1].hand[0].id], [["robin", "loki"], "recrue"], "Lupin échange")
	m = combat(["holmes", "recrue", "robin"], ["loki", "reine", "silver"])
	m.play(0, 0, 0)
	var known := func(c: Dictionary) -> bool: return c.has("seen")
	check([m.players[1].hand.filter(known).size(), m.players[0].hand.filter(known).size()], [2, 1], "Holmes révèle")
	m = duel(1, "moriarty", [], [])
	m.players[0].hand[0].id = "arthur"
	m.players[0].hand.append({"id": "recrue"})
	m.play(0, 0, 0)
	check(m.boards[0][0].bonus, -3, "Moriarty piège la carte suivante")
	check(forces(duel(1, "moriarty", [], ["holmes"]), 1)[0], [2], "Moriarty et Holmes")
	m = duel(1, "silver", [], [])
	check([m.players[1].hand.size(), m.score(1)], [2, 7], "Silver pioche")
	m.play(0, 0, 0)
	m.pass_round(1)
	check(m.last_result.scores, [9, 0], "Silver trahit")
	check(forces(duel(0, "cyrano", ["robin"], [], 0), 0)[0], [8, 1], "Cyrano")
	check(forces(duel(0, "cyrano", [], []), 0)[0], [4], "Cyrano sans allié")
	check(forces(duel(0, "quichotte", [], ["hercule"]), 0)[0], [8], "Don Quichotte face à un géant")
	check(forces(duel(0, "quichotte", [], ["loki"]), 0)[0], [1], "Don Quichotte sans géant")


# --- Contes ----------------------------------------------------------------------------

func test_tales() -> void:
	var m := combat(["alice", "recrue"], ["recrue", "recrue", "recrue", "recrue"])
	m.play(0, 0, 0, 1)
	check([m.boards[0].size(), CardDB.force(m.players[0].hand[-1])], [0, 3], "Alice revient affaiblie")
	m.play(1, 0, 0)
	m.play(0, 1, 0, 1)
	m.play(1, 0, 0)
	check(m.options(0, 1), [], "Alice finit par rester")
	m.play(0, 1, 0)
	check(m.score(0), 1 + 3, "Alice et ses +3")
	m = duel(1, "reine", [], ["robin", "lupin"], 1)
	check([forces(m, 1), m.players[1].kills, m.players[0].discard], [[[7], [4]], 1, ["lupin"] as Array[String]], "la Reine élimine")
	check(forces(duel(1, "reine", ["jekyll", "loki"], ["robin"]), 1), [[4, 7], [4]], "la Reine se retourne contre son camp")
	check(forces(duel(1, "chapelier", ["loki"], ["hercule"], 1), 1), [[10, 3], [4]], "le Chapelier")
	check(forces(duel(1, "sorciere", [], ["robin", "lupin", "recrue", "arthur"]), 1), [[5], [4, 3, 3, 4]], "la Sorcière")
	check(forces(duel(1, "sorciere", [], ["robin"], -1, {}, 1), 1)[1], [4], "la Sorcière ne vise que la ligne d'en face")
	m = duel(1, "sorciere", [], [])
	m._change(1, m.boards[1][0], -2)
	check(m.score(1), 3, "la Sorcière résiste à -2")
	m._change(1, m.boards[1][0], -3)
	check(m.boards[1], [], "la Sorcière fond à -3")
	for case: Array in [[6, 0], [7, 6]]:
		m = combat(["pinocchio", "recrue"], ["recrue"])
		m.play(0, 0, 0, 6)
		check([m.score(0, 1), m.score(0), m.play(1, 0, 0), m.pass_round(1)], [0, 6, false, false], "le secret de Pinocchio")
		check([m.guess_force(0, 6), m.guess_force(1, case[0]), m.score(0), m.turn], [false, true, case[1], 1], "la réponse")
	m = combat(["chat_botte", "robin", "recrue"], ["recrue"])
	var ally := put(m, 0, "arthur")
	m.play(0, 0, 0, ally.uid)
	check([forces(m, 0)[0], m.players[0].hand.size()], [[8, 3], 1], "le Chat botté")
	m = combat(["cyrano", "recrue"], ["cavalier", "recrue"])
	var red := put(m, 0, "chaperon")
	check(m.score(0), 2, "Chaperon rouge ignorée")
	m.play(0, 0, 0, red.uid)
	check(forces(m, 0)[0], [12, 1], "Chaperon rouge ciblée")


# --- Légendes ----------------------------------------------------------------------------

func test_legends() -> void:
	var m := duel(0, "arthur", ["robin", "golem"], [])
	check(forces(m, 0)[0], [5, 8, 5], "Arthur, sans effet sur le Golem")
	m._eliminate(0, m.boards[0][2], 1)
	check(forces(m, 0)[0], [3, 7], "Arthur éliminé")
	m = combat(["merlin", "robin", "recrue", "arthur"], ["recrue", "recrue"])
	m.play(0, 0, 0)
	check(m.players[0].hand.map(func(c: Dictionary) -> int: return CardDB.force(c)), [6, 2, 7], "Merlin renforce la main")
	m.play(1, 0, 0)
	check([m.can_pass(0), m.pass_round(0)], [false, false], "Merlin interdit de passer")
	check(m.pass_round(0, true), true, "sauf quand le chrono est écoulé")
	m = combat(["recrue"], ["morgane", "loki"])
	var victim := put(m, 0, "robin")
	m.turn = 1
	m.play(1, 0, 0, victim.uid)
	check([forces(m, 1), CardDB.force(m.players[1].hand[0])], [[[4], [2]], 2], "Morgane")
	check(forces(duel(0, "robin", ["lupin"], ["silver"]), 0), [[6, 4], [4]], "Robin prend aux riches")
	check(forces(duel(0, "robin", ["arthur", "lupin"], ["loki"]), 0), [[2, 7, 5], [4]], "Robin prend aussi chez vous")
	for s in 10:
		m = combat(["recrue"], ["baba_yaga", "loki", "recrue"])
		m.rng.seed = s
		m.turn = 1
		m.play(1, 0, 0)
		check(m.score(1) + m.players[1].hand.size(), 5 + 2 + (3 if m.score(1) == 9 else 0) - (0 if m.score(1) == 9 else 0), "Baba Yaga")
	check(forces(duel(0, "wukong", [], []), 0)[0], [4, 3], "Wukong et son clone")
	m = duel(0, "wukong", [], [])
	m.players[1].hand.assign([{"id": "cavalier"}, {"id": "recrue"}])
	m.play(1, 0, 0)
	check(forces(m, 0)[0], [1], "le clone disparaît")
	m = duel(0, "mulan", [], [])
	check(m.score(0), 3, "Mulan attend")
	m.pass_round(1)
	m.pass_round(0)
	check(m.last_result.scores, [7, 0], "Mulan se révèle")
	m = duel(0, "mulan", [], [], -1, {"seen": true})
	m.pass_round(1)
	m.pass_round(0)
	check(m.last_result.scores, [3, 0], "Mulan déjà révélée")
	m = duel(1, "meduse", [], ["mulan"], 0)
	m.pass_round(0)
	m.pass_round(1)
	check(m.last_result.scores, [3, 4], "Méduse fige Mulan")
	m = combat(["hercule", "recrue"], ["recrue"])
	for i in 4:
		put(m, 1, "loki")
	m.play(0, 0, 0)
	check(m.score(0), 11, "Hercule face à la foule")
	m.pass_round(1)
	m.pass_round(0)
	check([m.players[0].kept, m.players[0].discard], [[{"id": "hercule", "kept": true, "blocked": true}] as Array[Dictionary], [] as Array[String]], "Hercule revient bloqué")
	m.next_round()
	m.buy(0, [])
	m.buy(1, [])
	m.turn = 0
	check(m.can_play(0, 0), false, "Hercule bloqué")
	check(forces(duel(1, "loki", ["dorian"], ["arthur", "hercule"], 1), 1), [[7, 5], [4, 10]], "Loki prend la place d'Arthur")
	check(forces(duel(1, "loki", [], ["hercule"]), 1)[0], [4], "Loki sans cible")
	m = combat(["recrue"], ["anubis", "recrue"])
	m.players[1].discard.assign(["reine", "loki"])
	put(m, 1, "silver")
	m.turn = 1
	m.play(1, 0, 0, 1)
	check([forces(m, 1)[0], m.players[1].hand[-1].id, m.players[1].discard], [[5, 4], "loki", ["reine"] as Array[String]], "Anubis")


## Des matchs entiers entre deux adversaires automatiques, pour détecter blocages et incohérences.
func test_full_matches() -> void:
	var lengths := {}
	for s in 200:
		var m := MatchState.new(s)
		var ok := Runner.play(m, [AiPlayer.new(0, s, s % 3), AiPlayer.new(1, s + 1000, (s / 3) % 3)])
		check(ok, true, "match %d terminé sans coup refusé" % s)
		check(m.round_number <= 5, true, "5 manches au plus")
		lengths[m.round_number] = lengths.get(m.round_number, 0) + 1
	print("200 matchs IA contre IA : manches %s" % lengths)
