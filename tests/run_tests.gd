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


## Pose une carte puis renonce à attaquer, pour vérifier son effet seul.
func calm(m: MatchState, side: int, index: int, row: int, choice: Variant = null) -> bool:
	var ok := m.play(side, index, row, choice)
	if m.attacker != 0:
		m.attack(side, 0)
	return ok


## Ajoute une carte en jeu sans déclencher son effet.
func put(m: MatchState, side: int, id: String, row := 0, extra := {}) -> Dictionary:
	var unit := {"uid": m._uid(), "id": id, "row": row}
	unit.merge(extra)
	m.boards[side].append(unit)
	return unit


## Pose une carte pour le joueur 0 ou 1, qui a encore une Recrue en main, comme son adversaire.
func duel(side: int, id: String, mine: Array, theirs: Array, target := -1, card := {}, row := -1) -> MatchState:
	if row < 0:  # un soutien se joue à l'arrière
		row = 1 if CardDB.is_support(id) else 0
	var hand := [card.merged({"id": id}), CardDB.RECRUIT]
	var m := combat(hand if side == 0 else ["recrue"], hand if side == 1 else ["recrue"])
	m.plays = 1
	for other: String in mine:
		put(m, side, other)
	for other: String in theirs:
		put(m, 1 - side, other)
	m.turn = side
	var all: Array = (m.boards[side] + m.boards[1 - side]).map(func(u: Dictionary) -> int: return u.uid)
	check(calm(m, side, 0, row, all[target] if target >= 0 else null), true, "%s se joue" % id)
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
	m.players[0].embers = 8
	m.players[0].offer.assign(["golem", "lupin", "hercule"])
	check(m.buy(0, [0, 2]), false, "achat trop cher refusé")
	check(m.buy(0, [0, 0]), false, "même carte deux fois refusée")
	check(m.buy(0, [7]), false, "position inconnue refusée")
	check(m.buy(0, [0, 1]), true, "achat valide")
	check(m.players[0].embers, 8 - CardDB.cost("golem") - CardDB.cost("lupin"), "braises débitées")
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
	check(calm(m, 1, 0, 0), false, "pas son tour")
	check(calm(m, 0, 5, 0), false, "carte absente")
	check(calm(m, 0, 0, 2), false, "ligne inconnue")
	check(calm(m, 0, 0, 0, 3), false, "choix inutile refusé")
	check(calm(m, 0, 0, 1), true, "coup valide")
	check(m.row_score(0, 1), 8, "la carte est sur sa ligne")
	check(m.turn, 1, "au tour de l'autre")
	m.pass_round(1)
	check(m.turn, 0, "l'autre continue après un passe")
	calm(m, 0, 0, 0)
	check(m.phase, MatchState.Phase.RESULT, "main vide = passe automatique")


func test_choice_is_required() -> void:
	var m := combat(["recrue"], ["dracula", "recrue"])
	var victim := put(m, 0, "arthur")
	m.turn = 1
	check(calm(m, 1, 0, 0), false, "cible obligatoire")
	check(calm(m, 1, 0, 0, 999), false, "cible inconnue refusée")
	check(calm(m, 1, 0, 0, victim.uid), true, "cible valide")


func test_income_streak_and_ties() -> void:
	var m := combat(["golem"], ["recrue"])
	m.players[0].embers = 25
	m.players[1].embers = 0
	calm(m, 0, 0, 0)
	m.pass_round(1)
	check([m.last_result.winner, m.players[0].embers, m.players[1].embers], [0, 30, 8], "victoire plafonnée, première défaite")
	m.next_round()
	check(m.starter, 0, "le vainqueur commence")
	m.buy(0, [])
	m.buy(1, [])
	calm(m, 0, 0, 0)
	m.pass_round(1)
	m.pass_round(0)
	check(m.players[1].embers, 18, "deuxième défaite de suite")
	m = combat(["recrue"], ["recrue"])
	m.players[0].spent = 4
	m.players[1].spent = 2
	calm(m, 0, 0, 0)
	calm(m, 1, 0, 0)
	check(m.last_result.winner, 1, "égalité : le moins dépensier")
	m = combat(["recrue", "recrue"], ["recrue", "recrue"])
	calm(m, 0, 0, 0)
	calm(m, 1, 0, 0)
	m.pass_round(0)
	m.pass_round(1)
	check(m.last_result.winner, 0, "égalité : le premier à passer")


