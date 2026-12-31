class_name Coach
extends Panel
## Bulle d'aide du match guidé. Le conseil suit la situation, pendant la première manche et l'achat de la deuxième.

## Des héros simples pour la première main, du moins cher au plus cher.
const FIRST_OFFER: Array[String] = ["chaperon", "nemo", "dartagnan", "pinocchio", "mulan", "arthur", "wukong", "golem"]


static func buy_tip(round_number: int) -> String:
	if round_number == 1:
		return "Les braises sont votre argent. Cliquez sur des héros pour les acheter : leur prix est dans le rond jaune. Puis validez."
	return "Vous savez jouer ! Dans les autres matchs, vous retirez d'abord 2 cartes du deck adverse, et un chrono tourne."


## « kind » : ce que demande la carte choisie. « lead » : avance du joueur, en Force.
static func combat_tip(my_turn: bool, selected: bool, kind: String, attacking: bool, foe_passed: bool, lead: int, placed: int) -> String:
	if not my_turn:
		return "L'adversaire joue. Survolez une carte pour lire son pouvoir."
	if attacking:
		return "Cliquez sur une carte adverse : elle perd votre Force, et vous perdez la moitié de la sienne."
	if kind != "":
		return "Le pouvoir de ce héros demande un choix : cliquez sur la réponse en jaune."
	if selected:
		return "Posez-la à l'avant pour attaquer, ou à l'arrière pour la mettre à l'abri."
	if foe_passed and lead > 0:
		return "L'adversaire a passé et vous menez : passez aussi pour gagner la manche."
	if foe_passed:
		return "L'adversaire a passé : dépassez son total de Force, puis passez."
	if placed >= 2:
		return "Jouez encore, ou passez : jusqu'à 3 héros non joués seront gardés pour la manche suivante."
	return "Cliquez sur une carte de votre main. Le plus haut total de Force gagne la manche."


static func create(text: String, rect: Rect2) -> Coach:
	var bubble := Coach.new()
	var box := Style.box(Style.INK, false, 10)
	box.border_color = Style.SUN
	box.set_border_width_all(3)
	bubble.add_theme_stylebox_override("panel", box)
	bubble.position = rect.position
	bubble.size = rect.size
	bubble.z_index = 25  # au-dessus des rayons
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var words := Label.new()
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.text = text
	words.add_theme_font_size_override("font_size", 17)
	words.add_theme_color_override("font_color", Style.PAPER)
	words.add_theme_constant_override("line_spacing", -2)
	words.position = Vector2(14, 0)
	words.size = Vector2(rect.size.x - 28, rect.size.y)
	words.custom_minimum_size = words.size
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bubble.add_child(words)
	return bubble
