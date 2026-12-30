extends Control
## Écrans du jeu : menu, achat, combat, résultats. Les règles sont dans MatchState.

const ME := 0
const FOE := 1
const FOE_DELAY := 1.1
const CREAM := Color("fff3e4")
const MUTED := Color("b8a99d")
const GOLD := Color("ffc861")

const RULES := """Gagnez 3 manches avant votre adversaire. Une manche se gagne au plus haut total de puissance.

ACHAT. Dépensez vos braises pour choisir jusqu'à 6 cartes. Les places vides deviennent des Recrues gratuites.

COMBAT. Chacun son tour, posez une carte ou passez. Après avoir passé, vous ne jouez plus de la manche.

ÉCONOMIE. Une victoire rapporte 12 braises, une défaite 8, puis 10 si elle suit une autre défaite. Chaque unité détruite en rapporte 1.

GARDER. Jusqu'à 3 cartes achetées et non jouées restent pour la manche suivante. Passer tôt, c'est économiser.

DECKS. L'Alliance et l'Ombre ont 14 cartes différentes, toutes disponibles. Avant le match, chacun retire 2 cartes du deck adverse.

ÉGALITÉ. La manche va au moins dépensier, puis au premier à avoir passé."""

var game: MatchState
var ai: AiPlayer
var timed := true
var picks: Array[int] = []
var bans: Array[String] = []
var ban_left := 0.0
var selected := -1
var buy_left := 0.0
var clocks: Array[float] = [0.0, 0.0]
var foe_wait := 0.0
var auto_left := 0.0
var journal: Array[String] = []
var last_played := ""
var last_side := -1

var screen: Control
var clock_label: Label
var quit_dialog: ConfirmationDialog
var progress := Progress.new()


func _ready() -> void:
	get_window().min_size = Vector2i(960, 540)
	var ui_theme := Theme.new()
	ui_theme.default_font_size = 16
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = {"normal": Color("3a2a2b"), "hover": Color("54383a"), "pressed": Color("2a1e1f"),
			"disabled": Color("231b1d"), "focus": Color.TRANSPARENT}[state]
		box.set_corner_radius_all(8)
		box.set_content_margin_all(10)
		if state == "focus":
			box.set_border_width_all(2)
			box.border_color = GOLD
		ui_theme.set_stylebox(state, "Button", box)
	ui_theme.set_color("font_color", "Button", CREAM)
	theme = ui_theme
	quit_dialog = ConfirmationDialog.new()
	quit_dialog.title = "Quitter le match"
	quit_dialog.dialog_text = "Le match en cours sera perdu."
	quit_dialog.ok_button_text = "Quitter"
	quit_dialog.cancel_button_text = "Continuer à jouer"
	quit_dialog.confirmed.connect(show_menu)
	add_child(quit_dialog)
	show_menu()


func _process(delta: float) -> void:
	if game == null or quit_dialog.visible:
		return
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
			if timed:
				clocks[side] -= delta
				if clocks[side] <= 0:
					_do_pass(side)
					return
			_update_clock(clocks[side])
			if side == FOE:
				foe_wait -= delta
				if foe_wait <= 0:
					_foe_plays()
		MatchState.Phase.RESULT:
			if timed:
				auto_left -= delta
				if auto_left <= 0:
					next_round()


func _update_clock(seconds: float) -> void:
	if not is_instance_valid(clock_label):
		return
	clock_label.text = "%d s" % ceili(maxf(0, seconds)) if timed else ""
	clock_label.modulate = Color("ff6b4a") if seconds < 8 else Color.WHITE


# --- Déroulé -----------------------------------------------------------------

func start_match(with_clock: bool) -> void:
	timed = with_clock
	game = MatchState.new(-1, [progress.deck, CardDB.other_deck(progress.deck)])
	ai = AiPlayer.new(FOE, -1, progress.level)
	bans = []
	ban_left = MatchState.BAN_SECONDS
	show_ban()


func toggle_ban(id: String) -> void:
	var next := bans.duplicate()
	if id in next:
		next.erase(id)
	else:
		next.append(id)
	if game.can_ban(ME, next):
		bans = next
		show_ban()


func confirm_bans() -> void:
	if game.ban(ME, bans):
		game.ban(FOE, ai.choose_bans(game))
		_begin_buy()


func _begin_buy() -> void:
	picks = []
	journal = []
	last_side = -1
	buy_left = MatchState.BUY_SECONDS
	show_buy()


