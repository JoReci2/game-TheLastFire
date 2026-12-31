extends Control
## Écrans du jeu : menu, achat, combat, résultats. Les règles sont dans MatchState.

const ME := 0
const FOE := 1
const FOE_DELAY := 1.1
const START_BANNER := 1.5   ## annonce de qui commence la manche
const FLIGHT := 0.43       ## une carte vole de la main à sa ligne
const CLOSE_UP := 1.1      ## plan rapproché d'une capacité qui détruit ou retourne une unité
const LUNGE := 0.24        ## la carte qui attaque bondit sur sa cible
const AIM_DELAY := 0.6     ## l'adversaire réfléchit avant de choisir sa cible
const FLING := 0.38        ## l'unité détruite quitte la ligne
const LONGEST := 600.0      ## un match avec chrono ne dépasse jamais 10 minutes
const HAND_STEP := 156.0
const ROW_TOP := {FOE: [142.0, 54.0], ME: [298.0, 384.0]}  ## hauteur des lignes Avant et Arrière

## Les pouvoirs qui ont droit à un plan rapproché, quand ils touchent une autre carte. Les autres s'annoncent par leur nom.
const CLOSE_UPS := {"dracula": "吸血", "cthulhu": "深淵", "reine": "処刑", "meduse": "石化", "robin": "義賊", "chapelier": "欺瞞"}

const RULES := """Gagnez 3 manches avant votre adversaire. Une manche se gagne au plus haut total de Force.

ACHAT. Dépensez vos braises pour choisir jusqu'à 6 cartes. Les places vides deviennent des Recrues gratuites.

COMBAT. Chacun son tour, posez une carte ou passez. Après avoir passé, vous ne jouez plus de la manche. Le vainqueur d'une manche commence la suivante.

ATTAQUE. Une carte posée à l'avant peut attaquer une carte adverse : la cible perd la Force de l'attaquant, qui perd la moitié de celle de la cible. À 0, une carte est éliminée. À l'arrière, une carte n'attaque pas et reste à l'abri tant que son camp a une carte à l'avant.

SOUTIENS. Merlin, Cyrano, Robin, Moriarty, la Sorcière et Anubis n'utilisent leur pouvoir que depuis l'arrière.

HÉROS. Chaque héros a un pouvoir unique : un bonus pour votre camp (étiquette verte) ou un malus pour l'adversaire (étiquette rose). Aucune carte ne vous pénalise.

GARDER. Jusqu'à 3 héros achetés et non joués restent pour la manche suivante. Les autres vont dans votre défausse, comme les héros joués ou éliminés.

ÉCONOMIE. Une victoire rapporte 12 braises, une défaite 8, puis 10 si elle suit une autre défaite. Chaque carte adverse éliminée en rapporte 1. Celui qui commence la manche 1 reçoit 2 braises de plus.

DECKS. L'Alliance et l'Ombre ont 20 héros chacune. Votre camp est tiré au sort, puis chacun élimine 2 cartes du deck adverse.

ÉGALITÉ. La manche va au moins dépensier, puis au premier à avoir passé."""

## Ce qu'on demande au joueur, selon le choix lié à la carte.
const ASK := {"enemy": "Choisissez une carte adverse.", "ally": "Choisissez une de vos cartes en jeu.",
	"discard": "Quel héros reprenez-vous en main ?", "mode": "Que fait Alice ?"}


const LEVEL_HINTS := {
	AiPlayer.Level.EASY: "L'adversaire achète au hasard et se trompe souvent. Idéal pour découvrir le jeu.",
	AiPlayer.Level.NORMAL: "L'adversaire dépense davantage, mais fait encore des erreurs.",
	AiPlayer.Level.HARD: "L'adversaire utilise toutes ses braises et ne fait pas de cadeau.",
	AiPlayer.Level.LEGEND: "L'adversaire connaît la vraie valeur de chaque carte et ne se trompe jamais.",
}

var game: MatchState
var ai: AiPlayer
var timed := true
var picks: Array[int] = []
var bans: Array[String] = []
var shown_deck := CardDB.ALLIANCE  ## deck affiché dans « Les teams »
var ban_left := 0.0
var selected := -1
var chosen_row := -1            ## ligne choisie, en attente d'une cible
var choices := []               ## réponses possibles pour la carte choisie
var buy_left := 0.0
var clocks: Array[float] = [0.0, 0.0]
var foe_wait := 0.0
var auto_left := 0.0
var journal: Array[String] = []
var last_played := ""
var last_uid := -1
var last_side := -1
var elapsed := 0.0              ## durée du match avec chrono
var grace := 0.0                ## annonce en cours : le chrono attend
var guided := false             ## match guidé, avec les conseils de Coach
var challenge := ""             ## défi en cours, ou ""
var stage := -1                 ## étape du parcours en cours, ou -1
var by_key := false             ## le joueur se sert du clavier : les cibles montrent leur touche
var targets: Array[Callable] = []  ## cibles possibles, dans l'ordre des touches 1 à 9
var manner := 0                 ## style de l'adversaire
var used: Array[String] = []    ## héros joués par le joueur dans le match
var swap_slot := -1             ## carte gardée que le joueur veut échanger
var won_challenge := ""          ## défi réussi par le match qui vient de finir
var overlay := ""               ## fenêtre ouverte en combat : "journal", "defausse" ou ""
var primary: Button             ## bouton principal de l'écran, activé par Entrée

var screen: Control
var sheet: CardSheet             ## fiche de la carte lue, en combat
var sheet_rest: Callable         ## ce que montre la fiche quand la souris ne survole rien
var fx: Fx
var sound: Sound
var _ticked := 0                  ## dernière seconde annoncée par le chrono
var ink := Style.INK             ## couleur du texte sur le décor de l'écran affiché
var clock_label: Label
var steps: Array[Dictionary] = []  ## suite de l'animation en cours : {"left": secondes, "run": Callable}
var unit_views: Array[Dictionary] = []  ## unités affichées : {"unit": Dictionary, "view": CardView}
var hand_views: Array[CardView] = []
var score_labels: Array[Label] = [null, null]
var shown_scores: Array[float] = [0.0, 0.0]
var score_tweens: Array = [null, null]
var result_shown := false
var quit_dialog: ConfirmationDialog
var progress := Progress.new()
var mode := Progress.Mode.TRAINING  ## seul mode jouable pour l'instant
var xp_gain := 0                 ## expérience rapportée par le dernier match
var looks: Array[String] = ["", ""]  ## héros dont le logo représente chaque joueur pendant le match
var gears: Array[Dictionary] = [{}, {}]  ## titre, cadre, dos de cartes et couleur du logo de chaque joueur


func _ready() -> void:
	get_window().min_size = Vector2i(1120, 630)
	_apply_window()
	theme = Style.theme()
	fx = Fx.new()
	add_child(fx)
	sound = Sound.new()
	add_child(sound)
	_apply_sound()
	quit_dialog = ConfirmationDialog.new()
	quit_dialog.title = "Quitter le match"
	quit_dialog.dialog_text = "Le match en cours sera perdu."
	quit_dialog.ok_button_text = "Quitter"
	quit_dialog.cancel_button_text = "Continuer à jouer"
	quit_dialog.confirmed.connect(show_menu)
	add_child(quit_dialog)
	if progress.look == "":
		show_creation()
	else:
		show_menu()


func _process(delta: float) -> void:
	if game == null or quit_dialog.visible:
		return
	_run_steps(delta)
	if game == null:
		return
	if timed:
		elapsed += delta
	grace -= delta
	match game.phase:
		MatchState.Phase.BAN:
			if timed:
				ban_left -= delta
				if ban_left <= 0:
					confirm_bans()
					return
			_update_clock(ban_left)
		MatchState.Phase.BUY:
			if timed:
				buy_left -= delta
				if buy_left <= 0:
					confirm_purchase()
					return
			_update_clock(buy_left)
		MatchState.Phase.COMBAT:
			var side := game.turn
			if timed and not waiting():
				clocks[side] -= delta
				if clocks[side] <= 0 and not busy():
					_do_pass(side)
					return
			_update_clock(clocks[side])
			if side == FOE and not busy():
				foe_wait -= delta
				if foe_wait <= 0:
					_foe_plays()
		MatchState.Phase.RESULT:
			if timed:
				auto_left -= delta
				if auto_left <= 0 and result_shown:
					next_round()


## Le chrono attend la fin des animations, tant que le match est sûr de finir en 10 minutes.
func waiting() -> bool:
	return (busy() or grace > 0) and _slack() > 0


## Secondes d'avance sur la durée maximale, si chacun utilisait désormais tout son temps.
func _slack() -> float:
	var rounds_left := MatchState.WINS_NEEDED * 2 - 1 - game.round_number
	var full_round := MatchState.BUY_SECONDS + 2 * MatchState.COMBAT_SECONDS + MatchState.RESULT_SECONDS
	return LONGEST - elapsed - rounds_left * full_round - maxf(0, clocks[0]) - maxf(0, clocks[1]) - MatchState.RESULT_SECONDS


## Les 5 dernières secondes du joueur s'entendent.
func _tick(seconds: float) -> void:
	var left := ceili(seconds)
	if timed and left != _ticked and left in range(1, 6) and not busy():
		sound.play("chrono")
	_ticked = left


func _update_clock(seconds: float) -> void:
	if game.phase != MatchState.Phase.COMBAT or game.turn == ME:
		_tick(seconds)
	if not is_instance_valid(clock_label):
		return
	clock_label.text = str(ceili(maxf(0, seconds))) if timed else "∞"
	clock_label.add_theme_color_override("font_color", Style.SUN if seconds < 8 and timed else Color.WHITE)


## Vrai pendant l'animation d'une carte : les règles ont déjà avancé, l'écran les rattrape.
func busy() -> bool:
	return not steps.is_empty()


func _later(seconds: float, run: Callable) -> void:
	steps.append({"left": seconds, "run": run})


func _run_steps(delta: float) -> void:
	for step in steps:
		step.left -= delta
	while not steps.is_empty() and steps[0].left <= 0:
		var step: Dictionary = steps.pop_front()
		step.run.call()


# --- Déroulé -----------------------------------------------------------------

func start_match(with_clock: bool, for_challenge := "") -> void:
	timed = with_clock
	guided = false
	stage = -1
	challenge = for_challenge
	# Le camp est tiré au sort à chaque match.
	_new_match(CardDB.DECKS.keys().pick_random())
	if challenge == "dos_au_mur":
		game.players[FOE].wins = MatchState.WINS_NEEDED - 1
		for p in game.players:
			p.embers = Challenges.COMEBACK_EMBERS
	show_ban(true)


