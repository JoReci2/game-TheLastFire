class_name CardView
extends Control
## Une carte : debout dans la main, en fiche large (wide) dans les listes où l'on choisit, en petit (compact) sur le
## plateau. Partout, une bande à la couleur du camp borde la scène du héros, avec la Force dans un médaillon et le coût
## dans une flamme. Les effets sont toujours écrits sur le parchemin, jamais sur la scène.

signal clicked

const FULL := Vector2(148, 204)
const SMALL := Vector2(118, 76)
const EDGE := 3.0        ## bord de parchemin autour de la carte
const HAND_TEXT := Vector2(102, 80)  ## place de l'effet dans la carte en main
const FLAME := preload("res://assets/flamme.svg")
const ARROW := 12.0      ## place de la flèche devant le nom du pouvoir
const UP := Color("2a8a50")
const DOWN := Color("5a3fd0")
const LABELS := {"buff": "Bonus", "debuff": "Malus adverse"}  ## pour son camp, ou contre l'adversaire
## Noms courts, pour les cartes en jeu.
const SHORT := {"cavalier": "Cavalier", "invisible": "Invisible", "quichotte": "Quichotte", "silver": "Silver", "nemo": "Nemo",
	"holmes": "Holmes", "sorciere": "Sorcière", "reine": "Reine", "chapelier": "Chapelier", "fantome": "Fantôme", "robin": "Robin",
	"chaperon": "Chaperon", "lupin": "Lupin", "arthur": "Arthur", "dorian": "Dorian", "chat_botte": "Chat botté",
	"creature": "Créature", "wukong": "Wukong"}

var id := ""
var title := ""
var power := -1          ## puissance affichée (celle du plateau peut différer de la carte)
var compact := false
var wide := false
var selected := false
var disabled := false
var highlighted := false
var masked := false      ## carte que l'adversaire nous cache
var face_down := false   ## carte montrée de dos, avant de se retourner
var back := ""          ## dos de carte de son propriétaire
var targetable := false  ## carte en jeu que l'effet choisi peut viser
var clickable := false   ## petite carte qu'on peut cliquer, sans la signaler en jaune
var brief := false       ## sans le texte des effets, pour les petites cartes
var note := ""           ## étiquette : « Bloqué », « Vue »…
var status := ""         ## état en jeu : « Figée », « Sans effet »…
var forecast: Array[String] = []  ## ce que donnerait une attaque sur cette carte, en deux lignes
var stamped := false     ## carte éliminée du deck adverse
var stamp_scale := 1.0:
	set(value):
		stamp_scale = value
		queue_redraw()
var side_deck := ""       ## camp de son propriétaire, pour colorer une Recrue
var key_hint := ""        ## touche qui choisit cette cible, au clavier
var show_cost := true
var zoom := 1.0
var _hover := false

var _art: Texture2D  ## gardée ici : une image libérée pendant le dessin s'affiche en blanc


## card : l'identifiant d'une carte, ou une carte de la main avec ses bonus.
static func create(card: Variant, is_compact := false, scale_factor := 1.0, area := Vector2.ZERO) -> CardView:
	var held: Dictionary = card if card is Dictionary else {"id": card}
	var card_id: String = held.id
	var v := CardView.new()
	v.title = CardDB.title(held)
	v.id = card_id
	v._art = Style.scene(card_id)
	v.compact = is_compact
	v.zoom = scale_factor
	v.power = CardDB.force(held)
	v.custom_minimum_size = area if area != Vector2.ZERO else (SMALL if is_compact else FULL * scale_factor)
	v.size = v.custom_minimum_size
	v.pivot_offset = v.size / 2
	v.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	v.mouse_filter = Control.MOUSE_FILTER_PASS if is_compact else Control.MOUSE_FILTER_STOP
	v.tooltip_text = describe(card_id, v.title)
	return v


## Fiche large : la scène à gauche, les effets à droite.
static func create_wide(card: Variant, area: Vector2) -> CardView:
	var v := create(card, false, 1.0, area)
	v.wide = true
	v.tooltip_text = ""
	return v


## Fiche complète d'une carte, en texte.
static func describe(card_id: String, name := "") -> String:
	var card := CardDB.get_card(card_id)
	var text: String = name if name != "" else card.name
	return text + ("\n%s (%s) : %s" % [card.skill, LABELS[card.kind].to_lower(), card.text] if card.kind != "" else "")


## Aux couleurs de l'Ombre. Une Recrue prend celles de son propriétaire.
func is_dark() -> bool:
	var deck := CardDB.deck_of(id)
	return (deck if deck != "" else side_deck) == CardDB.SHADOW