func test_kept_and_discard() -> void:
	var m := combat(["golem", "holmes", "mulan", "arthur", "robin", "recrue"], ["recrue"])
	calm(m, 0, 0, 0)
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
	check(p.record_match(false, Progress.Mode.TRAINING), Progress.XP_LOSS, "une défaite rapporte un peu d'expérience")
	check(p.record_match(true, Progress.Mode.CASUAL), Progress.XP_WIN, "une victoire en rapporte plus")
	p.set_level(AiPlayer.Level.HARD)
	var again := Progress.new(path)
	check([again.level, again.played, again.won], [AiPlayer.Level.HARD, 2, 1], "réglages relus")
	check(again.xp, Progress.XP_LOSS + Progress.XP_WIN, "expérience conservée")
	check([again.record_match(true, Progress.Mode.RANKED), again.xp, again.won], [0, 140, 2], "pas d'expérience en Compétitif")
	check([again.music, again.effects, again.muted], [6, 8, false], "volumes de départ")
	again.set_sound(0, 12, true)
	again = Progress.new(path)
	check([again.music, again.effects, again.muted], [0, 10, true], "volumes conservés et bornés")
	check(again.timed, true, "chrono de départ")
	again.set_timed(false)
	check(Progress.new(path).timed, false, "chrono conservé")
	check(again.look, "", "apparence de départ")
	again.set_look("meduse")
	check(Progress.new(path).look, "meduse", "apparence conservée")
	again.set_look("recrue")
	check(Progress.new(path).look, "", "seul un héros sert d'apparence")
	check(again.xp, 140, "niveau 2 pour les récompenses")
	again.set_gear("title", "porte_flamme")
	again.set_gear("frame", "brasier")
	check(Progress.new(path).gear, {"title": "porte_flamme", "frame": "", "back": "", "color": ""}, "seule une récompense obtenue se porte")
	again.set_gear("color", "givre")
	check(again.gear.color, "", "une couleur pas encore obtenue est refusée")
	again.xp = 700
	again.set_gear("color", "givre")
	check(Progress.new(path).gear.color, "givre", "couleur conservée")
	for old: Array in [["loki_givre", "loki"], ["chat_botte", "chat_botte"], ["baba_yaga", "baba_yaga"]]:
		FileAccess.open(path, FileAccess.WRITE).store_string('{"xp": 700, "look": "%s"}' % old[0])
		check(Progress.new(path).look, old[1], "une ancienne tenue rend son héros")
	FileAccess.open(path, FileAccess.WRITE).store_string('{"xp": 50, "gear": {"title": "porte_flamme", "frame": 3}}')
	check(Progress.new(path).gear, {"title": "", "frame": "", "back": "", "color": ""}, "récompense non méritée ou abîmée ignorée")
	FileAccess.open(path, FileAccess.WRITE).store_string('{"version": 2, "level": 1, "unlocked": ["archer"], "active": ["archer"], "pending": 1, "played": 4, "won": 3}')
	p = Progress.new(path)
	check([p.music, p.effects, p.muted], [6, 8, false], "ancien fichier sans volumes")
	check(p.timed, true, "ancien fichier sans chrono")
	check([p.level, p.played, p.won], [AiPlayer.Level.NORMAL, 4, 3], "sauvegarde 0.4 reprise")
	check(p.xp, 3 * Progress.XP_WIN + Progress.XP_LOSS, "les anciens matchs comptent dans l'expérience")
	p.save()
	check(Progress.new(path).xp, 340, "les anciens matchs ne comptent qu'une fois")
	for bad: String in ["{oups", "[]", '{"level": "x", "won": [], "look": 3}', '{"look": "inconnu"}', '{"xp": -5}']:
		FileAccess.open(path, FileAccess.WRITE).store_string(bad)
		check(Progress.new(path).level, AiPlayer.Level.EASY, "fichier abîmé toléré")
		check(Progress.new(path).look, "", "apparence inconnue ignorée")
		check(Progress.new(path).xp, 0, "expérience abîmée ignorée")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func test_rewards() -> void:
	check(Rewards.LIST.map(func(r: Dictionary) -> int: return r.level), range(2, 21), "une récompense à chaque niveau de 2 à 20")
	check(Rewards.between(1, 3).size(), 2, "récompenses de deux niveaux")
	check([Rewards.next(1)[0].id, Rewards.next(20).size()], ["porte_flamme", 0], "prochaine récompense")
	check(Rewards.describe(Rewards.next(4)), "Titre « Stratège » et 2 couleurs", "palier avec deux couleurs")
	check(Rewards.COLORS.map(func(r: Dictionary) -> int: return r.level), [5, 5, 10, 10, 15, 15, 20, 20], "deux couleurs tous les 5 niveaux")
	check(Rewards.COLORS.map(func(r: Dictionary) -> String: return r.id), RewardArt.LOGO_COLORS.keys(), "teinte de chaque couleur")
	for id: String in CardDB.CARDS:
		check(ResourceLoader.exists("res://assets/logos/%s.svg" % id), true, "logo de " + id)
		check(ResourceLoader.exists("res://assets/scenes/%s.svg" % id), true, "scène de " + id)
	check(Rewards.random_gear(1).keys(), Rewards.KINDS.keys(), "l'ordinateur porte les mêmes récompenses")


