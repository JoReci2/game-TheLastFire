class_name CardView
extends Control
## Une carte dessinée par le code (visuels provisoires).

signal clicked

const FULL := Vector2(128, 172)
const SMALL := Vector2(74, 84)

## Une couleur par race.
const TINTS := {
	"": Color("6b6462"), "humain": Color("4f7396"), "nain": Color("b07a35"),
	"elfe_bois": Color("4f8a56"), "elfe_noir": Color("80589c"),
}

var id := ""
var power := -1          ## puissance affichée (celle du plateau peut différer de la carte)
var compact := false
var selected := false
var disabled := false
var highlighted := false
var show_cost := true
var _hover := false


static func create(card_id: String, is_compact := false) -> CardView:
	var v := CardView.new()
	v.id = card_id
	v.compact = is_compact
	v.power = CardDB.get_card(card_id).power
	v.custom_minimum_size = SMALL if is_compact else FULL
	v.size = v.custom_minimum_size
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
	var card := CardDB.get_card(id)
	var tint: Color = TINTS[card.race]
	var font := get_theme_default_font()
	var lift := -10.0 if selected and not compact else 0.0
	var rect := Rect2(Vector2(0, lift), size)
	var box := StyleBoxFlat.new()
	box.bg_color = Color("241c1e").lerp(tint, 0.22)
	box.set_corner_radius_all(8)
	box.set_border_width_all(2)
	box.border_color = tint
	if selected or highlighted:
		box.border_color = Color("ffc861")
		box.set_border_width_all(3)
	elif _hover and not disabled and not compact:
		box.border_color = tint.lightened(0.45)
	draw_style_box(box, rect)

	var spell := CardDB.is_spell(id)
	if compact:
		_draw_icon(card.effect if card.effect != "" else id, Vector2(size.x / 2, 27), 13.0, tint.lightened(0.35))
		var color := Color.WHITE
		if power > card.power:
			color = Color("8fe08a")
		elif power < card.power:
			color = Color("7fc4ee")
		draw_string(font, Vector2(0, 62), str(power), HORIZONTAL_ALIGNMENT_CENTER, size.x, 22, color)
		draw_string(font, Vector2(3, 77), card.name, HORIZONTAL_ALIGNMENT_CENTER, size.x - 6, _fit(font, card.name, 11, size.x - 6), Color("d8cbc0"))
		return

	if not spell:
		draw_string(font, Vector2(10, 30 + lift), str(power), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color.WHITE)
	if show_cost:
		draw_ember(self, Vector2(size.x - 34, 21 + lift), 8.0)
		draw_string(font, Vector2(size.x - 23, 28 + lift), str(card.cost), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("ffc861"))
	_draw_icon(card.effect if card.effect != "" else id, Vector2(size.x / 2, 55 + lift), 21.0, tint.lightened(0.35))
	draw_string(font, Vector2(4, 97 + lift), card.name, HORIZONTAL_ALIGNMENT_CENTER, size.x - 8, _fit(font, card.name, 15, size.x - 8), Color("fff3e4"))
	if card.text != "":
		draw_multiline_string(font, Vector2(7, 114 + lift), card.text, HORIZONTAL_ALIGNMENT_CENTER, size.x - 14, 11, 4, Color("d8cbc0"))
	if disabled:
		box.bg_color = Color(0.07, 0.055, 0.06, 0.6)
		box.set_border_width_all(0)
		draw_style_box(box, rect)


func _fit(font: Font, text: String, font_size: int, width: float) -> int:
	while font_size > 8 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > width:
		font_size -= 1
	return font_size


