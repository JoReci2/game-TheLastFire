class_name Style
extends RefCounted
## Charte graphique : couleurs, polices, images et dessins communs à tous les écrans.
## Le bleu ciel est toujours à l'Alliance, le rose vif toujours à l'Ombre, le jaune aux actions du joueur.

const SKY := Color("35b8ff")
const INK := Color("1c2350")
const SUN := Color("ffe14a")
const ROSE := Color("ff2e63")
const NIGHT := Color("2c1035")
const PAPER := Color("ffffff")
const SKEW := 0.158  ## inclinaison commune, soit 9 degrés

const BODY := preload("res://assets/fonts/MPLUSRounded1c-Bold.ttf")
const TITLE := preload("res://assets/fonts/Kanit-ExtraBoldItalic.ttf")
const JAPANESE := preload("res://assets/fonts/DelaGothicOne-Regular.ttf")

## Les cartes ont leurs propres couleurs et polices : parchemin, encre et or.
const PARCHMENT := Color("f6efdf")
const CARD_INK := Color("2a2530")
const GOLD := Color("d9ac52")
static var CARD_TITLE := _lining(preload("res://assets/fonts/Alegreya-ExtraBold.ttf"))
static var CARD_SKILL := _lining(preload("res://assets/fonts/AlegreyaSans-ExtraBold.ttf"))
static var CARD_TEXT := _lining(preload("res://assets/fonts/AlegreyaSans-Medium.ttf"))

## Le héros dont le logo représente chaque camp.
const LEADERS := {"alliance": "arthur", "ombre": "dracula"}


static func accent(deck: String) -> Color:
	return SKY if deck == CardDB.ALLIANCE else ROSE


static func accent_dark(deck: String) -> Color:
	return Color("1379e6") if deck == CardDB.ALLIANCE else Color("c4104c")


## Couleur d'un camp sur les cartes.
static func card_color(dark: bool) -> Color:
	return Color("7a2036") if dark else Color("234a73")


## Chiffres de même hauteur que les capitales : ceux d'Alegreya descendent sous la ligne.
static func _lining(font: Font) -> FontVariation:
	var f := FontVariation.new()
	f.base_font = font
	f.opentype_features = {TextServerManager.get_primary_interface().name_to_tag("lnum"): 1}
	return f


## Couleur du texte posé directement sur le décor d'un camp.
static func text_on(deck: String) -> Color:
	return INK if deck == CardDB.ALLIANCE else PAPER


static func logo(id: String) -> Texture2D:
	return load("res://assets/logos/%s.svg" % id)


## La scène d'une pièce, aux couleurs d'un camp.
static func scene(id: String, deck: String) -> Texture2D:
	return load("res://assets/scenes/%s_%s.svg" % [id, deck])


## Une image qui remplit toute la zone, recadrée au centre si les proportions diffèrent.
static func draw_cover(on: CanvasItem, texture: Texture2D, rect: Rect2, shade := Color.WHITE) -> void:
	var full := texture.get_size()
	var part := rect.size / maxf(rect.size.x / full.x, rect.size.y / full.y)
	on.draw_texture_rect_region(texture, rect, Rect2((full - part) / 2, part), shade)


## Un logo au milieu d'une zone, sur la couleur unie de son camp.
static func draw_logo(on: CanvasItem, texture: Texture2D, dark: bool, rect: Rect2, shade := Color.WHITE, fill := 0.74) -> void:
	on.draw_rect(rect, accent(CardDB.SHADOW if dark else CardDB.ALLIANCE) * shade)
	var side := minf(rect.size.x, rect.size.y) * fill
	on.draw_texture_rect(texture, Rect2(rect.get_center() - Vector2.ONE * side / 2, Vector2.ONE * side), false, shade)


static func box(color: Color, skewed := true, radius := 5) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = color
	b.set_corner_radius_all(radius)
	if skewed:
		b.skew = Vector2(SKEW, 0)
	return b


static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = BODY
	t.default_font_size = 16
	for state: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		t.set_stylebox(state, "Button", button_box(state, false))
	t.set_font("font", "Button", TITLE)
	t.set_font_size("font_size", "Button", 21)
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(state, "Button", INK)
	t.set_color("font_disabled_color", "Button", Color(INK, 0.45))
	var tip := box(INK, false, 6)
	tip.set_content_margin_all(10)
	t.set_stylebox("panel", "TooltipPanel", tip)
	t.set_color("font_color", "TooltipLabel", PAPER)
	return t


static func button_box(state: String, primary: bool) -> StyleBoxFlat:
	var base := SUN if primary else PAPER
	var b := box({"hover": base.lerp(PAPER, 0.45) if primary else Color("c9ecff"), "pressed": base.darkened(0.12),
		"hover_pressed": base.darkened(0.12), "disabled": base.lerp(Color("aab2cc"), 0.6)}.get(state, base))
	b.set_content_margin_all(6)
	b.shadow_color = Color(INK, 0.27)
	b.shadow_size = 1
	b.shadow_offset = Vector2(0, 5)
	if primary:
		b.border_color = PAPER
		b.set_border_width_all(4)
	if state == "focus":
		b.draw_center = false
		b.shadow_size = 0
		b.shadow_color = Color.TRANSPARENT
		b.border_color = ROSE
		b.set_border_width_all(3)
	return b


