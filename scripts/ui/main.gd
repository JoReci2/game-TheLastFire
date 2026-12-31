extends Control
## Écrans du jeu : menu, achat, combat, résultats. Les règles sont dans MatchState.

const ME := 0
const FOE := 1
const FOE_DELAY := 1.1
const FLIGHT := 0.43       ## une carte vole de la main à sa ligne
const CLOSE_UP := 1.1      ## plan rapproché d'une capacité qui détruit ou retourne une unité
const FLING := 0.38        ## l'unité détruite quitte la ligne
const HAND_STEP := 156.0
const ROW_TOP := {FOE: [142.0, 54.0], ME: [298.0, 384.0]}  ## hauteur des lignes Avant et Arrière

## Les capacités qui ont droit à un plan rapproché, quand elles touchent une autre carte.
const CLOSE_UPS := {"dracula": ["Morsure", "吸血"], "cthulhu": ["Le grand réveil", "深淵"], "reine": ["Coupez-lui la tête !", "処刑"],
	"cavalier": ["Coup fatal", "一撃必殺"], "loki": ["Tour de passe-passe", "欺瞞"], "meduse": ["Pétrification", "石化"],
	"robin": ["Prendre aux riches", "義賊"], "jekyll": ["Hyde se réveille", "変身"], "chapelier": ["Changement de place !", "交換"]}

const RULES := """Gagnez 3 manches avant votre adversaire. Une manche se gagne au plus haut total de Force.

ACHAT. Dépensez vos braises pour choisir jusqu'à 6 cartes. Les places vides deviennent des Recrues gratuites.

COMBAT. Chacun son tour, posez une carte ou passez. Après avoir passé, vous ne jouez plus de la manche.

HÉROS. Chaque héros a un bonus (en vert) et un malus (en rose). Une carte est « ciblée » quand un effet la vise, elle seule, qu'il soit allié ou adverse.

GARDER. Jusqu'à 3 héros achetés et non joués restent pour la manche suivante. Cthulhu, Nemo et Jekyll en profitent. Les autres héros joués, éliminés ou défaussés vont dans votre défausse.

ÉCONOMIE. Une victoire rapporte 12 braises, une défaite 8, puis 10 si elle suit une autre défaite. Chaque carte adverse éliminée en rapporte 1.

DECKS. L'Alliance et l'Ombre ont 20 héros chacune. Votre camp est tiré au sort, puis chacun élimine 2 cartes du deck adverse.

ÉGALITÉ. La manche va au moins dépensier, puis au premier à avoir passé."""

## Ce qu'on demande au joueur, selon le choix lié à la carte.
const ASK := {"enemy": "Choisissez une carte adverse.", "ally": "Choisissez une de vos cartes en jeu.", "any": "Choisissez une carte en jeu.",
	"hand": "Quelle carte donnez-vous ?", "discard": "Quelle carte de votre défausse reprenez-vous ?",
	"mode": "Que fait Alice ?", "number": "Quelle Force secrète pour Pinocchio ?"}

var game: MatchState
var ai: AiPlayer
var timed := true
var picks: Array[int] = []
var bans: Array[String] = []
var shown_deck := CardDB.ALLIANCE  ## deck affiché dans « Les deux decks »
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


func _ready() -> void:
	get_window().min_size = Vector2i(960, 540)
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
	show_menu()


func _process(delta: float) -> void:
	if game == null or quit_dialog.visible:
		return
	_run_steps(delta)
	if game == null:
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
				if clocks[side] <= 0 and not busy():
					if not game.guess.is_empty():
						_do_guess(side, randi_range(3, 8))
					else:
						_do_pass(side, true)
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

func start_match(with_clock: bool) -> void:
	timed = with_clock
	# Le camp est tiré au sort à chaque match.
	var mine: String = CardDB.DECKS.keys().pick_random()
	game = MatchState.new(-1, [mine, CardDB.other_deck(mine)])
	ai = AiPlayer.new(FOE, -1, progress.level)
	bans = []
	ban_left = MatchState.BAN_SECONDS
	steps = []
	fx.clear()
	fx.decks = [mine, CardDB.other_deck(mine)]
	sound.music(mine)
	show_ban(true)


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
	if game.can_buy(ME, next):
		picks = next
		sound.play("choix" if index in next else "retrait")
		show_buy()