func _ready() -> void:
	mouse_entered.connect(func() -> void: _hover = true; queue_redraw())
	mouse_exited.connect(func() -> void: _hover = false; queue_redraw())


func _gui_input(event: InputEvent) -> void:
	if disabled or (compact and not targetable and not clickable):
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		clicked.emit()


func _draw() -> void:
	if face_down:
		draw_style_box(Style.box(Style.PAPER, false, 10), Rect2(Vector2.ZERO, size).grow(3))
		RewardArt.draw_back(self, back, Rect2(Vector2.ZERO, size))
	elif compact:
		_draw_unit()
	elif wide:
		_draw_wide()
	else:
		_draw_card()


func _draw_card() -> void:
	var card := CardDB.get_card(id)
	var dark := is_dark()
	var lift := 0.0
	if selected and not stamped:
		lift = -16.0
	elif _hover and not disabled:
		lift = -6.0
	draw_set_transform(Vector2(0, lift * zoom), 0, Vector2.ONE * zoom)
	var all := Rect2(Vector2.ZERO, FULL)
	var shade := _shade()
	_draw_ground(all, 9, shade)
	if masked:
		_draw_back(all)
		draw_set_transform(Vector2.ZERO)
		return
	var camp := Style.card_color(dark) * shade
	var foot := FULL.y - EDGE if brief else 113.0
	Style.draw_cover(self, _art, Rect2(27, 32, FULL.x - 27 - EDGE, foot - 32), shade)
	draw_rect(Rect2(EDGE, EDGE, FULL.x - EDGE * 2, 29), camp)
	draw_rect(Rect2(EDGE, EDGE, 24, FULL.y - EDGE * 2), camp)
	_draw_rim(all, 9, shade)
	_draw_name(title, Rect2(42, EDGE, FULL.x - 48, 29), 21)
	# Le camp, écrit de bas en haut sur la bande
	var side: String = "Ombre" if dark else "Alliance"
	draw_set_transform(Vector2(20, 162 + lift) * zoom, -PI / 2, Vector2.ONE * zoom)
	draw_string(Style.CARD_TITLE, Vector2(0, 0), side, HORIZONTAL_ALIGNMENT_CENTER, 112, 14, Style.PARCHMENT)
	draw_set_transform(Vector2(0, lift * zoom), 0, Vector2.ONE * zoom)
	draw_force(self, Vector2(21, 21), 18, power, card.power, shade)
	if show_cost and card.kind != "":
		draw_cost(self, card.cost, Vector2(15, 183), 30, shade)
	if not brief:
		_draw_filet(Rect2(31, 117, FULL.x - 38, 80), shade)
		if card.kind == "":
			draw_string(Style.CARD_TEXT, Vector2(35, 161), "Sans effet", HORIZONTAL_ALIGNMENT_CENTER, HAND_TEXT.x, 15, Color(Style.CARD_INK, 0.7))
		draw_effect(self, fit_effect(card, HAND_TEXT.x, HAND_TEXT.y, 15, 11), Rect2(Vector2(35, 117), HAND_TEXT))
	if note != "":
		draw_style_box(Style.box(Style.CARD_INK, false, 3), Rect2(48, 92, 76, 18))
		draw_string(Style.CARD_SKILL, Vector2(48, 106), note, HORIZONTAL_ALIGNMENT_CENTER, 76, 14, Style.SUN)
	if stamped:
		_draw_stamp(FULL * zoom / 2, -14, zoom)
	draw_set_transform(Vector2.ZERO)


func _draw_wide() -> void:
	var card := CardDB.get_card(id)
	var big := size.y > 130
	var all := Rect2(Vector2.ZERO, size)
	var shade := _shade()
	_draw_ground(all, 9, shade)
	var camp := Style.card_color(is_dark()) * shade
	var band := 30.0 if big else 25.0
	var strip := 34.0 if big else 29.0
	var art := Rect2(EDGE + strip, EDGE + band, 88 if big else 62, size.y - EDGE * 2 - band)
	Style.draw_cover(self, _art, art, shade)
	draw_rect(Rect2(EDGE, EDGE, size.x - EDGE * 2, band), camp)
	draw_rect(Rect2(EDGE, EDGE, strip, size.y - EDGE * 2), camp)
	_draw_rim(all, 9, shade)
	var radius := 20.0 if big else 17.0
	draw_force(self, Vector2.ONE * (EDGE + radius), radius, power, card.power, shade)
	_draw_name(title, Rect2(EDGE + radius * 2 + 6, EDGE, size.x - EDGE - radius * 2 - 14, band), 23 if big else 19)
	if show_cost:
		draw_cost(self, card.cost, Vector2(EDGE + strip / 2, size.y - (26 if big else 22)), 36 if big else 30, shade)
	draw_effect(self, fit_wide(card, size), wide_text(size))
	if note != "":
		draw_rect(Rect2(art.position.x, size.y / 2 - 1, art.size.x, 24), Style.CARD_INK)
		draw_string(Style.CARD_SKILL, Vector2(art.position.x, size.y / 2 + 16), note, HORIZONTAL_ALIGNMENT_CENTER, art.size.x, Style.fit(Style.CARD_SKILL, note, 16, art.size.x - 4), Style.SUN)
	if stamped:
		draw_rect(all, Color(Style.CARD_INK, 0.35))
		_draw_stamp(size / 2, -9, 1.0)
		draw_set_transform(Vector2.ZERO)


