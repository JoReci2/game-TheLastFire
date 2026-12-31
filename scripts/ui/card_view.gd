class_name CardView
extends Control
## Une carte : debout dans la main, en fiche large (wide) dans les listes où l'on choisit, en petit (compact) sur le
## plateau. Les effets sont toujours écrits sur un fond uni, jamais sur le dessin.

signal clicked

const FULL := Vector2(148, 204)
const SMALL := Vector2(118, 76)
const LABEL := 21.0      ## hauteur de l'étiquette qui nomme le pouvoir
const UP := Color("2fc46a")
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
	v._art = Style.logo(card_id)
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


## Fiche large : le dessin à gauche, les effets à droite.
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
	var frame := Style.box(Color("2b0f33") if dark else Style.PAPER, false, 12)
	if selected and not stamped:
		frame.bg_color = Style.SUN
		frame.shadow_color = Color(Style.SUN, 0.55)
		frame.shadow_size = 12
	else:
		frame.shadow_color = Color(Style.INK, 0.25)
		frame.shadow_size = 1
		frame.shadow_offset = Vector2(0, 5)
		if _hover and not disabled:
			frame.bg_color = Style.SUN
	draw_style_box(frame, Rect2(-Vector2(4, 4), FULL + Vector2(8, 8)))
	var shade := Color(0.42, 0.42, 0.5) if stamped else (Color(0.7, 0.7, 0.78) if disabled else Color.WHITE)
	if masked:
		_draw_back(Rect2(Vector2.ZERO, FULL))
		draw_set_transform(Vector2.ZERO)
		return
	var texts := {} if brief else fit_effect(card, FULL.x - 16, 112, 16, 12)
	var top: float = FULL.y if brief else FULL.y - 28 - texts.height
	_draw_art(Rect2(0, 0, FULL.x, top), shade)
	var tag := Color(Style.NIGHT if dark else Style.PAPER) * shade
	var number := Style.PAPER if dark else Style.INK
	if power != card.power:
		tag = (UP if power > card.power else DOWN) * shade
		number = Style.PAPER
	Style.smooth(self, [Vector2(0, 8), Vector2(8, 0), Vector2(52, 0), Vector2(41, 40), Vector2(0, 40)], tag)
	draw_string(Style.TITLE, Vector2(0, 33), str(power), HORIZONTAL_ALIGNMENT_CENTER, 45, 36, number)
	if show_cost:
		draw_circle(Vector2(127, 23), 18, Style.INK, true, -1.0, true)
		draw_circle(Vector2(127, 23), 16, Style.SUN * shade, true, -1.0, true)
		draw_string(Style.TITLE, Vector2(109, 30), str(card.cost), HORIZONTAL_ALIGNMENT_CENTER, 34, 20, Style.INK)
	if note != "":
		draw_style_box(Style.box(Style.INK, true, 3), Rect2(56, 5, 48 if show_cost else 86, 20))
		draw_string(Style.BODY, Vector2(56, 20), note, HORIZONTAL_ALIGNMENT_CENTER, 48 if show_cost else 86, 12, Style.SUN)
	if brief:
		draw_string(Style.TITLE, Vector2(7, 192), title, HORIZONTAL_ALIGNMENT_CENTER, 134, Style.fit(Style.TITLE, title, 23, 134), Style.PAPER)
	else:
		draw_rect(Rect2(0, top, FULL.x, FULL.y - top), Style.NIGHT if dark else Style.PAPER)
		draw_string(Style.TITLE, Vector2(8, top + 19), title, HORIZONTAL_ALIGNMENT_LEFT, -1, Style.fit(Style.TITLE, title, 19, 132), Style.PAPER if dark else Style.INK)
		draw_effect(self, texts, Vector2(8, top + 25), dark)
	if stamped:
		draw_set_transform(FULL * zoom / 2, deg_to_rad(-14), Vector2.ONE * zoom * stamp_scale)
		draw_rect(Rect2(-86, -23, 172, 46), Style.SUN)
		draw_string(Style.TITLE, Vector2(-86, 10), "Éliminée", HORIZONTAL_ALIGNMENT_CENTER, 172, 29, Style.INK)
	draw_set_transform(Vector2.ZERO)


func _draw_art(rect: Rect2, shade: Color) -> void:
	Style.draw_logo(self, _art, is_dark(), rect, shade)


