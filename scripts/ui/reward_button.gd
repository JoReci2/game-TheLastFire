class_name RewardButton
extends Button
## Une récompense à choisir : un titre écrit, ou l'image d'un cadre, d'un dos de carte ou d'une couleur de logo. Grisée tant que le niveau manque.

const TILE := Vector2(104, 124)
const TITLE_SIZE := Vector2(196, 40)
const COLOR_SIZE := Vector2(152, 220)

var kind := ""
var id := ""
var label := ""
var needed := 0       ## niveau à atteindre, 0 si la récompense est obtenue
var chosen := false
var look := ""        ## héros dont le logo montre la couleur
var art: Texture2D


static func create(for_kind: String, reward: Dictionary, level: int, is_chosen: bool, look := "") -> RewardButton:
	var b := RewardButton.new()
	b.kind = for_kind
	b.id = reward.get("id", "")
	b.label = reward.get("name", {"title": "Sans titre", "frame": "Sans cadre", "back": "Étoile", "color": "Selon le camp"}.get(for_kind, ""))
	b.needed = reward.level if reward.get("level", 0) > level else 0
	b.disabled = b.needed > 0
	b.chosen = is_chosen
	b.size = {"title": TITLE_SIZE, "color": COLOR_SIZE}.get(for_kind, TILE)
	if for_kind == "color":
		b.look = look
		b.art = Style.logo(look)
		b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if b.needed > 0:
		b.tooltip_text = "S'obtient au niveau %d" % b.needed
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	return b


func _draw() -> void:
	var area := Rect2(Vector2.ZERO, size)
	var hot := is_hovered() or has_focus()
	var box := Style.box(Style.INK if chosen else (Color("dde1ee") if needed > 0 else (Color("c9ecff") if hot else Style.PAPER)), false, 6)
	box.border_color = Style.SUN if chosen else Color(Style.INK, 0.6 if hot else 0.25)
	box.set_border_width_all(3 if chosen else 1)
	draw_style_box(box, area)
	var ink := Style.SUN if chosen else Color(Style.INK, 0.75 if needed > 0 else 1.0)
	if kind == "title":
		var text := label if needed == 0 else "%s, niv. %d" % [label, needed]
		draw_string(Style.TITLE, Vector2(6, 27), text, HORIZONTAL_ALIGNMENT_CENTER, size.x - 12, Style.fit(Style.TITLE, text, 18, size.x - 16), ink)
		return
	if kind == "color":
		_draw_color(ink)
		return
	if kind == "back":
		RewardArt.draw_back(self, id, Rect2(23, 9, 58, 80))
	else:
		var hole := Rect2(28, 19, 48, 62)
		draw_rect(hole, Color("8fd8ff"))
		RewardArt.draw_frame(self, id, hole, 0.55)
	if needed > 0:
		draw_rect(Rect2(3, 3, size.x - 6, 90), Color("dde1ee", 0.55))
	var under := label if needed == 0 else "%s, niv. %d" % [label, needed]
	draw_string(Style.BODY, Vector2(3, 114), under, HORIZONTAL_ALIGNMENT_CENTER, size.x - 6, Style.fit(Style.BODY, under, 14, size.x - 8), ink)


func _draw_color(ink: Color) -> void:
	RewardArt.draw_badge(self, art, id, CardDB.deck_of(look), Vector2(size.x / 2, 84), 62)
	if needed > 0:
		draw_rect(Rect2(3, 3, size.x - 6, 156), Color("dde1ee", 0.5))
	draw_string(Style.TITLE, Vector2(6, 184), label, HORIZONTAL_ALIGNMENT_CENTER, size.x - 12, Style.fit(Style.TITLE, label, 20, size.x - 16), ink)
	if needed > 0:
		draw_string(Style.BODY, Vector2(6, 206), "Niveau %d" % needed, HORIZONTAL_ALIGNMENT_CENTER, size.x - 12, 14, ink)