## Place du texte dans une fiche large.
static func wide_text(area: Vector2) -> Rect2:
	var left := 132.0 if area.y > 130 else 100.0
	var top := 36.0 if area.y > 130 else 30.0
	return Rect2(left, top, area.x - left - 9, area.y - top - 6)


static func fit_wide(card: Dictionary, area: Vector2) -> Dictionary:
	var room := wide_text(area).size
	return fit_effect(card, room.x, room.y, 20 if area.y > 130 else 16, 12)


func _shade() -> Color:
	return Color(0.55, 0.55, 0.6) if stamped else (Color(0.78, 0.78, 0.82) if disabled else Color.WHITE)


## Le parchemin, entouré de jaune quand la carte est choisie ou survolée.
func _draw_ground(rect: Rect2, radius: int, shade: Color) -> void:
	var chosen := selected and not stamped
	if chosen or (_hover and not disabled):
		var halo := Style.box(Style.SUN, false, radius + 4)
		halo.shadow_color = Color(Style.SUN, 0.55)
		halo.shadow_size = 12 if chosen else 0
		draw_style_box(halo, rect.grow(4))
	var ground := Style.box(Style.PARCHMENT * shade, false, radius)
	ground.shadow_color = Color(Style.CARD_INK, 0.3)
	ground.shadow_size = 2
	ground.shadow_offset = Vector2(0, 3)
	draw_style_box(ground, rect)


## Le bord de parchemin, posé par-dessus la scène pour en arrondir les coins.
func _draw_rim(rect: Rect2, radius: int, shade: Color) -> void:
	var rim := Style.box(Style.PARCHMENT, false, radius)
	rim.draw_center = false
	rim.border_color = Style.PARCHMENT * shade
	rim.set_border_width_all(int(EDGE))
	draw_style_box(rim, rect)


func _draw_name(text: String, rect: Rect2, largest: int) -> void:
	var font_size := Style.fit(Style.CARD_TITLE, text, largest, rect.size.x)
	draw_string(Style.CARD_TITLE, Vector2(rect.position.x, rect.get_center().y + font_size * 0.31), text, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, font_size, Style.PARCHMENT)


## La Force dans son médaillon, vert si elle a monté, violet si elle a baissé.
static func draw_force(on: CanvasItem, at: Vector2, radius: float, force: int, base: int, shade := Color.WHITE) -> void:
	var ground := Style.PARCHMENT
	if force != base:
		ground = UP if force > base else DOWN
	on.draw_circle(at, radius, Style.GOLD * shade, true, -1.0, true)
	on.draw_circle(at, radius * 0.86, ground * shade, true, -1.0, true)
	var font_size := int(radius * (1.4 if force < 10 else 1.15))
	on.draw_string(Style.CARD_TITLE, at + Vector2(-radius, font_size * 0.32), str(force), HORIZONTAL_ALIGNMENT_CENTER, radius * 2, font_size,
		Style.CARD_INK if force == base else Style.PARCHMENT)


## Le coût en braises, dans une flamme de la hauteur donnée.
static func draw_cost(on: CanvasItem, cost: int, at: Vector2, height: float, shade := Color.WHITE) -> void:
	on.draw_texture_rect(FLAME, Rect2(at - Vector2(height * 0.4, height / 2), Vector2(height * 0.8, height)), false, shade)
	on.draw_string(Style.CARD_TITLE, at + Vector2(-height / 2, height * 0.33), str(cost), HORIZONTAL_ALIGNMENT_CENTER, height, int(height * 0.54), Style.CARD_INK)


