class_name RowView
extends Control
## Une ligne du plateau. Elle devient cliquable quand la carte choisie peut s'y poser.

signal clicked

var title := ""
var total := 0
var frozen := false
var mine := false
var target := false
var _hover := false


func _ready() -> void:
	mouse_entered.connect(func() -> void: _hover = true; queue_redraw())
	mouse_exited.connect(func() -> void: _hover = false; queue_redraw())


func set_units(units: Array[CardView]) -> void:
	var x := 112.0
	var step := minf(CardView.SMALL.x + 6, (size.x - x - CardView.SMALL.x - 6) / maxf(1, units.size() - 1))
	for u in units:
		u.position = Vector2(x, 4)
		x += step
		add_child(u)


func _gui_input(event: InputEvent) -> void:
	if target and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		clicked.emit()


func _draw() -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = Color("2a2024") if mine else Color("211a20")
	if frozen:
		box.bg_color = box.bg_color.lerp(Color("4a8fb5"), 0.3)
	box.set_corner_radius_all(8)
	if target:
		box.set_border_width_all(2)
		box.border_color = Color("ffc861")
		box.bg_color = box.bg_color.lerp(Color("ffc861"), 0.18 if _hover else 0.07)
	draw_style_box(box, Rect2(Vector2.ZERO, size))
	var font := get_theme_default_font()
	draw_string(font, Vector2(12, 28), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("b8a99d"))
	draw_string(font, Vector2(12, 62), str(total), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color("fff3e4"))
	if frozen:
		draw_string(font, Vector2(12, 82), "Givre", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("7fc4ee"))