## Un match sans chrono ni élimination, commenté pas à pas, contre un adversaire facile.
func start_guided() -> void:
	timed = false
	guided = true
	stage = -1
	challenge = ""
	_new_match(CardDB.ALLIANCE)
	game.starter = ME
	game.ban(ME, [])
	game.ban(FOE, [])
	game.players[ME].offer.assign(Coach.FIRST_OFFER)
	_begin_buy()


## Un match du parcours, contre l'adversaire de cette étape.
func start_stage(index: int) -> void:
	timed = progress.timed
	guided = false
	challenge = ""
	stage = index
	_new_match(Journey.my_deck(index))
	show_ban(true)


func difficulty() -> AiPlayer.Level:
	if stage >= 0:
		return Journey.STAGES[stage].level
	if guided:
		return AiPlayer.Level.EASY
	return AiPlayer.Level.HARD if challenge == "maitre" else progress.level


func _new_match(mine: String) -> void:
	game = MatchState.new(-1, [mine, CardDB.other_deck(mine)])
	manner = 0 if guided else progress.manner
	if stage >= 0:
		manner = Journey.STAGES[stage].manner
	elif manner == Progress.ANY_MANNER:
		manner = randi() % AiPlayer.STYLES.size()
	ai = AiPlayer.new(FOE, -1, difficulty(), manner)
	used = []
	elapsed = 0
	clocks = [MatchState.COMBAT_SECONDS, MatchState.COMBAT_SECONDS]
	looks = [progress.look, _foe_look(CardDB.other_deck(mine))]
	gears = [progress.gear, Rewards.random_gear(progress.player_level())]
	if stage >= 0:  # il porte le logo de son héros, aux couleurs de son camp
		looks[FOE] = Journey.STAGES[stage].id
		gears[FOE] = {"title": "", "frame": "", "back": gears[FOE].back, "color": ""}
	bans = []
	ban_left = MatchState.BAN_SECONDS
	steps = []
	fx.clear()
	fx.decks = [mine, CardDB.other_deck(mine)]
	sound.music(mine)


## L'ordinateur prend le logo d'un héros de son camp, différent de celui du joueur.
func _foe_look(deck: String) -> String:
	return CardDB.deck_cards(deck).filter(func(id: String) -> bool: return id != progress.look).pick_random()


func toggle_ban(id: String) -> void:
	var next := bans.duplicate()
	if id in next:
		next.erase(id)
	else:
		next.append(id)
	if game.can_ban(ME, next):
		bans = next
		sound.play("tampon" if id in next else "retrait")
		show_ban(false, id if id in next else "")


func confirm_bans() -> void:
	if game.ban(ME, bans):
		game.ban(FOE, ai.choose_bans(game))
		_begin_buy()


func _begin_buy() -> void:
	picks = []
	journal = []
	last_side = -1
	overlay = ""
	swap_slot = -1
	result_shown = false
	buy_left = MatchState.BUY_SECONDS
	fx.clear()
	fx.flash(0.3)
	show_buy(true)


func toggle_pick(index: int) -> void:
	var next := picks.duplicate()
	if index in next:
		next.erase(index)
	else:
		next.append(index)
	if game.can_buy(ME, next) and _refusal(index) == "":
		picks = next
		sound.play("choix" if index in next else "retrait")
		show_buy()


## Pourquoi une carte proposée ne peut pas être ajoutée, ou "".
func _refusal(index: int) -> String:
	var p := game.players[ME]
	if index in picks:
		return ""
	if challenge == "petit_budget" and CardDB.cost(p.offer[index]) > Challenges.MAX_COST:
		return "Défi"
	if p.kept.size() + picks.size() >= MatchState.HAND_SIZE:
		return "Main pleine"
	return "Trop chère" if not game.can_buy(ME, picks + [index]) else ""


func confirm_purchase() -> void:
	if not game.buy(ME, picks):
		return
	game.buy(FOE, ai.choose_purchase(game))
	sound.play("achat")
	clocks = [MatchState.COMBAT_SECONDS, MatchState.COMBAT_SECONDS]
	_unselect()
	journal.append("Vous commencez." if game.turn == ME else "L'adversaire commence.")
	grace = START_BANNER
	foe_wait = FOE_DELAY + START_BANNER  # l'adversaire attend la fin de l'annonce
	shown_scores = [0.0, 0.0]
	fx.flash(0.3)
	show_combat(true)
	fx.banner("Manche %d" % game.round_number, "Vous commencez" if game.turn == ME else "L'adversaire commence",
		Style.SUN if game.turn == ME else Style.accent(game.players[FOE].deck_id), game.turn == ME, START_BANNER)
	if game.turn == ME:
		sound.play("a_vous")


func _unselect() -> void:
	selected = -1
	chosen_row = -1
	choices = []


func select_card(index: int) -> void:
	if busy() or game.phase != MatchState.Phase.COMBAT or game.turn != ME:
		return
	var again := selected == index
	_unselect()
	overlay = ""
	if not again and game.can_play(ME, index):
		selected = index
	sound.play("choix" if selected >= 0 else "retrait")
	show_combat()


func _choice_kind() -> String:
	return CardDB.get_card(game.players[ME].hand[selected].id).choice


## La ligne d'abord, puis la cible si l'effet en demande une.
func play_selected(row: int) -> void:
	if selected < 0 or busy() or (challenge == "premiere_ligne" and row == MatchState.BACK):
		return
	choices = game.options(ME, selected, row)
	if choices.is_empty():
		_do_play(ME, selected, row, null)
	else:
		chosen_row = row
		show_combat()


func answer(choice: Variant) -> void:
	if chosen_row >= 0 and choice in choices:
		_do_play(ME, selected, chosen_row, choice)


func _do_play(side: int, index: int, row: int, choice: Variant) -> void:
	if busy() or not game.can_play(side, index):
		return
	var card: Dictionary = game.players[side].hand[index]
	var my_hand := game.players[ME].hand.duplicate()
	var before := _snapshot()
	var uid := game._next_uid
	if not game.play(side, index, row, choice):
		return
	overlay = ""
	if side == ME and CardDB.is_hero(card.id):
		used.append(card.id)
	last_played = card.id
	last_uid = uid
	var found := game._find(uid)
	last_side = side if found.is_empty() else found.side
	var masked: bool = side == FOE and not found.is_empty() and found.unit.has("hidden")
	journal.append("%s : %s%s" % ["Vous" if side == ME else "Adversaire", "une carte cachée" if masked else CardDB.title(card),
		_hand_changes(my_hand, card)])
	_unselect()
	_after_action()
	_animate_play(side, index, row, before, card, masked)


## Ce que la main du joueur a gagné ou perdu, en plus de la carte jouée.
func _hand_changes(before: Array[Dictionary], played: Dictionary) -> String:
	var hand := game.players[ME].hand
	var lost := before.filter(func(c: Dictionary) -> bool: return not is_same(c, played) and not hand.any(func(o: Dictionary) -> bool: return is_same(o, c)))
	var won := hand.filter(func(c: Dictionary) -> bool: return not before.any(func(o: Dictionary) -> bool: return is_same(o, c)))
	var parts: Array[String] = []
	if not lost.is_empty():
		parts.append("sans " + CardDB.title(lost[0]))
	if not won.is_empty() and won[0].id != played.id:
		parts.append("avec " + CardDB.title(won[0]))
	return "" if parts.is_empty() else ". Votre main : %s." % ", ".join(parts)


func _do_pass(side: int) -> void:
	if busy():
		return
	if game.attacker != 0 and game.turn == side:  # chrono écoulé pendant le choix de la cible
		game.attack(side, 0)
		_after_action()
		if not game.can_pass(side):  # la main est passée à l'autre, ou la manche est finie
			show_combat()
			_close_round()
			_call_player(side)
			return
	var before := _snapshot()
	if not game.pass_round(side):
		return
	journal.append("Vous passez." if side == ME else "L'adversaire passe.")
	_unselect()
	_after_action()
	show_combat()
	sound.play("passe")
	fx.pop("Passe", Vector2(520, 383 if side == ME else 140), 54, Color.WHITE)
	_close_round(_show_changes(before))
	_call_player(side)


## La carte qui vient d'arriver à l'avant attaque « prey », ou renonce avec 0.
func _do_attack(side: int, prey: int) -> void:
	if busy() or game.attacker == 0 or game.turn != side:
		return
	var before := _snapshot()
	var mine := game._find(game.attacker)
	var target := game._find(prey)
	if not game.attack(side, prey):
		return
	_after_action()
	if prey == 0:
		show_combat()
		_close_round()
		_call_player(side)
		return
	journal.append("%s attaque %s%s." % ["Une carte cachée" if _masked(side, mine.unit) else _unit_name(mine.unit), _unit_name(target.unit),
		", éliminée" if game._find(prey).is_empty() else ""])
	_animate_attack(side, mine.unit, target.unit, before)


func _unit_name(unit: Dictionary) -> String:
	return "Mister Hyde" if unit.id == "jekyll" and unit.has("kept") else CardDB.get_card(unit.id).name


func _foe_plays() -> void:
	var action := ai.choose_action(game)
	if action.has("prey"):
		_do_attack(FOE, action.prey)
	elif action.has("pass"):
		_do_pass(FOE)
	else:
		_do_play(FOE, action.index, action.row, action.choice)


func _after_action() -> void:
	won_challenge = ""
	foe_wait = AIM_DELAY if game.attacker != 0 else FOE_DELAY
	auto_left = MatchState.RESULT_SECONDS  # l'animation de fin est comprise : le match reste sous 10 minutes
	if game.phase == MatchState.Phase.OVER:
		if Challenges.achieved(challenge, game, ME):
			won_challenge = challenge
		xp_gain = progress.record_match(game.last_result.winner == ME, mode, difficulty(), game.players[ME].deck_id, used, won_challenge, stage)


func next_round() -> void:
	if game.next_round():
		_begin_buy()


# --- Animations ----------------------------------------------------------------

## Une carte que l'adversaire cache au joueur.
func _masked(side: int, unit: Dictionary) -> bool:
	return side == FOE and unit.has("hidden")


## Les cartes en jeu et leur Force, pour montrer ensuite ce qui a changé.
func _snapshot() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for side in 2:
		for unit: Dictionary in game.boards[side]:
			list.append({"unit": unit, "side": side, "power": 0 if _masked(side, unit) else game.power_of(side, unit), "status": _status(unit)})
	return list


func _status(unit: Dictionary) -> String:
	if unit.has("frozen"):
		return "Figée"
	if unit.has("muted"):
		return "Sans effet"
	if unit.has("no_buff"):
		return "Sans bonus"
	if unit.has("tiny"):
		return "Minuscule"
	if unit.has("hidden"):
		return "Cachée"
	if game.is_guarded(unit):
		return "Protégée"
	if unit.has("bites"):
		return "Mordue"
	if unit.has("scared"):
		return "Effrayée"
	return ""


