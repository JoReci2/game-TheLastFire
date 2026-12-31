class_name RewardButton
extends Button
## Une récompense à choisir : un titre écrit, ou l'image d'un cadre, d'un dos de carte ou d'une tenue. Grisée tant que le niveau manque.

const TILE := Vector2(104, 124)
const TITLE_SIZE := Vector2(196, 40)
const OUTFIT_SIZE := Vector2(194, 240)

var kind := ""
var id := ""
var label := ""
var needed := 0       ## niveau à atteindre, 0 si la récompense est obtenue
var chosen := false
var art: Texture2D


static func create(for_kind: String, reward: Dictionary, level: int, is_chosen: bool) -> RewardButton:
	var b := RewardButton.new()
	b.kind = for_kind
	b.id = reward.get("id", "")
	b.label = reward.get("name", {"title": "Sans titre", "frame": "Sans cadre", "back": "Étoile"}.get(for_kind, ""))
	b.needed = reward.level if reward.get("level", 0) > level else 0
	b.disabled = b.needed > 0
	b.chosen = is_chosen
	b.size = {"title": TITLE_SIZE, "outfit": OUTFIT_SIZE}.get(for_kind, TILE)
	if for_kind == "outfit":
		b.art = Style.portrait(b.id)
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
	if kind == "outfit":
		_draw_outfit(ink)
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


func _draw_outfit(ink: Color) -> void:
	var hero := Rewards.hero_of(id)
	var good := CardDB.deck_of(hero) == CardDB.ALLIANCE
	var view := Rect2(6, 6, size.x - 12, 186)
	Style.gradient(self, [view.position, Vector2(view.end.x, view.position.y), view.end, Vector2(view.position.x, view.end.y)],
		Color("1c8df0") if good else Color("260b30"), Color("bdf0ff") if good else Color("a81c5a"))
	draw_texture_rect_region(art, view, Rect2(0, 0, 900, 900 * view.size.y / view.size.x))
	if needed > 0:
		draw_rect(view, Color("dde1ee", 0.5))
		draw_colored_polygon(Style.slanted(Rect2(size.x - 100, 14, 86, 28)), Style.INK)
		draw_string(Style.TITLE, Vector2(size.x - 100, 34), "Niv. %d" % needed, HORIZONTAL_ALIGNMENT_CENTER, 86, 18, Style.SUN)
	draw_string(Style.TITLE, Vector2(6, 213), label, HORIZONTAL_ALIGNMENT_CENTER, size.x - 12, Style.fit(Style.TITLE, label, 19, size.x - 16), ink)
	draw_string(Style.BODY, Vector2(6, 231), CardDB.get_card(hero).name, HORIZONTAL_ALIGNMENT_CENTER, size.x - 12, 14, ink)
