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
	m.players[0].embers = 7
	m.players[0].offer.assign(["golem", "lupin", "hercule"])
	check(m.buy(0, [0, 2]), false, "achat trop cher refusé")
	check(m.buy(0, [0, 0]), false, "même carte deux fois refusée")
	check(m.buy(0, [7]), false, "position inconnue refusée")
	check(m.buy(0, [0, 1]), true, "achat valide")
	check(m.players[0].embers, 7 - CardDB.cost("golem") - CardDB.cost("lupin"), "braises débitées")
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
	check(Progress.new(path).gear, {"title": "porte_flamme", "frame": "", "back": ""}, "seule une récompense obtenue se porte")
	again.set_look("loki_givre")
	check(again.look, "loki", "une tenue pas encore obtenue rend son héros")
	again.xp = 700
	again.set_look("loki_givre")
	check(Progress.new(path).look, "loki_givre", "tenue conservée")
	FileAccess.open(path, FileAccess.WRITE).store_string('{"xp": 50, "gear": {"title": "porte_flamme", "frame": 3}}')
	check(Progress.new(path).gear, {"title": "", "frame": "", "back": ""}, "récompense non méritée ou abîmée ignorée")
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
	check(Rewards.describe(Rewards.next(4)), "Titre « Stratège » et 2 tenues", "palier avec deux tenues")
	for level: int in [5, 10, 15, 20]:
		var sides := Rewards.OUTFITS.filter(func(r: Dictionary) -> bool: return r.level == level).map(func(r: Dictionary) -> String: return CardDB.deck_of(r.hero))
		sides.sort()
		check(sides, [CardDB.ALLIANCE, CardDB.SHADOW], "une tenue par camp au niveau %d" % level)
	for outfit in Rewards.OUTFITS:
		check(ResourceLoader.exists("res://assets/personnages/%s.webp" % outfit.id), true, "dessin de " + outfit.name)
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
	m = charge("nemo", [["hercule", 0]])
	m.attack(0, m.boards[1][0].uid)
	check([forces(m, 0), m.players[1].kills], [[[1], [4]], 0], "la cible survit")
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
	for extra: Dictionary in [{"hidden": true}, {"frozen": 4}, {"safe": true}]:
		var m := combat(["recrue", "recrue"], ["recrue"])
		put(m, 1, "loki", 0, extra)
		m.play(0, 0, 0)
		check(m.attacker, 0, "carte protégée : %s" % extra)
	var m := charge("dorian", [["arthur", 0]], 1)
	m.attack(1, m.boards[0][0].uid)
	check(forces(m, 1), [[6], []], "Dorian ne craint pas la riposte")
	m = charge("loki", [["chaperon", 0]], 1)
	m.attack(1, m.boards[0][0].uid)
	check(forces(m, 1), [[], [4]], "le Chaperon rouge se renforce avant le coup")
	m = charge("cthulhu", [["arthur", 0], ["robin", 0]], 1)
	m.attack(1, m.boards[0][0].uid)
	check(forces(m, 1), [[8], [3]], "l'effet passe avant l'attaque, Arthur n'aide plus")
	m = combat(["recrue"], ["reine", "recrue"])
	put(m, 0, "lupin")
	put(m, 0, "robin", 1)
	m.turn = 1
	m.play(1, 0, 0, m.boards[0][0].uid)
	check(m.preys(1), [m.boards[0][0].uid] as Array[int], "l'abri tombe avec la dernière carte de l'avant")


# --- Effets ------------------------------------------------------------------------

