class_name RowView
extends Control
## Une ligne du plateau. Elle devient cliquable quand la carte choisie peut s'y poser.

signal clicked

const FIRST := 112.0  ## place de la première unité

var title := ""
var total := 0
var frozen := false
var deck := CardDB.ALLIANCE  ## camp du joueur à qui appartient la ligne
var target := false
var _hover := false


func _ready() -> void:
	mouse_entered.connect(func() -> void: _hover = true; queue_redraw())
	mouse_exited.connect(func() -> void: _hover = false; queue_redraw())


## Place d'une unité quand la ligne en compte « count » : elles se resserrent si besoin.
static func slot(index: int, count: int, width: float) -> Vector2:
	var step := minf(CardView.SMALL.x + 14, (width - FIRST - CardView.SMALL.x - 14) / maxf(1, count - 1))
	return Vector2(FIRST + index * step, 3)


func set_units(units: Array[CardView]) -> void:
	for i in units.size():
		units[i].position = slot(i, units.size(), size.x)
		add_child(units[i])


func _gui_input(event: InputEvent) -> void:
	if target and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		clicked.emit()


func _draw() -> void:
	var good := deck == CardDB.ALLIANCE
	var ink := Style.text_on(deck)
	var box := Style.box(Color(1, 1, 1, 0.72) if good else Color("4a1748", 0.69))
	if frozen:
		box.bg_color = Color("bfe9ff", 0.9) if good else Color("3f5fae", 0.85)
	if target:
		box.bg_color = Color("fff6c2") if not _hover else Color("ffee8a")
		box.border_color = Style.SUN
		box.set_border_width_all(4)
		box.set_expand_margin_all(4)
		box.shadow_color = Color(Style.SUN, 0.6)
		box.shadow_size = 14
		ink = Style.INK
	draw_style_box(box, Rect2(Vector2.ZERO, size))
	if not target:
		var line := Style.box(Color(Style.accent(deck), 0.38), true, 2)
		draw_style_box(line, Rect2(-size.y * Style.SKEW / 2 + 1, size.y - 4, size.x, 4))
	if frozen:
		for i in 9:
			Style.star(self, Vector2(150 + i * 88, 14 + (i * 31) % 56), 7 + (i % 3) * 3, Color(1, 1, 1, 0.75), i * 0.4, 6)
	draw_string(Style.BODY, Vector2(20, 21), title + (" · gel" if frozen else ""), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, ink)
	draw_string(Style.TITLE, Vector2(14, 66), str(total), HORIZONTAL_ALIGNMENT_LEFT, -1, 44, ink)
