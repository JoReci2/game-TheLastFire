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


## Prépare un combat avec des mains imposées ; le joueur 0 (Alliance) commence.
func combat(a: Array, b: Array) -> MatchState:
	var m := MatchState.new(1)
	m.ban(0, "")
	m.ban(1, "")
	m.starter = 0
	m.buy(0, [])
	m.buy(1, [])
	var hands := [a, b]
	for i in 2:
		m.players[i].hand.assign(hands[i].map(func(id: String) -> Dictionary: return {"id": id}))
	return m


## Pose une pièce puis renonce à attaquer.
func calm(m: MatchState, side: int, index: int, row: int) -> bool:
	var ok := m.play(side, index, row)
	if m.attacker != 0:
		m.attack(side, 0)
	return ok


## Ajoute une pièce en jeu, sans attaque.
func put(m: MatchState, side: int, id: String, row := MatchState.FRONT) -> Dictionary:
	var unit := {"uid": m._uid(), "id": id, "row": row}
	m.boards[side].append(unit)
	return unit


## Le joueur 0 pose une pièce face à « theirs » ([id, ligne]) et attend sa cible.
func charge(id: String, theirs: Array, row := MatchState.FRONT, mine := []) -> MatchState:
	var m := combat([id, "pion"], ["pion"])
	for ally: String in mine:
		put(m, 0, ally, MatchState.BACK)
	for other: Array in theirs:
		put(m, 1, other[0], other[1])
	m.play(0, 0, row)
	return m


## Les Forces en jeu : [joueur 0, joueur 1].
func forces(m: MatchState) -> Array:
	return [0, 1].map(func(s: int) -> Array:
		return m.boards[s].map(func(u: Dictionary) -> int: return m.power_of(s, u)))


func ids(cards: Array) -> Array:
	return cards.map(func(c: Dictionary) -> String: return c.id)


func test_army_and_duration() -> void:
	var total := 0
	var skills := {}
	for id: String in CardDB.CARDS:
		total += CardDB.get_card(id).count
		skills[CardDB.get_card(id).skill] = true
	check([total, skills.size()], [16, 6], "16 pièces, un pouvoir par type")
	check([CardDB.nobles().size(), CardDB.army().size()], [5, 8], "5 types à acheter, 8 pièces")
	check(MatchState.max_match_seconds() <= 600.0, true, "10 minutes au maximum")


func test_bans() -> void:
	var m := MatchState.new(1)
	check(m.buy(0, []), false, "pas d'achat avant le retrait")
	check([m.ban(0, CardDB.PAWN), m.ban(0, "golem")], [false, false], "ni les Pions, ni une pièce inconnue")
	check([m.ban(0, CardDB.KNIGHT), m.ban(0, "")], [true, false], "un seul retrait")
	check([m.phase, m.players[1].removed], [MatchState.Phase.BAN, CardDB.KNIGHT], "on attend l'autre joueur")
	check([m.ban(1, ""), m.phase], [true, MatchState.Phase.BUY], "ne rien retirer est permis")
	check([m.players[0].offer.size(), m.players[1].offer.size()], [8, 6], "les deux exemplaires disparaissent")
	m.next_round()
	m._start_buy()
	check(CardDB.KNIGHT in m.players[1].offer, false, "pour tout le match")
	for level: int in AiPlayer.LEVELS:
		var n := MatchState.new(level)
		check(n.can_ban(0, AiPlayer.new(0, 3, level).choose_ban(n)), true, "retrait de l'IA valide")


func test_purchase() -> void:
	var m := MatchState.new(3)
	m.ban(0, "")
	m.ban(1, "")
	var p := m.players[0]
	p.embers = 8
	var queen := p.offer.find(CardDB.QUEEN)
	var king := p.offer.find(CardDB.KING)
	var rook := p.offer.find(CardDB.ROOK)
	check([m.buy(0, [queen, king]), m.buy(0, [rook, rook]), m.buy(0, [8])], [false, false, false], "achats interdits refusés")
	check([m.buy(0, [queen, rook]), p.embers, p.spent], [true, 0, 8], "braises débitées")
	check(ids(p.hand), ["dame", "tour", "pion", "pion", "pion", "pion"], "main complétée par des Pions")
	check([m.buy(0, []), m.phase], [false, MatchState.Phase.BUY], "un seul achat, on attend l'autre joueur")
	m.buy(1, [])
	check(m.phase, MatchState.Phase.COMBAT, "le combat commence")