func test_effects_never_hurt_their_owner() -> void:
	for id: String in CardDB.CARDS:
		var card := CardDB.get_card(id)
		check(card.has("debuff") or card.has("buff"), false, "%s : un seul effet" % id)
		if CardDB.is_hero(id):
			check([card.kind in ["buff", "debuff"], card.text != ""], [true, true], "%s : effet décrit" % id)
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
			var list := m.options(side, 0)
			calm(m, side, 0, 0, null if list.is_empty() else list[s % list.size()])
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
	check(forces(duel(1, "dracula", [], ["golem", "arthur"], 1), 1), [[5], [9, 3]], "Dracula")
	check(forces(duel(0, "van_helsing", [], ["dracula"]), 0)[0], [8], "Van Helsing face à l'Horreur")
	check(forces(duel(0, "van_helsing", [], ["loki"]), 0)[0], [4], "Van Helsing sans Horreur")
	var m := duel(1, "creature", [], [])
	check(m.score(1), 3, "la Créature sans défausse")
	m.players[1].discard.assign(["loki", "reine", "silver", "milady", "dorian"])
	check(m.score(1), 7, "la Créature plafonne à +4")
	check(forces(duel(1, "jekyll", ["loki"], []), 1)[0], [4, 3], "Jekyll")
	check(forces(duel(1, "jekyll", ["loki"], [], -1, {"kept": true}), 1)[0], [4, 9], "Hyde")
	check(forces(duel(1, "carmilla", [], ["hercule", "recrue"], 0), 1)[0], [6], "Carmilla copie Hercule")
	check(forces(duel(1, "carmilla", ["loki"], ["cyrano"], 1), 1)[0], [8, 4], "Carmilla copie Cyrano")
	check(forces(duel(1, "carmilla", [], ["holmes"]), 1)[0], [4], "Carmilla ne copie pas un malus")
	m = duel(1, "fantome", [], [])
	m.players[0].hand[0].id = "wukong"
	check([calm(m, 0, 0, 0), m.boards[0].size()], [true, 1], "effet annulé par le Fantôme")
	check(forces(duel(1, "cthulhu", [], ["golem", "robin", "recrue"]), 1), [[10], [8, 3, 1]], "Cthulhu")
	m = duel(1, "dorian", ["loki"], [])
	m._change(1, m.boards[1][1], -3)
	check(forces(m, 1)[0], [4, 6], "Dorian Gray")
	check(forces(duel(1, "cavalier", [], ["golem", "robin", "lupin"]), 1)[1], [8, 1, 3], "le Cavalier évite le Golem")
	m = duel(1, "invisible", ["loki"], ["van_helsing"])
	check([m.score(1), m.score(1, 0), m.score(0)], [8, 4, 4], "l'Homme invisible est caché à l'adversaire")
	m.pass_round(0)
	m.pass_round(1)
	check(m.last_result.scores, [8, 8], "il est révélé à la fin")


func test_adventure() -> void:
	var m := duel(0, "quasimodo", ["robin"], [], 0)
	m.players[1].hand.assign([{"id": "dracula"}, {"id": "cavalier"}, {"id": "recrue"}])
	check(m.options(1, 0), [m.boards[0][1].uid], "la carte protégée ne se vise pas")
	calm(m, 1, 1, 0)
	check(forces(m, 0)[0], [4, 2], "Quasimodo protège")
	m._eliminate(0, m.boards[0][1], 1)
	check(m.is_guarded(m.boards[0][0]), false, "plus de protection sans lui")
	m = duel(0, "nemo", [], [])
	m.players[1].hand.assign([{"id": "cavalier"}, {"id": "cavalier"}, {"id": "recrue"}])
	calm(m, 1, 0, 0)
	check(m.score(0), 5, "Nemo intouchable un tour")
	calm(m, 0, 0, 0)
	calm(m, 1, 0, 0)
	check(m.score(0), 2 + 2, "Nemo touché ensuite")
	check(forces(duel(0, "dartagnan", ["lupin", "nemo", "cyrano"], []), 0)[0][-1], 10, "d'Artagnan entouré")
	check(forces(duel(0, "dartagnan", ["robin"], []), 0)[0][-1], 4, "d'Artagnan seul")
	check(forces(duel(1, "milady", [], ["dartagnan", "nemo"], 0), 1), [[4], [4, 5]], "Milady et d'Artagnan")
	check(forces(duel(1, "milady", [], ["golem"]), 1)[0], [4], "Milady sans cible")
	for case: Array in [[1, 7], [0, 3]]:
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
	m.players[0].hand.assign([{"id": "arthur"}, {"id": "recrue"}])
	calm(m, 0, 0, 0)
	check(m.score(0), 3, "Moriarty piège la carte suivante")
	m = duel(1, "silver", [], [])
	check([m.players[1].hand.size(), m.score(1)], [2, 7], "Silver pioche")
	calm(m, 0, 0, 0)
	m.pass_round(1)
	check(m.last_result.scores, [2, 7], "Silver reste fidèle")
	check(forces(duel(0, "cyrano", ["robin"], [], 0), 0)[0], [8, 3], "Cyrano")
	check(forces(duel(0, "cyrano", [], []), 0)[0], [3], "Cyrano sans allié")
	check(forces(duel(0, "quichotte", [], ["hercule"]), 0)[0], [8], "Don Quichotte face à un géant")
	check(forces(duel(0, "quichotte", [], ["loki"]), 0)[0], [3], "Don Quichotte sans géant")