## Le filet doré autour du texte, aux coins creusés.
func _draw_filet(rect: Rect2, shade: Color) -> void:
	var line := PackedVector2Array()
	var corners := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	for i in 4:
		for step in 7:
			line.append(corners[i] + Vector2.from_angle(PI / 2 + i * PI / 2 - step * PI / 12) * 5)
	line.append(line[0])
	draw_polyline(line, Style.GOLD * shade, 1.2, true)


func _draw_stamp(at: Vector2, degrees: float, factor: float) -> void:
	draw_set_transform(at, deg_to_rad(degrees), Vector2.ONE * factor * stamp_scale)
	draw_rect(Rect2(-76, -21, 152, 42), Style.SUN)
	draw_string(Style.CARD_TITLE, Vector2(-76, 10), "Éliminée", HORIZONTAL_ALIGNMENT_CENTER, 152, 30, Style.CARD_INK)


## L'effet, à la plus grande taille qui tient dans la zone : {"size", "height", "lines", "kind", "skill", "skill_size"}.
static func fit_effect(card: Dictionary, width: float, height: float, largest: int, smallest: int) -> Dictionary:
	var fitted := {}
	for font_size in range(largest, smallest - 1, -1):
		var lines := _wrap(card.text, font_size, width)
		var skill_size := Style.fit(Style.CARD_SKILL, card.skill, font_size + 1, width - ARROW)
		fitted = {"size": font_size, "height": (skill_size * 1.25 + lines.size() * _leading(font_size)) if card.kind != "" else 0.0,
			"lines": lines, "kind": card.kind, "skill": card.skill, "skill_size": skill_size}
		if fitted.height <= height:
			break
	return fitted


static func _leading(font_size: int) -> float:
	return roundf(font_size * 1.12)


## Le nom du pouvoir, en vert pour un bonus ou en rouge pour un malus infligé à l'adversaire, puis le texte, au milieu de la zone.
static func draw_effect(on: CanvasItem, effect: Dictionary, rect: Rect2) -> void:
	if effect.kind == "":
		return
	var buff: bool = effect.kind == "buff"
	var color := Color("1f6340") if buff else Color("a3263f")
	var width: float = Style.CARD_SKILL.get_string_size(effect.skill, HORIZONTAL_ALIGNMENT_LEFT, -1, effect.skill_size).x + ARROW
	var left := rect.get_center().x - width / 2
	var y: float = rect.get_center().y - effect.height / 2 + effect.skill_size * 0.9
	var way := 1.0 if buff else -1.0
	var c := Vector2(left + 4.5, y - effect.skill_size * 0.3)
	Style.smooth(on, [c + Vector2(-4, 3 * way), c + Vector2(4, 3 * way), c + Vector2(0, -3.5 * way)], color)
	on.draw_string(Style.CARD_SKILL, Vector2(left + ARROW, y), effect.skill, HORIZONTAL_ALIGNMENT_LEFT, -1, effect.skill_size, color)
	y += effect.skill_size * 0.35
	for line: String in effect.lines:
		y += _leading(effect.size)
		on.draw_string(Style.CARD_TEXT, Vector2(rect.position.x, y - effect.size * 0.18), line, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, effect.size, Style.CARD_INK)


## Découpe le texte en lignes de longueurs proches.
static func _wrap(text: String, font_size: int, width: float) -> PackedStringArray:
	var lines := _wrap_at(text, font_size, width)
	while width > 40:
		width -= 4
		var tighter := _wrap_at(text, font_size, width)
		if tighter.size() > lines.size() or _widest(tighter, font_size) > width:
			break
		lines = tighter
	return lines


