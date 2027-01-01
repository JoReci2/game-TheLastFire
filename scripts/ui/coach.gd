class_name Coach
extends Panel
## Bulle d'aide du match guidé. Le conseil suit la situation, pendant la première manche et l'achat de la deuxième.

static func buy_tip(round_number: int) -> String:
	if round_number == 1:
		return "Les braises sont votre argent. Cliquez sur des pièces pour les acheter : leur prix est dans la flamme. Puis validez."
	return "Une pièce capturée manque une manche, puis revient. Dans les autres matchs, vous retirez d'abord un type de pièce à l'adversaire."


## « lead » : avance du joueur, en Force. « piece » : la pièce choisie, ou "".
static func combat_tip(my_turn: bool, piece: String, attacking: bool, foe_passed: bool, lead: int, placed: int) -> String:
	if not my_turn:
		return "L'adversaire joue. Survolez une pièce pour lire son pouvoir."
	if attacking:
		return "Cliquez sur une pièce adverse : elle perd votre Force, et vous perdez la moitié de la sienne."
	if piece == CardDB.KING:
		return "Gardez le Roi à l'arrière : vos autres pièces perdent leur +2 s'il est éliminé. Une Tour à l'avant le protège."
	if piece == CardDB.BISHOP:
		return "Posez le Fou à l'arrière : il attaque quand même, et sans riposte."
	if piece != "":
		return "Posez-la à l'avant pour attaquer, ou à l'arrière pour la mettre à l'abri."
	if foe_passed and lead > 0:
		return "L'adversaire a passé et vous menez : passez aussi pour gagner la manche."
	if foe_passed:
		return "L'adversaire a passé : dépassez son total de Force, puis passez."
	if placed >= 2:
		return "Jouez encore, ou passez : jusqu'à 3 pièces non jouées seront gardées pour la manche suivante."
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