func test_levels() -> void:
	for case: Array in [[0, 1, 0, 100], [99, 1, 99, 100], [100, 2, 0, 150], [249, 2, 149, 150], [250, 3, 0, 200], [2700, 10, 0, 550]]:
		check(Progress.level_at(case[0]), {"level": case[1], "into": case[2], "needed": case[3]}, "niveau à %d XP" % case[0])


# --- Attaques -----------------------------------------------------------------------

## Pose une carte à l'avant face à « theirs » ([id, ligne]) et attend sa cible.
func charge(id: String, theirs: Array, side := 0) -> MatchState:
	var m := combat([id, "recrue"] if side == 0 else ["recrue"], [id, "recrue"] if side == 1 else ["recrue"])
	m.turn = side
	for other: Array in theirs:
		put(m, 1 - side, other[0], other[1])
	m.play(side, 0, 0)
	return m


func test_attack() -> void:
	var m := charge("golem", [["loki", 0], ["reine", 1]])
	var prey: int = m.boards[1][0].uid
	check([m.turn, m.can_play(0, 0), m.can_pass(0)], [0, false, false], "le tour attend l'attaque")
	check(m.preys(0), [prey] as Array[int], "l'avant abrite l'arrière")
	check([m.attack(1, 0), m.attack(0, m.boards[1][1].uid)], [false, false], "attaques interdites refusées")
	check(m.forecast(0, prey), {"left": 0, "loss": 2}, "résultat annoncé")
	check(m.boards[1].size(), 2, "l'annonce ne change rien")
	check(m.attack(0, prey), true, "attaque valide")
	check([forces(m, 0), m.players[0].kills, m.players[1].discard, m.turn, m.attacker], [[[6], [7]], 1, ["loki"] as Array[String], 1, 0], "cible éliminée, riposte de moitié")
	check(m.attack(0, m.boards[1][0].uid), false, "une seule attaque")
	m = charge("golem", [["reine", 1]])
	check(m.preys(0).size(), 1, "sans carte à l'avant, l'arrière est exposé")
	m.attack(0, 0)
	check([forces(m, 0), m.turn], [[[8], [7]], 1], "l'attaque est facultative")
	m = charge("quasimodo", [["hercule", 0]])
	m.attack(0, m.boards[1][0].uid)
	check([forces(m, 0), m.players[1].kills], [[[1], [3]], 0], "la cible survit")
	m = charge("recrue", [["cthulhu", 0]])
	m.attack(0, m.boards[1][0].uid)
	check([forces(m, 0), m.players[1].kills], [[[], [8]], 1], "la riposte peut éliminer l'attaquant")
	m = combat(["golem", "recrue"], ["recrue"])
	put(m, 1, "loki")
	m.play(0, 0, 1)
	check([m.attacker, m.turn], [0, 1], "depuis l'arrière, pas d'attaque")
	m = combat(["recrue"], ["recrue"])
	put(m, 1, "loki")
	m.pass_round(0)
	m.play(1, 0, 0)
	check(m.phase, MatchState.Phase.RESULT, "sans cible, la manche se termine")
	m = combat(["golem"], ["recrue"])
	put(m, 1, "loki")
	m.turn = 1
	m.pass_round(1)
	m.play(0, 0, 0)
	check(m.phase, MatchState.Phase.COMBAT, "la dernière carte peut attaquer")
	m.attack(0, m.boards[1][0].uid)
	check([m.phase, m.last_result.scores], [MatchState.Phase.RESULT, [6, 0]], "puis la manche se termine")


func test_attack_and_effects() -> void:
	for id: String in ["golem", "dorian"]:
		var side := 1 if id == "golem" else 0
		check(charge("recrue", [[id, 0]], side).attacker, 0, "%s ne s'attaque pas" % id)
	for extra: Dictionary in [{"hidden": true}, {"tiny": true}]:
		var m := combat(["recrue", "recrue"], ["recrue"])
		put(m, 1, "loki", 0, extra)
		m.play(0, 0, 0)
		check(m.attacker, 0, "carte protégée : %s" % extra)
	var m := charge("dorian", [["arthur", 0]], 1)
	m.attack(1, m.boards[0][0].uid)
	check(forces(m, 1), [[6], []], "Dorian ne craint pas la riposte")
	m = charge("loki", [["chaperon", 0]], 1)
	m.attack(1, m.boards[0][0].uid)
	check([forces(m, 1), m.players[1].kills], [[[3], [5]], 0], "le Chaperon rouge survit au coup")
	m = charge("cthulhu", [["arthur", 0], ["robin", 0]], 1)
	m.attack(1, m.boards[0][0].uid)
	check(forces(m, 1), [[8], [4]], "l'effet passe avant l'attaque, Arthur n'aide plus")
	m = combat(["recrue"], ["reine", "recrue"])
	put(m, 0, "lupin")
	put(m, 0, "robin", 1)
	m.turn = 1
	m.play(1, 0, 0, m.boards[0][0].uid)
	check(m.preys(1), [m.boards[0][0].uid] as Array[int], "l'abri tombe avec la dernière carte de l'avant")


