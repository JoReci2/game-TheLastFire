# TheLastFire

Jeu de cartes 1v1 inspiré du Gwent, avec une économie entre les manches inspirée de Counter-Strike et Valorant.
Cette première version se joue sur Mac contre l'ordinateur.

## Lancer le jeu

Ouvrir `project.godot` avec [Godot 4.8](https://godotengine.org/download/macos/), puis appuyer sur Lecture.

## Tester

```sh
godot --headless --import
godot --headless -s res://tests/run_tests.gd   # règles et 200 matchs IA contre IA
godot --headless -s res://tests/idle_match.gd  # les chronos terminent un match sans joueur
godot -s res://tests/ui_smoke.gd               # un match entier à la souris dans l'interface
```

## Exporter l'application Mac

```sh
mkdir -p build && godot --headless --export-release macOS build/TheLastFire-macOS.zip
```

L'application est universelle (Apple Silicon et Intel). Elle n'est pas notariée par Apple : au premier
lancement, macOS la bloque. Il faut alors l'autoriser dans Réglages Système > Confidentialité et sécurité.

## Organisation

- `scripts/core/` : règles, cartes et adversaire, sans affichage. Équilibrer une carte : `card_db.gd`. Équilibrer
  l'économie et les chronos : constantes de `match_state.gd`.
- `scripts/ui/` : écrans et dessin des cartes (visuels provisoires).
