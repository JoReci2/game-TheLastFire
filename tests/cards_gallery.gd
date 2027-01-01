extends SceneTree
## Dessine les pièces des deux camps sous leurs trois formes et vérifie que les effets tiennent dans la carte.
## godot -s res://tests/cards_gallery.gd -- [dossier de captures]

func _initialize() -> void:
	await process_frame
	var small := []
	for id: String in CardDB.CARDS:
		var card := CardDB.get_card(id)
		var hand := CardView.fit_effect(card, CardView.HAND_TEXT.x, CardView.HAND_TEXT.y, 15, 11)
		var buy := CardView.fit_wide(card, Vector2(295, 156))
		var sheet := CardView.fit_effect(card, CardSheet.TEXT.x, CardSheet.TEXT.y, 22, 14)
		if hand.height > CardView.HAND_TEXT.y or buy.height > CardView.wide_text(Vector2(295, 156)).size.y or sheet.height > CardSheet.TEXT.y:
			printerr("Texte trop long : ", id)
			quit(1)
			return
		small.append("%s %d/%d/%d" % [id, hand.size, buy.size, sheet.size])
	print("Taille des effets (main/achat/fiche) : ", ", ".join(small))
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		for deck: String in CardDB.DECKS:
			var page := ColorRect.new()
			page.color = Style.accent(deck)
			page.size = Vector2(1280, 720)
			root.add_child(page)
			var ids := CardDB.CARDS.keys()
			for i in ids.size():
				var card := CardView.create(ids[i], deck, false, 1.3)
				card.position = Vector2(16 + i * 208, 20)
				page.add_child(card)
				var wide := CardView.create_wide(ids[i], deck, Vector2(295, 156))
				wide.position = Vector2(16 + (i % 4) * 306, 312 + (i / 4) * 166)
				page.add_child(wide)
				var unit := CardView.create(ids[i], deck, true)
				unit.status = "Promu" if i == 0 else ""
				unit.position = Vector2(640 + (i % 4) * 138, 480 + (i / 4) * 84)
				page.add_child(unit)
			for i in 5:
				await process_frame
			root.get_texture().get_image().save_png("%s/galerie_%s.png" % [args[0], deck])
			page.free()
	quit()