# --- Effets ------------------------------------------------------------------------

func test_effects_never_hurt_their_owner() -> void:
	var seen := {}
	for id: String in CardDB.CARDS:
		var card := CardDB.get_card(id)
		if CardDB.is_hero(id):
			check([card.kind in ["buff", "debuff"], card.text != "", card.skill != ""], [true, true, true], "%s : pouvoir décrit" % id)
			check([seen.has(card.skill), seen.has(card.text)], [false, false], "%s : pouvoir unique" % id)
			seen[card.skill] = true
			seen[card.text] = true
	# Pour chaque héros : un debuff ne change rien dans son camp, un buff ne change rien en face.
	for id: String in CardDB.CARDS:
		if not CardDB.is_hero(id):
			continue
		var side := 0 if CardDB.deck_of(id) == CardDB.ALLIANCE else 1
		for s in 6:
			var m := combat(["recrue", "recrue", "recrue"], ["recrue", "recrue", "recrue"])
			m.rng.seed = s
			m.players[side].hand.push_front({"id": id})
			for other: String in ["recrue", "silver", "arthur"]:
				put(m, 0, other)
				put(m, 1, other)
			m.players[side].discard.assign(["robin"])
			m.turn = side
			var before := forces(m, side)
			var hands := [m.players[side].hand.size() - 1, m.players[1 - side].hand.size()]
			var row := 1 if CardDB.is_support(id) else 0
			var list := m.options(side, 0, row)
			calm(m, side, 0, row, null if list.is_empty() else list[s % list.size()])
			var after := forces(m, side)
			var kind: String = CardDB.get_card(id).kind
			if kind == "buff":
				check([after[1], m.players[1 - side].hand.size()], [before[1], hands[1]], "%s ne touche pas l'adversaire" % id)
			else:
				check(after[1].size() <= before[1].size() and m.players[1 - side].hand.size() <= hands[1], true, "%s gêne l'adversaire" % id)
				check([after[0].slice(0, 3), after[0].size(), m.players[side].hand.size()], [before[0], 4, hands[0]], "%s n'aide pas son camp" % id)
			for i in 3:
				check(after[0][i] >= before[0][i], true, "%s ne pénalise pas son camp" % id)
			check(after[0][3] >= CardDB.get_card(id).power and m.players[side].hand.size() >= hands[0], true, "%s ne se pénalise pas" % id)


func test_horror() -> void:
	var bitten := duel(1, "dracula", [], ["golem", "arthur"], 1)
	check(forces(bitten, 1), [[6], [9, 4]], "Dracula mord")
	calm(bitten, 0, 0, 0)
	check(forces(bitten, 1)[1], [9, 4, 3], "la morsure attend une carte de Dracula")
	calm(bitten, 1, 0, 0)
	check(forces(bitten, 1)[1], [9, 3, 3], "la morsure continue")
	check(forces(duel(0, "van_helsing", [], ["dracula"]), 0)[0], [9], "Van Helsing face à un monstre")
	check(forces(duel(0, "van_helsing", [], ["loki"]), 0)[0], [5], "Van Helsing sans monstre")
	var m := duel(1, "creature", [], [])
	check(m.score(1), 4, "la Créature sans défausse")
	m.players[1].discard.assign(["loki", "reine", "silver", "milady", "dorian"])
	check(m.score(1), 8, "la Créature plafonne à +4")
	check(forces(duel(1, "jekyll", ["loki"], []), 1)[0], [4, 3], "Jekyll")
	check(forces(duel(1, "jekyll", ["loki"], [], -1, {"kept": true}), 1)[0], [4, 9], "Hyde")
	check(forces(duel(1, "carmilla", [], ["hercule", "recrue"], 0), 1), [[5], [4, 2]], "Carmilla")
	check(forces(duel(1, "carmilla", [], ["alice"], 0), 1)[1], [3], "Carmilla arrondit la perte vers le bas")
	m = duel(1, "fantome", [], [])
	m.players[0].hand[0].id = "wukong"
	check([calm(m, 0, 0, 0), m.boards[0].size()], [true, 1], "effet annulé par le Fantôme")
	check(forces(duel(1, "cthulhu", [], ["golem", "robin", "recrue"]), 1), [[10], [8, 4, 1]], "Cthulhu")
	m = duel(1, "dorian", ["loki"], [])
	m._change(1, m.boards[1][1], -3)
	check(forces(m, 1)[0], [4, 6], "Dorian Gray")
	m = duel(1, "cavalier", [], [])
	m.players[0].hand.assign([{"id": "recrue"}, {"id": "golem"}, {"id": "arthur"}, {"id": "arthur"}])
	m.players[1].hand.assign([{"id": "recrue"}, {"id": "recrue"}, {"id": "recrue"}, {"id": "recrue"}])
	var charges := []
	for i in 3:
		m.play(0, 0, 0)
		charges.append(m.attacker != 0)
		if m.attacker != 0:
			m.attack(0, 0)
		calm(m, 1, 0, 0)
	check(charges, [false, true, true], "le Cavalier effraie deux cartes, pas le Golem")
	m = duel(1, "invisible", ["loki"], ["van_helsing"])
	check([m.score(1), m.score(1, 0), m.score(0)], [8, 4, 5], "l'Homme invisible est caché à l'adversaire")
	m.pass_round(0)
	m.pass_round(1)
	check(m.last_result.scores, [5, 8], "il est révélé à la fin")