static func _widest(lines: PackedStringArray, font_size: int) -> float:
	var widest := 0.0
	for line in lines:
		widest = maxf(widest, Style.CARD_TEXT.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	return widest


## Découpe le texte à une largeur donnée. Un nombre reste avec le mot qui le précède.
static func _wrap_at(text: String, font_size: int, width: float) -> PackedStringArray:
	var lines := PackedStringArray()
	if text == "":
		return lines
	var glue := RegEx.create_from_string(" (?=[0-9:]+( |[.,]|$))")
	var line := ""
	for word in glue.sub(text, "\u00a0", true).split(" "):
		var longer := word if line == "" else line + " " + word
		if line != "" and Style.CARD_TEXT.get_string_size(longer, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > width:
			lines.append(line)
			line = word
		else:
			line = longer
	lines.append(line)
	return lines


## Retourne la carte, d'abord montrée de dos.
func reveal(owner_back: String, delay: float) -> void:
	back = owner_back
	face_down = true
	var t := create_tween()
	t.tween_interval(delay)
	t.tween_property(self, "scale:x", 0.05, 0.09)
	t.tween_callback(func() -> void:
		face_down = false
		queue_redraw())
	t.tween_property(self, "scale:x", 1.0, 0.13).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


## Dos d'une carte cachée.
func _draw_back(rect: Rect2) -> void:
	RewardArt.draw_back(self, back, rect)
	var middle := rect.get_center()
	var radius := rect.size.y * 0.36
	draw_circle(middle, radius, Color(Style.INK, 0.8), true, -1.0, true)
	draw_string(Style.TITLE, Vector2(rect.position.x, middle.y + radius * 0.62), "?", HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, int(radius * 1.8), Style.PAPER)


func _draw_unit() -> void:
	var card := CardDB.get_card(id)
	var all := Rect2(Vector2.ZERO, size)
	if highlighted or targetable:
		draw_style_box(Style.box(Style.SUN, false, 11), all.grow(6 if targetable and _hover else 4))
	var shade := Color(0.72, 0.9, 1.0) if status == "Figée" else Color.WHITE
	_draw_ground(all, 7, shade)
	if masked:
		_draw_back(Rect2(EDGE, EDGE, size.x - EDGE * 2, size.y - EDGE * 2))
		_draw_rim(all, 7, shade)
		return
	var camp := Style.card_color(is_dark()) * shade
	var strip := 37.0 if size.x > 100 else 31.0
	var art := Rect2(EDGE + strip, EDGE + 19, size.x - EDGE * 2 - strip, size.y - EDGE * 2 - 19)
	Style.draw_cover(self, _art, art, shade)
	draw_rect(Rect2(EDGE, EDGE, size.x - EDGE * 2, 19), camp)
	draw_rect(Rect2(EDGE, EDGE, strip, size.y - EDGE * 2), camp)
	_draw_rim(all, 7, shade)
	var short: String = "Hyde" if title == "Mister Hyde" else SHORT.get(id, title)
	_draw_name(short, Rect2(7, EDGE, size.x - 14, 19), 16)
	draw_force(self, Vector2(EDGE + strip / 2, art.get_center().y), strip / 2 - 1, power, card.power, Color.WHITE)
	if not forecast.is_empty():
		draw_rect(art, Color(Style.CARD_INK, 0.92))
		for i in forecast.size():
			var font_size := Style.fit(Style.CARD_SKILL, forecast[i], 19 if i == 0 else 16, art.size.x - 6)
			draw_string(Style.CARD_SKILL, art.position + Vector2(0, 20 + i * 20), forecast[i], HORIZONTAL_ALIGNMENT_CENTER, art.size.x, font_size, Style.SUN if i == 0 else Style.PARCHMENT)
	elif status != "":
		draw_rect(Rect2(art.position.x, art.end.y - 17, art.size.x, 17), Color(Style.CARD_INK, 0.88))
		draw_string(Style.CARD_SKILL, Vector2(art.position.x, art.end.y - 4), status, HORIZONTAL_ALIGNMENT_CENTER, art.size.x, Style.fit(Style.CARD_SKILL, status, 14, art.size.x - 6), Style.SUN)
	if key_hint != "":
		draw_circle(Vector2(size.x / 2, -6), 15, Style.INK, true, -1.0, true)
		draw_circle(Vector2(size.x / 2, -6), 13, Style.SUN, true, -1.0, true)
		draw_string(Style.TITLE, Vector2(size.x / 2 - 15, 1), key_hint, HORIZONTAL_ALIGNMENT_CENTER, 30, 20, Style.INK)


## La flamme des braises, la monnaie du jeu.
static func draw_ember(on: CanvasItem, c: Vector2, r: float) -> void:
	on.draw_colored_polygon(_flame(c, r), Color("ff5a1f"))
	on.draw_colored_polygon(_flame(c + Vector2(0, r * 0.35), r * 0.55), Color("fff3a0"))


static func _flame(c: Vector2, r: float) -> PackedVector2Array:
	var shape := [Vector2(0.05, -1.1), Vector2(0.3, -0.55), Vector2(0.7, -0.05), Vector2(0.72, 0.45), Vector2(0.4, 0.9),
		Vector2(0, 1), Vector2(-0.4, 0.9), Vector2(-0.72, 0.45), Vector2(-0.62, -0.05), Vector2(-0.3, -0.2), Vector2(-0.12, -0.6)]
	var points := PackedVector2Array()
	for p: Vector2 in shape:
		points.append(c + p * r)
	return points