func test_turns() -> void:
	var m := combat(["tour", "tour"], ["pion", "pion"])
	check([m.play(1, 0, 0), m.play(0, 5, 0), m.play(0, 0, 2)], [false, false, false], "coups interdits refusés")
	check([calm(m, 0, 0, 1), m.row_score(0, 1), m.turn], [true, 5, 1], "la pièce est sur sa ligne")
	m.pass_round(1)
	check(m.turn, 0, "l'autre continue après un passe")
	calm(m, 0, 0, 0)
	check(m.phase, MatchState.Phase.RESULT, "main vide = passe automatique")


func test_attack() -> void:
	var m := charge("tour", [["cavalier", 0], ["fou", 1]])
	var prey: int = m.boards[1][0].uid
	check([m.turn, m.can_play(0, 0), m.can_pass(0)], [0, false, false], "le tour attend l'attaque")
	check(m.preys(0), [prey] as Array[int], "l'avant abrite l'arrière")
	check([m.attack(1, 0), m.attack(0, m.boards[1][1].uid)], [false, false], "attaques interdites refusées")
	check([m.forecast(0, prey), m.boards[1].size()], [{"left": 0, "loss": 2}, 2], "résultat annoncé sans rien changer")
	check([m.attack(0, prey), forces(m), m.players[0].kills, m.players[1].fallen, m.turn], [true, [[3], [4]], 1, ["cavalier"] as Array[String], 1], "cible éliminée, riposte de moitié")
	check(m.attack(0, m.boards[1][0].uid), false, "une seule attaque")
	m = charge("pion", [["roi", 0]])
	m.attack(0, m.boards[1][0].uid)
	check([forces(m), m.players[1].kills], [[[], [4]], 1], "la riposte peut éliminer l'attaquant")
	m = charge("cavalier", [["fou", 1]])
	m.attack(0, 0)
	check([forces(m), m.turn], [[[5], [4]], 1], "l'attaque est facultative")
	m = charge("dame", [["fou", 0]], MatchState.BACK)
	check([m.attacker, m.turn], [0, 1], "depuis l'arrière, pas d'attaque")
	m = combat(["pion"], ["pion"])
	m.pass_round(0)
	m.play(1, 0, 0)
	check(m.phase, MatchState.Phase.RESULT, "sans cible, la manche se termine")


func test_rook_and_knight() -> void:
	var theirs := [["pion", 0], ["fou", 1]]
	check(charge("cavalier", theirs).preys(0).size(), 2, "le Cavalier saute l'avant")
	check(charge("dame", theirs).preys(0).size(), 1, "pas les autres")
	theirs.append(["tour", 0])
	for id: String in ["cavalier", "dame", "fou"]:
		var m := charge(id, theirs)
		check(m.preys(0), [m.boards[1][2].uid] as Array[int], "la Tour prend les attaques : " + id)
	theirs[2] = ["tour", 1]
	check(charge("cavalier", theirs).preys(0).size(), 3, "une Tour à l'arrière ne protège personne")


func test_bishop() -> void:
	var m := charge("fou", [["tour", 0]], MatchState.BACK)
	check(m.forecast(0, m.preys(0)[0]), {"left": 1, "loss": 0}, "annonce sans riposte")
	m.attack(0, m.preys(0)[0])
	check(forces(m), [[4], [1]], "depuis l'arrière, sans riposte")
	m = charge("fou", [["tour", 0]])
	m.attack(0, m.preys(0)[0])
	check(forces(m), [[2], [1]], "à l'avant, la riposte compte")


func test_queen() -> void:
	var m := charge("dame", [["fou", 0], ["pion", 0]])
	m.attack(0, m.preys(0)[0])
	check([m.turn, m.strikes, forces(m)], [0, 1, [[4], [2]]], "une deuxième attaque")
	m.attack(0, m.preys(0)[0])
	check([m.turn, forces(m)], [1, [[3], []]], "puis le tour passe")
	m = charge("dame", [["fou", 0], ["pion", 0]])
	m.attack(0, m.preys(0)[0])
	m.attack(0, 0)
	check([m.turn, m.boards[1].size()], [1, 1], "elle peut s'arrêter à une")
	m = charge("dame", [["fou", 0]])
	m.attack(0, m.preys(0)[0])
	check(m.turn, 1, "plus de cible, plus d'attaque")


func test_promotion() -> void:
	var m := charge("pion", [["pion", 0]])
	m.attack(0, m.preys(0)[0])
	check([forces(m), m.boards[0][0].has("promoted")], [[[6], []], true], "promu en éliminant")
	m = charge("pion", [["tour", 0]])
	m.attack(0, m.preys(0)[0])
	check(forces(m), [[], [3]], "éliminé, il n'est pas promu")
	m = charge("pion", [["fou", 0]], 0, ["roi"])
	m.attack(0, m.preys(0)[0])
	check(forces(m), [[6, 8], []], "le Roi l'aide encore après la promotion")