func confirm_purchase() -> void:
	if not game.buy(ME, picks):
		return
	game.buy(FOE, ai.choose_purchase(game))
	sound.play("achat")
	clocks = [MatchState.COMBAT_SECONDS, MatchState.COMBAT_SECONDS]
	_unselect()
	journal.append("Vous commencez." if game.turn == ME else "L'adversaire commence.")
	foe_wait = FOE_DELAY
	shown_scores = [0.0, 0.0]
	fx.flash(0.3)
	show_combat(true)


func _unselect() -> void:
	selected = -1
	chosen_row = -1
	choices = []


func select_card(index: int) -> void:
	if busy() or game.phase != MatchState.Phase.COMBAT or game.turn != ME:
		return
	if chosen_row >= 0 and index != selected and _choice_kind() == "hand":
		answer(index)
		return
	var again := selected == index
	_unselect()
	if not again and game.can_play(ME, index):
		selected = index
	sound.play("choix" if selected >= 0 else "retrait")
	show_combat()


func _choice_kind() -> String:
	return CardDB.get_card(game.players[ME].hand[selected].id).choice


## La ligne d'abord, puis la cible si l'effet en demande une.
func play_selected(row: int) -> void:
	if selected < 0 or busy():
		return
	choices = game.options(ME, selected)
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


func _do_pass(side: int, forced := false) -> void:
	if busy():
		return
	var before := _snapshot()
	if not game.pass_round(side, forced):
		return
	journal.append("Vous passez." if side == ME else "L'adversaire passe.")
	_unselect()
	_after_action()
	show_combat()
	sound.play("passe")
	fx.pop("Passe", Vector2(520, 383 if side == ME else 140), 54, Color.WHITE)
	_close_round(_show_changes(before))


## Réponse à Pinocchio.
func _do_guess(side: int, value: int) -> void:
	if busy() or game.guess.is_empty():
		return
	var uid: int = game.guess.uid
	var before := _snapshot()
	if not game.guess_force(side, value):
		return
	var found := game._find(uid)
	var caught: bool = not found.is_empty() and game.power_of(found.side, found.unit) == 0
	journal.append("Pinocchio : %d deviné, %s" % [value, "démasqué !" if caught else "raté."])
	_unselect()
	_after_action()
	show_combat()
	_show_changes(before)
	sound.play("malus" if caught else "bonus")
	fx.pop("Démasqué !" if caught else "Raté !", Vector2(520, 260), 54)
	_close_round(true)


func _foe_plays() -> void:
	if not game.guess.is_empty():
		_do_guess(FOE, ai.choose_guess(game))
		return
	var action := ai.choose_action(game)
	if action.has("pass"):
		_do_pass(FOE)
	else:
		_do_play(FOE, action.index, action.row, action.choice)


func _after_action() -> void:
	foe_wait = FOE_DELAY
	auto_left = MatchState.RESULT_SECONDS  # l'animation de fin est comprise : le match reste sous 10 minutes
	if game.phase == MatchState.Phase.OVER:
		progress.record_match(game.last_result.winner == ME)


func next_round() -> void:
	if game.next_round():
		_begin_buy()


# --- Animations ----------------------------------------------------------------

## Une carte que l'adversaire cache au joueur.
func _masked(side: int, unit: Dictionary) -> bool:
	return side == FOE and (unit.has("hidden") or unit.has("secret"))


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
	if unit.has("safe"):
		return "Intouchable"
	if unit.has("hidden") or unit.has("secret"):
		return "Cachée"
	if unit.has("guard") and not game._find(unit.guard).is_empty():
		return "Protégée"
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
	fx.fly(card, masked, from, to, FLIGHT)
	sound.play("vol", 0.08)
	var at := FLIGHT
	touched = touched or not gone.is_empty() or not turned.is_empty()
	var played := game._find(last_uid)
	if touched and CLOSE_UPS.has(card.id) and not (not played.is_empty() and played.unit.has("muted")) and (card.id != "jekyll" or card.has("kept")):
		_later(at, func() -> void:
			sound.play("capacite")
			fx.close_up(card.id, CLOSE_UPS[card.id][0], CLOSE_UPS[card.id][1], CLOSE_UP))
		at += CLOSE_UP
	if not gone.is_empty() or not turned.is_empty():
		_later(at, _strike.bind(gone))
		at += FLING if not gone.is_empty() else 0.0
	var old_places := {}
	for view: CardView in turned:
		old_places[view] = _center(view)
	_later(at, _land.bind(index if side == ME else -1, to, before, turned.values(), old_places.values()))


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