## Camp où se trouve une unité, ou -1 si elle a quitté le plateau.
func _side_of(unit: Dictionary) -> int:
	for side in 2:
		for other: Dictionary in game.boards[side]:
			if is_same(other, unit):
				return side
	return -1


func _view_of(unit: Dictionary) -> CardView:
	for shown in unit_views:
		if is_same(shown.unit, unit) and is_instance_valid(shown.view):
			return shown.view
	return null


static func _center(view: Control) -> Vector2:
	return view.global_position + view.size / 2


func _animate_play(side: int, index: int, row: int, before: Array[Dictionary], card: Dictionary, masked: bool) -> void:
	var gone: Array[CardView] = []
	var turned := {}
	var touched := false
	for old in before:
		var now := _side_of(old.unit)
		var view := _view_of(old.unit)
		if view == null:
			continue
		if now < 0:
			gone.append(view)
		elif now != old.side:
			turned[view] = old.unit
		elif not _masked(now, old.unit):
			touched = touched or game.power_of(now, old.unit) != old.power or _status(old.unit) != old.status
	var from := Vector2(1040, -110)
	if side == ME and index < hand_views.size():
		from = _center(hand_views[index])
		hand_views[index].modulate.a = 0
	for view in hand_views:
		view.disabled = true
		view.queue_redraw()
	for shown in unit_views:
		shown.view.targetable = false
		shown.view.queue_redraw()
	for row_view: RowView in screen.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is RowView):
		row_view.target = false
		row_view.queue_redraw()
	var to := _landing(row)
	fx.fly(card, masked, from, to, FLIGHT, gears[side].back, side == FOE, game.players[side].deck_id)
	sound.play("vol", 0.08)
	var at := FLIGHT
	touched = touched or not gone.is_empty() or not turned.is_empty()
	var played := game._find(last_uid)
	var active: bool = CardDB.is_hero(card.id) and not masked and not (not played.is_empty() and played.unit.has("muted"))
	var close: bool = active and touched and CLOSE_UPS.has(card.id)
	if close:
		_later(at, func() -> void:
			sound.play("capacite")
			fx.close_up(card.id, CardDB.get_card(card.id).skill, CLOSE_UPS[card.id], CLOSE_UP))
		at += CLOSE_UP
	if not gone.is_empty() or not turned.is_empty():
		_later(at, _strike.bind(gone))
		at += FLING if not gone.is_empty() else 0.0
	var old_places := {}
	for view: CardView in turned:
		old_places[view] = _center(view)
	_later(at, _land.bind(index if side == ME else -1, to, before, turned.values(), old_places.values()))
	if active and not close:
		_later(at, func() -> void: fx.pop(CardDB.get_card(card.id).skill, to - Vector2(0, 54), 28, Style.SUN, 1.1))


## L'attaquant bondit sur sa cible, puis l'écran montre les Forces restantes.
func _animate_attack(side: int, mine: Dictionary, target: Dictionary, before: Array[Dictionary]) -> void:
	var from := _view_of(mine)
	var to := _view_of(target)
	for shown in unit_views:
		shown.view.targetable = false
		shown.view.queue_redraw()
	if from == null or to == null:
		_later(0.0, _settle.bind(side, before))
		return
	from.z_index = 5
	var home := from.position
	var gap := _center(to) - _center(from)
	var t := create_tween()
	t.tween_property(from, "position", home + gap * 0.72, LUNGE).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
	t.tween_property(from, "position", home, 0.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	sound.play("vol", 0.08)
	var hit := _center(to)
	var gone: Array[CardView] = []
	for view: CardView in [from, to]:
		if _side_of(mine if view == from else target) < 0:
			gone.append(view)
	_later(LUNGE, func() -> void:
		fx.burst(hit, 26, [Color.WHITE, Style.SUN, Style.accent(game.players[side].deck_id)], 480)
		if gone.is_empty():
			sound.play("pose", 0.08)
		_strike(gone))
	_later(LUNGE + (FLING if not gone.is_empty() else 0.2), _settle.bind(side, before))


func _settle(side: int, before: Array[Dictionary]) -> void:
	show_combat()
	_close_round(_show_changes(before))
	_call_player(side)


## Place où se posera la carte qui vient d'être jouée.
func _landing(row: int) -> Vector2:
	var found := game._find(last_uid)
	if not found.is_empty():
		row = found.unit.row
	var count := 0
	var place := 0
	for unit: Dictionary in game.boards[last_side]:
		if unit.row == row:
			if unit.uid == last_uid:
				place = count
			count += 1
	return Vector2(34, ROW_TOP[last_side][row]) + RowView.slot(place, count, 900) + CardView.SMALL / 2


func _strike(gone: Array[CardView]) -> void:
	fx.flash(0.3)
	for view in gone:
		if is_instance_valid(view):
			fx.fling(view)
	if not gone.is_empty():
		sound.play("destruction", 0.05)
		var shake := create_tween()
		for offset: float in [9, -7, 4, 0]:
			shake.tween_property(screen, "position", Vector2(offset, -offset), 0.065)


func _land(hand_index: int, to: Vector2, before: Array[Dictionary], turned: Array, old_places: Array) -> void:
	show_combat()
	sound.play("pose", 0.08)
	fx.flash(0.18, 0.3)
	fx.burst(to, 22, [Color.WHITE, Style.SUN, Style.accent(game.players[last_side].deck_id)], 420)
	_show_changes(before)
	for shown in unit_views:
		if not before.any(func(old: Dictionary) -> bool: return is_same(old.unit, shown.unit)):
			shown.view.scale = Vector2.ONE * 1.6
			create_tween().tween_property(shown.view, "scale", Vector2.ONE, 0.26).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	for i in turned.size():
		var view := _view_of(turned[i])
		if view:
			var end := view.position
			view.position += old_places[i] - _center(view)
			create_tween().tween_property(view, "position", end, 0.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUART)
	if hand_index >= 0:
		for i in range(hand_index, hand_views.size()):
			_slide(hand_views[i], Vector2(HAND_STEP, 0), 0.3)
	_close_round()
	_call_player(ME if hand_index >= 0 else FOE)


## Prévient le joueur que l'adversaire vient de finir son tour.
func _call_player(who_played: int) -> void:
	if who_played == FOE and game.phase == MatchState.Phase.COMBAT and game.turn == ME:
		sound.play("a_vous")


## Fait sauter les gains et pertes au-dessus des cartes. Renvoie vrai si quelque chose a changé.
func _show_changes(before: Array[Dictionary]) -> bool:
	var changed := false
	var gains := {"bonus": false, "malus": false}
	for old in before:
		var view := _view_of(old.unit)
		if view == null or view.masked:
			continue
		var gap: int = view.power - old.power
		if gap != 0:
			changed = true
			gains["bonus" if gap > 0 else "malus"] = true
			fx.pop("%+d" % gap, _center(view) - Vector2(0, 26), 32, Color("8dffb0") if gap > 0 else Color("ff9ab4"))
		if _side_of(old.unit) != old.side:
			changed = true
			gains.malus = true
			fx.pop("Change de camp", _center(view) + Vector2(0, 20), 26)
	for id: String in gains:
		if gains[id]:
			sound.play(id)
	return changed


func _slide(view: Control, offset: Vector2, seconds: float, delay := 0.0) -> void:
	var end := view.position
	view.position += offset
	create_tween().tween_property(view, "position", end, seconds).set_delay(delay).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUART)


## Fin de manche : le rayon du vainqueur envahit l'écran, puis le résultat s'affiche.
func _close_round(watch := false) -> void:
	if game.phase not in [MatchState.Phase.RESULT, MatchState.Phase.OVER]:
		return
	var wait := 0.8 if watch else 0.0  # le temps de voir les révélations de fin de manche
	_later(wait + 0.45, func() -> void:
		fx.share = 1.05 if game.last_result.winner == ME else -0.05
		fx.force = 2.4)
	_later(wait + 1.05, _show_result)


# --- Écrans ------------------------------------------------------------------

func _new_screen(backdrop: Backdrop) -> void:
	if is_instance_valid(screen):
		screen.hide()
		screen.queue_free()
	screen = Control.new()
	screen.size = Vector2(1280, 720)
	add_child(screen)
	screen.add_child(backdrop)
	unit_views = []
	hand_views = []
	primary = null


func _label(text: String, pos: Vector2, font_size := 16, color := ink, width := 0.0, parent: Control = null) -> Label:
	var l := Label.new()
	if width > 0:  # avant le texte, sinon la largeur du texte non coupé reste imposée
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.text = text
	l.position = pos
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	if font_size >= 20:
		l.add_theme_font_override("font", Style.TITLE)
	if width > 0:
		l.custom_minimum_size.x = width
		l.size.x = width
	(parent if parent else screen).add_child(l)
	return l


## Grand titre avec contour.
func _headline(text: String, pos: Vector2, font_size: int, color: Color, edge: Color, japanese := false) -> Label:
	var l := Fx.outlined(text, font_size, color, edge, Style.JAPANESE if japanese else Style.TITLE)
	l.position = pos
	screen.add_child(l)
	return l


func _button(text: String, rect: Rect2, action: Callable, main_action := false) -> Button:
	var b := Button.new()
	b.text = text
	b.position = rect.position
	b.size = rect.size
	b.pressed.connect(func() -> void: sound.play("clic"))
	b.pressed.connect(action)
	if main_action:
		primary = b
		b.add_theme_font_size_override("font_size", 25)
		for state: String in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
			b.add_theme_stylebox_override(state, Style.button_box(state, true))
	screen.add_child(b)
	return b


func _logo(id: String, rect: Rect2, deck := "", color := "") -> LogoView:
	var view := LogoView.create(id, rect, deck, color)
	screen.add_child(view)
	return view


## Le logo du joueur dans les menus, avec sa couleur.
func _my_logo() -> void:
	_logo(progress.look, Rect2(960, 220, 270, 270), "", progress.gear.color)


func _bar(side: int, pos: Vector2, details: String, color: Color) -> void:
	var p := game.players[side]
	var bar := PlayerBar.new()
	bar.position = pos
	bar.size = Vector2(900, 38)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.player_name = "%s, %s" % ["Vous" if side == ME else _foe_name(), _deck_name(p.deck_id)]
	bar.deck = p.deck_id
	bar.ink = color
	bar.wins = p.wins
	bar.embers = p.embers
	bar.details = details
	bar.active = game.phase == MatchState.Phase.COMBAT and game.turn == side
	screen.add_child(bar)


func _foe_name() -> String:
	if stage >= 0:
		return CardDB.get_card(Journey.STAGES[stage].id).name
	return "Ordi" if manner == 0 else "Ordi " + AiPlayer.STYLES[manner].name.to_lower()