func test_adventure() -> void:
	var m := duel(0, "quasimodo", ["robin"], [], 0)
	m.players[1].hand.assign([{"id": "dracula"}, {"id": "cthulhu"}, {"id": "recrue"}])
	check(m.options(1, 0, 0), [m.boards[0][1].uid], "la carte protégée ne se vise pas")
	calm(m, 1, 1, 0)
	check(forces(m, 0)[0], [5, 4], "Quasimodo protège")
	m._eliminate(0, m.boards[0][1], 1)
	check(m.is_guarded(m.boards[0][0]), false, "plus de protection sans lui")
	m = combat(["nemo", "recrue"], ["recrue"])
	put(m, 1, "loki")
	m.play(0, 0, 1)
	check(m.attacker != 0, true, "Nemo attaque depuis l'arrière")
	m.attack(0, m.boards[1][0].uid)
	check(forces(m, 0), [[2], []], "Nemo coule sa cible")
	check(forces(duel(0, "dartagnan", ["lupin", "nemo", "cyrano"], []), 0)[0][-1], 10, "d'Artagnan entouré")
	check(forces(duel(0, "dartagnan", ["robin"], [], -1, {}, 1), 0)[0][-1], 4, "d'Artagnan seul sur sa ligne")
	check(forces(duel(1, "milady", [], ["dartagnan", "nemo"], 0), 1), [[5], [4, 4]], "Milady et d'Artagnan")
	check(forces(duel(1, "milady", [], ["golem"]), 1)[0], [5], "Milady sans cible")
	for case: Array in [[1, 8], [0, 4]]:
		m = combat(["monte_cristo", "recrue"], ["recrue"])
		m.last_result = {"winner": case[0]}
		calm(m, 0, 0, 0)
		check(m.score(0), case[1], "Monte-Cristo")
	m = combat(["lupin", "robin"], ["loki", "loki"])
	calm(m, 0, 0, 0)
	check([m.players[0].hand.size(), m.players[1].hand.size(), m.players[1].discard], [1, 1, ["loki"] as Array[String]], "Lupin fait perdre une carte")
	m = combat(["holmes", "robin"], ["loki", "reine", "silver"])
	calm(m, 0, 0, 0)
	var known := func(c: Dictionary) -> bool: return c.has("seen")
	check([m.players[1].hand.filter(known).size(), m.players[0].hand.filter(known).size()], [2, 0], "Holmes révèle")
	m = duel(1, "moriarty", [], [])
	m.players[0].hand.assign([{"id": "arthur"}, {"id": "golem"}, {"id": "recrue"}, {"id": "recrue"}])
	m.pass_round(0)
	m.players[0].passed = false
	m.turn = 0
	calm(m, 0, 0, 0)
	calm(m, 1, 0, 0)
	calm(m, 0, 0, 0)
	check(forces(m, 1)[1], [5, 9], "la toile de Moriarty épargne le Golem")
	m._eliminate(1, m.boards[1][0], 0)
	m.turn = 0
	calm(m, 0, 0, 0)
	check(forces(m, 1)[1], [5, 9, 3], "la toile disparaît avec Moriarty")
	for alive: bool in [true, false]:
		m = duel(1, "silver", [], [])
		if not alive:
			m._eliminate(1, m.boards[1][0], 0)
		var purse := m.players[1].embers
		m.pass_round(0)
		m.pass_round(1)
		var income: Dictionary = m.last_result.income[1]
		check([income.treasure, m.players[1].embers], [3 if alive else 0, purse + income.base + income.treasure], "le trésor de Silver")
	check(forces(duel(0, "cyrano", ["robin"], [], 0), 0)[0], [9, 4], "Cyrano")
	check(forces(duel(0, "cyrano", ["robin"], [], 0, {"bonus": 2}), 0)[0], [11, 6], "Cyrano renforcé par Merlin")
	check(forces(duel(0, "cyrano", [], []), 0)[0], [4], "Cyrano sans allié")
	check(forces(duel(0, "quichotte", [], ["hercule"]), 0)[0], [9], "Don Quichotte face à un géant")
	check(forces(duel(0, "quichotte", [], ["loki"]), 0)[0], [4], "Don Quichotte sans géant")