func toggle_pick(index: int) -> void:
	var next := picks.duplicate()
	if index in next:
		next.erase(index)
	else:
		next.append(index)
	if game.can_buy(ME, next):
		picks = next
		show_buy()


func confirm_purchase() -> void:
	if not game.buy(ME, picks):
		return
	game.buy(FOE, ai.choose_purchase(game))
	clocks = [MatchState.COMBAT_SECONDS, MatchState.COMBAT_SECONDS]
	selected = -1
	journal.append("Vous commencez." if game.turn == ME else "L'adversaire commence.")
	_after_action()


func select_card(index: int) -> void:
	if game.phase != MatchState.Phase.COMBAT or game.turn != ME:
		return
	selected = -1 if selected == index else index
	show_combat()


func play_selected(row: int) -> void:
	if selected >= 0:
		_do_play(ME, selected, row)


func _do_play(side: int, index: int, row: int) -> void:
	var id := game.players[side].hand[index]
	var kills := game.players[side].kills
	if not game.play(side, index, row):
		return
	var text := "%s : %s" % ["Vous" if side == ME else "Adversaire", CardDB.get_card(id).name]
	if CardDB.effect(id) == "burn" and game.players[side].kills == kills:
		text += " (sans cible)"
	journal.append(text)
	last_played = id
	last_side = 1 - side if CardDB.effect(id) == "spy" else side
	selected = -1
	_after_action()


func _do_pass(side: int) -> void:
	if not game.pass_round(side):
		return
	journal.append("Vous passez." if side == ME else "L'adversaire passe.")
	selected = -1
	_after_action()


func _foe_plays() -> void:
	var action := ai.choose_action(game)
	if action.has("pass"):
		_do_pass(FOE)
	else:
		_do_play(FOE, action.index, action.row)


func _after_action() -> void:
	foe_wait = FOE_DELAY
	auto_left = MatchState.RESULT_SECONDS
	if game.phase == MatchState.Phase.OVER:
		progress.record_match(game.last_result.winner == ME)
	show_combat()
	if game.phase in [MatchState.Phase.RESULT, MatchState.Phase.OVER]:
		_show_result()


func next_round() -> void:
	if game.next_round():
		_begin_buy()


# --- Écrans ------------------------------------------------------------------

func _new_screen() -> void:
	if is_instance_valid(screen):
		screen.hide()
		screen.queue_free()
	screen = Control.new()
	screen.size = Vector2(1280, 720)
	add_child(screen)


func _label(text: String, pos: Vector2, font_size := 16, color := CREAM, width := 0.0, parent: Control = null) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	if width > 0:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = width
		l.size.x = width
	(parent if parent else screen).add_child(l)
	return l


func _button(text: String, rect: Rect2, action: Callable, primary := false, parent: Control = null) -> Button:
	var b := Button.new()
	b.text = text
	b.position = rect.position
	b.size = rect.size
	b.pressed.connect(action)
	if primary:
		for state: String in ["normal", "hover", "pressed"]:
			var box: StyleBoxFlat = theme.get_stylebox(state, "Button").duplicate()
			box.bg_color = {"normal": Color("b8461d"), "hover": Color("d65a2a"), "pressed": Color("93360f")}[state]
			b.add_theme_stylebox_override(state, box)
	(parent if parent else screen).add_child(b)
	return b


func _bar(side: int, pos: Vector2, details: String) -> void:
	var p := game.players[side]
	var bar := PlayerBar.new()
	bar.position = pos
	bar.size = Vector2(960, 42)
	bar.player_name = "Vous" if side == ME else "Ordi, %s" % AiPlayer.LEVELS[progress.level].name.to_lower()
	bar.wins = p.wins
	bar.embers = p.embers
	bar.details = details
	bar.active = game.phase == MatchState.Phase.COMBAT and game.turn == side
	screen.add_child(bar)


