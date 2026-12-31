class_name Fx
extends Control
## Effets animés par-dessus les écrans : duel de rayons, étoiles, éclairs, plan rapproché.
## Rien ici ne touche aux règles : couper cette couche ne change pas le match.

const VICTORY_FLASH := 0.36

var duel := false          ## affiche le duel de rayons entre les deux camps
var decks := [CardDB.ALLIANCE, CardDB.SHADOW]  ## camp de gauche (le joueur), camp de droite
var share := 0.5           ## part visée par le rayon de gauche
var force := 1.0
var turn := -1             ## joueur dont c'est le tour : 0 le joueur, 1 l'adversaire, -1 personne
var _turn_age := 0.0       ## secondes depuis le début de ce tour
var _shown := 0.5
var _time := 0.0
var _sparks: Array[Dictionary] = []
var _flash: ColorRect
var _temporary: Array[Node] = []


func _init() -> void:
	size = Vector2(1280, 720)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 20


func _ready() -> void:
	_flash = ColorRect.new()
	_flash.size = size
	_flash.color = Color(1, 1, 1, 0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.z_index = 10
	add_child(_flash)


func _process(delta: float) -> void:
	_time += delta
	_turn_age += delta
	_shown = lerpf(_shown, share, minf(1, delta * 4))
	if duel and randf() < delta * 26:
		var x := _shown * 1280
		burst(Vector2(x, Backdrop.split(x)), 1, [Color.WHITE, Style.SUN], 260)
	for s in _sparks:
		s.age += delta
		s.at += s.speed * delta
		s.speed *= maxf(0, 1 - 2.4 * delta)
	_sparks = _sparks.filter(func(s: Dictionary) -> bool: return s.age < s.life)
	queue_redraw()


func _draw() -> void:
	if duel:
		_draw_duel()
	for s in _sparks:
		Style.star(self, s.at, s.radius * (1 - s.age / s.life), s.color)
	if duel and turn >= 0:
		_draw_turn()


## Étiquette sur la ligne de combat : jaune quand c'est au joueur, sombre quand c'est à l'adversaire.
func _draw_turn() -> void:
	var mine := turn == 0
	var text := "À vous de jouer" if mine else "L'adversaire joue"
	var wide := Style.TITLE.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x + 40
	var grow := 1 + (0.7 if mine else 0.25) * maxf(0, 1 - _turn_age / 0.25)  # elle claque au changement de tour
	var center := Vector2(44 + wide / 2, 261)
	draw_set_transform(center, 0, Vector2.ONE * grow)
	var area := Rect2(-wide / 2, -21, wide, 42)
	if mine:
		var glow := 0.5 + 0.5 * sin(_time * 4)
		Style.smooth(self, Style.slanted(area.grow(6 + 4 * glow)), Color(Style.SUN, 0.45))
	Style.smooth(self, Style.slanted(area.grow(3)), Color.WHITE if mine else Style.accent(decks[1]))
	Style.smooth(self, Style.slanted(area), Style.SUN if mine else Style.INK)
	draw_string(Style.TITLE, Vector2(-wide / 2 + 20, 9), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Style.INK if mine else Color.WHITE)
	draw_set_transform(Vector2.ZERO)


func _draw_duel() -> void:
	var middle := clampf(_shown, -0.02, 1.02) * 1280
	for layer in 3:
		var height: float = [17.0, 11.0, 4.5][layer]
		for side in 2:
			var from := 0.0 if side == 0 else maxf(0, middle)
			var to := minf(1280, middle) if side == 0 else 1280.0
			if to - from < 2:
				continue
			var color: Color = [Style.accent_dark(decks[side]), Style.accent(decks[side]), Style.accent(decks[side]).lerp(Color.WHITE, 0.85)][layer]
			var way := 1.0 if side == 0 else -1.0
			var steps := maxi(2, ceili((to - from) / 12))
			var top := PackedVector2Array()
			var bottom := PackedVector2Array()
			for i in steps + 1:
				var x := lerpf(from, to, float(i) / steps)
				var wave := 1 + 0.32 * sin(x * 0.05 - way * _time * 16) + 0.2 * sin(x * 0.13 - way * _time * 25)
				var half := height * force * wave * (1 + 0.5 * exp(-absf(x - middle) / 60))
				top.append(Vector2(x, Backdrop.split(x) - half))
				bottom.append(Vector2(x, Backdrop.split(x) + half))
			bottom.reverse()
			top.append_array(bottom)
			Style.smooth(self, top, color)
	var at := Vector2(middle, Backdrop.split(middle))
	var radius := 40 + 9 * sin(_time * 22)
	Style.star(self, at, radius, Style.SUN, _time * 1.5)
	Style.star(self, at, radius * 0.75, Color.WHITE, _time * 1.5 + 0.78)


func set_score(mine: int, theirs: int) -> void:
	share = 0.5 if mine + theirs == 0 else clampf(float(mine) / (mine + theirs), 0.06, 0.94)


func show_turn(side: int) -> void:
	if side != turn:
		turn = side
		_turn_age = 0


## Efface les effets en cours, par exemple au retour au menu.
func clear() -> void:
	duel = false
	turn = -1
	force = 1.0
	_sparks = []
	for node in _temporary:
		if is_instance_valid(node):
			node.queue_free()
	_temporary = []
	_flash.color.a = 0


func burst(at: Vector2, count: int, colors: Array, speed := 330.0) -> void:
	for i in count:
		_sparks.append({"at": at, "speed": Vector2.from_angle(randf() * TAU) * speed * randf_range(0.3, 1.3), "age": 0.0,
			"life": randf_range(0.35, 0.85), "radius": randf_range(5, 15), "color": colors[i % colors.size()]})


func flash(seconds := 0.26, strength := 1.0) -> void:
	_flash.color.a = strength
	create_tween().tween_property(_flash, "color:a", 0.0, seconds)


func _keep(node: Control) -> void:
	_temporary = _temporary.filter(func(n: Variant) -> bool: return is_instance_valid(n))
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_temporary.append(node)
	add_child(node)


## Un mot qui claque puis s'envole : « Éliminée », « +3 », « Passe ».
func pop(text: String, center: Vector2, font_size := 40, color := Style.SUN, seconds := 0.9) -> void:
	var l := outlined(text, font_size, color, Style.INK, Style.TITLE)
	l.size = Vector2(500, font_size * 1.6)
	l.position = center - l.size / 2
	l.position.x = clampf(l.position.x, -170, 1280 - 330)
	l.pivot_offset = l.size / 2
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.scale = Vector2.ONE * 2.2
	l.modulate.a = 0
	_keep(l)
	var t := create_tween()
	t.tween_property(l, "scale", Vector2.ONE, seconds * 0.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	t.parallel().tween_property(l, "modulate:a", 1.0, seconds * 0.12)
	t.tween_interval(seconds * 0.5)
	t.tween_property(l, "position:y", l.position.y - 34, seconds * 0.3)
	t.parallel().tween_property(l, "modulate:a", 0.0, seconds * 0.3)
	t.tween_callback(l.queue_free)


## Bandeau qui traverse l'écran au début d'une manche. Il n'empêche pas de jouer.
func banner(title: String, text: String, color: Color, dark_text: bool, seconds: float) -> void:
	var strip := Control.new()
	strip.size = Vector2(1280, 170)
	strip.position = Vector2(-1400, 176)
	strip.draw.connect(func() -> void:
		Style.smooth(strip, Style.slanted(Rect2(-60, 0, 1400, 170)), Color.WHITE)
		Style.smooth(strip, Style.slanted(Rect2(-60, 8, 1400, 154)), color))
	_keep(strip)
	var ink := Style.INK if dark_text else Color.WHITE
	var edge := Color.WHITE if dark_text else Style.INK
	for line: Array in [[title, 34, 6.0], [text, 76, 40.0]]:
		var l := outlined(line[0], line[1], ink, edge, Style.TITLE)
		l.size.x = 1280
		l.position.y = line[2]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		strip.add_child(l)
	var t := create_tween()
	t.tween_property(strip, "position:x", 0.0, seconds * 0.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUART)
	t.tween_interval(seconds * 0.62)
	t.tween_property(strip, "position:x", 1400.0, seconds * 0.18).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUART)
	t.tween_callback(strip.queue_free)


static func outlined(text: String, font_size: int, color: Color, edge: Color, font: Font) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", edge)
	l.add_theme_constant_override("outline_size", maxi(8, font_size / 5))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## La carte jouée vole de la main jusqu'à sa place sur la ligne. Celle de l'adversaire part de dos (turn).
func fly(played: Dictionary, masked: bool, from: Vector2, to: Vector2, seconds: float, back := "", turn := false, deck := "") -> void:
	var card := CardView.create(played)
	card.masked = masked
	card.back = back
	card.side_deck = deck
	card.face_down = turn
	card.show_cost = false
	card.position = from - card.size / 2
	_keep(card)
	var end := to - card.size / 2
	var t := card.create_tween()  # s'arrête avec la carte, si on quitte le match en plein vol
	t.tween_property(card, "position", from.lerp(to, 0.65) - card.size / 2 - Vector2(0, 40), seconds * 0.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	t.parallel().tween_property(card, "scale", Vector2.ONE * 1.12, seconds * 0.6)
	t.parallel().tween_property(card, "rotation", 0.1, seconds * 0.6)
	t.tween_callback(func() -> void:
		card.face_down = false
		card.queue_redraw())
	t.tween_property(card, "position", end, seconds * 0.4).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.parallel().tween_property(card, "scale", Vector2.ONE * 0.55, seconds * 0.4)
	t.parallel().tween_property(card, "rotation", -0.15, seconds * 0.4)
	t.tween_callback(card.queue_free)


## Une unité détruite est projetée hors de la ligne.
func fling(unit: CardView) -> void:
	var ghost := CardView.create(unit.id, true)
	ghost.power = unit.power
	ghost.side_deck = unit.side_deck
	var at := unit.get_global_rect().position - global_position
	ghost.position = at
	_keep(ghost)
	unit.modulate.a = 0
	ghost.modulate = Color(3, 3, 3)
	var t := create_tween()
	t.tween_property(ghost, "position", at + Vector2(-14, 4), 0.1)
	t.parallel().tween_property(ghost, "rotation", -0.1, 0.1)
	t.tween_property(ghost, "position", at + Vector2(70, -80), 0.28)
	t.parallel().tween_property(ghost, "rotation", 0.7, 0.28)
	t.parallel().tween_property(ghost, "scale", Vector2.ONE * 0.4, 0.28)
	t.parallel().tween_property(ghost, "modulate:a", 0.0, 0.28)
	t.tween_callback(ghost.queue_free)
	burst(at + ghost.size / 2, 40, [Color.WHITE, Style.SUN, Style.ROSE, Style.SKY], 600)
	pop("Éliminée", at + ghost.size / 2 + Vector2(60, -14), 50)


## Plan rapproché sur le logo du héros dont la capacité détruit ou retourne une unité.
func close_up(id: String, title: String, japanese: String, seconds: float) -> void:
	var cut := CloseUp.new()
	cut.deck = CardDB.deck_of(id)
	cut.size = size
	cut.texture = Style.logo(id)
	_keep(cut)
	cut.play(title, japanese, seconds)
