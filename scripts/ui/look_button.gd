class_name LookButton
extends Button
## Visage d'un héros à choisir comme apparence.

const FACE := Rect2(42, 40, 360, 469)  ## partie de l'image de la carte montrée

var id := ""
var chosen := false
var art: Texture2D


static func create(hero: String, is_chosen: bool) -> LookButton:
	var b := LookButton.new()
	b.id = hero
	b.chosen = is_chosen
	b.art = Style.card_art(hero)
	b.size = Vector2(76, 99)
	b.tooltip_text = CardDB.get_card(hero).name
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	return b


func _draw() -> void:
	var area := Rect2(Vector2.ZERO, size)
	draw_texture_rect_region(art, area, FACE)
	if chosen:
		draw_rect(area.grow(-1), Style.INK, false, 6)
		draw_rect(area.grow(-1), Style.SUN, false, 3)
	elif is_hovered() or has_focus():
		draw_rect(area.grow(-1), Style.INK, false, 2)
