class_name CardView
extends Control
## Une carte : en grand dans la main et les listes, en petit (compact) sur le plateau.

signal clicked

const FULL := Vector2(148, 204)
const SMALL := Vector2(92, 76)
const UP := Color("2fc46a")
const DOWN := Color("5a3fd0")

var id := ""
var title := ""
var power := -1          ## puissance affichée (celle du plateau peut différer de la carte)
var compact := false
var selected := false
var disabled := false
var highlighted := false
var masked := false      ## carte que l'adversaire nous cache
var targetable := false  ## carte en jeu que l'effet choisi peut viser
var brief := false       ## sans le texte des effets, pour les petites cartes
var note := ""           ## étiquette : « Bloqué », « Vue »…
var status := ""         ## état en jeu : « Figée », « Sans effet »…
var stamped := false     ## carte éliminée du deck adverse
var stamp_scale := 1.0:
	set(value):
		stamp_scale = value
		queue_redraw()
var show_cost := true
var zoom := 1.0
var _hover := false

var _art: Texture2D  ## gardée ici : une image libérée pendant le dessin s'affiche en blanc


## card : l'identifiant d'une carte, ou une carte de la main avec ses bonus.
static func create(card: Variant, is_compact := false, scale_factor := 1.0) -> CardView:
	var held: Dictionary = card if card is Dictionary else {"id": card}
	var card_id: String = held.id
	var v := CardView.new()
	v.title = CardDB.title(held)
	v.id = card_id
	v._art = Style.card_art(card_id)
	v.compact = is_compact
	v.zoom = scale_factor
	v.power = CardDB.force(held)
	v.custom_minimum_size = SMALL if is_compact else FULL * scale_factor
	v.size = v.custom_minimum_size
	v.pivot_offset = v.size / 2
	v.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	v.mouse_filter = Control.MOUSE_FILTER_PASS if is_compact else Control.MOUSE_FILTER_STOP
	v.tooltip_text = describe(card_id, v.title)
	return v


## Fiche complète d'une carte, en texte.
static func describe(card_id: String, name := "") -> String:
	var card := CardDB.get_card(card_id)
	var text: String = name if name != "" else card.name
	if card.family != "":
		text += " (%s)" % CardDB.FAMILIES[card.family]
	for line: String in [card.buff, card.debuff]:
		text += "\n" + line if line != "" else ""
	return text


func _ready() -> void:
	mouse_entered.connect(func() -> void: _hover = true; queue_redraw())
	mouse_exited.connect(func() -> void: _hover = false; queue_redraw())


func _gui_input(event: InputEvent) -> void:
	if disabled or (compact and not targetable):
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		clicked.emit()


func _draw() -> void:
	if compact:
		_draw_unit()
	else:
		_draw_card()


func _draw_card() -> void:
	var card := CardDB.get_card(id)
	var dark := CardDB.deck_of(id) == CardDB.SHADOW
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
	draw_texture_rect(_art, Rect2(Vector2.ZERO, FULL), false, shade)
	var tag := Color(Style.ROSE if dark else Style.PAPER) * shade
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
	var ink := Color(Style.PAPER, 0.55 if stamped else 1.0)
	var bottom := 197.0
	for part: Array in [[card.debuff, Color("ffb3c8"), -1], [card.buff, Color("c4ffd6"), 1]]:
		if brief or part[0] == "":
			continue
		var lines := _wrap(part[0])
		for i in lines.size():
			draw_string(Style.BODY, Vector2(17, bottom - (lines.size() - 1 - i) * 12.5), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(part[1], ink.a))
		var at := Vector2(10, bottom - (lines.size() - 1) * 12.5 - 4)
		draw_colored_polygon([at + Vector2(-3.5, 2.5 * part[2]), at + Vector2(3.5, 2.5 * part[2]), at + Vector2(0, -3.5 * part[2])], Color(part[1], ink.a))
		bottom -= lines.size() * 12.5 + 2
	if brief:
		draw_string(Style.TITLE, Vector2(7, 192), title, HORIZONTAL_ALIGNMENT_CENTER, 134, Style.fit(Style.TITLE, title, 23, 134), ink)
	else:
		draw_string(Style.TITLE, Vector2(8, bottom - 1), title, HORIZONTAL_ALIGNMENT_LEFT, -1, Style.fit(Style.TITLE, title, 18, 132), ink)
	if stamped:
		draw_set_transform(FULL * zoom / 2, deg_to_rad(-14), Vector2.ONE * zoom * stamp_scale)
		draw_rect(Rect2(-86, -23, 172, 46), Style.SUN)
		draw_string(Style.TITLE, Vector2(-86, 10), "Éliminée", HORIZONTAL_ALIGNMENT_CENTER, 172, 29, Style.INK)
	draw_set_transform(Vector2.ZERO)