func _draw_icon(effect: String, c: Vector2, r: float, color: Color) -> void:
	var w := maxf(2.0, r / 7.0)
	match effect:
		"frost":
			for i in 3:
				var d := Vector2.UP.rotated(i * PI / 3) * r
				draw_line(c - d, c + d, color, w, true)
		"burn":
			draw_ember(self, c, r)
		"banner":
			draw_line(c + Vector2(-r * 0.6, -r), c + Vector2(-r * 0.6, r), color, w, true)
			draw_colored_polygon([c + Vector2(-r * 0.6, -r), c + Vector2(r * 0.9, -r * 0.5), c + Vector2(-r * 0.6, 0)], color)
		"bond":
			for x: float in [-0.45, 0.45]:
				_draw_person(c + Vector2(x * r, 0), r * 0.75, color)
		"spy":
			_draw_person(c, r, color)
			draw_line(c + Vector2(-r * 0.6, -r * 0.62), c + Vector2(r * 0.6, -r * 0.62), Color("241c1e"), w * 1.3, true)
		"hero":
			draw_colored_polygon([c + Vector2(-r, r * 0.6), c + Vector2(-r, -r * 0.5), c + Vector2(-r * 0.45, 0),
				c + Vector2(0, -r * 0.8), c + Vector2(r * 0.45, 0), c + Vector2(r, -r * 0.5), c + Vector2(r, r * 0.6)], color)
		"veteran":
			draw_colored_polygon([c + Vector2(-r * 0.8, -r * 0.8), c + Vector2(r * 0.8, -r * 0.8), c + Vector2(r * 0.8, r * 0.1),
				c + Vector2(0, r), c + Vector2(-r * 0.8, r * 0.1)], color)
		"snipe":
			draw_arc(c, r * 0.8, 0, TAU, 32, color, w, true)
			for i in 4:
				var d := Vector2.UP.rotated(i * PI / 2)
				draw_line(c + d * r * 0.35, c + d * r * 1.1, color, w, true)
		"trade", "steal":
			draw_arc(c, r * 0.8, 0, TAU, 32, color, w, true)
			draw_circle(c, r * 0.35, color, true, -1.0, true)
			if effect == "steal":
				draw_line(c + Vector2(-r, r), c + Vector2(r, -r), color, w * 1.3, true)
		"rally":
			for x: float in [-0.75, 0.0, 0.75]:
				_draw_person(c + Vector2(x * r, 0), r * (0.8 if x == 0.0 else 0.55), color)
		"comeback":
			draw_colored_polygon([c + Vector2(0, -r), c + Vector2(r * 0.8, -r * 0.1), c + Vector2(r * 0.3, -r * 0.1),
				c + Vector2(r * 0.3, r), c + Vector2(-r * 0.3, r), c + Vector2(-r * 0.3, -r * 0.1), c + Vector2(-r * 0.8, -r * 0.1)], color)
		"kinship":
			var star := PackedVector2Array()
			for i in 10:
				star.append(c + Vector2.UP.rotated(i * PI / 5) * r * (1.0 if i % 2 == 0 else 0.45))
			draw_colored_polygon(star, color)
		"guard":
			draw_colored_polygon([c + Vector2(-r * 0.8, -r * 0.8), c + Vector2(r * 0.8, -r * 0.8), c + Vector2(r * 0.8, r * 0.1),
				c + Vector2(0, r), c + Vector2(-r * 0.8, r * 0.1)], color)
			draw_line(c + Vector2(0, -r * 0.55), c + Vector2(0, r * 0.55), Color("241c1e"), w * 1.3, true)
			draw_line(c + Vector2(-r * 0.45, -r * 0.2), c + Vector2(r * 0.45, -r * 0.2), Color("241c1e"), w * 1.3, true)
		"forge":
			draw_colored_polygon([c + Vector2(-r, -r * 0.45), c + Vector2(r, -r * 0.45), c + Vector2(r * 0.35, r * 0.1), c + Vector2(r * 0.35, r * 0.45),
				c + Vector2(r * 0.7, r * 0.8), c + Vector2(-r * 0.7, r * 0.8), c + Vector2(-r * 0.35, r * 0.45), c + Vector2(-r * 0.35, r * 0.1)], color)
		"solo":
			for y in 3:
				for x in 2:
					var shift := 0.0 if y % 2 == 0 else r * 0.3
					draw_rect(Rect2(c + Vector2(-r + x * r * 0.9 + shift, -r * 0.75 + y * r * 0.52), Vector2(r * 0.8, r * 0.42)), color)
		"barrage":
			for x: float in [-0.7, 0.0, 0.7]:
				draw_line(c + Vector2(x * r, -r), c + Vector2(x * r, r * 0.3), color, w, true)
				draw_circle(c + Vector2(x * r, r * 0.65), r * 0.24, color, true, -1.0, true)
		"choir":
			for x: float in [-0.5, 0.5]:
				draw_circle(c + Vector2(x * r - r * 0.2, r * 0.6), r * 0.3, color, true, -1.0, true)
				draw_line(c + Vector2(x * r + r * 0.06, r * 0.6), c + Vector2(x * r + r * 0.06, -r * 0.8), color, w, true)
			draw_line(c + Vector2(-r * 0.47, -r * 0.75), c + Vector2(r * 0.6, -r * 0.75), color, w * 1.8, true)
		"grow":
			draw_line(c + Vector2(0, r), c + Vector2(0, -r * 0.3), color, w * 1.2, true)
			draw_colored_polygon([c + Vector2(0, r * 0.2), c + Vector2(-r * 0.9, -r * 0.1), c + Vector2(-r * 0.6, -r * 0.7)], color)
			draw_colored_polygon([c + Vector2(0, -r * 0.2), c + Vector2(r * 0.9, -r * 0.5), c + Vector2(r * 0.5, -r)], color)
		"ambush":
			draw_colored_polygon([c + Vector2(-r, 0), c + Vector2(-r * 0.4, -r * 0.55), c + Vector2(r * 0.4, -r * 0.55), c + Vector2(r, 0),
				c + Vector2(r * 0.4, r * 0.55), c + Vector2(-r * 0.4, r * 0.55)], color)
			draw_circle(c, r * 0.3, Color("241c1e"), true, -1.0, true)
		"seed":
			for i in 3:
				draw_circle(c + Vector2.UP.rotated(i * TAU / 3) * r * 0.55, r * 0.35, color, true, -1.0, true)
		"poison":
			draw_circle(c + Vector2(0, r * 0.35), r * 0.6, color, true, -1.0, true)
			draw_colored_polygon([c + Vector2(0, -r), c + Vector2(r * 0.55, r * 0.15), c + Vector2(-r * 0.55, r * 0.15)], color)
		"sacrifice":
			draw_colored_polygon([c + Vector2(-r * 0.22, -r * 0.3), c + Vector2(r * 0.22, -r * 0.3), c + Vector2(0, r)], color)
			draw_line(c + Vector2(-r * 0.55, -r * 0.35), c + Vector2(r * 0.55, -r * 0.35), color, w * 1.3, true)
			draw_line(c + Vector2(0, -r * 0.35), c + Vector2(0, -r), color, w * 1.6, true)
		"charm":
			for x: float in [-0.42, 0.42]:
				draw_circle(c + Vector2(x * r, -r * 0.3), r * 0.48, color, true, -1.0, true)
			draw_colored_polygon([c + Vector2(-r * 0.84, -r * 0.08), c + Vector2(r * 0.84, -r * 0.08), c + Vector2(0, r * 0.95)], color)
		"nain":
			draw_line(c + Vector2(-r * 0.6, r), c + Vector2(r * 0.35, -r * 0.8), color, w * 1.3, true)
			draw_colored_polygon([c + Vector2(-r * 0.25, -r * 0.95), c + Vector2(r * 0.55, -r * 0.95), c + Vector2(r, -r * 0.1),
				c + Vector2(r * 0.55, r * 0.3), c + Vector2(r * 0.15, -r * 0.35)], color)
		"elfe_bois":
			draw_colored_polygon([c + Vector2(0, -r), c + Vector2(r * 0.6, -r * 0.3), c + Vector2(r * 0.55, r * 0.35),
				c + Vector2(0, r * 0.8), c + Vector2(-r * 0.55, r * 0.35), c + Vector2(-r * 0.6, -r * 0.3)], color)
			draw_line(c + Vector2(0, -r * 0.5), c + Vector2(0, r * 1.1), Color("241c1e"), w * 0.8, true)
		"elfe_noir":
			var moon := PackedVector2Array()
			for i in 17:
				moon.append(c + Vector2.UP.rotated(-PI * i / 16.0) * r)
			for i in range(15, 0, -1):
				var p := Vector2.UP.rotated(-PI * i / 16.0) * r
				moon.append(c + Vector2(p.x * 0.35, p.y))
			draw_colored_polygon(moon, color)
		_:
			draw_line(c + Vector2(-r * 0.7, r * 0.7), c + Vector2(r * 0.75, -r * 0.75), color, w * 1.4, true)
			draw_line(c + Vector2(-r * 0.65, r * 0.05), c + Vector2(-r * 0.05, r * 0.65), color, w * 1.4, true)


func _draw_person(c: Vector2, r: float, color: Color) -> void:
	draw_circle(c + Vector2(0, -r * 0.5), r * 0.38, color, true, -1.0, true)
	draw_colored_polygon([c + Vector2(-r * 0.65, r), c + Vector2(-r * 0.4, 0), c + Vector2(r * 0.4, 0), c + Vector2(r * 0.65, r)], color)


static func draw_ember(on: CanvasItem, c: Vector2, r: float) -> void:
	on.draw_colored_polygon(_flame(c, r), Color("e8622c"))
	on.draw_colored_polygon(_flame(c + Vector2(0, r * 0.35), r * 0.55), Color("ffc861"))


static func _flame(c: Vector2, r: float) -> PackedVector2Array:
	var shape := [Vector2(0.05, -1.1), Vector2(0.3, -0.55), Vector2(0.7, -0.05), Vector2(0.72, 0.45), Vector2(0.4, 0.9),
		Vector2(0, 1), Vector2(-0.4, 0.9), Vector2(-0.72, 0.45), Vector2(-0.62, -0.05), Vector2(-0.3, -0.2), Vector2(-0.12, -0.6)]
	var points := PackedVector2Array()
	for p: Vector2 in shape:
		points.append(c + p * r)
	return points
