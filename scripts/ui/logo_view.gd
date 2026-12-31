class_name LogoView
extends Control
## Le logo d'un héros ou d'un joueur sur sa pastille, aux couleurs de son camp.

var deck := CardDB.ALLIANCE
var logo: Texture2D  ## gardé ici : une image libérée pendant le dessin s'affiche en blanc


static func create(id: String, rect: Rect2, side := "") -> LogoView:
	var v := LogoView.new()
	v.deck = side if side != "" else CardDB.deck_of(id)
	v.logo = Style.logo(id)
	v.position = rect.position
	v.size = rect.size
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return v


func _draw() -> void:
	var middle := size / 2
	var radius := minf(size.x, size.y) / 2
	draw_circle(middle + Vector2(0, radius * 0.05), radius, Color(Style.INK, 0.28), true, -1.0, true)
	draw_circle(middle, radius, Style.PAPER, true, -1.0, true)
	draw_circle(middle, radius * 0.93, Style.accent_dark(deck), true, -1.0, true)
	draw_circle(middle, radius * 0.82, Style.accent(deck), true, -1.0, true)
	draw_texture_rect(logo, Rect2(middle - Vector2.ONE * radius * 0.68, Vector2.ONE * radius * 1.36), false)