static func fit(font: Font, text: String, font_size: int, width: float) -> int:
	while font_size > 8 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > width:
		font_size -= 1
	return font_size


## Parallélogramme de la charte, penché comme les boutons et les lignes.
static func slanted(rect: Rect2) -> PackedVector2Array:
	var s := rect.size.y * SKEW / 2
	return PackedVector2Array([rect.position + Vector2(s, 0), Vector2(rect.end.x + s, rect.position.y),
		rect.end - Vector2(s, 0), Vector2(rect.position.x - s, rect.end.y)])


## Polygone opaque aux bords lissés : le moteur de rendu choisi ne lisse pas les dessins 2D lui-même.
static func smooth(on: CanvasItem, shape: PackedVector2Array, color: Color) -> void:
	on.draw_colored_polygon(shape, color)
	var edge := shape.duplicate()
	edge.append(shape[0])
	on.draw_polyline(edge, color, 1.0, true)


static func gradient(on: CanvasItem, shape: PackedVector2Array, top: Color, bottom: Color) -> void:
	var low := shape[0].y
	var high := shape[0].y
	for p in shape:
		low = minf(low, p.y)
		high = maxf(high, p.y)
	var colors := PackedColorArray()
	for p in shape:
		colors.append(top.lerp(bottom, (p.y - low) / maxf(1, high - low)))
	on.draw_polygon(shape, colors)


static func star(on: CanvasItem, at: Vector2, radius: float, color: Color, angle := 0.0, points := 4) -> void:
	if radius < 0.6:
		return
	var shape := PackedVector2Array()
	for i in points * 2:
		shape.append(at + Vector2.from_angle(angle + i * PI / points) * radius * (0.3 if i % 2 else 1.0))
	smooth(on, shape, color)


static func rays(on: CanvasItem, at: Vector2, color: Color, angle := 0.0, count := 18, radius := 1500.0) -> void:
	for i in count:
		var a := angle + i * TAU / count
		smooth(on, [at, at + Vector2.from_angle(a) * radius, at + Vector2.from_angle(a + PI / count) * radius], color)


static func dots(on: CanvasItem, at: Vector2, scale: float, color: Color, columns := 24) -> void:
	for y in 9:
		for x in columns:
			on.draw_circle(at + Vector2(x * 13 + (y % 2) * 6.5, y * 12) * scale, (5.4 - y * 0.6) * scale, color, true, -1.0, true)


static func cloud(on: CanvasItem, at: Vector2, scale: float, alpha: float) -> void:
	var color := Color(1, 1, 1, alpha)
	var shape := PackedVector2Array([Vector2(0, 60)])
	for bump: Array in [[Vector2(22, 46), 24.0], [Vector2(54, 32), 27.0], [Vector2(94, 30), 31.0], [Vector2(136, 44), 26.0]]:
		for i in 13:
			var p: Vector2 = bump[0] + Vector2.from_angle(PI + i * PI / 12) * bump[1]
			if shape.size() < 2 or p.x > shape[-1].x:
				shape.append(p)
	shape.append(Vector2(164, 60))
	for i in shape.size():
		shape[i] = at + shape[i] * scale
	on.draw_colored_polygon(shape, color)


## Décor d'un camp dans une zone : ciel clair pour l'Alliance, nuit d'éclipse pour l'Ombre.
static func scenery(on: CanvasItem, deck: String, shape: PackedVector2Array, ground: float) -> void:
	if deck == CardDB.ALLIANCE:
		gradient(on, shape, Color("5cc9ff"), Color("e2f7ff"))
		cloud(on, Vector2(620, ground - 130), 1.4, 0.55)
		cloud(on, Vector2(100, ground - 125), 1.5, 0.6)
		cloud(on, Vector2(330, ground - 215), 1.0, 0.45)
		cloud(on, Vector2(900, ground - 240), 0.9, 0.4)
	else:
		gradient(on, shape, Color("260b30"), Color("a81c5a"))
		var moon := Vector2(700, ground - 150)
		on.draw_circle(moon, 96, Color("ffb3c6", 0.25), true, -1.0, true)
		on.draw_circle(moon, 78, Color("260b30", 0.75), true, -1.0, true)
		var x := 0.0
		var heights := [54, 78, 46, 98, 118, 48, 70, 34, 62, 92, 32, 58, 28, 68, 88, 36, 60, 96, 40, 72]
		for i in heights.size():
			var width := 40.0 + (i * 37) % 50
			on.draw_rect(Rect2(x, ground - heights[i], width, heights[i]), Color("3b0f42", 0.75))
			x += width