func show_menu() -> void:
	game = null
	_new_screen()
	var flame := CPUParticles2D.new()
	flame.position = Vector2(640, 210)
	flame.amount = 90
	flame.lifetime = 1.3
	flame.preprocess = 2.0
	flame.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	flame.emission_sphere_radius = 34
	flame.direction = Vector2.UP
	flame.spread = 14
	flame.gravity = Vector2(0, -90)
	flame.initial_velocity_min = 30
	flame.initial_velocity_max = 80
	flame.scale_amount_min = 0.5
	flame.scale_amount_max = 1.2
	var dot := GradientTexture2D.new()
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(0.5, 0.0)
	dot.gradient = Gradient.new()
	dot.gradient.set_color(0, Color.WHITE)
	dot.gradient.set_color(1, Color(1, 1, 1, 0))
	flame.texture = dot
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 1))
	shrink.add_point(Vector2(1, 0))
	flame.scale_amount_curve = shrink
	var ramp := Gradient.new()
	ramp.set_color(0, Color("ffc861"))
	ramp.set_color(1, Color(0.7, 0.15, 0.05, 0))
	ramp.add_point(0.45, Color("e8622c"))
	flame.color_ramp = ramp
	screen.add_child(flame)
	var title := _label("The Last Fire", Vector2(0, 262), 60, CREAM)
	title.size.x = 1280
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sub := _label("Deux camps, une dernière flamme.", Vector2(0, 344), 18, MUTED)
	sub.size.x = 1280
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_button("Jouer contre l'ordinateur", Rect2(490, 376, 300, 46), start_match.bind(true), true)
	for level: int in AiPlayer.LEVELS:
		var choice := _button(AiPlayer.LEVELS[level].name, Rect2(490 + level * 102, 427, 96, 43), _choose_level.bind(level))
		if level == progress.level:
			_mark_chosen(choice)
	_deck_choice(Vector2(490, 475))
	_button("Jouer sans chrono", Rect2(490, 528, 300, 43), start_match.bind(false))
	_button("Comment jouer", Rect2(490, 622, 300, 43), show_rules)
	_button("Voir les decks", Rect2(490, 575, 300, 43), show_decks)
	_button("Quitter", Rect2(490, 669, 300, 43), func() -> void: get_tree().quit())


func _choose_level(level: int) -> void:
	progress.set_level(level)
	show_menu()


func _choose_deck(deck: String) -> void:
	var in_menu := not screen.has_meta("decks")
	progress.set_deck(deck)
	if in_menu:
		show_menu()
	else:
		show_decks()


func show_rules() -> void:
	_new_screen()
	_label("Comment jouer", Vector2(240, 60), 34)
	_label(RULES, Vector2(240, 130), 18, Color("e3d6ca"), 800)
	_button("Retour", Rect2(240, 620, 200, 48), show_menu, true)


## Les 14 cartes d'un deck, sur deux rangées.
func _deck_grid(deck: String, top: float) -> Array[CardView]:
	var views: Array[CardView] = []
	var ids := CardDB.deck_cards(deck)
	for i in ids.size():
		var card := CardView.create(ids[i])
		card.position = Vector2(168 + (i % 7) * 136, top + (i / 7) * 184)
		screen.add_child(card)
		views.append(card)
	return views


func show_decks() -> void:
	game = null
	_new_screen()
	screen.set_meta("decks", true)
	_label("Les deux decks", Vector2(168, 24), 34)
	_label("14 cartes chacun, toutes disponibles. Vous jouez le deck choisi, l'ordinateur joue l'autre.", Vector2(168, 72), 16, MUTED)
	_deck_choice(Vector2(168, 108))
	_label(CardDB.DECKS[progress.deck].side, Vector2(168, 164), 16, GOLD)
	for card in _deck_grid(progress.deck, 196):
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_button("Jouer", Rect2(168, 630, 220, 52), start_match.bind(timed), true)
	_button("Menu", Rect2(404, 630, 160, 52), show_menu)
	_label("Matchs gagnés : %d sur %d" % [progress.won, progress.played], Vector2(880, 646), 16, MUTED)


func _deck_choice(pos: Vector2) -> void:
	var ids := CardDB.DECKS.keys()
	for i in ids.size():
		var choice := _button(CardDB.DECKS[ids[i]].name, Rect2(pos + Vector2(i * 153, 0), Vector2(147, 43)), _choose_deck.bind(ids[i]))
		if ids[i] == progress.deck:
			_mark_chosen(choice)


func _mark_chosen(choice: Button) -> void:
	var box: StyleBoxFlat = theme.get_stylebox("normal", "Button").duplicate()
	box.border_color = GOLD
	box.set_border_width_all(2)
	choice.add_theme_stylebox_override("normal", box)
	choice.add_theme_color_override("font_color", GOLD)


