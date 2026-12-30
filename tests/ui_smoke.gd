extends SceneTree
## Joue un match entier à la souris dans la vraie interface.
## godot -s res://tests/ui_smoke.gd -- [dossier de captures]

var main: Control
var shots := ""
var taken := {}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	shots = args[0] if args.size() > 0 else ""
	seed(4)
	main = load("res://scenes/main.tscn").instantiate()
	main.progress = Progress.new("user://test_ui.json")
	main.progress.reset()
	root.add_child(main)
	run()


func wait(frames := 3) -> void:
	for i in frames:
		await process_frame


func shot(label: String) -> void:
	if shots == "" or taken.has(label):
		return
	taken[label] = true
	await wait(4)
	root.get_texture().get_image().save_png("%s/%s.png" % [shots, label])


func click(control: Control) -> void:
	var at := control.get_global_transform_with_canvas() * (control.size / 2)
	at = root.get_final_transform() * at
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		e.global_position = at
		Input.parse_input_event(e)
		await wait(2)


func find(type: Variant, test: Callable) -> Array:
	return main.screen.find_children("*", "", true, false).filter(
		func(n: Node) -> bool: return is_instance_of(n, type) and test.call(n))


func press(text: String) -> void:
	var buttons := find(Button, func(b: Button) -> bool: return b.text == text and not b.disabled)
	if buttons.is_empty():
		printerr("Bouton introuvable : ", text)
		quit(1)
		return
	await click(buttons[0])


func press_starting(text: String) -> void:
	var buttons := find(Button, func(b: Button) -> bool: return b.text.begins_with(text))
	await click(buttons[0])


func run() -> void:
	await wait(10)
	await press("Normal")
	if main.progress.level != AiPlayer.Level.NORMAL:
		printerr("Niveau incorrect")
		quit(1)
		return
	await shot("1_menu")
	await press("Comment jouer")
	await shot("2_regles")
	await press("Retour")
	# Un match gagné : on débloque l'Archer depuis l'écran des clans, puis on joue avec tout.
	main.progress.record_match(true)
	await press_starting("Mes clans")
	await shot("2_clans")
	var locks := find(Button, func(b: Button) -> bool: return b.text == "Débloquer")
	await click(locks[1])
	if main.progress.active != (["archer"] as Array[String]):
		printerr("Déblocage incorrect : ", main.progress.active)
		quit(1)
		return
	await press("Retirer")
	await press("Activer")
	if main.progress.active != (["archer"] as Array[String]):
		printerr("Activation incorrecte : ", main.progress.active)
		quit(1)
		return
	for id in ["marchand", "capitaine", "sentinelle", "dryade", "gardien", "canonnier", "voleur", "enjoleuse"]:
		main.progress.record_match(true)
		main.progress.unlock(id)
	for race in ["Humains", "Nains", "Elfes des bois", "Elfes noirs"]:
		await press_starting(race)
		await shot("2_clan_" + race)
	await press("Menu")
	await press("Jouer contre l'ordinateur")
	Engine.time_scale = 4.0
	var steps := 0
	while main.game.phase != MatchState.Phase.OVER and steps < 3000:
		steps += 1
		match main.game.phase:
			MatchState.Phase.BUY:
				for guard in 6:
					var cards := find(CardView, func(c: CardView) -> bool:
						return not c.disabled and not c.selected and c.mouse_filter == Control.MOUSE_FILTER_STOP)
					if cards.is_empty():
						break
					await click(cards.back())
				await shot("3_achat_manche_%d" % main.game.round_number)
				await press("Valider l'achat")
			MatchState.Phase.COMBAT:
				if main.game.turn != 0:
					await wait(1)
					continue
				if main.game.players[1].passed and main.game.score(0) > main.game.score(1):
					await press("Passer")
					continue
				var hand := find(CardView, func(c: CardView) -> bool: return not c.compact and not c.disabled)
				var before: int = main.game.players[0].hand.size()
				await click(hand[0])
				if before == 3:
					await shot("4_combat")
				var rows := find(RowView, func(r: RowView) -> bool: return r.target)
				if rows.is_empty():
					printerr("Aucune ligne proposée")
					quit(1)
					return
				await click(rows[steps % rows.size()])
				if main.game.phase == MatchState.Phase.COMBAT and main.game.players[0].hand.size() != before - 1:
					printerr("La carte n'a pas été jouée")
					quit(1)
					return
			MatchState.Phase.RESULT:
				await shot("5_resultat")
				if main.game.phase == MatchState.Phase.RESULT:
					await press("Manche suivante")
	await shot("6_fin")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_ui.json"))
	var ok: bool = main.game.phase == MatchState.Phase.OVER
	print("Interface : match %s en %d manches" % ["terminé" if ok else "BLOQUÉ", main.game.round_number])
	main.show_clans()
	await shot("7_clans_fin")
	quit(0 if ok else 1)