func _button(text: String, rect: Rect2, action: Callable, primary := false) -> Button:
	var b := Button.new()
	b.text = text
	b.position = rect.position
	b.size = rect.size
	b.pressed.connect(func() -> void: sound.play("clic"))
	b.pressed.connect(action)
	if primary:
		b.add_theme_font_size_override("font_size", 25)
		for state: String in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
			b.add_theme_stylebox_override(state, Style.button_box(state, true))
	screen.add_child(b)
	return b


func _portrait(id: String, rect: Rect2, crop := Rect2()) -> TextureRect:
	var t := TextureRect.new()
	t.texture = Style.portrait(id)
	if crop.has_area():
		var part := AtlasTexture.new()
		part.atlas = t.texture
		part.region = crop
		t.texture = part
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.position = rect.position
	t.size = rect.size
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(t)
	return t


func _bar(side: int, pos: Vector2, details: String, color: Color) -> void:
	var p := game.players[side]
	var bar := PlayerBar.new()
	bar.position = pos
	bar.size = Vector2(900, 38)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.player_name = "%s, %s" % ["Vous" if side == ME else "Ordi", _deck_name(p.deck_id)]
	bar.deck = p.deck_id
	bar.ink = color
	bar.wins = p.wins
	bar.embers = p.embers
	bar.details = details
	bar.active = game.phase == MatchState.Phase.COMBAT and game.turn == side
	screen.add_child(bar)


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
	var good := _portrait("arthur", Rect2(-50, 92, 480, 640))
	var evil := _portrait("dracula", Rect2(848, 92, 480, 640))
	_slide(good, Vector2(-120, 0), 0.5)
	_slide(evil, Vector2(120, 0), 0.5)
	var japanese := _headline("最後の炎", Vector2(0, 34), 54, Style.SUN, Style.INK, true)
	var title := _headline("The Last Fire", Vector2(0, 92), 104, Color.WHITE, Style.INK)
	for l: Label in [japanese, title]:
		l.size.x = 1280
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_button("Jouer contre l'ordinateur", Rect2(470, 282, 340, 62), start_match.bind(true), true)
	for level: int in AiPlayer.LEVELS:
		var choice := _button(AiPlayer.LEVELS[level].name, Rect2(470 + level * 116, 366, 108, 44), _choose_level.bind(level))
		if level == progress.level:
			_mark_chosen(choice)
	_button("Jouer sans chrono", Rect2(490, 434, 300, 46), start_match.bind(false))
	_button("Voir les decks", Rect2(490, 494, 300, 46), show_decks)
	_button("Comment jouer", Rect2(490, 554, 300, 46), show_rules)
	_button("Son", Rect2(490, 614, 144, 46), show_sound)
	_button("Quitter", Rect2(646, 614, 144, 46), func() -> void: get_tree().quit())


func _choose_level(level: int) -> void:
	progress.set_level(level)
	show_menu()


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
	_portrait("arthur", Rect2(890, 150, 440, 587))
	_label("Comment jouer", Vector2(60, 28), 48)
	_panel(Rect2(60, 90, 850, 540))
	_label(RULES, Vector2(82, 102), 14, Style.INK, 810)
	_button("Retour", Rect2(72, 648, 220, 56), show_menu, true)


func show_sound() -> void:
	_new_screen(Backdrop.create(Backdrop.Mode.ONE, CardDB.ALLIANCE))
	ink = Style.INK
	_portrait("arthur", Rect2(890, 150, 440, 587))
	_label("Son", Vector2(60, 28), 48)
	_panel(Rect2(60, 130, 800, 330))
	_volume_line("Musique", 170, progress.music, func(value: int) -> void: progress.set_sound(value, progress.effects, false))
	_volume_line("Bruitages", 262, progress.effects, func(value: int) -> void: progress.set_sound(progress.music, value, false))
	_button("Remettre le son" if progress.muted else "Couper le son", Rect2(100, 370, 260, 56), func() -> void:
		toggle_mute()
		show_sound())
	_label("En match, le haut-parleur en haut à droite coupe et remet le son.", Vector2(388, 376), 16, Style.INK, 440)
	_button("Retour", Rect2(72, 648, 220, 56), show_menu, true)


## Un volume de 0 à 10 : moins, dix barres, plus.
func _volume_line(text: String, top: float, value: int, change: Callable) -> void:
	_label(text, Vector2(100, top + 4), 26, Style.INK)
	var set_to := func(step: int) -> void:
		change.call(clampi(value + step, 0, Sound.STEPS))
		_apply_sound()
		sound.play("choix")
		show_sound()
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


func toggle_mute() -> void:
	progress.set_sound(progress.music, progress.effects, not progress.muted)
	_apply_sound()


