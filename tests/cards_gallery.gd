extends SceneTree
## Dessine les 40 héros sous leurs trois formes et vérifie que les effets tiennent dans la carte.
## godot -s res://tests/cards_gallery.gd -- [dossier de captures]

func _initialize() -> void:
	await process_frame
	var small := []
	for id: String in CardDB.CARDS:
		var card := CardDB.get_card(id)
		var hand := CardView.fit_effect(card, CardView.HAND_TEXT.x, CardView.HAND_TEXT.y, 15, 11)
		var buy := CardView.fit_wide(card, Vector2(295, 156))
		var ban := CardView.fit_wide(card, Vector2(238, 121))
		var sheet := CardView.fit_effect(card, CardSheet.TEXT.x, CardSheet.TEXT.y, 22, 14)
		if hand.height > CardView.HAND_TEXT.y or buy.height > CardView.wide_text(Vector2(295, 156)).size.y \
				or ban.height > CardView.wide_text(Vector2(238, 121)).size.y or sheet.height > CardSheet.TEXT.y:
			printerr("Texte trop long : ", id)
			quit(1)
			return
		small.append("%s %d/%d/%d/%d" % [id, hand.size, buy.size, ban.size, sheet.size])
	print("Taille des effets (main/achat/élimination/fiche) : ", ", ".join(small))
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		for deck: String in CardDB.DECKS:
			var page := ColorRect.new()
			page.color = Style.accent(deck)
			page.size = Vector2(1280, 720)
			root.add_child(page)
			var ids := CardDB.deck_cards(deck)
			for i in 16:
				var card := CardView.create(ids[i])
				card.position = Vector2(16 + (i % 8) * 157, 20 + (i / 8) * 220)
				page.add_child(card)
			for i in 20:
				var unit := CardView.create(ids[i], true)
				unit.position = Vector2(20 + (i % 9) * 138, 465 + (i / 9) * 84)
				page.add_child(unit)
			for i in 5:
				await process_frame
			root.get_texture().get_image().save_png("%s/galerie_%s.png" % [args[0], deck])
			page.free()
	quit()