func test_tales() -> void:
	for case: Array in [[0, 9, 1], [1, 6, 0]]:
		var a := combat(["alice", "recrue"], ["dracula", "recrue"])
		calm(a, 0, 0, 0, case[0])
		check([a.score(0), a.preys(1).size(), a.options(1, 0, 0).size()], [case[1], case[2], case[2]], "Alice")
	var m := duel(1, "reine", [], ["robin", "lupin"], 1)
	check([forces(m, 1), m.players[1].kills, m.players[0].discard], [[[7], [5]], 1, ["lupin"] as Array[String]], "la Reine élimine")
	check(forces(duel(1, "reine", ["jekyll"], ["robin"]), 1), [[3, 7], [5]], "la Reine épargne son camp")
	for s in 20:
		for case: Array in [["hercule", 5], ["recrue", 1]]:
			m = combat(["recrue"], ["chapelier", "recrue"])
			m.rng.seed = s
			var guest := put(m, 0, case[0])
			m.turn = 1
			calm(m, 1, 0, 0, guest.uid)
			check(m.score(0) >= 1 and m.score(0) <= case[1], true, "le Chapelier")
		m = combat(["recrue"], ["sorciere", "recrue"])
		m.rng.seed = s
		put(m, 0, "golem")
		put(m, 0, "robin", 1)
		put(m, 0, "recrue")
		m.turn = 1
		calm(m, 1, 0, 1)
		check([m.score(0), m.power_of(0, m.boards[0][0])], [8 + 5 + 2 - 4, 8], "les singes évitent le Golem")
	check(forces(duel(1, "sorciere", [], ["recrue"]), 1)[1], [0], "les singes s'arrêtent à 0")
	m = combat(["pinocchio", "recrue", "recrue", "recrue"], ["recrue"])
	calm(m, 0, 0, 0)
	m.pass_round(1)
	calm(m, 0, 0, 0)
	calm(m, 0, 0, 0)
	check(m.score(0), 6 + 4, "le nez de Pinocchio s'allonge")
	m = combat(["chat_botte", "robin"], ["recrue"])
	put(m, 0, "lupin")
	put(m, 0, "recrue")
	calm(m, 0, 0, 0)
	check(forces(m, 0)[0], [3, 6, 4], "le Chat botté anoblit la plus faible")
	m = combat(["recrue", "recrue"], ["reine", "reine", "recrue"])
	var red := put(m, 0, "chaperon")
	put(m, 0, "arthur")
	red.bonus = -2
	m.turn = 1
	calm(m, 1, 0, 0, red.uid)
	check([forces(m, 0)[0], m.players[1].kills], [[6, 6], 0], "Chaperon rouge revient")
	red.bonus = -4
	m.turn = 1
	calm(m, 1, 0, 0, red.uid)
	check([forces(m, 0)[0], m.players[1].kills], [[6], 1], "une seule fois")


func test_legends() -> void:
	var m := duel(0, "arthur", ["robin", "golem"], [])
	check(forces(m, 0)[0], [6, 9, 6], "Arthur")
	m._eliminate(0, m.boards[0][2], 1)
	check(forces(m, 0)[0], [5, 8], "Arthur éliminé, sans pénalité")
	m = combat(["merlin", "robin", "recrue", "arthur"], ["recrue", "recrue"])
	calm(m, 0, 0, 1)
	check(m.players[0].hand.map(func(c: Dictionary) -> int: return CardDB.force(c)), [8, 2, 9], "Merlin renforce la main")
	calm(m, 1, 0, 0)
	check(m.pass_round(0), true, "Merlin laisse passer")
	check(forces(duel(1, "morgane", [], ["robin", "golem", "lupin"], 0), 1), [[5], [3, 8, 3]], "Morgane")
	check(forces(duel(1, "morgane", [], ["robin"]), 1), [[5], [5]], "Morgane sans discorde à semer")
	check(forces(duel(0, "robin", ["lupin", "hercule", "nemo"], []), 0)[0], [6, 8, 7, 5], "Robin aide les plus faibles")
	m = combat(["recrue"], ["baba_yaga", "loki", "reine", "silver", "milady"])
	m.turn = 1
	calm(m, 1, 0, 0)
	m.pass_round(0)
	m.pass_round(1)
	check([m.players[1].kept.map(func(c: Dictionary) -> String: return c.id), m.players[1].discard], [["baba_yaga", "reine", "silver"], ["loki", "milady"] as Array[String]], "Baba Yaga revient, trois cartes au plus")
	m = duel(0, "wukong", [], [])
	m.players[1].hand.assign([{"id": "cthulhu"}, {"id": "recrue"}])
	calm(m, 1, 0, 0)
	check(forces(m, 0)[0], [4, 2], "le clone reste")
	m = duel(0, "mulan", [], [], -1, {"seen": true})
	check(m.score(0), 4, "Mulan attend")
	m.pass_round(1)
	m.pass_round(0)
	check(m.last_result.scores, [8, 0], "Mulan se révèle")
	m = duel(1, "meduse", [], ["mulan"], 0)
	m.pass_round(0)
	m.pass_round(1)
	check(m.last_result.scores, [4, 3], "Méduse fige Mulan")
	m = combat(["hercule", "recrue"], ["recrue"])
	calm(m, 0, 0, 0)
	for case: Array in [[1, 10], [3, 14], [5, 14]]:
		m.players[0].kills = case[0]
		check(m.score(0), case[1], "les travaux d'Hercule")
	m.pass_round(1)
	m.pass_round(0)
	check([m.players[0].kept, m.players[0].discard], [[] as Array[Dictionary], ["hercule"] as Array[String]], "Hercule part à la défausse")
	check(forces(duel(1, "loki", [], ["arthur", "hercule"]), 1)[0], [9], "Loki imite Hercule")
	check(forces(duel(1, "loki", [], ["recrue"]), 1)[0], [4], "Loki garde sa Force")
	m = combat(["recrue"], ["anubis", "recrue"])
	m.players[1].discard.assign(["reine", "loki"])
	put(m, 1, "silver")
	m.turn = 1
	calm(m, 1, 0, 1, 1)
	check([forces(m, 1)[0], m.players[1].hand[-1].id, m.players[1].discard], [[7, 3], "loki", ["reine"] as Array[String]], "Anubis")