func _apply_sound() -> void:
	sound.set_volumes(progress.music, progress.effects, progress.muted)


## Les 20 héros d'un deck, chacun avec ses effets.
func _deck_grid(deck: String, top: float) -> Array[CardView]:
	var views: Array[CardView] = []
	var ids := CardDB.deck_cards(deck)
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
	_label("Les deux decks", Vector2(44, 14), 48, Color.WHITE)
	var ids := CardDB.DECKS.keys()
	for i in ids.size():
		var tab := _button(CardDB.DECKS[ids[i]].name, Rect2(880 + i * 182, 22, 170, 48), _open_deck.bind(ids[i]))
		if ids[i] == shown_deck:
			_mark_chosen(tab)
	_deck_grid(shown_deck, 124)
	_button("Jouer", Rect2(1030, 652, 224, 54), start_match.bind(timed), true)
	_button("Menu", Rect2(856, 654, 150, 50), show_menu)
	_label(CardDB.DECKS[shown_deck].side, Vector2(30, 644), 22)
	_label("Votre camp est tiré au sort au début de chaque match. Matchs gagnés : %d sur %d" % [progress.won, progress.played],
		Vector2(30, 682), 16)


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
	_button("Valider", Rect2(1018, 650, 236, 56), confirm_bans, true)
	_side_controls()


func show_buy(entering := false) -> void:
	var p := game.players[ME]
	var cost := game.offer_cost(ME, picks)
	_new_screen(Backdrop.create(Backdrop.Mode.ONE, p.deck_id))
	ink = Style.text_on(p.deck_id)
	_bar(FOE, Vector2(34, 10), _kept_text(FOE), ink)
	_label("Manche %d : composez votre main" % game.round_number, Vector2(34, 48), 36)
	_label("Éliminées de votre deck : %s.   Du deck adverse : %s." % [_names(p.removed), _names(game.players[FOE].removed)],
		Vector2(34, 96), 15)

	for i in p.offer.size():
		var card := CardView.create_wide(p.offer[i], Vector2(295, 156))
		card.position = Vector2(34 + (i % 4) * 306, 126 + (i / 4) * 167)
		card.selected = i in picks
		card.disabled = not card.selected and not game.can_buy(ME, picks + [i])
		card.clicked.connect(toggle_pick.bind(i))
		screen.add_child(card)
		if entering:
			_slide(card, Vector2(0, -360), 0.35, i * 0.03)

	_label("Votre main", Vector2(34, 456), 26)
	for slot in MatchState.HAND_SIZE:
		var held := {"id": CardDB.RECRUIT}
		var origin := "Gratuite"
		if slot < p.kept.size():
			held = p.kept[slot]
			origin = "Bloquée" if held.has("blocked") else "Gardée"
		elif slot - p.kept.size() < picks.size():
			held = {"id": p.offer[picks[slot - p.kept.size()]]}
			origin = "Achetée"
		var card := CardView.create(held, true, 1.0, Vector2(134, 88))
		card.position = Vector2(42 + slot * 154, 500)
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
	_button("Valider l'achat", Rect2(982, 622, 256, 66), confirm_purchase, true)
	_bar(ME, Vector2(34, 640), _kept_text(ME), ink)
	_side_controls()


