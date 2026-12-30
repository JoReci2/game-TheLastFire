class_name Backdrop
extends Control
## Décor de fond d'un écran : un seul camp, ou les deux séparés par la ligne de combat.

enum Mode { ONE, COMBAT, MENU, VICTORY }

var mode := Mode.ONE
var deck := CardDB.ALLIANCE   ## camp du bas, ou camp unique
var band := 0.0               ## hauteur du bandeau de titre
var angle := 0.0


static func create(for_mode: Mode, for_deck: String, title_band := 0.0) -> Backdrop:
	var b := Backdrop.new()
	b.mode = for_mode
	b.deck = for_deck
	b.band = title_band
	b.size = Vector2(1280, 720)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.set_process(for_mode == Mode.VICTORY)
	return b


## Hauteur de la séparation entre les deux camps.
static func split(x: float) -> float:
	return 270.0 - x * 0.025


func _process(delta: float) -> void:
	angle += delta * 0.1
	queue_redraw()


func _draw() -> void:
	var full := PackedVector2Array([Vector2.ZERO, Vector2(1280, 0), Vector2(1280, 720), Vector2(0, 720)])
	var good := deck == CardDB.ALLIANCE
	match mode:
		Mode.COMBAT:
			Style.scenery(self, deck, full, 720)
			Style.scenery(self, CardDB.other_deck(deck),
				[Vector2.ZERO, Vector2(1280, 0), Vector2(1280, split(1280)), Vector2(0, split(0))], split(1280))
		Mode.MENU:
			Style.scenery(self, CardDB.ALLIANCE, full, 720)
			var night := PackedVector2Array([Vector2(760, 0), Vector2(1280, 0), Vector2(1280, 720), Vector2(520, 720)])
			Style.gradient(self, night, Color("260b30"), Color("a81c5a"))
			draw_circle(Vector2(1050, 210), 190, Color("ffb3c6", 0.2), true, -1.0, true)
			draw_circle(Vector2(1050, 210), 158, Color("260b30", 0.7), true, -1.0, true)
			draw_line(Vector2(760, -4), Vector2(520, 724), Color.WHITE, 8, true)
		Mode.VICTORY:
			draw_rect(Rect2(0, 0, 1280, 720), Style.SKY if good else Color("5a1050"))
			Style.rays(self, Vector2(880, 380), Color("7fd6ff") if good else Color("8c1c62"), angle)
			Style.smooth(self, [Vector2(0, 560), Vector2(1280, 430), Vector2(1280, 720), Vector2(0, 720)], Style.SUN if good else Style.ROSE)
			Style.smooth(self, [Vector2(0, 590), Vector2(1280, 460), Vector2(1280, 720), Vector2(0, 720)], Color.WHITE if good else Style.NIGHT)
			Style.dots(self, Vector2(20, 590), 1.0, Color("1c8df0", 0.35) if good else Color(Style.ROSE, 0.35))
		_:
			if good:
				Style.scenery(self, deck, full, 720)
			else:
				draw_rect(Rect2(0, 0, 1280, 720), Style.NIGHT)
				Style.dots(self, Vector2(700, 560), 2.0, Color(Style.ROSE, 0.28))
			if band > 0:
				Style.smooth(self, [Vector2.ZERO, Vector2(1280, 0), Vector2(1280, band - 22), Vector2(0, band + 22)],
					Style.accent(deck) if not good else Style.INK)
