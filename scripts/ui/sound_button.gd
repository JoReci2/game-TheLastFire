class_name SoundButton
extends Button
## Haut-parleur dessiné : barré quand le son est coupé.

var muted := false


func _draw() -> void:
	var c := size / 2
	var ink := Style.INK
	draw_colored_polygon([c + Vector2(-14, -5), c + Vector2(-8, -5), c + Vector2(0, -12), c + Vector2(0, 12), c + Vector2(-8, 5), c + Vector2(-14, 5)], ink)
	if muted:
		draw_line(c + Vector2(5, -6), c + Vector2(15, 6), ink, 3, true)
		draw_line(c + Vector2(15, -6), c + Vector2(5, 6), ink, 3, true)
	else:
		for radius: float in [7.0, 13.0]:
			draw_arc(c + Vector2(1, 0), radius, -0.85, 0.85, 14, ink, 3, true)
