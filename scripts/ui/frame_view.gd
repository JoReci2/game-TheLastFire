class_name FrameView
extends Control
## Cadre posé sur le portrait d'un joueur, et sa plaque de titre au milieu du bord inférieur.

const PLATE := 26.0

var frame := ""
var title := ""
var plate_left := 14.0  ## début de la place libre pour la plaque


static func create(gear: Dictionary, rect: Rect2) -> FrameView:
	var v := FrameView.new()
	v.frame = gear.frame
	v.title = Rewards.find("title", gear.title).get("name", "")
	v.position = rect.position
	v.size = rect.size
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return v


func _draw() -> void:
	RewardArt.draw_frame(self, frame, Rect2(Vector2.ZERO, size))
	if title == "":
		return
	var width := minf(size.x - 14 - plate_left, Style.TITLE.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 36)
	var plate := Rect2((plate_left + size.x - 14 - width) / 2, size.y - PLATE / 2, width, PLATE)
	Style.smooth(self, Style.slanted(plate.grow(2)), Style.SUN)
	Style.smooth(self, Style.slanted(plate), Style.INK)
	draw_string(Style.TITLE, plate.position + Vector2(8, 19), title, HORIZONTAL_ALIGNMENT_CENTER, width - 16,
		Style.fit(Style.TITLE, title, 18, width - 16), Style.SUN)