func test_tales() -> void:
	for case: Array in [[0, 8, 1], [1, 5, 2]]:
		var a := combat(["alice", "recrue"], ["recrue"])
		calm(a, 0, 0, 0, case[0])
		check([a.score(0), a.players[0].hand.size()], [case[1], case[2]], "Alice")
	var m := duel(1, "reine", [], ["robin", "lupin"], 1)
	check([forces(m, 1), m.players[1].kills, m.players[0].discard], [[[7], [4]], 1, ["lupin"] as Array[String]], "la Reine élimine")
	check(forces(duel(1, "reine", ["jekyll"], ["robin"]), 1), [[3, 7], [4]], "la Reine épargne son camp")
	check(forces(duel(1, "chapelier", ["loki"], ["hercule"], 1), 1), [[4, 3], [3]], "le Chapelier")
	check(forces(duel(1, "sorciere", [], ["robin", "lupin", "recrue", "arthur"]), 1), [[6], [4, 3, 3, 5]], "la Sorcière")
	check(forces(duel(1, "sorciere", [], ["robin"], -1, {}, 1), 1)[1], [4], "la Sorcière ne vise que la ligne d'en face")
	m = combat(["pinocchio", "recrue", "recrue", "recrue"], ["recrue"])
	calm(m, 0, 0, 0)
	m.pass_round(1)
	calm(m, 0, 0, 0)
	calm(m, 0, 0, 0)
	check(m.score(0), 5 + 4, "le nez de Pinocchio s'allonge")
	m = combat(["chat_botte", "robin"], ["recrue"])
	var ally := put(m, 0, "lupin")
	calm(m, 0, 0, 0, ally.uid)
	check([forces(m, 0)[0], m.players[0].hand.size()], [[6, 2], 1], "le Chat botté")
	m = combat(["cyrano", "recrue"], ["dracula", "recrue"])
	var red := put(m, 0, "chaperon")
	check(m.score(0), 3, "Chaperon rouge")
	calm(m, 0, 0, 0, red.uid)
	calm(m, 1, 0, 0, red.uid)
	check(forces(m, 0)[0], [9, 3], "Chaperon rouge ne réagit qu'une fois")


func test_legends() -> void:
	var m := duel(0, "arthur", ["robin", "golem"], [])
	check(forces(m, 0)[0], [5, 9, 6], "Arthur")
	m._eliminate(0, m.boards[0][2], 1)
	check(forces(m, 0)[0], [4, 8], "Arthur éliminé, sans pénalité")
	m = combat(["merlin", "robin", "recrue", "arthur"], ["recrue", "recrue"])
	calm(m, 0, 0, 0)
	check(m.players[0].hand.map(func(c: Dictionary) -> int: return CardDB.force(c)), [6, 2, 8], "Merlin renforce la main")
	calm(m, 1, 0, 0)
	check(m.pass_round(0), true, "Merlin laisse passer")
	check(forces(duel(1, "morgane", [], ["robin"], 0), 1), [[4], [2]], "Morgane")
	check(forces(duel(0, "robin", ["lupin", "hercule", "nemo"], []), 0)[0], [5, 8, 7, 4], "Robin aide les plus faibles")
	for s in 10:
		m = combat(["recrue"], ["baba_yaga", "loki"])
		m.rng.seed = s
		m.turn = 1
		calm(m, 1, 0, 0)
		check([m.score(1), m.players[1].hand.size()] in [[9, 1], [5, 2]], true, "Baba Yaga")
	m = duel(0, "wukong", [], [])
	m.players[1].hand.assign([{"id": "cavalier"}, {"id": "recrue"}])
	calm(m, 1, 0, 0)
	check(forces(m, 0)[0], [2, 3], "le clone reste")
	m = duel(0, "mulan", [], [], -1, {"seen": true})
	check(m.score(0), 3, "Mulan attend")
	m.pass_round(1)
	m.pass_round(0)
	check(m.last_result.scores, [7, 0], "Mulan se révèle")
	m = duel(1, "meduse", [], ["mulan"], 0)
	m.pass_round(0)
	m.pass_round(1)
	check(m.last_result.scores, [3, 3], "Méduse fige Mulan")
	m = combat(["hercule", "recrue"], ["recrue"])
	for i in 4:
		put(m, 1, "loki")
	calm(m, 0, 0, 0)
	check(m.score(0), 11, "Hercule face à la foule")
	m.pass_round(1)
	m.pass_round(0)
	check([m.players[0].kept, m.players[0].discard], [[] as Array[Dictionary], ["hercule"] as Array[String]], "Hercule part à la défausse")
	check(forces(duel(1, "loki", [], ["arthur", "hercule"]), 1)[0], [10], "Loki imite Hercule")
	check(forces(duel(1, "loki", [], ["recrue"]), 1)[0], [4], "Loki garde sa Force")
	m = combat(["recrue"], ["anubis", "recrue"])
	m.players[1].discard.assign(["reine", "loki"])
	put(m, 1, "silver")
	m.turn = 1
	calm(m, 1, 0, 0, 1)
	check([forces(m, 1)[0], m.players[1].hand[-1].id, m.players[1].discard], [[7, 4], "loki", ["reine"] as Array[String]], "Anubis")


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
