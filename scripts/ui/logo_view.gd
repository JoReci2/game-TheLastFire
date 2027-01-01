class_name LogoView
extends Control
## Le logo d'un héros ou d'un joueur sur sa pastille.

var deck := CardDB.ALLIANCE
var color := ""      ## couleur obtenue avec les niveaux, ou "" pour celle du camp
var logo: Texture2D  ## gardé ici : une image libérée pendant le dessin s'affiche en blanc


static func create(id: String, rect: Rect2, side := "", tint := "") -> LogoView:
	var v := LogoView.new()
	v.deck = side if side != "" else Heroes.camp_of(id)
	v.color = tint
	v.logo = Style.logo(id)
	v.position = rect.position
	v.size = rect.size
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return v


func _draw() -> void:
	RewardArt.draw_badge(self, logo, color, deck, size / 2, minf(size.x, size.y) / 2)