## Le nom du camp dans une phrase : « l'Ombre ».
static func _deck_name(deck: String) -> String:
	var deck_name: String = CardDB.DECKS[deck].name
	return deck_name[0].to_lower() + deck_name.substr(1)


func show_menu() -> void:
	game = null
	steps = []
	fx.clear()
	sound.music("menu")
	_new_screen(Backdrop.create(Backdrop.Mode.MENU, CardDB.ALLIANCE))
	var good := _logo("arthur", Rect2(70, 270, 320, 320))
	var evil := _logo("dracula", Rect2(890, 270, 320, 320))
	_slide(good, Vector2(-120, 0), 0.5)
	_slide(evil, Vector2(120, 0), 0.5)
	var japanese := _headline("最後の炎", Vector2(0, 34), 54, Style.SUN, Style.INK, true)
	var title := _headline("The Last Fire", Vector2(0, 92), 104, Color.WHITE, Style.INK)
	for l: Label in [japanese, title]:
		l.size.x = 1280
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_panel(Rect2(24, 20, 296, 76))
	screen.add_child(XpBar.create(progress.xp, Rect2(36, 32, 272, 52)))
	var entries := {"Jouer": show_play, "Teams": show_decks, "Paramètres": show_settings, "Règles": show_rules,
		"Quitter": func() -> void: get_tree().quit()}
	if progress.played == 0:  # un nouveau joueur commence par le match guidé
		entries = {"Match guidé": start_guided}.merged(entries)
	for i in entries.size():
		_button(entries.keys()[i], Rect2(470, 282, 340, 68) if i == 0 else Rect2(490, 304 + i * 66, 300, 52), entries.values()[i], i == 0)


## Avant un match : le mode, la difficulté, puis le style de l'adversaire.
func show_play() -> void:
	game = null
	_new_screen(Backdrop.create(Backdrop.Mode.ONE, CardDB.ALLIANCE))
	ink = Style.INK
	_my_logo()
	screen.add_child(FrameView.create({"title": progress.gear.title, "frame": ""}, Rect2(945, 220, 300, 310)))
	_button("Changer d'apparence", Rect2(960, 644, 270, 58), show_looks)
	_label("Jouer", Vector2(60, 28), 48)
	_panel(Rect2(60, 104, 850, 520))
	_label("Mode", Vector2(100, 112), 26)
	_mark_chosen(_button("Entraînement", Rect2(104, 152, 246, 54), show_play))
	_label("Contre l'ordinateur", Vector2(104, 212), 16, ink, 246)
	var coming := ["Décontracté", "Compétitif"]
	for i in coming.size():
		var left := 362 + i * 258
		_button(coming[i], Rect2(left, 152, 246, 54), show_play).disabled = true
		_label("1v1 en ligne, à venir", Vector2(left, 212), 16, ink, 246)
	_label("Difficulté", Vector2(100, 242), 26)
	for level: int in AiPlayer.LEVELS:
		var choice := _button(AiPlayer.LEVELS[level].name, Rect2(104 + level * 194, 282, 186, 50), _choose_level.bind(level))
		if level == progress.level:
			_mark_chosen(choice)
	_label("Adversaire", Vector2(100, 340), 26)
	for i in AiPlayer.STYLES.size() + 1:
		var manner_id := i - 1  # d'abord « Au hasard »
		var choice := _button("Au hasard" if i == 0 else AiPlayer.STYLES[manner_id].name, Rect2(104 + i * 155, 380, 146, 50), _choose_manner.bind(manner_id))
		if manner_id == progress.manner:
			_mark_chosen(choice)
	var about: String = "Un style différent à chaque match." if progress.manner == Progress.ANY_MANNER else "Cet adversaire " + AiPlayer.STYLES[progress.manner].hint
	_label(LEVEL_HINTS[progress.level] + "\n" + about, Vector2(104, 442), 17, ink, 770)
	screen.add_child(XpBar.create(progress.xp, Rect2(104, 552, 390, 52)))
	_label("Victoire : +%d XP. Défaite : +%d XP.\nMatchs gagnés : %d sur %d\n%s" % [Progress.win_xp(progress.level), Progress.XP_LOSS,
		progress.won, progress.played, _next_reward()], Vector2(520, 538), 15)
	_button("Retour", Rect2(72, 648, 150, 56), show_menu)
	_button("Défis", Rect2(240, 648, 140, 56), show_challenges)
	_button("Parcours", Rect2(398, 648, 172, 56), show_journey)
	_button("Lancer le match", Rect2(590, 640, 310, 66), func() -> void: start_match(progress.timed), true)


func _choose_manner(id: int) -> void:
	progress.set_manner(id)
	show_play()


## Les huit adversaires du parcours : battus, à affronter ou à venir.
func show_journey() -> void:
	game = null
	_new_screen(Backdrop.create(Backdrop.Mode.ONE, CardDB.ALLIANCE))
	ink = Style.INK
	_label("Parcours", Vector2(60, 28), 48)
	_label("Huit adversaires, de plus en plus forts. Après une défaite, vous affrontez le même. La première victoire contre chacun rapporte %d XP de plus, et %d contre le dernier." % [
		Journey.BONUS_XP, Journey.LAST_BONUS_XP], Vector2(330, 34), 16, ink, 760)
	for i in Journey.STAGES.size():
		var foe := Journey.STAGES[i]
		var at := Vector2(60 + (i % 4) * 294, 108 + (i / 4) * 264)
		_panel(Rect2(at, Vector2(278, 248)))
		var face := _logo(foe.id, Rect2(at + Vector2(89, 14), Vector2(100, 100)))
		var lines := [_label("%d. %s" % [i + 1, CardDB.get_card(foe.id).name], at + Vector2(0, 116), 23, Style.INK, 278),
			_label("%s, %s" % [AiPlayer.LEVELS[foe.level].name, AiPlayer.STYLES[foe.manner].name.to_lower()], at + Vector2(0, 150), 17, Style.INK, 278)]
		if i == progress.journey:
			_button("Affronter", Rect2(at + Vector2(44, 184), Vector2(190, 50)), start_stage.bind(i), true)
		else:
			var beaten := i < progress.journey
			lines.append(_label("Battu" if beaten else "À venir", at + Vector2(0, 192), 22, CardView.UP.darkened(0.25) if beaten else Color(Style.INK, 0.55), 278))
			face.modulate.a = 1.0 if beaten else 0.45
		for line: Label in lines:
			line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_button("Retour", Rect2(72, 648, 220, 56), show_play, progress.journey == Journey.STAGES.size())
	if progress.journey == Journey.STAGES.size():
		_label("Parcours terminé !", Vector2(330, 654), 28)
	if progress.journey > 0:
		_button("Recommencer", Rect2(1000, 648, 220, 56), func() -> void:
			progress.restart_journey()
			show_journey())


## Les défis et les statistiques du joueur.
func show_challenges() -> void:
	_new_screen(Backdrop.create(Backdrop.Mode.ONE, CardDB.ALLIANCE))
	ink = Style.INK
	_label("Défis", Vector2(60, 28), 48)
	_label("Un défi réussi rapporte %d XP de plus, une seule fois. Il se joue à la difficulté choisie dans Jouer (%s)." % [
		Challenges.BONUS_XP, AiPlayer.LEVELS[progress.level].name], Vector2(230, 40), 16, ink, 640)
	for i in Challenges.ALL.size():
		var item := Challenges.ALL[i]
		var at := Vector2(60 + (i % 3) * 392, 106 + (i / 3) * 192)
		_panel(Rect2(at, Vector2(376, 176)))
		_label(item.name, at + Vector2(20, 8), 25, Style.INK)
		_label(item.text, at + Vector2(20, 46), 17, Style.INK, 336)
		_button("Relever", Rect2(at + Vector2(20, 114), Vector2(150, 46)), start_match.bind(progress.timed, item.id))
		if item.id in progress.challenges:
			_label("Réussi", at + Vector2(200, 120), 24, CardView.UP.darkened(0.25))
	_panel(Rect2(60, 494, 1160, 136))
	_label("Statistiques", Vector2(82, 500), 25, Style.INK)
	var lines: Array[String] = ["Matchs gagnés : %d sur %d" % [progress.won, progress.played]]
	for deck: String in CardDB.DECKS:
		lines.append("Avec %s : %d sur %d" % [_deck_name(deck), progress.by_deck[deck][1], progress.by_deck[deck][0]])
	_label("\n".join(lines), Vector2(82, 540), 17, Style.INK)
	_label("Vos héros les plus joués", Vector2(520, 500), 25, Style.INK)
	var best := progress.favourites(5)
	if best.is_empty():
		_label("Ils apparaîtront après votre prochain match.", Vector2(520, 544), 17, Style.INK)
	for i in best.size():
		var card := CardView.create(best[i], true, 1.0, Vector2(118, 76))
		card.position = Vector2(526 + i * 138, 542)
		card.status = "%d fois" % progress.heroes[best[i]]
		screen.add_child(card)
	_button("Retour", Rect2(72, 648, 220, 56), show_play, true)


## Le logo que l'adversaire verra en face de lui.
func show_looks() -> void:
	_new_screen(Backdrop.create(Backdrop.Mode.ONE, CardDB.ALLIANCE))
	ink = Style.INK
	_label("Apparence", Vector2(60, 28), 48)
	_look_tabs(show_looks)
	_panel(Rect2(60, 106, 850, 522))
	_logo_grid(progress.look, _choose_look)
	_my_logo()
	_logo_name(progress.look)
	_button("Retour", Rect2(72, 648, 220, 56), show_play, true)
	_label("Changer de logo ne change pas vos cartes.", Vector2(330, 662), 16)


## Au premier lancement, le joueur crée son personnage en choisissant le logo qui le représente.
func show_creation(chosen := "") -> void:
	_new_screen(Backdrop.create(Backdrop.Mode.ONE, CardDB.ALLIANCE))
	ink = Style.INK
	sound.music("menu")
	_label("Créez votre personnage", Vector2(60, 24), 48)
	_panel(Rect2(60, 106, 850, 522))
	_logo_grid(chosen, func(id: String) -> void:
		sound.play("choix")
		show_creation(id))
	if chosen != "":
		_logo(chosen, Rect2(960, 220, 270, 270))
		_logo_name(chosen)
	_label("Vous pourrez en changer à tout moment dans Jouer, puis Apparence.", Vector2(82, 658), 16)
	var start := _button("Commencer", Rect2(960, 640, 270, 66), func() -> void:
		progress.set_look(chosen)
		show_menu(), true)
	start.disabled = chosen == ""


