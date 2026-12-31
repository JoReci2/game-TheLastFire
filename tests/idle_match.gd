extends SceneTree
## Un joueur absent : les chronos doivent terminer le match seuls, en moins de 10 minutes de jeu.
## godot --headless -s res://tests/idle_match.gd

func _initialize() -> void:
	var main: Control = load("res://scenes/main.tscn").instantiate()
	main.progress = Progress.new("user://test_idle.json")
	main.progress.look = "arthur"  # personnage déjà créé
	root.add_child(main)
	await process_frame
	main.start_match(true)
	var elapsed := 0.0
	while main.game.phase != MatchState.Phase.OVER and elapsed < 600.0:
		main._process(0.1)
		elapsed += 0.1
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_idle.json"))
	var ok: bool = main.game.phase == MatchState.Phase.OVER
	print("Joueur absent : match %s après %d s de jeu" % ["terminé" if ok else "BLOQUÉ", elapsed])
	quit(0 if ok else 1)
