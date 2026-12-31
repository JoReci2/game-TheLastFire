extends SceneTree
## Joue un match entier à la souris dans la vraie interface.
## godot -s res://tests/ui_smoke.gd -- [dossier de captures] [vite] [graine]
## « vite » ne dessine que les images capturées. À lancer avec --fixed-fps 60, car les images non dessinées
## passent très vite. À retirer si le jeu utilise un jour des particules calculées par la carte graphique.

const START_XP := 2200 - 40  ## niveau 8, à une défaite du niveau 9

var main: Control
var shots := ""
var taken := {}
var heard := {}  ## bruitages entendus pendant le match


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	shots = args[0] if args.size() > 0 else ""
	RenderingServer.render_loop_enabled = "vite" not in args
	seed(int(args[2]) if args.size() > 2 else 4)
	main = load("res://scenes/main.tscn").instantiate()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_ui.json"))
	main.progress = Progress.new("user://test_ui.json")
	root.add_child(main)
	run()


func wait(frames := 3) -> void:
	for i in frames:
		await process_frame
		if main.sound:
			heard[main.sound.last_effect] = true


func shot(label: String) -> void:
	if shots == "" or taken.has(label):
		return
	taken[label] = true
	var drawing := RenderingServer.render_loop_enabled
	RenderingServer.render_loop_enabled = true
	await wait(5)
	root.get_texture().get_image().save_png("%s/%s.png" % [shots, label])
	RenderingServer.render_loop_enabled = drawing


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


## Répond à la question posée par la carte choisie.
func answer_choice() -> void:
	var kind: String = main._choice_kind()
	await shot("4_choix_" + kind)
	match kind:
		"mode": await press("Grandir : +3")
		"discard": await click(find(CardView, func(c: CardView) -> bool: return c.targetable)[0])
		_: await click(find(CardView, func(c: CardView) -> bool: return c.targetable)[0])


