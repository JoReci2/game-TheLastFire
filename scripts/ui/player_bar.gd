class_name PlayerBar
extends Control
## Bandeau d'un joueur : manches gagnées, braises, taille de la main.

var player_name := ""
var wins := 0
var embers := 0
var details := ""
var active := false


func _draw() -> void:
	var font := get_theme_default_font()
	var box := StyleBoxFlat.new()
	box.bg_color = Color("1b1418")
	box.set_corner_radius_all(8)
	if active:
		box.border_color = Color("e8622c")
		box.set_border_width_all(2)
	draw_style_box(box, Rect2(Vector2.ZERO, size))
	draw_string(font, Vector2(14, 28), player_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("fff3e4"))
	for i in MatchState.WINS_NEEDED:
		var c := Vector2(150 + i * 26, 21)
		if i < wins:
			CardView.draw_ember(self, c, 9)
		else:
			draw_circle(c, 5, Color("4a3d3d"))
	CardView.draw_ember(self, Vector2(262, 21), 8)
	draw_string(font, Vector2(276, 28), "%d braises" % embers, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("ffc861"))
	draw_string(font, Vector2(400, 28), details, HORIZONTAL_ALIGNMENT_LEFT, size.x - 410, 15, Color("b8a99d"))