func show_ban() -> void:
	_new_screen()
	var deck := game.players[FOE].deck_id
	_label("Retirez 2 cartes du deck adverse", Vector2(168, 24), 34)
	_label("%s jouera sans ces cartes pendant tout le match. L'adversaire fait de même avec votre deck." % CardDB.DECKS[deck].name,
		Vector2(168, 72), 16, MUTED)
	for card in _deck_grid(deck, 130):
		card.selected = card.id in bans
		card.disabled = not card.selected and bans.size() >= CardDB.MAX_BANS
		card.clicked.connect(toggle_ban.bind(card.id))
	_label("Cartes retirées : %d sur %d" % [bans.size(), CardDB.MAX_BANS], Vector2(168, 540), 20, GOLD)
	_button("Valider", Rect2(168, 590, 260, 56), confirm_bans, true)
	_side_controls()


func show_buy() -> void:
	_new_screen()
	var p := game.players[ME]
	var cost := game.offer_cost(ME, picks)
	_bar(FOE, Vector2(20, 14), _kept_text(FOE))
	_label("Manche %d : composez votre main" % game.round_number, Vector2(24, 72), 28)
	_label("Les places vides deviennent des Recrues gratuites. Les braises restantes sont conservées.", Vector2(24, 106), 16, MUTED)

	_label("Retirées de votre deck : %s.   Du deck adverse : %s." % [_names(p.removed), _names(game.players[FOE].removed)],
		Vector2(24, 127), 14, MUTED)

	for i in p.offer.size():
		var card := CardView.create(p.offer[i])
		card.position = Vector2(24 + i * 136, 160)
		card.selected = i in picks
		card.disabled = not card.selected and not game.can_buy(ME, picks + [i])
		card.clicked.connect(toggle_pick.bind(i))
		screen.add_child(card)

	_label("Votre main", Vector2(24, 366), 18, MUTED)
	var x := 24.0
	for slot in MatchState.HAND_SIZE:
		var id := CardDB.RECRUIT
		var origin := "Gratuite"
		if slot < p.kept.size():
			id = p.kept[slot]
			origin = "Gardée"
		elif slot - p.kept.size() < picks.size():
			id = p.offer[picks[slot - p.kept.size()]]
			origin = "Achetée"
		var card := CardView.create(id)
		card.show_cost = false
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.position = Vector2(x, 398)
		screen.add_child(card)
		var tag := _label(origin, Vector2(x, 574), 13, MUTED if origin == "Gratuite" else GOLD)
		tag.size.x = CardView.FULL.x
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		x += 136

	_label("Dépense : %d\nReste : %d" % [cost, p.embers - cost], Vector2(880, 420), 24, GOLD)
	_button("Valider l'achat", Rect2(880, 500, 260, 56), confirm_purchase, true)
	_bar(ME, Vector2(20, 660), _kept_text(ME))
	_side_controls()


func _side_controls() -> void:
	clock_label = _label("", Vector2(1000, 12), 30)
	_button("Menu", Rect2(1160, 14, 100, 42), func() -> void: quit_dialog.popup_centered())


func show_combat() -> void:
	_new_screen()
	var my_turn := game.phase == MatchState.Phase.COMBAT and game.turn == ME
	var effect := CardDB.effect(game.players[ME].hand[selected]) if selected >= 0 else ""
	_bar(FOE, Vector2(20, 14), _combat_details(FOE))
	var layout := [[FOE, MatchState.BACK], [FOE, MatchState.FRONT], [ME, MatchState.FRONT], [ME, MatchState.BACK]]
	for i in 4:
		var side: int = layout[i][0]
		var line: int = layout[i][1]
		var row := RowView.new()
		row.position = Vector2(20, 64 + i * 96 + (8 if i >= 2 else 0))
		row.size = Vector2(960, 92)
		row.title = "Avant" if line == MatchState.FRONT else "Arrière"
		row.mine = side == ME
		row.total = game.row_score(side, line)
		row.frozen = game.frost[line]
		if selected >= 0:
			match effect:
				"spy", "burn": row.target = side == FOE
				_: row.target = side == ME
		row.clicked.connect(play_selected.bind(line))
		screen.add_child(row)
		var units: Array[CardView] = []
		var board: Array = game.boards[side]
		for u in board.size():
			if board[u].row != line:
				continue
			var card := CardView.create(board[u].id, true)
			card.power = game.unit_power(side, u)
			card.highlighted = side == last_side and u == board.size() - 1 and board[u].id == last_played
			units.append(card)
		row.set_units(units)

	_bar(ME, Vector2(20, 458), _combat_details(ME))
	var hand := game.players[ME].hand
	for i in hand.size():
		var card := CardView.create(hand[i])
		card.show_cost = false
		card.position = Vector2(20 + i * 136, 526)
		card.selected = i == selected
		card.disabled = not my_turn
		card.clicked.connect(select_card.bind(i))
		screen.add_child(card)

	_label("Adversaire", Vector2(1000, 76), 15, MUTED)
	_label(str(game.score(FOE)), Vector2(1000, 92), 52)
	_label("Vous", Vector2(1140, 76), 15, MUTED)
	_label(str(game.score(ME)), Vector2(1140, 92), 52, GOLD)
	_label("\n".join(journal.slice(-9)), Vector2(1000, 180), 15, Color("d8cbc0"), 260)
	var hint := ""
	if my_turn:
		hint = "Choisissez une carte, ou passez."
		if selected >= 0:
			hint = "Cliquez sur une ligne dorée."
	elif game.phase == MatchState.Phase.COMBAT:
		hint = "L'adversaire réfléchit…"
	_label(hint, Vector2(1000, 526), 16, MUTED, 260)
	var pass_button := _button("Passer", Rect2(1000, 584, 260, 56), _do_pass.bind(ME), true)
	pass_button.disabled = not my_turn
	_label("Vos 3 meilleures cartes non jouées\nseront gardées, sauf les Recrues.", Vector2(1000, 652), 13, MUTED)
	_side_controls()


