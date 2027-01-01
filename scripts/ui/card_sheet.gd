class_name CardSheet
extends Control
## Fiche agrandie d'une carte pendant le combat : celle que la souris survole, sinon la carte choisie ou la dernière jouée.

const TEXT := Vector2(268, 104)  ## place de l'effet

var card_id := ""
var title := ""
var power := 0
var state := ""      ## « Figée », « Protégée »…
var side_deck := ""  ## camp de son propriétaire, pour une Recrue
var heading := ""    ## pourquoi cette carte est affichée


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func display(id: String, card_name: String, force: int, status: String, reason: String, deck := "") -> void:
	card_id = id
	title = card_name
	power = force
	state = status
	heading = reason
	side_deck = deck
	visible = id != ""
	queue_redraw()


func _draw() -> void:
	if card_id == "":
		return
	var card := CardDB.get_card(card_id)
	var origin := CardDB.deck_of(card_id)
	var dark := (origin if origin != "" else side_deck) == CardDB.SHADOW
	var camp := Style.card_color(dark)
	var frame := Style.box(Style.PARCHMENT, false, 12)
	frame.shadow_color = Color(Style.CARD_INK, 0.3)
	frame.shadow_size = 2
	frame.shadow_offset = Vector2(0, 3)
	draw_style_box(frame, Rect2(Vector2.ZERO, size))
	var band := Style.box(camp, false, 0)
	band.corner_radius_top_left = 9
	band.corner_radius_top_right = 9
	draw_style_box(band, Rect2(3, 3, size.x - 6, 53))
	var about: String = heading
	if state != "":
		about += ", " + state.to_lower()
	draw_string(Style.CARD_TEXT, Vector2(66, 20), about, HORIZONTAL_ALIGNMENT_LEFT, -1, Style.fit(Style.CARD_TEXT, about, 15, size.x - 76), Style.PARCHMENT)
	draw_string(Style.CARD_TITLE, Vector2(66, 46), title, HORIZONTAL_ALIGNMENT_LEFT, -1, Style.fit(Style.CARD_TITLE, title, 27, size.x - 76), Style.PARCHMENT)
	CardView.draw_force(self, Vector2(34, 31), 25, power, card.power)
	var room := Rect2(Vector2(16, 60), TEXT)
	if card.kind == "":
		draw_string(Style.CARD_TEXT, Vector2(16, 118), "Carte gratuite, sans effet.", HORIZONTAL_ALIGNMENT_CENTER, room.size.x, 20, Style.CARD_INK)
	CardView.draw_effect(self, CardView.fit_effect(card, TEXT.x, TEXT.y, 22, 14), room)
