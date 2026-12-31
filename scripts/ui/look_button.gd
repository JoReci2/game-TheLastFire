class_name LookButton
extends Button
## Logo d'un héros, que le joueur peut prendre pour le représenter.

var id := ""
var chosen := false
var art: Texture2D


static func create(hero: String, is_chosen: bool) -> LookButton:
	var b := LookButton.new()
	b.id = hero
	b.chosen = is_chosen
	b.art = Style.logo(hero)
	b.size = Vector2(78, 82)
	b.tooltip_text = CardDB.get_card(hero).name
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	return b


func _draw() -> void:
	var area := Rect2(Vector2.ZERO, size)
	Style.draw_logo(self, art, CardDB.deck_of(id) == CardDB.SHADOW, area)
	if chosen:
		draw_rect(area.grow(-1), Style.INK, false, 6)
		draw_rect(area.grow(-1), Style.SUN, false, 3)
	elif is_hovered() or has_focus():
		draw_rect(area.grow(-1), Style.INK, false, 2)