## Découpe le texte en lignes, pour garder un interligne serré.
static func _wrap(text: String) -> PackedStringArray:
	var lines := PackedStringArray()
	if text == "":
		return lines
	var paragraph := TextParagraph.new()
	paragraph.width = 125
	paragraph.add_string(text, Style.BODY, 11)
	for i in paragraph.get_line_count():
		var part := paragraph.get_line_range(i)
		lines.append(text.substr(part.x, part.y - part.x).strip_edges())
	return lines


## Dos d'une carte cachée.
func _draw_back(rect: Rect2) -> void:
	draw_rect(rect, Style.NIGHT)
	var middle := rect.get_center()
	var radius := rect.size.y * 0.36
	Style.star(self, middle, radius * 1.25, Color(Style.ROSE, 0.55), 0.3, 8)
	draw_string(Style.TITLE, Vector2(rect.position.x, middle.y + radius * 0.62), "?", HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, int(radius * 1.8), Style.PAPER)


func _draw_unit() -> void:
	var card := CardDB.get_card(id)
	var dark := CardDB.deck_of(id) == CardDB.SHADOW
	var rect := Rect2(Vector2.ZERO, size)
	var shape := Style.slanted(rect)
	var thick := 6.0 if targetable and _hover else (4.0 if highlighted or targetable else 3.0)
	draw_colored_polygon(Style.slanted(Rect2(Vector2(-3, 3), size + Vector2(6, 6))), Color(Style.INK, 0.22))
	Style.smooth(self, Style.slanted(rect.grow(thick)), Style.SUN if highlighted or targetable else Style.PAPER)
	if masked:
		draw_colored_polygon(shape, Style.NIGHT)
		_draw_back(Rect2(14, 2, size.x - 28, size.y - 4))
		return
	var uvs := PackedVector2Array()
	for p in shape:
		uvs.append(Vector2(0.5 + (p.x - size.x / 2) / size.x * 0.5, 0.385 + (p.y / size.y - 0.5) * 0.3))
	draw_colored_polygon(shape, Color(0.72, 0.9, 1.0) if status == "Figée" else Color.WHITE, uvs, _art)
	if status != "":
		draw_colored_polygon(Style.slanted(Rect2(3, 0, size.x - 6, 17)), Color(Style.INK, 0.85))
		draw_string(Style.BODY, Vector2(4, 13), status, HORIZONTAL_ALIGNMENT_CENTER, size.x, Style.fit(Style.BODY, status, 12, 84), Style.SUN)
	var tag := Style.ROSE if dark else Style.PAPER
	var ink := Style.PAPER if dark else Style.INK
	if power != card.power:
		tag = UP if power > card.power else DOWN
		ink = Style.PAPER
	var slant := size.y * Style.SKEW / 2
	Style.smooth(self, [Vector2(-slant + 4, size.y - 25), Vector2(34, size.y - 25), Vector2(38, size.y), Vector2(-slant, size.y)], tag)
	draw_string(Style.TITLE, Vector2(-4, size.y - 4), str(power), HORIZONTAL_ALIGNMENT_CENTER, 39, 23, ink)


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
