class_name PlayerBar
extends Control
## Bandeau d'un joueur : camp, manches gagnées, braises, taille de la main.

var player_name := ""
var deck := CardDB.ALLIANCE
var ink := Style.INK     ## couleur du texte, selon le décor derrière
var wins := 0
var embers := 0
var details := ""
var active := false


func _draw() -> void:
	var x := 0.0
	if active:
		Style.star(self, Vector2(-14, 19), 11, Style.SUN)
	draw_string(Style.TITLE, Vector2(x, 28), player_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 25, ink)
	x += Style.TITLE.get_string_size(player_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x + 24
	for i in MatchState.WINS_NEEDED:
		Style.smooth(self, Style.slanted(Rect2(x + i * 35, 13, 30, 13)), Style.accent(deck) if i < wins else Color(ink, 0.2))
	x += 35 * MatchState.WINS_NEEDED + 16
	draw_style_box(Style.box(Style.SUN, true, 3), Rect2(x, 6, 66, 27))
	CardView.draw_ember(self, Vector2(x + 18, 20), 8)
	draw_string(Style.TITLE, Vector2(x + 28, 28), str(embers), HORIZONTAL_ALIGNMENT_CENTER, 34, 21, Style.INK)
	draw_string(Style.BODY, Vector2(x + 86, 26), details, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, ink)