func test_supports() -> void:
	check(forces(duel(0, "robin", ["lupin"], [], -1, {}, 0), 0)[0], [3, 5], "Robin n'aide personne depuis l'avant")
	var m := combat(["cyrano", "recrue"], ["recrue"])
	put(m, 0, "robin")
	check([m.options(0, 0, 0).size(), m.options(0, 0, 1).size()], [0, 1], "un soutien ne vise que depuis l'arrière")
	m = duel(1, "moriarty", [], [], -1, {}, 0)
	calm(m, 0, 0, 0)
	check(m.score(0), 2, "la toile ne se tisse que depuis l'arrière")
	for id: String in CardDB.SUPPORTS:
		check(CardDB.get_card(id).text.begins_with("À l'arrière : "), true, "%s annonce sa ligne" % id)


func test_frozen() -> void:
	var m := duel(1, "meduse", [], ["arthur"], 0)
	var stone: Dictionary = m.boards[0][0]
	m._change(0, stone, 5)
	check(m.power_of(0, stone), 6, "une carte figée ne monte plus")
	check(stone.uid in m.preys(1), true, "une carte figée peut être attaquée")
	m._change(0, stone, -4)
	check(m.power_of(0, stone), 2, "une carte figée peut baisser")


func test_swap_kept() -> void:
	var m := combat(["golem", "holmes", "mulan", "arthur", "robin", "recrue"], ["recrue"])
	m.pass_round(0)
	m.pass_round(1)
	var p := m.players[0]
	check(p.spare.map(func(c: Dictionary) -> String: return c.id), ["mulan", "holmes"], "cartes laissées de côté")
	var out: String = p.kept[2].id
	check(m.swap_kept(0, 2, 1), true, "échange")
	check([p.kept[2].id, "holmes" in p.discard, out in p.discard], ["holmes", false, true], "la défausse suit l'échange")
	check([m.swap_kept(0, 3, 0), m.swap_kept(0, 0, 5)], [false, false], "échanges impossibles refusés")
	m.next_round()
	check(m.swap_kept(0, 0, 0), false, "trop tard une fois la manche suivante commencée")


func test_opening_bonus() -> void:
	var m := MatchState.new(4)
	m.ban(0, [])
	m.ban(1, [])
	check([m.players[m.starter].embers, m.players[1 - m.starter].embers], [MatchState.START_EMBERS + MatchState.START_BONUS, MatchState.START_EMBERS], "celui qui commence a 2 braises de plus")
	m.round_number = 2
	m._start_buy()
	check(m.players[m.starter].embers, MatchState.START_EMBERS + MatchState.START_BONUS, "une seule fois")


func test_lupin_and_anubis() -> void:
	var m := combat(["lupin", "robin"], ["loki", "recrue", "reine"])
	calm(m, 0, 0, 0)
	check(m.players[1].hand.map(func(c: Dictionary) -> String: return c.id), ["loki", "reine"], "Lupin prend la carte la plus faible")
	m = combat(["recrue"], ["anubis", "recrue"])
	m.players[1].discard.assign(["reine", "loki"])
	check([m.options(1, 0, 1), m.options(1, 0, 0)], [[1], []], "Anubis ne reprend qu'un héros à 2 braises ou moins")