func _names(ids: Array[String]) -> String:
	var names: Array[String] = []
	for id in ids:
		names.append(CardDB.get_card(id).name)
	return ", ".join(names) if not names.is_empty() else "aucune"


func _kept_text(side: int) -> String:
	return "Cartes gardées : %d" % game.players[side].kept.size()


func _combat_details(side: int) -> String:
	var p := game.players[side]
	var text := "Main : %d   Achetées : %d   Dépense : %d" % [p.hand.size(), p.bought, p.spent]
	return text + ("   A passé" if p.passed else "")


func _show_result() -> void:
	var over := game.phase == MatchState.Phase.OVER
	var result := game.last_result
	var won: bool = result.winner == ME
	var veil := ColorRect.new()
	veil.color = Color(0.04, 0.03, 0.03, 0.72)
	veil.size = Vector2(1280, 720)
	screen.add_child(veil)
	var panel := Panel.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color("241a1c")
	box.border_color = Color("e8622c") if won else Color("5b6b7d")
	box.set_border_width_all(2)
	box.set_corner_radius_all(14)
	panel.add_theme_stylebox_override("panel", box)
	panel.position = Vector2(340, 150)
	panel.size = Vector2(600, 420)
	screen.add_child(panel)
	var title := "Manche gagnée" if won else "Manche perdue"
	if over:
		title = "La flamme est à vous !" if won else "La flamme s'éteint…"
	_label(title, Vector2(36, 26), 36, GOLD if won else CREAM, 0, panel)
	_label("Puissance %d à %d. Manches : %d à %d." % [result.scores[ME], result.scores[FOE],
		game.players[ME].wins, game.players[FOE].wins], Vector2(36, 86), 18, CREAM, 0, panel)
	if result.tie:
		_label("Égalité départagée par la dépense, puis par le premier à passer.", Vector2(36, 114), 14, MUTED, 0, panel)
	if over:
		if not won and progress.level > AiPlayer.Level.EASY:
			_label("Trop difficile ? Vous pouvez baisser le niveau dans le menu.", Vector2(36, 216), 16, MUTED, 528, panel)
		_button("Rejouer", Rect2(36, 330, 250, 54), start_match.bind(timed), true, panel)
		_button("Menu", Rect2(306, 330, 160, 54), show_menu, false, panel)
		return
	var income: Dictionary = result.income[ME]
	var lines := "%s : +%d braises" % ["Victoire" if won else "Défaite", income.base]
	if income.kills > 0:
		lines += "\nUnités détruites : +%d" % income.kills
	if income.spies > 0:
		lines += "\nEspion : +%d" % income.spies
	if income.trades > 0:
		lines += "\nMarchand : +%d" % income.trades
	if income.theft != 0:
		lines += "\nVoleur : %+d" % income.theft
	lines += "\nRéserve : %d braises" % game.players[ME].embers
	lines += "\nCartes gardées : %s" % _names(game.players[ME].kept)
	_label(lines, Vector2(36, 146), 18, Color("e3d6ca"), 528, panel)
	_button("Manche suivante", Rect2(36, 330, 250, 54), next_round, true, panel)