func _draw_wide() -> void:
	var card := CardDB.get_card(id)
	var dark := is_dark()
	var big := size.y > 130
	var edge := 4.0 if selected or (_hover and not disabled) else 2.0
	var frame := Style.box(Style.SUN if edge > 2 else (Color("6b2f63") if dark else Style.PAPER), false, 10)
	frame.shadow_color = Color(Style.SUN, 0.6) if selected else Color(Style.INK, 0.25)
	frame.shadow_size = 10 if selected else 1
	frame.shadow_offset = Vector2.ZERO if selected else Vector2(0, 4)
	draw_style_box(frame, Rect2(Vector2.ZERO, size).grow(edge))
	draw_rect(Rect2(Vector2.ZERO, size), Style.NIGHT if dark else Style.PAPER)
	var shade := Color(0.5, 0.5, 0.58) if disabled or stamped else Color.WHITE
	var art := Rect2(0, 0, 100 if big else 56, size.y)
	_draw_art(art, shade)
	var unit := 1.0 if big else 0.8
	Style.smooth(self, [Vector2.ZERO, Vector2(48, 0) * unit, Vector2(39, 36) * unit, Vector2(0, 36) * unit], Style.NIGHT if dark else Style.PAPER)
	draw_string(Style.TITLE, Vector2(0, 30 * unit), str(power), HORIZONTAL_ALIGNMENT_CENTER, 42 * unit, int(33 * unit), Style.PAPER if dark else Style.INK)
	if show_cost:
		var at := Vector2(22, size.y - 22 * unit) if big else Vector2(18, size.y - 18)
		draw_circle(at, 19 * unit, Style.INK, true, -1.0, true)
		draw_circle(at, 17 * unit, Style.SUN, true, -1.0, true)
		draw_string(Style.TITLE, at + Vector2(-17, 8 * unit), str(card.cost), HORIZONTAL_ALIGNMENT_CENTER, 33, int(23 * unit), Style.INK)
	var left := art.end.x + (9 if big else 7)
	var room := size.x - left - 8
	var name_size := Style.fit(Style.TITLE, title, 22 if big else 17, room)
	var under := 32.0 if big else 23.0
	draw_string(Style.TITLE, Vector2(left, under - 8 if big else 17.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, name_size, Style.PAPER if dark else Style.INK)
	draw_effect(self, fit_effect(card, room, size.y - under - 4, 20 if big else 16, 12), Vector2(left, under), dark)
	if note != "":
		draw_rect(Rect2(0, size.y / 2 - 12, art.size.x, 24), Style.INK)
		draw_string(Style.BODY, Vector2(0, size.y / 2 + 6), note, HORIZONTAL_ALIGNMENT_CENTER, art.size.x, 15, Style.SUN)
	if stamped:
		draw_rect(Rect2(Vector2.ZERO, size), Color(Style.INK, 0.45))
		draw_set_transform(size / 2, deg_to_rad(-9), Vector2.ONE * stamp_scale)
		draw_rect(Rect2(-86, -23, 172, 46), Style.SUN)
		draw_string(Style.TITLE, Vector2(-86, 10), "Éliminée", HORIZONTAL_ALIGNMENT_CENTER, 172, 29, Style.INK)
		draw_set_transform(Vector2.ZERO)


## L'effet, à la plus grande taille qui tient dans la zone : {"size", "height", "lines", "kind", "skill", "width"}.
static func fit_effect(card: Dictionary, width: float, height: float, largest: int, smallest: int) -> Dictionary:
	var fitted := {}
	for font_size in range(largest, smallest - 1, -1):
		var lines := _wrap(card.text, font_size, width)
		fitted = {"size": font_size, "height": (LABEL + lines.size() * _leading(font_size) + 4) if card.kind != "" else 0.0,
			"lines": lines, "kind": card.kind, "skill": card.skill, "width": width}
		if fitted.height <= height:
			break
	return fitted


static func _leading(font_size: int) -> float:
	return roundf(font_size * 1.18)


## Le nom du pouvoir, sur une étiquette verte pour un bonus ou rose pour un malus infligé à l'adversaire, puis le texte.
static func draw_effect(on: CanvasItem, effect: Dictionary, at: Vector2, dark: bool) -> void:
	if effect.kind == "":
		return
	var buff: bool = effect.kind == "buff"
	var color := (Color("9dffbe") if dark else Color("0b6b39")) if buff else (Color("ffb3c8") if dark else Color("a80f43"))
	var label: String = effect.skill
	var font_size := Style.fit(Style.BODY, label, 13, effect.width - 23)
	var width := Style.BODY.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + 23
	on.draw_style_box(Style.box(color, false, 4), Rect2(at.x, at.y + 2, width, 17))
	var way := 1.0 if buff else -1.0
	var ink := Style.NIGHT if dark else Style.PAPER
	var c := Vector2(at.x + 9, at.y + 10.5)
	on.draw_colored_polygon([c + Vector2(-4.5, 3.5 * way), c + Vector2(4.5, 3.5 * way), c + Vector2(0, -4.5 * way)], ink)
	on.draw_string(Style.BODY, Vector2(at.x + 17, at.y + 15), label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink)
	var step := _leading(effect.size)
	var y := at.y + LABEL
	for line: String in effect.lines:
		y += step
		on.draw_string(Style.BODY, Vector2(at.x, y - step * 0.2), line, HORIZONTAL_ALIGNMENT_LEFT, -1, effect.size, Style.PAPER if dark else Style.INK)


## Découpe le texte en lignes, pour garder un interligne serré. Un nombre reste avec le mot qui le précède.
static func _wrap(text: String, font_size: int, width: float) -> PackedStringArray:
	var lines := PackedStringArray()
	if text == "":
		return lines
	var glue := RegEx.create_from_string(" (?=[0-9:]+( |[.,]|$))")
	var line := ""
	for word in glue.sub(text, "\u00a0", true).split(" "):
		var longer := word if line == "" else line + " " + word
		if line != "" and Style.BODY.get_string_size(longer, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > width:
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
	var dark := is_dark()
	var rect := Rect2(Vector2.ZERO, size)
	var shape := Style.slanted(rect)
	var thick := 6.0 if targetable and _hover else (4.0 if highlighted or targetable else 3.0)
	draw_colored_polygon(Style.slanted(Rect2(Vector2(-3, 3), size + Vector2(6, 6))), Color(Style.INK, 0.22))
	Style.smooth(self, Style.slanted(rect.grow(thick)), Style.SUN if highlighted or targetable else Style.PAPER)
	if masked:
		draw_colored_polygon(shape, Style.NIGHT)
		_draw_back(Rect2(14, 2, size.x - 28, size.y - 4))
		return
	var shade := Color(0.72, 0.9, 1.0) if status == "Figée" else Color.WHITE
	draw_colored_polygon(shape, Style.accent(CardDB.SHADOW if dark else CardDB.ALLIANCE) * shade)
	var top := 18.0 if status != "" else 5.0
	var side := size.y - 24 - top
	draw_texture_rect(_art, Rect2((size.x - side) / 2 + 3, top, side, side), false, shade)
	if not forecast.is_empty():
		draw_colored_polygon(Style.slanted(Rect2(2, 0, size.x - 4, 50)), Color(Style.INK, 0.92))
		for i in forecast.size():
			draw_string(Style.TITLE, Vector2(2, 21 + i * 22), forecast[i], HORIZONTAL_ALIGNMENT_CENTER, size.x, 20 if i == 0 else 17, Style.SUN if i == 0 else Style.PAPER)
	elif status != "":
		draw_colored_polygon(Style.slanted(Rect2(3, 0, size.x - 6, 17)), Color(Style.INK, 0.85))
		draw_string(Style.BODY, Vector2(4, 13), status, HORIZONTAL_ALIGNMENT_CENTER, size.x, Style.fit(Style.BODY, status, 13, size.x - 12), Style.SUN)
	var slant := size.y * Style.SKEW / 2
	draw_colored_polygon([Vector2(-slant + 3, size.y - 21), Vector2(size.x - slant + 3, size.y - 21), Vector2(size.x - slant, size.y), Vector2(-slant, size.y)], Color(Style.INK, 0.88))
	var short: String = "Hyde" if title == "Mister Hyde" else SHORT.get(id, title)
	draw_string(Style.BODY, Vector2(36, size.y - 5), short, HORIZONTAL_ALIGNMENT_CENTER, size.x - 42, Style.fit(Style.BODY, short, 14, size.x - 44), Style.PAPER)
	var tag := Style.NIGHT if dark else Style.PAPER
	var ink := Style.PAPER if dark else Style.INK
	if power != card.power:
		tag = UP if power > card.power else DOWN
		ink = Style.PAPER
	Style.smooth(self, [Vector2(-slant + 4, size.y - 25), Vector2(34, size.y - 25), Vector2(38, size.y), Vector2(-slant, size.y)], tag)
	draw_string(Style.TITLE, Vector2(-4, size.y - 4), str(power), HORIZONTAL_ALIGNMENT_CENTER, 39, 23, ink)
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