func test_king() -> void:
	var m := charge("tour", [["pion", 1]], 0, ["roi", "pion"])
	check(forces(m)[0], [6, 4, 7], "+2 aux autres pièces")
	m = charge("dame", [["roi", 0], ["fou", 0], ["fou", 0]])
	m.attack(0, m.preys(0)[0])
	check([m.phase, m.last_result.winner, m.last_result.mate, m.last_result.tie], [MatchState.Phase.RESULT, 0, true, false], "échec et mat, même avec moins de Force")
	check([m.last_result.key.id, m.players[1].captured], ["dame", ["roi"] as Array[String]], "coup décisif et Roi capturé")
	m = combat(["roi", "pion"], ["pion"])
	put(m, 1, "roi")
	put(m, 0, "pion").bonus = -1
	m.play(0, 0, 0)
	m.boards[0][-1].bonus = -4
	m.attack(0, m.preys(0)[0])
	check([m.last_result.mate, m.last_result.winner], [true, 1], "un Roi qui tombe sur la riposte perd aussi")


func test_captured() -> void:
	var m := combat(["cavalier", "fou"], ["pion"])
	put(m, 0, "cavalier").bonus = -4
	put(m, 0, "pion").bonus = -1
	m.players[0].fallen.assign(["tour", "pion"])
	m.pass_round(0)
	m.pass_round(1)
	check(m.players[0].captured, ["tour"] as Array[String], "un Pion revient toujours")
	m.next_round()
	check([m.players[0].offer.count("tour"), m.players[0].offer.count("fou"), m.players[0].offer.count("cavalier")], [1, 1, 1], "pièces capturées et gardées absentes de l'achat")
	m.buy(0, [])
	m.buy(1, [])
	check(ids(m.players[0].hand).slice(0, 3), ["cavalier", "fou", "pion"], "les pièces gardées sont en main")
	m.pass_round(0)
	m.pass_round(1)
	m.pass_round(0)
	m.next_round()
	check(m.players[0].offer.count("tour"), 2, "de retour une manche plus tard")


func test_kept_and_swap() -> void:
	var m := combat(["dame", "roi", "tour", "fou", "cavalier", "pion"], ["pion"])
	m.pass_round(0)
	m.pass_round(1)
	var p := m.players[0]
	check([ids(p.kept), p.spare.size()], [["dame", "roi", "tour"], 2], "les trois plus chères, sans Pion")
	var wanted: String = p.spare[1].id
	check([m.swap_kept(0, 2, 1), p.kept[2].id, p.spare[1].id], [true, wanted, "tour"], "échange")
	check([m.swap_kept(0, 3, 0), m.swap_kept(0, 0, 5)], [false, false], "échanges impossibles refusés")
	m.next_round()
	check(m.swap_kept(0, 0, 0), false, "trop tard une fois la manche suivante commencée")


func test_income_streak_and_ties() -> void:
	var m := combat(["tour"], ["pion"])
	m.players[0].embers = 25
	m.players[1].embers = 0
	calm(m, 0, 0, 0)
	m.pass_round(1)
	check([m.last_result.winner, m.players[0].embers, m.players[1].embers], [0, MatchState.MAX_EMBERS, 8], "victoire plafonnée, première défaite")
	m.next_round()
	check(m.starter, 0, "le vainqueur commence")
	m.buy(0, [])
	m.buy(1, [])
	calm(m, 0, 0, 0)
	m.pass_round(1)
	m.pass_round(0)
	check(m.players[1].embers, 18, "deuxième défaite de suite")
	m = combat(["pion"], ["pion"])
	m.players[0].spent = 4
	m.players[1].spent = 2
	calm(m, 0, 0, 0)
	calm(m, 1, 0, 0)
	check([m.last_result.winner, m.last_result.tie], [1, true], "égalité : le moins dépensier")
	m = combat(["pion", "pion"], ["pion", "pion"])
	calm(m, 0, 0, 0)
	calm(m, 1, 0, 0)
	m.pass_round(0)
	m.pass_round(1)
	check(m.last_result.winner, 0, "égalité : le premier à passer")


func test_opening_bonus() -> void:
	var m := MatchState.new(4)
	m.ban(0, "")
	m.ban(1, "")
	check([m.players[m.starter].embers, m.players[1 - m.starter].embers], [MatchState.START_EMBERS + 4, MatchState.START_EMBERS], "celui qui commence a 4 braises de plus")
	m.round_number = 2
	m._start_buy()
	check(m.players[m.starter].embers, MatchState.START_EMBERS + 4, "une seule fois")