## Les logos des 40 héros, par camp. « choose » reçoit l'identifiant du héros cliqué.
func _logo_grid(chosen: String, choose: Callable) -> void:
	_label("Choisissez votre logo : c'est lui que votre adversaire verra.", Vector2(82, 118), 20)
	var top := 158.0
	for deck: String in CardDB.DECKS:
		_label(CardDB.DECKS[deck].name, Vector2(82, top), 22, Style.accent_dark(deck))
		var ids := CardDB.deck_cards(deck)
		for i in ids.size():
			var tile := LookButton.create(ids[i], ids[i] == chosen)
			tile.position = Vector2(82 + (i % 10) * 81, top + 36 + (i / 10) * 88)
			tile.pressed.connect(choose.bind(ids[i]))
			screen.add_child(tile)
		top += 226


## Le nom du héros choisi, sous son logo.
func _logo_name(id: String) -> void:
	var title := _label(CardDB.get_card(id).name, Vector2(930, 504), 30)
	title.size.x = 330
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _look_tabs(current: Callable) -> void:
	var tabs := {"Logo": show_looks, "Couleurs": show_colors, "Récompenses": show_rewards}
	for i in tabs.size():
		var tab := _button(tabs.keys()[i], Rect2(340 + i * 188, 36, 178, 52), tabs.values()[i])
		if tabs.values()[i] == current:
			_mark_chosen(tab)


## Les couleurs de logo, deux tous les 5 niveaux, après celle du camp.
func show_colors() -> void:
	_new_screen(Backdrop.create(Backdrop.Mode.ONE, CardDB.ALLIANCE))
	ink = Style.INK
	_label("Apparence", Vector2(60, 28), 48)
	_look_tabs(show_colors)
	_panel(Rect2(60, 106, 850, 522))
	var colors: Array[Dictionary] = [{}]
	colors.append_array(Rewards.COLORS)
	for i in colors.size():
		var choice := RewardButton.create("color", colors[i], progress.player_level(), colors[i].get("id", "") == progress.gear.color, progress.look)
		choice.position = Vector2(81 + (i % 5) * 164, 134 + (i / 5) * 240)
		choice.pressed.connect(_choose_color.bind(choice.id))
		screen.add_child(choice)
	_my_logo()
	_logo_name(progress.look)
	_button("Retour", Rect2(72, 648, 220, 56), show_play, true)
	_label("Une couleur change votre logo, pas vos cartes.", Vector2(330, 662), 16)


func _choose_color(id: String) -> void:
	sound.play("choix")
	progress.set_gear("color", id)
	show_colors()


func _next_reward() -> String:
	var rewards := Rewards.next(progress.player_level())
	return "Toutes les récompenses sont à vous !" if rewards.is_empty() else "Niveau %d : %s" % [rewards[0].level, Rewards.describe(rewards)]


## Titre, cadre et dos de cartes obtenus avec les niveaux. Rien ici ne change la force du joueur.
func show_rewards() -> void:
	_new_screen(Backdrop.create(Backdrop.Mode.ONE, CardDB.ALLIANCE))
	ink = Style.INK
	_label("Apparence", Vector2(60, 28), 48)
	_look_tabs(show_rewards)
	_panel(Rect2(60, 106, 850, 522))
	var top := 110.0
	for kind: String in ["title", "frame", "back"]:
		_label({"title": "Titres", "frame": "Cadres", "back": "Dos de cartes"}[kind], Vector2(82, top), 22, Style.INK)
		var choices_shown: Array[Dictionary] = [{}]
		choices_shown.append_array(Rewards.of_kind(kind))
		for i in choices_shown.size():
			var choice := RewardButton.create(kind, choices_shown[i], progress.player_level(), choices_shown[i].get("id", "") == progress.gear[kind])
			choice.position = Vector2(82 + i * 116, top + 36)
			if kind == "title":
				choice.position = Vector2(82 + (i % 4) * 204, top + 36 + (i / 4) * 47)
			choice.pressed.connect(_choose_reward.bind(kind, choice.id))
			screen.add_child(choice)
		top += 136 if kind == "title" else 178
	_my_logo()
	screen.add_child(FrameView.create(progress.gear, Rect2(942, 128, 304, 464)))
	_button("Retour", Rect2(72, 648, 220, 56), show_play, true)
	var next := _label(_next_reward() + "\nCes récompenses sont visuelles : elles ne donnent aucun avantage.", Vector2(330, 650), 16)
	next.size.x = 580


func _choose_reward(kind: String, id: String) -> void:
	sound.play("choix")
	progress.set_gear(kind, id)
	show_rewards()


func _choose_look(id: String) -> void:
	sound.play("choix")
	progress.set_look(id)
	show_looks()


func _choose_level(level: int) -> void:
	progress.set_level(level)
	show_play()


func _open_deck(deck: String) -> void:
	shown_deck = deck
	show_decks()


func _panel(rect: Rect2) -> Panel:
	var panel := Panel.new()
	var box := Style.box(Color(1, 1, 1, 0.94), false, 10)
	box.shadow_color = Color(Style.INK, 0.25)
	box.shadow_size = 1
	box.shadow_offset = Vector2(0, 6)
	panel.add_theme_stylebox_override("panel", box)
	panel.position = rect.position
	panel.size = rect.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(panel)
	return panel


func show_rules() -> void:
	_new_screen(Backdrop.create(Backdrop.Mode.ONE, CardDB.ALLIANCE))
	ink = Style.INK
	_my_logo()
	_label("Règles", Vector2(60, 28), 48)
	_panel(Rect2(60, 90, 850, 540))
	_label(RULES, Vector2(82, 100), 15, Style.INK, 810).add_theme_constant_override("line_spacing", -4)
	_button("Retour", Rect2(72, 648, 220, 56), show_menu, true)
	_button("Match guidé", Rect2(330, 648, 260, 56), start_guided)


func show_settings() -> void:
	_new_screen(Backdrop.create(Backdrop.Mode.ONE, CardDB.ALLIANCE))
	ink = Style.INK
	_my_logo()
	_label("Paramètres", Vector2(60, 28), 48)
	_panel(Rect2(60, 100, 850, 532))
	_volume_line("Musique", 122, progress.music, func(value: int) -> void: progress.set_sound(value, progress.effects, false))
	_volume_line("Bruitages", 196, progress.effects, func(value: int) -> void: progress.set_sound(progress.music, value, false))
	_button("Remettre le son" if progress.muted else "Couper le son", Rect2(100, 270, 260, 52), func() -> void:
		toggle_mute()
		show_settings())
	_label("En match, le haut-parleur en haut à droite coupe et remet le son.", Vector2(388, 272), 16, Style.INK, 440)
	_label("Chrono", Vector2(100, 346), 26, Style.INK)
	for timer: bool in [true, false]:
		var choice := _button("Avec" if timer else "Sans", Rect2(330 if timer else 450, 344, 108, 50), func() -> void:
			progress.set_timed(timer)
			show_settings())
		if timer == progress.timed:
			_mark_chosen(choice)
	_label("Sans chrono, vous prenez tout votre temps à chaque manche.", Vector2(580, 344), 16, Style.INK, 290)
	_label("Plein écran", Vector2(100, 416), 26, Style.INK)
	for full: bool in [true, false]:
		var choice := _button("Oui" if full else "Non", Rect2(330 if full else 450, 414, 108, 50), func() -> void:
			toggle_fullscreen(full)
			show_settings())
		if full == progress.fullscreen:
			_mark_chosen(choice)
	_label("Clavier", Vector2(100, 474), 26, Style.INK)
	_label("1 à 6 : choisir une carte.   Flèches haut et bas : la poser à l'avant ou à l'arrière.\n1 à 9 : choisir la cible d'une attaque ou d'un pouvoir.\nP : passer, ou ne pas attaquer.   H : historique.   D : défausse.\nEntrée : bouton principal.   Échap : annuler ou revenir.   F : plein écran.",
		Vector2(100, 512), 16, Style.INK, 780)
	_button("Retour", Rect2(72, 648, 220, 56), show_menu, true)


## Un volume de 0 à 10 : moins, dix barres, plus.
func _volume_line(text: String, top: float, value: int, change: Callable) -> void:
	_label(text, Vector2(100, top + 4), 26, Style.INK)
	var set_to := func(step: int) -> void:
		change.call(clampi(value + step, 0, Sound.STEPS))
		_apply_sound()
		sound.play("choix")
		show_settings()
	var less := _button("−", Rect2(290, top, 64, 52), set_to.bind(-1))
	less.disabled = value == 0
	for i in Sound.STEPS:
		var bar := ColorRect.new()
		bar.color = Style.ROSE if i < value and not progress.muted else Color(Style.INK, 0.35 if i < value else 0.14)
		bar.position = Vector2(378 + i * 34, top + 8)
		bar.size = Vector2(24, 36)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		screen.add_child(bar)
	var more := _button("+", Rect2(730, top, 64, 52), set_to.bind(1))
	more.disabled = value == Sound.STEPS


func toggle_fullscreen(full: bool) -> void:
	progress.set_fullscreen(full)
	_apply_window()


func _apply_window() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	if full != progress.fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if progress.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)


## Raccourcis. Les chiffres suivent la place des touches, pour marcher sans Maj sur un clavier français.
func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		by_key = false


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or key.is_command_or_control_pressed():
		return
	by_key = true
	var fighting := game != null and game.phase == MatchState.Phase.COMBAT
	match key.keycode:
		KEY_F:
			toggle_fullscreen(not progress.fullscreen)
		KEY_ESCAPE:
			_escape()
		KEY_ENTER, KEY_KP_ENTER:
			if not fighting and is_instance_valid(primary) and not primary.disabled:
				primary.pressed.emit()
		KEY_H when fighting:
			toggle_overlay("journal")
		KEY_D when fighting:
			toggle_overlay("defausse")
		KEY_P when fighting:
			if is_instance_valid(primary) and not primary.disabled:
				primary.pressed.emit()
		KEY_UP when fighting:
			_play_by_key(MatchState.FRONT)
		KEY_DOWN when fighting:
			_play_by_key(MatchState.BACK)
		_:
			var index := key.physical_keycode - KEY_1
			if fighting and not targets.is_empty() and index in range(9):
				if index < targets.size():
					targets[index].call()
			elif fighting and index >= 0 and index < game.players[ME].hand.size():
				select_card(index)
			else:
				return
	get_viewport().set_input_as_handled()


func _play_by_key(row: int) -> void:
	if chosen_row < 0:
		play_selected(row)


func _escape() -> void:
	if overlay != "":
		toggle_overlay(overlay)
	elif selected >= 0 and not busy():
		_unselect()
		show_combat()
	elif game != null and game.phase != MatchState.Phase.OVER:
		quit_dialog.popup_centered()
	else:
		for b: Button in screen.find_children("*", "Button", true, false):
			if b.text in ["Retour", "Menu"]:
				b.pressed.emit()
				return


