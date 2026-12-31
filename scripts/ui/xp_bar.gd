class_name XpBar
extends Control
## Niveau du joueur et avancée vers le niveau suivant.

var xp := 0.0:  ## décimal pour pouvoir s'animer
	set(value):
		xp = value
		queue_redraw()


static func create(total: int, rect: Rect2) -> XpBar:
	var bar := XpBar.new()
	bar.xp = total
	bar.position = rect.position
	bar.size = rect.size
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return bar


func _draw() -> void:
	var step := Progress.level_at(int(xp))
	Style.smooth(self, Style.slanted(Rect2(4, 0, 52, 52)), Style.INK)
	draw_string(Style.TITLE, Vector2(4, 36), str(step.level), HORIZONTAL_ALIGNMENT_CENTER, 52,
		Style.fit(Style.TITLE, str(step.level), 30, 42), Style.SUN)
	draw_string(Style.TITLE, Vector2(72, 20), "Niveau %d" % step.level, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Style.INK)
	draw_string(Style.BODY, Vector2(72, 19), "%d / %d XP" % [step.into, step.needed], HORIZONTAL_ALIGNMENT_RIGHT, size.x - 76, 15, Style.INK)
	var track := Rect2(74, 30, size.x - 78, 18)
	Style.smooth(self, Style.slanted(track), Color("c3c8db"))
	track.size.x *= float(step.into) / step.needed
	if track.size.x >= 1:
		Style.smooth(self, Style.slanted(track), Style.ROSE)