func _side_controls() -> void:
	_button("Menu", Rect2(1174, 16, 84, 46), func() -> void: quit_dialog.popup_centered())
	var speaker := SoundButton.new()
	speaker.position = Vector2(1016, 16)
	speaker.size = Vector2(54, 46)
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
	tag.position = Vector2(1086, 16)
	tag.size = Vector2(72, 46)
	screen.add_child(tag)
	clock_label = _label("", Vector2(1086, 14), 32, Color.WHITE)
	clock_label.size.x = 72
	clock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func show_combat(entering := false) -> void:
	var mine := game.players[ME].deck_id
	var theirs := game.players[FOE].deck_id
	_new_screen(Backdrop.create(Backdrop.Mode.COMBAT, mine))
	ink = Style.text_on(mine)
	fx.duel = true
	fx.set_score(game.score(ME), game.score(FOE, ME))
	var guessing := game.phase == MatchState.Phase.COMBAT and game.turn == ME and not game.guess.is_empty()
	var my_turn := game.phase == MatchState.Phase.COMBAT and game.turn == ME and not guessing
	var kind := _choice_kind() if chosen_row >= 0 else ""
	var foe_face := _portrait(Style.LEADERS[theirs], Rect2(986, 4, 330, 246), Rect2(0, 150, 900, 671))
	var my_face := _portrait(Style.LEADERS[mine], Rect2(940, 262, 370, 470), Rect2(0, 90, 900, 1110))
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
			row.clicked.connect(play_selected.bind(line))
			screen.add_child(row)
			var units: Array[CardView] = []
			var board: Array = game.boards[side]
			for u in board.size():
				if board[u].row != line:
					continue
				var unit: Dictionary = board[u]
				var card := CardView.create({"id": unit.id, "kept": true} if unit.id == "jekyll" and unit.has("kept") else unit.id, true)
				card.masked = _masked(side, unit)
				card.power = 0 if card.masked else game.power_of(side, unit)
				card.status = _status(unit)
				card.tooltip_text = "Carte cachée" if card.masked else ""
				_read_on_hover(card, "En jeu")
				card.highlighted = unit.uid == last_uid and kind == ""
				if kind in ["enemy", "ally", "any"] and unit.uid in choices:
					card.targetable = true
					card.mouse_filter = Control.MOUSE_FILTER_STOP
					card.clicked.connect(answer.bind(unit.uid))
				units.append(card)
				unit_views.append({"unit": board[u], "view": card})
			row.set_units(units)

	_bar(ME, Vector2(34, 466), _combat_details(ME), ink)
	var hand := game.players[ME].hand
	for i in hand.size():
		var card := CardView.create(hand[i], false, 0.97)
		card.show_cost = false
		card.tooltip_text = ""
		_read_on_hover(card, "Dans votre main")
		card.position = Vector2(36 + i * HAND_STEP, 519)
		card.selected = i == selected
		card.disabled = not my_turn or not game.can_play(ME, i)
		if kind != "":
			card.disabled = i != selected and not (kind == "hand" and i in choices)
		if hand[i].has("blocked"):
			card.note = "Bloqué"
		elif not MatchState.is_ready(hand[i]):
			card.note = "À garder"
		elif hand[i].has("seen"):
			card.note = "Vue"
		card.clicked.connect(select_card.bind(i))
		screen.add_child(card)
		hand_views.append(card)
		if entering:
			_slide(card, Vector2(0, 230), 0.35, i * 0.05)
	if entering:
		_slide(foe_face, Vector2(330, 0), 0.4)
		_slide(my_face, Vector2(370, 0), 0.4)

	var hint := journal[-1] if not journal.is_empty() else ""
	if my_turn:
		hint = "Choisissez une carte, ou passez." if game.can_pass(ME) else "Merlin vous oblige à jouer une carte."
		if kind != "":
			hint = "" if kind in ["number", "mode", "discard"] else ASK[kind]
		elif selected >= 0:
			hint = "Cliquez sur une ligne jaune."
	var foe_seen := game.players[FOE].hand.filter(func(c: Dictionary) -> bool: return c.has("seen") and not game.players[FOE].passed)
	for i in mini(3, foe_seen.size()):
		var chip := CardView.create(foe_seen[i], true)
		chip.scale = Vector2.ONE * 0.37
		chip.pivot_offset = Vector2.ZERO
		chip.position = Vector2(634 + i * 42, 14)
		chip.tooltip_text = ""
		_read_on_hover(chip, "Dans la main adverse")
		screen.add_child(chip)
	var room := 374.0 - (42.0 * mini(3, foe_seen.size()) + 76 if not foe_seen.is_empty() else 0.0)
	if game.players[FOE].passed:
		room = 250
	var last := _label(journal[-1] if my_turn and not journal.is_empty() else "", Vector2(934 - room, 8), 14, Style.text_on(theirs), room)
	last.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var help := _label(hint, Vector2(560, 474), 16, ink, 374)
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if hint.length() > 42:
		help.add_theme_font_size_override("font_size", 13)
		help.position.y = 466
	_score_label(FOE, Vector2(958, 108), 88)
	_score_label(ME, Vector2(958, 300), 104)
	var pass_button := _button("Passer", Rect2(1002, 624, 244, 66), _do_pass.bind(ME), true)
	pass_button.disabled = not my_turn or not game.can_pass(ME)
	pass_button.tooltip_text = "Vos 3 meilleures cartes non jouées\nseront gardées, sauf les Recrues."
	sheet = CardSheet.new()
	sheet.position = Vector2(968, 424)
	sheet.size = Vector2(296, 188)
	screen.add_child(sheet)
	sheet_rest = _rest_sheet
	sheet_rest.call()
	_side_controls()
	if guessing:
		_ask_number("Pinocchio cache sa Force. Laquelle ?", func(value: int) -> void: _do_guess(ME, value))
	elif kind == "number":
		_ask_number(ASK.number, answer)
	elif kind == "mode":
		_question(ASK.mode, 150)
		_button("+3 Force", Rect2(230, 124, 220, 58), answer.bind(0), true)
		_button("Retour en main (-2)", Rect2(480, 124, 260, 58), answer.bind(1), true)
	elif kind == "discard":
		var lines := ceili(choices.size() / 6.0)
		_question(ASK.discard, 58 + lines * 88)
		fx.duel = lines == 1  # sinon la fenêtre recouvre la ligne de combat
		for i in choices:
			var card := CardView.create(game.players[ME].discard[i], true)
			card.targetable = true
			card.mouse_filter = Control.MOUSE_FILTER_STOP
			card.position = Vector2(76 + (i % 6) * 138, 106 + (i / 6) * 88)
			card.clicked.connect(answer.bind(i))
			card.tooltip_text = ""
			_read_on_hover(card, "Dans votre défausse")
			screen.add_child(card)