## Ouvre ou ferme l'historique de la manche ou la défausse, pendant le combat.
func toggle_overlay(which: String) -> void:
	if busy():
		return
	overlay = "" if overlay == which else which
	sound.play("choix" if overlay != "" else "retrait")
	show_combat()


func toggle_mute() -> void:
	progress.set_sound(progress.music, progress.effects, not progress.muted)
	_apply_sound()


func _apply_sound() -> void:
	sound.set_volumes(progress.music, progress.effects, progress.muted)


## Les héros d'un deck, du moins cher au plus cher.
static func sorted_deck(deck: String) -> Array[String]:
	var ids := CardDB.deck_cards(deck)
	ids.sort_custom(func(a: String, b: String) -> bool:
		return CardDB.cost(a) < CardDB.cost(b) if CardDB.cost(a) != CardDB.cost(b) else CardDB.get_card(a).name.naturalnocasecmp_to(CardDB.get_card(b).name) < 0)
	return ids


## Les 20 héros d'un deck, chacun avec ses effets.
func _deck_grid(deck: String, top: float) -> Array[CardView]:
	var views: Array[CardView] = []
	var ids := sorted_deck(deck)
	for i in ids.size():
		var card := CardView.create_wide(ids[i], Vector2(238, 121))
		card.position = Vector2(25 + (i % 5) * 248, top + (i / 5) * 130)
		screen.add_child(card)
		views.append(card)
	return views


func show_decks() -> void:
	game = null
	_new_screen(Backdrop.create(Backdrop.Mode.ONE, shown_deck, 100))
	ink = Style.text_on(shown_deck)
	_label("Les teams", Vector2(44, 14), 48, Color.WHITE)
	var ids := CardDB.DECKS.keys()
	for i in ids.size():
		var tab := _button(CardDB.DECKS[ids[i]].name, Rect2(880 + i * 182, 22, 170, 48), _open_deck.bind(ids[i]))
		if ids[i] == shown_deck:
			_mark_chosen(tab)
	_deck_grid(shown_deck, 124)
	_button("Jouer", Rect2(1030, 652, 224, 54), show_play, true)
	_button("Retour", Rect2(856, 654, 150, 50), show_menu)
	_label(CardDB.DECKS[shown_deck].side, Vector2(30, 644), 22)
	_label("Votre camp est tiré au sort au début de chaque match.", Vector2(30, 682), 16)


func _mark_chosen(choice: Button) -> void:
	for state: String in ["normal", "hover", "pressed"]:
		var box := Style.button_box("normal", false)
		box.bg_color = Style.INK
		box.border_color = Style.SUN
		box.set_border_width_all(3)
		choice.add_theme_stylebox_override(state, box)
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		choice.add_theme_color_override(state, Style.SUN)


func show_ban(entering := false, just_banned := "") -> void:
	var deck := game.players[FOE].deck_id
	_new_screen(Backdrop.create(Backdrop.Mode.ONE, deck, 104))
	ink = Style.text_on(deck)
	_label("Éliminez 2 cartes de %s" % _deck_name(deck), Vector2(44, 14), 48, Color.WHITE)
	var views := _deck_grid(deck, 124)
	for i in views.size():
		var card := views[i]
		card.selected = card.id in bans
		card.stamped = card.selected
		card.disabled = not card.selected and bans.size() >= CardDB.MAX_BANS
		card.clicked.connect(toggle_ban.bind(card.id))
		if entering:
			card.modulate.a = 0
			_slide(card, Vector2(0, 90), 0.38, i * 0.03)
			create_tween().tween_property(card, "modulate:a", 1.0, 0.2).set_delay(i * 0.03)
		if card.id == just_banned:
			card.z_index = 1
			card.stamp_scale = 3.0
			var slam := create_tween()
			slam.tween_property(card, "stamp_scale", 1.0, 0.18).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
			slam.tween_callback(fx.burst.bind(card.position + card.size / 2, 22, [Style.SUN, Color.WHITE, Style.accent(deck)], 480))
			slam.tween_property(card, "scale", Vector2.ONE * 0.96, 0.04)
			slam.tween_property(card, "scale", Vector2.ONE, 0.2)
	_label("Vous jouez %s" % _deck_name(game.players[ME].deck_id), Vector2(30, 640), 26)
	_label("Cartes éliminées : %d sur %d. L'adversaire fait de même avec votre deck." % [bans.size(), CardDB.MAX_BANS], Vector2(30, 680), 17)
	_button(["Ne rien éliminer", "Valider 1 carte", "Valider"][bans.size()], Rect2(1018, 650, 236, 56), confirm_bans, true)
	_side_controls()


func show_buy(entering := false) -> void:
	var p := game.players[ME]
	var cost := game.offer_cost(ME, picks)
	_new_screen(Backdrop.create(Backdrop.Mode.ONE, p.deck_id))
	ink = Style.text_on(p.deck_id)
	_bar(FOE, Vector2(34, 10), _kept_text(FOE), ink)
	_label("Manche %d : composez votre main" % game.round_number, Vector2(34, 48), 36)
	if guided and game.round_number <= 2:
		screen.add_child(Coach.create(Coach.buy_tip(game.round_number), Rect2(596, 10, 408, 104)))
	else:
		var bonus: String = ["Vous commencerez : +%d braises.", "L'adversaire commencera : il a %d braises de plus."][0 if game.starter == ME else 1] % MatchState.START_BONUS
		_label(bonus if game.round_number == 1 else ("Vous commencerez le combat." if game.starter == ME else "L'adversaire commencera le combat."), Vector2(610, 62), 20, Style.SUN if ink == Color.WHITE else ink)
	if not guided:
		_label("Éliminées de votre deck : %s.   Du deck adverse : %s." % [_names(p.removed), _names(game.players[FOE].removed)],
		Vector2(34, 96), 15)

	for i in p.offer.size():
		var card := CardView.create_wide(p.offer[i], Vector2(295, 156))
		card.position = Vector2(34 + (i % 4) * 306, 126 + (i / 4) * 167)
		card.selected = i in picks
		card.disabled = not card.selected and _refusal(i) != ""
		card.note = _refusal(i)
		card.clicked.connect(toggle_pick.bind(i))
		screen.add_child(card)
		if entering:
			_slide(card, Vector2(0, -360), 0.35, i * 0.03)
			card.reveal(gears[ME].back, 0.3 + i * 0.03)

	_label("Votre main", Vector2(34, 456), 26)
	for slot in MatchState.HAND_SIZE:
		var held := {"id": CardDB.RECRUIT}
		var origin := "Gratuite"
		if slot < p.kept.size():
			held = p.kept[slot]
			origin = "Gardée"
		elif slot - p.kept.size() < picks.size():
			held = {"id": p.offer[picks[slot - p.kept.size()]]}
			origin = "Achetée"
		var card := CardView.create(held, true, 1.0, Vector2(134, 88))
		card.position = Vector2(42 + slot * 154, 500)
		card.side_deck = p.deck_id
		screen.add_child(card)
		if entering:
			_slide(card, Vector2(0, 360), 0.35, slot * 0.03)
		elif slot == p.kept.size() + picks.size() - 1 and slot >= p.kept.size():
			card.scale = Vector2.ONE * 1.15
			create_tween().tween_property(card, "scale", Vector2.ONE, 0.25).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		var tag := _label(origin, Vector2(card.position.x - 6, 594), 15)
		tag.size.x = card.size.x
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_panel(Rect2(976, 470, 272, 134))
	_label("Dépense", Vector2(998, 482), 17, Style.INK)
	_label(str(cost), Vector2(1168, 468), 38, Style.INK)
	_label("Reste", Vector2(998, 522), 17, Style.INK)
	_label(str(p.embers - cost), Vector2(1168, 508), 38, Style.INK)
	_label("Le reste est gardé pour la suite.", Vector2(998, 566), 14, Style.INK)
	_button("Valider l'achat" if not picks.is_empty() else "Ne rien acheter", Rect2(982, 622, 256, 66), confirm_purchase, true)
	_bar(ME, Vector2(34, 640), _kept_text(ME), ink)
	_side_controls()