## Ce que l'écran de fin de manche raconte.
func test_round_story() -> void:
	var m := combat(["dame", "pion"], ["fou", "pion"])
	m.play(0, 1, 1)
	m.play(1, 0, 0)
	m.attack(1, 0)
	m.play(0, 0, 0)
	m.attack(0, m.boards[1][0].uid)
	m.pass_round(1)
	check([m.last_result.winner, m.last_result.key.id, m.last_result.key.gap], [0, "dame", 8], "coup décisif, attaque et riposte comprises")
	check([m.players[0].fallen, m.players[1].fallen], [[] as Array[String], ["fou"] as Array[String]], "pièces perdues")
	m.next_round()
	check([m.swings.size(), m.players[1].fallen.size()], [0, 0], "nouvelle manche, nouveau récit")


## L'ordinateur imagine la suite sur une copie : le vrai match ne doit pas bouger.
func test_copy_is_harmless() -> void:
	var m := charge("dame", [["tour", 0], ["roi", 1]])
	var before := [forces(m), m.turn, m.attacker, ids(m.players[1].hand)]
	var hand: Array[Dictionary] = [{"id": "fou"}]
	var copy := m.copy_for(0, hand)
	copy.attack(0, copy.preys(0)[0])
	copy.attack(0, 0)
	copy.play(1, 0, 0)
	AiPlayer.new(0, 1, AiPlayer.Level.HARD).choose_action(m)
	check([forces(m), m.turn, m.attacker, ids(m.players[1].hand)], before, "le vrai match est intact")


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
	again.set_look("dame")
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
	var looks := Heroes.of_camp(CardDB.ALLIANCE) + Heroes.of_camp(CardDB.SHADOW)
	check(looks.size(), 40, "40 apparences")
	for id: String in looks:
		check(ResourceLoader.exists("res://assets/logos/%s.svg" % id), true, "logo de " + id)
		check(Heroes.title(id) != "", true, "nom de " + id)
	for id: String in CardDB.CARDS:
		check(ResourceLoader.exists("res://assets/logos/piece_%s.svg" % id), true, "logo de " + id)
		for deck: String in CardDB.DECKS:
			check(ResourceLoader.exists("res://assets/scenes/%s_%s.svg" % [id, deck]), true, "scène de " + id)
	check(Rewards.random_gear(1).keys(), Rewards.KINDS.keys(), "l'ordinateur porte les mêmes récompenses")


func test_levels() -> void:
	for case: Array in [[0, 1, 0, 100], [99, 1, 99, 100], [100, 2, 0, 150], [249, 2, 149, 150], [250, 3, 0, 200], [2700, 10, 0, 550]]:
		check(Progress.level_at(case[0]), {"level": case[1], "into": case[2], "needed": case[3]}, "niveau à %d XP" % case[0])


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
		check(Journey.my_deck(i) != Heroes.camp_of(Journey.STAGES[i].id), true, "camps opposés")
		check(i == 0 or Journey.STAGES[i].level >= Journey.STAGES[i - 1].level, true, "de plus en plus fort")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func test_challenges() -> void:
	var m := combat(["dame"], ["pion"])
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
	var used: Array[String] = ["tour", "dame", "tour"]
	check(p.record_match(true, Progress.Mode.TRAINING, AiPlayer.Level.HARD, "ombre", used, "maitre"), 250, "victoire difficile et premier défi")
	check(p.record_match(true, Progress.Mode.TRAINING, AiPlayer.Level.HARD, "ombre", used, "maitre"), 150, "le bonus d'un défi ne se gagne qu'une fois")
	p.record_match(false, Progress.Mode.TRAINING, 0, "alliance")
	p.set_manner(AiPlayer.Manner.THRIFTY)
	p.set_fullscreen(true)
	var again := Progress.new(path)
	check([again.by_deck, again.pieces, again.favourites(1)], [{"alliance": [1, 0], "ombre": [2, 2]}, {"tour": 4, "dame": 2}, ["tour"]], "statistiques conservées")
	check([again.challenges, again.manner, again.fullscreen], [["maitre"] as Array[String], AiPlayer.Manner.THRIFTY, true], "défis et réglages conservés")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string('{"manner": 99, "challenges": [3, "inconnu"], "by_deck": {"ombre": "x"}, "pieces": {"zzz": 4}, "fullscreen": 1}')
	file.close()
	again = Progress.new(path)
	check([again.manner, again.challenges.size(), again.by_deck.ombre, again.pieces, again.fullscreen], [AiPlayer.STYLES.size() - 1, 0, [0, 0], {}, false], "fichier abîmé toléré")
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
