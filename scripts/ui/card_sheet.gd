class_name CardSheet
extends Control
## Fiche agrandie d'une carte pendant le combat : celle que la souris survole, sinon la carte choisie ou la dernière jouée.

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
	var ink := Style.PAPER if dark else Style.INK
	var frame := Style.box(Color(Style.NIGHT if dark else Style.PAPER, 0.97), false, 12)
	frame.border_color = Style.accent(CardDB.SHADOW if dark else CardDB.ALLIANCE)
	frame.set_border_width_all(3)
	draw_style_box(frame, Rect2(Vector2.ZERO, size))
	var about: String = heading
	if state != "":
		about += ", " + state.to_lower()
	draw_string(Style.BODY, Vector2(14, 21), about, HORIZONTAL_ALIGNMENT_LEFT, -1, Style.fit(Style.BODY, about, 14, size.x - 28), Color(ink, 0.8))
	draw_string(Style.TITLE, Vector2(14, 47), title, HORIZONTAL_ALIGNMENT_LEFT, -1, Style.fit(Style.TITLE, title, 25, size.x - 78), ink)
	var tag := Style.ROSE if dark else Style.INK
	if power != card.power:
		tag = CardView.UP if power > card.power else CardView.DOWN
	Style.smooth(self, Style.slanted(Rect2(size.x - 56, 12, 42, 38)), tag)
	draw_string(Style.TITLE, Vector2(size.x - 57, 42), str(power), HORIZONTAL_ALIGNMENT_CENTER, 42, 30, Style.PAPER)
	if card.kind == "":
		draw_string(Style.BODY, Vector2(14, 78), "Carte gratuite, sans effet.", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, ink)
	CardView.draw_effect(self, CardView.fit_effect(card, size.x - 28, size.y - 66, 21, 14), Vector2(14, 58), dark)