func _side_controls() -> void:
	_button("Menu", Rect2(1174, 8, 84, 42), func() -> void: quit_dialog.popup_centered())
	var speaker := SoundButton.new()
	speaker.position = Vector2(1016, 8)
	speaker.size = Vector2(54, 42)
	speaker.muted = progress.muted
	speaker.tooltip_text = "Couper ou remettre le son"
	speaker.pressed.connect(func() -> void:
		toggle_mute()
		speaker.muted = progress.muted
		speaker.queue_redraw())
	screen.add_child(speaker)
	if game.phase in [MatchState.Phase.RESULT, MatchState.Phase.OVER]:
		return
	var tag := Panel.new()
	tag.add_theme_stylebox_override("panel", Style.box(Color(Style.INK, 0.9)))
	tag.position = Vector2(1086, 8)
	tag.size = Vector2(72, 42)
	screen.add_child(tag)
	clock_label = _label("", Vector2(1086, 4), 32, Color.WHITE)
	clock_label.size.x = 72
	clock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func show_combat(entering := false) -> void:
	var mine := game.players[ME].deck_id
	var theirs := game.players[FOE].deck_id
	_new_screen(Backdrop.create(Backdrop.Mode.COMBAT, mine))
	ink = Style.text_on(mine)
	fx.duel = true
	targets = []
	fx.set_score(game.score(ME), game.score(FOE, ME))
	var my_turn := game.phase == MatchState.Phase.COMBAT and game.turn == ME
	fx.show_turn(game.turn if game.phase == MatchState.Phase.COMBAT else -1)
	var kind := _choice_kind() if chosen_row >= 0 else ""
	var preys: Array[int] = game.preys(ME) if my_turn and game.attacker != 0 else ([] as Array[int])
	var foe_face := _logo(looks[FOE], Rect2(1128, 72, 100, 100), theirs, gears[FOE].color)
	var my_face := _logo(looks[ME], Rect2(1128, 288, 100, 100), mine, gears[ME].color)
	var foe_frame := FrameView.create(gears[FOE], Rect2(962, 60, 300, 132))
	var my_frame := FrameView.create(gears[ME], Rect2(962, 276, 300, 132))
	screen.add_child(foe_frame)
	screen.add_child(my_frame)
	_bar(FOE, Vector2(34, 10), _combat_details(FOE), Style.text_on(theirs))
	for side in 2:
		for line in 2:
			var row := RowView.new()
			row.position = Vector2(34, ROW_TOP[side][line])
			row.size = Vector2(900, 82)
			row.title = "Avant" if line == MatchState.FRONT else "Arrière"
			row.deck = game.players[side].deck_id
			row.total = game.row_score(side, line, ME)
			row.target = side == ME and selected >= 0 and chosen_row < 0
			if row.target:
				row.hint = _row_hint(game.players[ME].hand[selected].id, line)
				row.target = row.hint != ""
			row.clicked.connect(play_selected.bind(line))
			screen.add_child(row)
			var units: Array[CardView] = []
			var board: Array = game.boards[side]
			for u in board.size():
				if board[u].row != line:
					continue
				var unit: Dictionary = board[u]
				var card := CardView.create({"id": unit.id, "kept": true} if unit.id == "jekyll" and unit.has("kept") else unit.id, true)
				card.side_deck = game.players[side].deck_id
				card.masked = _masked(side, unit)
				card.back = gears[side].back
				card.power = 0 if card.masked else game.power_of(side, unit)
				card.status = _status(unit)
				card.tooltip_text = "Carte cachée" if card.masked else ""
				_read_on_hover(card, "En jeu")
				card.highlighted = unit.uid == last_uid and kind == ""
				if kind in ["enemy", "ally"] and unit.uid in choices:
					card.targetable = true
					card.mouse_filter = Control.MOUSE_FILTER_STOP
					card.clicked.connect(answer.bind(unit.uid))
					_add_target(answer.bind(unit.uid), card)
				elif side == FOE and unit.uid in preys:
					var after := game.forecast(ME, unit.uid)
					card.targetable = true
					card.forecast = ["Éliminée" if after.left == 0 else "Reste %d" % after.left, "Vous : -%d" % after.loss]
					card.mouse_filter = Control.MOUSE_FILTER_STOP
					card.clicked.connect(_do_attack.bind(ME, unit.uid))
					_add_target(_do_attack.bind(ME, unit.uid), card)
				units.append(card)
				unit_views.append({"unit": board[u], "view": card})
			row.set_units(units)

	_bar(ME, Vector2(34, 466), _combat_details(ME), ink)
	var hand := game.players[ME].hand
	for i in hand.size():
		var card := CardView.create(hand[i], false, 0.97)
		card.side_deck = mine
		card.show_cost = false
		card.tooltip_text = ""
		_read_on_hover(card, "Dans votre main")
		card.position = Vector2(36 + i * HAND_STEP, 519)
		card.selected = i == selected
		card.disabled = not my_turn or not game.can_play(ME, i)
		if kind != "":
			card.disabled = i != selected
		if hand[i].has("seen"):
			card.note = "Vue"
		card.clicked.connect(select_card.bind(i))
		screen.add_child(card)
		hand_views.append(card)
		if entering:
			_slide(card, Vector2(0, 230), 0.35, i * 0.05)
			card.reveal(gears[ME].back, 0.35 + i * 0.05)
	if entering:
		_slide(foe_face, Vector2(330, 0), 0.4)
		_slide(my_face, Vector2(370, 0), 0.4)
		_slide(foe_frame, Vector2(330, 0), 0.4)
		_slide(my_frame, Vector2(370, 0), 0.4)

	var hint := ""
	if my_turn:
		hint = "Choisissez une carte, ou passez."
		if kind != "":
			hint = "" if kind in ["mode", "discard"] else ASK[kind]
		elif selected >= 0:
			hint = "Choisissez une ligne."
		if not preys.is_empty():
			hint = "Choisissez une cible à attaquer."
	var foe_seen := game.players[FOE].hand.filter(func(c: Dictionary) -> bool: return c.has("seen") and not game.players[FOE].passed)
	for i in mini(3, foe_seen.size()):
		var chip := CardView.create(foe_seen[i], true)
		chip.scale = Vector2.ONE * 0.37
		chip.pivot_offset = Vector2.ZERO
		chip.position = Vector2(634 + i * 42, 14)
		chip.tooltip_text = ""
		_read_on_hover(chip, "Dans la main adverse")
		screen.add_child(chip)
	var help := _label(hint, Vector2(560, 474), 16, ink, 374)
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if hint.length() > 42:
		help.add_theme_font_size_override("font_size", 15)
		help.position.y = 466
	_score_label(FOE, Vector2(970, 78), 84)
	_score_label(ME, Vector2(970, 294), 84)
	for side in 2:
		var total := _label("Force", Vector2(970, 66 if side == FOE else 282), 16, Style.text_on(game.players[side].deck_id), 150)
		total.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if preys.is_empty():
		var pass_button := _button("Passer", Rect2(976, 606, 278, 54), _do_pass.bind(ME), true)
		pass_button.disabled = not my_turn or not game.can_pass(ME)
		pass_button.tooltip_text = "Vos 3 meilleures cartes non jouées\nseront gardées, sauf les Recrues."
	else:
		_button("Ne pas attaquer", Rect2(976, 606, 278, 54), _do_attack.bind(ME, 0), true)
	sheet = CardSheet.new()
	sheet.position = Vector2(964, 426)
	sheet.size = Vector2(300, 170)
	screen.add_child(sheet)
	sheet_rest = _rest_sheet
	sheet_rest.call()
	_side_controls()
	for i in 2:
		var which: String = ["journal", "defausse"][i]
		var opener := _button(["Historique", "Défausse : %d" % game.players[ME].discard.size()][i], Rect2(972 + i * 146, 672, 138, 38), toggle_overlay.bind(which))
		opener.add_theme_font_size_override("font_size", 17)
		if overlay == which:
			_mark_chosen(opener)
	if guided and overlay == "" and game.round_number == 1 and game.phase == MatchState.Phase.COMBAT:
		screen.add_child(Coach.create(Coach.combat_tip(my_turn, selected >= 0, kind, not preys.is_empty(), game.players[FOE].passed,
			game.score(ME) - game.score(FOE, ME), game.boards[ME].size()), Rect2(296, 232, 636, 58)))
	elif journal.size() > 1 and overlay == "" and grace <= 0:  # la première ligne dit qui commence, comme l'étiquette voisine
		_show_last_action()
	_show_overlay()
	if kind == "mode":
		_question(ASK.mode, 150)
		for i in 2:
			var words: String = ["Grandir : +3", "Rapetisser"][i]
			_button("%d. %s" % [i + 1, words] if by_key else words, Rect2(230 + i * 270, 124, 250, 58), answer.bind(i), true)
			_add_target(answer.bind(i))
	elif kind == "discard":
		var lines := ceili(choices.size() / 6.0)
		_question(ASK.discard, 58 + lines * 88)
		fx.duel = lines == 1  # sinon la fenêtre recouvre la ligne de combat
		for i in choices.size():
			var card := CardView.create(game.players[ME].discard[choices[i]], true)
			card.targetable = true
			card.mouse_filter = Control.MOUSE_FILTER_STOP
			card.position = Vector2(76 + (i % 6) * 138, 106 + (i / 6) * 88)
			card.clicked.connect(answer.bind(choices[i]))
			_add_target(answer.bind(choices[i]), card)
			card.tooltip_text = ""
			_read_on_hover(card, "Dans votre défausse")
			screen.add_child(card)


## Une cible que le joueur peut aussi choisir au clavier.
func _add_target(choose: Callable, card: CardView = null) -> void:
	targets.append(choose)
	if card and by_key and targets.size() <= 9:
		card.key_hint = str(targets.size())
		card.z_index = 1  # la touche dépasse sur la ligne voisine


## Le dernier coup, écrit sur la ligne de combat, à côté de l'étiquette qui dit à qui de jouer.
func _show_last_action() -> void:
	var words := Label.new()
	words.text = journal[-1]
	words.add_theme_font_size_override("font_size", 16)
	words.add_theme_color_override("font_color", Style.PAPER)
	var plate := Style.box(Color(Style.INK, 0.9), true, 8)
	plate.content_margin_left = 16
	plate.content_margin_right = 16
	plate.content_margin_top = 4
	plate.content_margin_bottom = 4
	words.add_theme_stylebox_override("normal", plate)
	words.position = Vector2(300, 245)
	words.z_index = 22  # au-dessus du duel de rayons
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(words)
	if words.get_minimum_size().x > 630:
		words.clip_text = true
		words.size.x = 630


## L'historique de la manche, ou la défausse du joueur, par-dessus le plateau.
func _show_overlay() -> void:
	if overlay == "":
		return
	var panel := _panel(Rect2(40, 58, 884, 404))
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.z_index = 22  # au-dessus du duel de rayons
	var title := "Manche %d, du début à maintenant" % game.round_number if overlay == "journal" else "Votre défausse"
	_label(title, Vector2(26, 6), 26, Style.INK, 0, panel)
	if overlay == "journal":
		var lines := journal.slice(-24)
		for i in lines.size():
			var line := _label(lines[i], Vector2(26 + (i / 12) * 420, 52 + (i % 12) * 28), 16, Style.INK, 0, panel)
			line.size.x = 405
			line.clip_text = true
		return
	var ids := game.players[ME].discard
	if ids.is_empty():
		_label("Vide pour l'instant. Les héros éliminés y vont aussitôt, les héros joués à la fin de la manche.", Vector2(26, 60), 17, Style.INK, 820, panel)
	for i in ids.size():
		var card := CardView.create(ids[i], true, 1.0, Vector2(118, 72))
		card.position = Vector2(28 + (i % 6) * 140, 56 + (i / 6) * 84)
		card.tooltip_text = ""
		_read_on_hover(card, "Dans votre défausse")
		panel.add_child(card)


## Ce qu'une ligne apporte à la carte choisie, ou "" si elle est interdite par le défi.
func _row_hint(id: String, row: int) -> String:
	var p := game.players[ME]
	var able := not p.silenced or id == "golem"
	if row == MatchState.BACK:
		if challenge == "premiere_ligne":
			return ""
		if CardDB.is_support(id):
			return "Pouvoir et abri" if able else "Abri, pouvoir annulé"
		return "Attaque et abri" if id == "nemo" and able and p.scared == 0 else "Abri"
	if p.scared > 0 and id != "golem":
		return "Pas d'attaque : Terreur"
	return "Attaque, sans pouvoir" if CardDB.is_support(id) else "Attaque"


## La fiche montre la carte survolée, puis revient à la carte choisie ou à la dernière jouée.
func _read_on_hover(card: CardView, reason: String) -> void:
	card.mouse_entered.connect(func() -> void:
		if not card.masked:
			sheet.display(card.id, card.title, card.power, card.status, reason, card.side_deck))
	card.mouse_exited.connect(func() -> void: sheet_rest.call())


func _rest_sheet() -> void:
	if selected >= 0:
		var card: Dictionary = game.players[ME].hand[selected]
		sheet.display(card.id, CardDB.title(card), CardDB.force(card), "", "Carte choisie", game.players[ME].deck_id)
		return
	for shown in unit_views:
		if shown.unit.uid == last_uid and not shown.view.masked:
			sheet.display(shown.view.id, shown.view.title, shown.view.power, shown.view.status, "Dernière carte jouée", shown.view.side_deck)
			return
	sheet.display("", "", 0, "", "")