## La fiche montre la carte survolée, puis revient à la carte choisie ou à la dernière jouée.
func _read_on_hover(card: CardView, reason: String) -> void:
	card.mouse_entered.connect(func() -> void:
		if not card.masked:
			sheet.display(card.id, card.title, card.power, card.status, reason))
	card.mouse_exited.connect(func() -> void: sheet_rest.call())


func _rest_sheet() -> void:
	if selected >= 0:
		var card: Dictionary = game.players[ME].hand[selected]
		sheet.display(card.id, CardDB.title(card), CardDB.force(card), "", "Carte choisie")
		return
	for shown in unit_views:
		if shown.unit.uid == last_uid and not shown.view.masked:
			sheet.display(shown.view.id, shown.view.title, shown.view.power, shown.view.status, "Dernière carte jouée")
			return
	sheet.display("", "", 0, "", "")


## Fenêtre posée sur les lignes adverses, sous laquelle on répond à une question.
func _question(text: String, height: float) -> void:
	var panel := _panel(Rect2(40, 58, 884, height))
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_label(text, Vector2(66, 62), 26, Style.INK)


func _ask_number(text: String, action: Callable) -> void:
	_question(text, 150)
	for value in range(3, 9):
		_button(str(value), Rect2(130 + (value - 3) * 118, 106, 96, 54), action.bind(value), true)
	_label("Si la Force est devinée, Pinocchio tombe à 0.", Vector2(66, 172), 15, Style.INK)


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
		text = "Dépense : %d   Défausse : %d" % [p.spent, p.discard.size()]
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
	_slide(_portrait(_best_unit(result.winner), Rect2(610, -10, 640, 853)), Vector2(560, 0), 0.42)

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
		if not won and progress.level > AiPlayer.Level.EASY:
			lines += "\nTrop difficile ? Vous pouvez baisser le niveau dans le menu."
	else:
		lines += "\n%s : +%d braises" % ["Victoire" if won else "Défaite", income.base]
		if income.kills > 0:
			lines += "\nCartes éliminées : +%d" % income.kills
		lines += "\nRéserve : %d braises" % game.players[ME].embers
		lines += "\nCartes gardées : %s" % _names(game.players[ME].kept.map(func(c: Dictionary) -> String: return c.id))
	var panel := _panel(Rect2(62, 290, 560, 290))
	var details := _label(lines, Vector2(88, 306), 18, Style.INK, 510)
	panel.size.y = details.get_line_count() * (details.get_line_height() + 3) + 34
	if over:
		_button("Rejouer", Rect2(70, 616, 250, 64), start_match.bind(timed), true)
		_button("Menu", Rect2(346, 624, 160, 50), show_menu)
	else:
		_button("Manche suivante", Rect2(70, 616, 290, 64), next_round, true)
	for i in 5:
		fx.burst(Vector2(120 + i * 250, 90 + (i % 2) * 420), 10, [Style.SUN, Color.WHITE, Style.accent(deck)], 420)


## L'unité la plus forte du vainqueur s'affiche en grand.
func _best_unit(side: int) -> String:
	var best: String = Style.LEADERS[game.players[side].deck_id]
	var best_power := 0
	for i in game.boards[side].size():
		var id: String = game.boards[side][i].id
		if CardDB.is_hero(id) and game.unit_power(side, i) > best_power:
			best_power = game.unit_power(side, i)
			best = id
	return best