func key(code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	Input.parse_input_event(e)
	await wait(3)


func expect(ok: bool, label: String) -> bool:
	if not ok:
		printerr("Incorrect : ", label)
		quit(1)
	return ok


## Le match guidé, au clavier et à la souris, puis les fenêtres du combat et un défi.
func run_extras() -> bool:
	main.start_guided()
	await wait(45)
	await shot("8_guide_achat")
	var tips := func() -> int: return find(Coach, func(_c: Coach) -> bool: return true).size()
	if not expect(main.game.phase == MatchState.Phase.BUY and tips.call() == 1, "le match guidé commence par l'achat"):
		return false
	for i in [0, 2, 3, 5]:
		await click(find(CardView, func(c: CardView) -> bool: return c.wide)[i])
	await key(KEY_ENTER)
	await wait(100)
	await shot("8_guide_combat")
	if not expect(main.game.phase == MatchState.Phase.COMBAT and tips.call() == 1, "Entrée valide l'achat"):
		return false
	await key(KEY_1)
	await shot("8_guide_ligne")
	if not expect(main.selected == 0, "1 choisit la première carte"):
		return false
	await key(KEY_ESCAPE)
	if not expect(main.selected < 0 and not main.quit_dialog.visible, "Échap annule le choix"):
		return false
	await key(KEY_1)
	await key(KEY_DOWN)
	if not expect(main.game.boards[0].size() == 1 and main.game.boards[0][0].row == MatchState.BACK, "la flèche pose à l'arrière"):
		return false
	while main.busy() or main.game.turn != 0:
		await wait(1)
	await key(KEY_H)
	await shot("8_historique")
	if not expect(main.overlay == "journal", "H ouvre l'historique"):
		return false
	main.game.players[0].discard.assign(["robin", "alice", "holmes"])
	await key(KEY_D)
	await shot("8_defausse")
	await key(KEY_ESCAPE)
	if not expect(main.overlay == "", "Échap ferme la fenêtre"):
		return false
	# Fin de manche avec plus de 3 héros en main : on peut échanger une carte gardée.
	main.game.players[0].hand.assign([{"id": "golem"}, {"id": "arthur"}, {"id": "wukong"}, {"id": "nemo"}, {"id": "mulan"}])
	main.game.players[1].hand.assign([{"id": "recrue"}])
	await key(KEY_P)
	while main.game.phase == MatchState.Phase.COMBAT or main.busy():
		await wait(1)
	await wait(40)
	await shot("8_garder")
	var spare: String = main.game.players[0].spare[0].id
	await click(find(CardView, func(c: CardView) -> bool: return c.compact and c.id == spare)[0])
	if not expect(main.game.players[0].kept[2].id == spare, "échange d'une carte gardée"):
		return false
	main.show_menu()
	await press("Jouer")
	await press("Défis")
	await shot("8_defis")
	await click(find(Button, func(b: Button) -> bool: return b.text == "Relever")[1])
	if not expect(main.challenge == "premiere_ligne" and main.game.phase == MatchState.Phase.BAN, "un défi démarre"):
		return false
	await shot("8_ban_vide")
	await key(KEY_ENTER)
	await key(KEY_ENTER)
	while main.game.turn != 0 or main.busy() or main.game.attacker != 0:
		await wait(1)
	await key(KEY_1)
	await key(KEY_DOWN)
	if not expect(main.game.boards[0].is_empty(), "l'arrière est interdit par le défi"):
		return false
	# Au clavier : l'avant, puis la cible de l'attaque, et enfin la cible d'un pouvoir.
	main.start_match(false)
	main.game.ban(0, [])
	main.game.ban(1, [])
	main.game.starter = 0
	main._begin_buy()
	await key(KEY_ENTER)
	main.game.players[0].hand.assign([{"id": "golem"}, {"id": "cyrano"}, {"id": "recrue"}])
	main.game.players[1].hand.assign([{"id": "recrue"}])
	for id: String in ["hercule", "loki"]:
		main.game.boards[1].append({"uid": main.game._uid(), "id": id, "row": 0})
	main.show_combat()
	await key(KEY_1)
	await key(KEY_UP)
	while main.busy():
		await wait(1)
	await shot("9_clavier_cible")
	var hints: Array = find(CardView, func(c: CardView) -> bool: return c.key_hint != "").map(func(c: CardView) -> String: return c.key_hint)
	if not expect(hints == ["1", "2"], "les cibles montrent leur touche : %s" % [hints]):
		return false
	await key(KEY_2)
	if not expect(main.game.players[1].fallen == (["loki"] as Array[String]), "2 attaque la deuxième cible"):
		return false
	while main.busy() or main.game.turn != 0 or main.game.attacker != 0:
		await wait(1)
	await shot("9_dernier_coup")
	await key(KEY_1)
	await key(KEY_DOWN)
	await key(KEY_1)
	if not expect(main.game.boards[0].any(func(u: Dictionary) -> bool: return u.id == "cyrano"), "1 choisit la cible d'un pouvoir"):
		return false
	# Le parcours : une victoire mène à l'adversaire suivant.
	main.show_menu()
	await press("Jouer")
	await press("Parcours")
	await shot("9_parcours")
	await press("Affronter")
	if not expect(main.stage == 0 and main.looks[1] == "quichotte" and main.game.players[1].deck_id == CardDB.ALLIANCE and main.ai.level == AiPlayer.LEVELS[AiPlayer.Level.EASY], "premier adversaire"):
		return false
	await key(KEY_ENTER)
	await key(KEY_ENTER)
	main.game.players[0].wins = 2
	main.game.boards[0].append({"uid": main.game._uid(), "id": "hercule", "row": 0})
	main.game.players[1].hand.clear()
	main.game.turn = 0
	main.steps.clear()
	main.show_combat()
	await key(KEY_P)
	while main.busy():
		await wait(1)
	await wait(100)
	await shot("9_parcours_victoire")
	if not expect(main.progress.journey == 1, "adversaire battu"):
		return false
	await press("Adversaire suivant")
	if not expect(main.stage == 1 and main.looks[1] == "reine", "deuxième adversaire"):
		return false
	main.show_menu()
	await press("Jouer")
	await press("Légende")
	await shot("9_jouer_legende")
	main.start_match(true, "dos_au_mur")
	if not expect(main.game.players[1].wins == 2, "Dos au mur"):
		return false
	main.show_menu()
	return true


func run() -> void:
	await wait(10)
	await shot("0_creation")
	var start: Button = find(Button, func(b: Button) -> bool: return b.text == "Commencer")[0]
	if not start.disabled:
		printerr("Il faut choisir un logo avant de commencer")
		quit(1)
		return
	for id: String in ["arthur", "loki"]:  # le dernier choix compte
		await click(find(LookButton, func(b: LookButton) -> bool: return b.id == id)[0])
	await shot("0_creation_choix")
	await press("Commencer")
	if Progress.new("user://test_ui.json").look != "loki":
		printerr("Logo de départ non conservé")
		quit(1)
		return
	var entries := find(Button, func(_b: Button) -> bool: return true).map(func(b: Button) -> String: return b.text)
	if entries != ["Match guidé", "Jouer", "Teams", "Paramètres", "Règles", "Quitter"]:
		printerr("Menu principal incorrect : ", entries)
		quit(1)
		return
	await shot("1_menu")
	await press("Jouer")
	await press("Normal")
	if main.progress.level != AiPlayer.Level.NORMAL:
		printerr("Niveau incorrect")
		quit(1)
		return
	var coming := find(Button, func(b: Button) -> bool: return b.disabled).map(func(b: Button) -> String: return b.text)
	if coming != ["Décontracté", "Compétitif"]:
		printerr("Les modes en ligne n'existent pas encore, ils doivent être grisés : ", coming)
		quit(1)
		return
	await shot("1_jouer")
	await press("Changer d'apparence")
	var faces := find(LookButton, func(_b: LookButton) -> bool: return true)
	if faces.size() != 40:
		printerr("Il manque des apparences : ", faces.size())
		quit(1)
		return
	await click(find(LookButton, func(b: LookButton) -> bool: return b.id == "meduse")[0])
	await shot("1_apparence")
	if Progress.new("user://test_ui.json").look != "meduse":
		printerr("Apparence non conservée")
		quit(1)
		return
	await press("Récompenses")
	await shot("1_recompenses_niveau_1")
	var open := find(RewardButton, func(b: RewardButton) -> bool: return not b.disabled)
	if open.size() != 3 or find(RewardButton, func(_b: RewardButton) -> bool: return true).size() != 22:
		printerr("Au niveau 1, seuls les choix de départ sont possibles : ", open.size())
		quit(1)
		return
	main.progress.xp = START_XP
	main.show_rewards()
	for id: String in ["stratege", "ruban", "lune"]:
		await click(find(RewardButton, func(b: RewardButton) -> bool: return b.id == id)[0])
	await shot("1_recompenses")
	if Progress.new("user://test_ui.json").gear != {"title": "stratege", "frame": "ruban", "back": "lune", "color": ""}:
		printerr("Récompenses non conservées : ", main.progress.gear)
		quit(1)
		return
	await press("Couleurs")
	if find(RewardButton, func(b: RewardButton) -> bool: return not b.disabled).size() != 3:
		printerr("Au niveau 8, seules la couleur du camp et les deux du niveau 5 sont possibles")
		quit(1)
		return
	for expected: String in ["givre", "", "braise"]:
		await click(find(RewardButton, func(b: RewardButton) -> bool: return b.id == expected)[0])
		if Progress.new("user://test_ui.json").gear.color != expected:
			printerr("Couleur incorrecte : ", main.progress.gear)
			quit(1)
			return
	await shot("1_couleurs")
	await press("Retour")
	await shot("1_jouer_couleur")
	await press("Retour")
	await press("Règles")
	await shot("2_regles")
	await press("Retour")
	await press("Teams")
	await shot("2_team_alliance")
	await press("L'Ombre")
	await shot("2_team_ombre")
	await press("L'Alliance")
	await press("Jouer")  # mène au choix du mode, pas directement au match
	await press("Retour")
	if not find(Button, func(b: Button) -> bool: return b.text in ["L'Alliance", "L'Ombre"]).is_empty():
		printerr("Le camp ne doit pas se choisir")
		quit(1)
		return
	await press("Paramètres")
	for i in 4:
		await press("+")
	await shot("2_parametres")
	await press("Couper le son")
	if main.progress.music != 10 or not AudioServer.is_bus_mute(AudioServer.get_bus_index(Sound.MUSIC)):
		printerr("Réglage du son incorrect : ", main.progress.music)
		quit(1)
		return
	await press("Remettre le son")
	for choice: String in ["Sans", "Avec"]:
		await press(choice)
		if Progress.new("user://test_ui.json").timed != (choice == "Avec"):
			printerr("Réglage du chrono incorrect : ", choice)
			quit(1)
			return
		if choice == "Sans":
			await press("Retour")
			await press("Jouer")
			await press("Lancer le match")
			if main.timed:
				printerr("Le match devrait être sans chrono")
				quit(1)
				return
			main.show_menu()
			await press("Paramètres")
	await press("Retour")
	var drawn := {}
	for i in 30:
		main.start_match(true)
		drawn[main.game.players[0].deck_id] = true
		if main.game.players[1].deck_id != CardDB.other_deck(main.game.players[0].deck_id):
			printerr("Les deux joueurs ont le même deck")
			quit(1)
			return
		if main.looks[0] != "meduse" or main.looks[1] == "meduse" or CardDB.deck_of(main.looks[1]) != main.game.players[1].deck_id:
			printerr("Apparences incorrectes : ", main.looks)
			quit(1)
			return
	if drawn.size() != 2:
		printerr("Camp toujours identique : ", drawn)
		quit(1)
		return
	main.show_menu()
	await press("Jouer")
	await press("Lancer le match")
	if not main.timed or main.ai.level != AiPlayer.LEVELS[AiPlayer.Level.NORMAL]:
		printerr("Chrono ou difficulté non repris dans le match")
		quit(1)
		return
	var foe_cards: Array[String] = main.sorted_deck(main.game.players[1].deck_id)
	for i in [9, 2, 2, 15]:  # la 3e carte est choisie, retirée puis remplacée
		await click(find(CardView, func(_c: CardView) -> bool: return true)[i])
	await shot("3_elimination")
	await press("Valider")
	if main.game.players[1].removed != ([foe_cards[9], foe_cards[15]] as Array[String]) or main.game.players[0].removed.size() != 2:
		printerr("Élimination incorrecte : ", main.game.players[1].removed, main.game.players[0].removed)
		quit(1)
		return
	if main.sound.playing != main.game.players[0].deck_id or not main.sound._music[main.sound.playing].playing:
		printerr("La musique ne suit pas le camp : ", main.sound.playing)
		quit(1)
		return
	Engine.time_scale = 4.0
	var steps := 0
	var attacks := 0
	while main.game.phase != MatchState.Phase.OVER and steps < 6000:
		steps += 1
		if main.busy():  # une animation est en cours : l'écran n'accepte pas de coup
			await wait(1)
			continue
		if main.game.phase == MatchState.Phase.COMBAT and (main.fx.turn != main.game.turn or not main.fx.duel):
			printerr("L'écran n'indique pas à qui de jouer : ", main.fx.turn, " au lieu de ", main.game.turn)
			quit(1)
			return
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
				await wait(45)  # les cartes glissent encore vers leur place
			MatchState.Phase.COMBAT:
				if main.game.turn != 0:
					await wait(1)
					continue
				if main.game.attacker != 0:
					await shot("4_attaque")
					if attacks == 1:
						await press("Ne pas attaquer")
					else:
						await click(find(CardView, func(c: CardView) -> bool: return c.targetable)[0])
					attacks += 1
					if main.game.attacker != 0:
						printerr("L'attaque n'a pas été prise en compte")
						quit(1)
						return
					if attacks == 1 and main.busy():
						await wait(6)
						await shot("4_attaque_bond")
					continue
				if main.game.players[1].passed and main.game.score(0) > main.game.score(1):
					await press("Passer")
					continue
				var hand := find(CardView, func(c: CardView) -> bool: return not c.compact and not c.disabled)
				if hand.is_empty():
					await press("Passer")
					continue
				var before: int = main.game._next_uid
				if main.selected < 0:
					await click(hand[steps % hand.size()])
				if main.game.players[0].hand.size() == 3:
					await shot("4_combat")
				var rows := find(RowView, func(r: RowView) -> bool: return r.target)
				if rows.is_empty():
					printerr("Aucune ligne proposée")
					quit(1)
					return
				await shot("4_ligne")
				await click(rows[steps % rows.size()])
				if main.chosen_row >= 0:
					await answer_choice()
				if main.game.phase == MatchState.Phase.COMBAT and main.game._next_uid == before:
					printerr("La carte n'a pas été jouée : ", main.selected, main.choices)
					quit(1)
					return
			MatchState.Phase.RESULT:
				await shot("5_resultat")
				if main.game.phase == MatchState.Phase.RESULT:
					await press("Manche suivante")
	while main.busy():
		await wait(1)
	if find(Button, func(b: Button) -> bool: return b.text == "Rejouer").is_empty():
		printerr("Écran de fin absent")
		quit(1)
		return
	await wait(130)  # la barre d'expérience se remplit
	await shot("6_fin")
	var gained: int = Progress.win_xp(AiPlayer.Level.NORMAL) if main.game.last_result.winner == 0 else Progress.XP_LOSS
	var bars := find(XpBar, func(_b: XpBar) -> bool: return true)
	if bars.size() != 1 or int(bars[0].xp) != START_XP + gained or Progress.new("user://test_ui.json").xp != START_XP + gained:
		printerr("Expérience du match incorrecte")
		quit(1)
		return
	await press("Voir ma récompense")
	if find(RewardButton, func(b: RewardButton) -> bool: return b.id == "rempart" and not b.disabled).is_empty():
		printerr("La récompense du niveau 9 devrait être obtenue")
		quit(1)
		return
	await shot("7_recompense")
	var ok: bool = main.game.phase == MatchState.Phase.OVER
	var rounds: int = main.game.round_number
	if not await run_extras():
		return
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_ui.json"))
	print("Bruitages entendus : ", heard.keys())
	for id: String in ["clic", "choix", "achat", "tampon", "vol", "pose", "passe", "a_vous"]:
		if not heard.has(id):
			printerr("Bruitage jamais joué : ", id)
			quit(1)
			return
	if attacks < 3:
		printerr("Trop peu d'attaques à la souris : ", attacks)
		quit(1)
		return
	print("Interface : match %s en %d manches" % ["terminé" if ok else "BLOQUÉ", rounds])
	quit(0 if ok else 1)
