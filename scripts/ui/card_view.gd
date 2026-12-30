class_name CardView
extends Control
## Une carte : en grand dans la main et les listes, en petit (compact) sur le plateau.

signal clicked

const FULL := Vector2(148, 204)
const SMALL := Vector2(92, 76)

var id := ""
var power := -1          ## puissance affichée (celle du plateau peut différer de la carte)
var compact := false
var selected := false
var disabled := false
var highlighted := false
var stamped := false     ## carte éliminée du deck adverse
var stamp_scale := 1.0:
	set(value):
		stamp_scale = value
		queue_redraw()
var show_cost := true
var zoom := 1.0
var _hover := false
var _art: Texture2D  ## gardée ici : une image libérée pendant le dessin s'affiche en blanc


static func create(card_id: String, is_compact := false, scale_factor := 1.0) -> CardView:
	var v := CardView.new()
	v.id = card_id
	v._art = Style.card_art(card_id)
	v.compact = is_compact
	v.zoom = scale_factor
	v.power = CardDB.get_card(card_id).power
	v.custom_minimum_size = SMALL if is_compact else FULL * scale_factor
	v.size = v.custom_minimum_size
	v.pivot_offset = v.size / 2
	v.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	v.mouse_filter = Control.MOUSE_FILTER_PASS if is_compact else Control.MOUSE_FILTER_STOP
	if is_compact:
		var card := CardDB.get_card(card_id)
		v.tooltip_text = card.name + ("\n" + card.text if card.text != "" else "")
	return v


func _ready() -> void:
	mouse_entered.connect(func() -> void: _hover = true; queue_redraw())
	mouse_exited.connect(func() -> void: _hover = false; queue_redraw())


func _gui_input(event: InputEvent) -> void:
	if compact or disabled:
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
	var dark := Style.deck_of(id) == CardDB.SHADOW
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
	draw_texture_rect(_art, Rect2(Vector2.ZERO, FULL), false, shade)
	if not CardDB.is_spell(id):
		var tag := Color(Style.ROSE if dark else Style.PAPER) * shade
		Style.smooth(self, [Vector2(0, 8), Vector2(8, 0), Vector2(52, 0), Vector2(41, 40), Vector2(0, 40)], tag)
		draw_string(Style.TITLE, Vector2(0, 33), str(power), HORIZONTAL_ALIGNMENT_CENTER, 45, 36, Style.PAPER if dark else Style.INK)
	if show_cost:
		draw_circle(Vector2(127, 23), 18, Style.INK, true, -1.0, true)
		draw_circle(Vector2(127, 23), 16, Style.SUN * shade, true, -1.0, true)
		draw_string(Style.TITLE, Vector2(109, 30), str(card.cost), HORIZONTAL_ALIGNMENT_CENTER, 34, 20, Style.INK)
	var ink := Color(Style.PAPER, 0.55 if stamped else 1.0)
	var lines := _wrap(card.text)
	draw_string(Style.TITLE, Vector2(9, 190 - lines.size() * 15), card.name, HORIZONTAL_ALIGNMENT_LEFT, -1, Style.fit(Style.TITLE, card.name, 20, 132), ink)
	for i in lines.size():
		draw_string(Style.BODY, Vector2(9, 206 - (lines.size() - i) * 15), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ink)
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
	paragraph.width = 134
	paragraph.add_string(text, Style.BODY, 12)
	for i in paragraph.get_line_count():
		var part := paragraph.get_line_range(i)
		lines.append(text.substr(part.x, part.y - part.x).strip_edges())
	return lines


func _draw_unit() -> void:
	var card := CardDB.get_card(id)
	var dark := Style.deck_of(id) == CardDB.SHADOW
	var rect := Rect2(Vector2.ZERO, size)
	var frame := Style.SUN if highlighted else Style.PAPER
	draw_colored_polygon(Style.slanted(Rect2(Vector2(-3, 3), size + Vector2(6, 6))), Color(Style.INK, 0.22))
	Style.smooth(self, Style.slanted(rect.grow(4 if highlighted else 3)), frame)
	var shape := Style.slanted(rect)
	var uvs := PackedVector2Array()
	for p in shape:
		uvs.append(Vector2(0.5 + (p.x - size.x / 2) / size.x * 0.52, 0.415 + (p.y / size.y - 0.5) * 0.31))
	draw_colored_polygon(shape, Color.WHITE, uvs, _art)
	var tag := Style.ROSE if dark else Style.PAPER
	var ink := Style.PAPER if dark else Style.INK
	if power > card.power:
		tag = Color("2fc46a")
		ink = Style.PAPER
	elif power < card.power:
		tag = Color("5a3fd0")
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