## Ce que l'écran de fin de manche raconte.
func test_round_story() -> void:
	var m := combat(["golem", "recrue"], ["loki", "recrue"])
	m.play(0, 1, 1)
	m.play(1, 1, 0)
	m.attack(1, 0)
	m.play(0, 0, 0)
	m.attack(0, m.boards[1][0].uid)
	m.pass_round(1)
	check([m.last_result.winner, m.last_result.key.id, m.last_result.key.gap], [0, "golem", 9], "coup décisif, attaque et riposte comprises")
	check([m.players[0].fallen, m.players[1].fallen], [[] as Array[String], ["recrue"] as Array[String]], "cartes perdues")
	m = combat(["mulan"], ["recrue"])
	m.play(0, 0, 1)
	m.pass_round(1)
	check(m.last_result.key.gap, 8, "le bonus de fin de Mulan compte")
	m.next_round()
	check([m.swings.size(), m.players[1].fallen.size()], [0, 0], "nouvelle manche, nouveau récit")


func test_journey() -> void:
	var path := "user://test_parcours.json"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var p := Progress.new(path)
	var lose := p.record_match(false, Progress.Mode.TRAINING, 0, "ombre", [], "", 0)
	check([lose, p.journey], [Progress.XP_LOSS, 0], "une défaite laisse au même adversaire")
	check([p.record_match(true, Progress.Mode.TRAINING, 0, "ombre", [], "", 0), p.journey], [Progress.XP_WIN + Journey.BONUS_XP, 1], "adversaire battu")
	check(Progress.new(path).journey, 1, "parcours conservé")
	p.restart_journey()
	check([p.record_match(true, Progress.Mode.TRAINING, 0, "ombre", [], "", 0), p.journey], [Progress.XP_WIN, 1], "le bonus ne se gagne qu'une fois")
	for i in Journey.STAGES.size():
		check(Journey.my_deck(i) != CardDB.deck_of(Journey.STAGES[i].id), true, "camps opposés")
		check(i == 0 or Journey.STAGES[i].level >= Journey.STAGES[i - 1].level, true, "de plus en plus fort")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func test_challenges() -> void:
	var m := combat(["golem"], ["recrue"])
	check(Challenges.achieved("sans_faute", m, 0), false, "défi non fini")
	m.phase = MatchState.Phase.OVER
	m.last_result = {"winner": 0}
	m.players[0].hunted = Challenges.HUNT - 1
	check(["sans_faute", "chasse", "petit_budget", ""].map(func(id: String) -> bool: return Challenges.achieved(id, m, 0)), [true, false, true, false], "défis jugés")
	m.players[1].wins = 1
	m.players[0].hunted = Challenges.HUNT
	check([Challenges.achieved("sans_faute", m, 0), Challenges.achieved("chasse", m, 0), Challenges.achieved("chasse", m, 1)], [false, true, false], "défis jugés à la fin")


func test_statistics() -> void:
	var path := "user://test_stats.json"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var p := Progress.new(path)
	var used: Array[String] = ["loki", "reine", "loki"]
	check(p.record_match(true, Progress.Mode.TRAINING, AiPlayer.Level.HARD, "ombre", used, "maitre"), 250, "victoire difficile et premier défi")
	check(p.record_match(true, Progress.Mode.TRAINING, AiPlayer.Level.HARD, "ombre", used, "maitre"), 150, "le bonus d'un défi ne se gagne qu'une fois")
	p.record_match(false, Progress.Mode.TRAINING, 0, "alliance")
	p.set_manner(AiPlayer.Manner.THRIFTY)
	p.set_fullscreen(true)
	var again := Progress.new(path)
	check([again.by_deck, again.heroes, again.favourites(1)], [{"alliance": [1, 0], "ombre": [2, 2]}, {"loki": 4, "reine": 2}, ["loki"]], "statistiques conservées")
	check([again.challenges, again.manner, again.fullscreen], [["maitre"] as Array[String], AiPlayer.Manner.THRIFTY, true], "défis et réglages conservés")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string('{"manner": 99, "challenges": [3, "inconnu"], "by_deck": {"ombre": "x"}, "heroes": {"zzz": 4}, "fullscreen": 1}')
	file.close()
	again = Progress.new(path)
	check([again.manner, again.challenges.size(), again.by_deck.ombre, again.heroes, again.fullscreen], [AiPlayer.STYLES.size() - 1, 0, [0, 0], {}, false], "fichier abîmé toléré")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## Des matchs entiers entre deux adversaires automatiques, pour détecter blocages et incohérences.
func test_full_matches() -> void:
	var lengths := {}
	for s in 200:
		var m := MatchState.new(s)
		var ok := Runner.play(m, [AiPlayer.new(0, s, s % 3, s % 4), AiPlayer.new(1, s + 1000, (s / 3) % 3, (s / 4) % 4)])
		check(ok, true, "match %d terminé sans coup refusé" % s)
		check(m.round_number <= 5, true, "5 manches au plus")
		lengths[m.round_number] = lengths.get(m.round_number, 0) + 1
	print("200 matchs IA contre IA : manches %s" % lengths)