## Fenêtre posée sur les lignes adverses, sous laquelle on répond à une question.
func _question(text: String, height: float) -> void:
	var panel := _panel(Rect2(40, 58, 884, height))
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_label(text, Vector2(66, 62), 26, Style.INK)


## Le total d'un camp, qui compte jusqu'à sa nouvelle valeur.
func _score_label(side: int, pos: Vector2, font_size: int) -> void:
	var deck := game.players[side].deck_id
	var good := deck == CardDB.ALLIANCE
	var l := _headline(str(roundi(shown_scores[side])), pos, font_size, Style.INK if good else Color.WHITE, Color.WHITE if good else Style.ROSE)
	l.size = Vector2(150, font_size * 1.3)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.pivot_offset = l.size / 2
	score_labels[side] = l
	if score_tweens[side]:
		score_tweens[side].kill()
	var goal := game.score(side, ME)
	if roundi(shown_scores[side]) == goal:
		shown_scores[side] = goal
		return
	l.scale = Vector2.ONE * (1.35 if goal > shown_scores[side] else 0.75)
	var t := create_tween().set_parallel()
	score_tweens[side] = t
	t.tween_property(l, "scale", Vector2.ONE, 0.32).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	t.tween_method(_count_score.bind(side, l), shown_scores[side], float(goal), 0.42)


func _count_score(value: float, side: int, l: Label) -> void:
	shown_scores[side] = value
	if is_instance_valid(l):
		l.text = str(roundi(value))


func _names(ids: Array) -> String:
	var names: Array[String] = []
	for id in ids:
		names.append(CardDB.get_card(id).name)
	return ", ".join(names) if not names.is_empty() else "aucune"


func _kept_text(side: int) -> String:
	return "Cartes gardées : %d" % game.players[side].kept.size()


func _combat_details(side: int) -> String:
	var p := game.players[side]
	var text := "Main : %d   Dépense : %d" % [p.hand.size(), p.spent]
	if side == ME:
		text = "Dépense : %d" % p.spent
	return text + ("   A passé" if p.passed else "")


func _show_result() -> void:
	var over := game.phase == MatchState.Phase.OVER
	var result := game.last_result
	var won: bool = result.winner == ME
	var deck := game.players[result.winner].deck_id
	var good := deck == CardDB.ALLIANCE
	fx.clear()
	fx.flash(Fx.VICTORY_FLASH)
	if over:
		sound.fanfare("victoire" if won else "defaite")
	else:
		sound.fanfare("manche_gagnee" if won else "manche_perdue")
	result_shown = true
	_new_screen(Backdrop.create(Backdrop.Mode.VICTORY, deck))
	ink = Style.INK
	var hero: String = looks[result.winner] if over or result.key.is_empty() else result.key.id
	_slide(_logo(hero, Rect2(846, 84, 340, 340), deck, gears[result.winner].color if hero == looks[result.winner] else ""), Vector2(560, 0), 0.42)

	var title := "Manche gagnée" if won else "Manche perdue"
	if over:
		title = "Victoire !" if won else "Défaite…"
	var japanese := _headline("勝利" if won else "敗北", Vector2(62, 14), 96, Color.WHITE, Style.INK, true)
	var words := _headline(title, Vector2(62, 124), 96, Style.INK if good else Color.WHITE, Color.WHITE if good else Style.INK)
	_slide(japanese, Vector2(-760, 0), 0.38, 0.06)
	_slide(words, Vector2(-760, 0), 0.38, 0.12)

	var income: Dictionary = result.income[ME]
	var lines := "Force : %d à %d. Manches : %d à %d." % [result.scores[ME], result.scores[FOE], game.players[ME].wins, game.players[FOE].wins]
	if result.tie:
		lines += "\nÉgalité : la manche va au moins dépensier, puis au premier à avoir passé."
	if over:
		lines += "\nLa dernière flamme est à vous." if won else "\nLa dernière flamme vous échappe."
		if challenge != "":
			lines += "\nDéfi « %s » : %s." % [Challenges.find(challenge).name, "réussi" if won_challenge != "" else "manqué"]
		elif stage >= 0:
			lines += "\nParcours, adversaires battus : %d sur %d." % [progress.journey, Journey.STAGES.size()]
		elif not won and progress.level > AiPlayer.Level.EASY:
			lines += "\nTrop difficile ? Vous pouvez baisser la difficulté dans le menu Jouer."
	else:
		lines += "\n%s : +%d braises" % ["Victoire" if won else "Défaite", income.base]
		if income.kills > 0:
			lines += "\nCartes éliminées : +%d" % income.kills
		if income.treasure > 0:
			lines += "\nLe trésor de Silver : +%d" % income.treasure
		lines += "\nRéserve : %d braises" % game.players[ME].embers
		lines += "\nCartes gardées : %s" % _names(game.players[ME].kept.map(func(c: Dictionary) -> String: return c.id))
	var panel := _panel(Rect2(62, 290, 560, 290))
	var details := _label(lines, Vector2(88, 306), 18, Style.INK, 510)
	panel.size.y = details.get_line_count() * (details.get_line_height() + 3) + 34
	_show_story(result)
	if not over and not game.players[ME].spare.is_empty():
		_kept_choice(panel.position.y + panel.size.y + 12)
	if over:
		screen.add_child(FrameView.create({"title": gears[result.winner].title, "frame": ""}, Rect2(866, 120, 300, 310)))
		if xp_gain > 0:
			_show_xp(panel.position.y + panel.size.y + 14)
		var again := start_match.bind(progress.timed, challenge)
		var label := "Rejouer"
		if stage >= 0:
			var finished := progress.journey == Journey.STAGES.size()
			label = "Voir le parcours" if finished else ("Adversaire suivant" if won else "Réessayer")
			again = show_journey if finished else start_stage.bind(progress.journey)
		_button(label, Rect2(70, 616, 260, 64), again, true)
		_button("Menu", Rect2(346, 624, 160, 50), show_menu)
	else:
		_button("Manche suivante", Rect2(70, 616, 290, 64), next_round, true)
	for i in 5:
		fx.burst(Vector2(120 + i * 250, 90 + (i % 2) * 420), 10, [Style.SUN, Color.WHITE, Style.accent(deck)], 420)


## Ce qui a fait la manche : le coup décisif du vainqueur et les cartes éliminées de chaque côté.
func _show_story(result: Dictionary) -> void:
	_panel(Rect2(792, 446, 448, 214))
	_label("Ce qui a compté", Vector2(816, 452), 25, Style.INK)
	var lines: Array[String] = []
	if not result.key.is_empty():
		lines.append("%s : %s, %d points d'écart." % ["Votre coup décisif" if result.winner == ME else "Coup décisif adverse",
			CardDB.get_card(result.key.id).name, result.key.gap])
	lines.append("Vos cartes perdues : %s." % _tally(game.players[ME].fallen))
	lines.append("Cartes adverses perdues : %s." % _tally(game.players[FOE].fallen))
	_label("\n".join(lines), Vector2(816, 490), 17, Style.INK, 402)


## Des noms de cartes, en regroupant les Recrues : « Golem, 2 Recrues ».
func _tally(ids: Array[String]) -> String:
	var names: Array[String] = []
	var recruits := ids.count(CardDB.RECRUIT)
	for id in ids:
		if id != CardDB.RECRUIT:
			names.append(CardDB.get_card(id).name)
	if recruits > 0:
		names.append("1 Recrue" if recruits == 1 else "%d Recrues" % recruits)
	return "aucune" if names.is_empty() else ", ".join(names)


## Plus de 3 héros non joués : le joueur peut changer ceux qu'il garde.
func _kept_choice(top: float) -> void:
	var p := game.players[ME]
	if swap_slot < p.returned:
		swap_slot = p.kept.size() - 1
	if swap_slot < p.returned:  # rien à échanger
		return
	_panel(Rect2(62, top, 690, 136))
	_label("Gardées", Vector2(84, top + 6), 18, Style.INK)
	_label("Cliquez pour échanger avec la jaune", Vector2(84 + 3 * 104 + 16, top + 6), 18, Style.INK, 330)
	for i in p.kept.size():
		var card := CardView.create(p.kept[i], true, 1.0, Vector2(94, 76))
		card.position = Vector2(86 + i * 104, top + 48)
		card.highlighted = i == swap_slot
		card.clickable = i >= p.returned
		card.clicked.connect(func() -> void:
			swap_slot = i
			_refresh_kept(top))
		_choice_card(card)
	for i in p.spare.size():
		var card := CardView.create(p.spare[i], true, 1.0, Vector2(94, 76))
		card.position = Vector2(86 + 3 * 104 + 20 + i * 104, top + 48)
		card.clickable = true
		card.clicked.connect(func() -> void:
			game.swap_kept(ME, swap_slot, i)
			_refresh_kept(top))
		_choice_card(card)


func _choice_card(card: CardView) -> void:
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	screen.add_child(card)


## Le joueur choisit : il garde un temps de réflexion entier, si la durée du match le permet.
func _refresh_kept(top: float) -> void:
	sound.play("choix")
	if _slack() > 0:
		auto_left = MatchState.RESULT_SECONDS
	for card: CardView in screen.find_children("*", "", false, false).filter(func(n: Node) -> bool: return n is CardView):
		card.queue_free()
	_kept_choice(top)


## L'expérience gagnée remplit la barre, et chaque niveau franchi est annoncé.
func _show_xp(top: float) -> void:
	_panel(Rect2(62, top, 560, 76))
	var bar := XpBar.create(progress.xp - xp_gain, Rect2(76, top + 12, 400, 52))
	screen.add_child(bar)
	_label("+%d XP" % xp_gain, Vector2(500, top + 20), 26, Style.INK)
	var level: int = Progress.level_at(progress.xp).level
	var tween := bar.create_tween()
	tween.tween_property(bar, "xp", float(progress.xp), 1.2).set_delay(0.7).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	var earned := Rewards.between(Progress.level_at(progress.xp - xp_gain).level, level)
	if not earned.is_empty():
		_button("Voir ma récompense", Rect2(516, 624, 256, 50), func() -> void:
			sound.music("menu")
			show_rewards())
	if level > Progress.level_at(progress.xp - xp_gain).level:
		tween.tween_callback(func() -> void:
			sound.play("bonus")
			fx.pop("Niveau %d !" % level, Vector2(342, top), 54, Style.SUN)
			if not earned.is_empty():
				var won := _label("Récompense : " + Rewards.describe(earned), Vector2(70, minf(top + 80, 584)), 22, Style.SUN)
				won.add_theme_color_override("font_outline_color", Style.INK)
				won.add_theme_constant_override("outline_size", 8))
