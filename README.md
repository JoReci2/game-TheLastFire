# TheLastFire

Jeu de cartes 1v1 inspiré du Gwent, avec une économie entre les manches inspirée de Counter-Strike et Valorant.
40 héros de légende (livres anciens, contes et mythologies), chacun avec un pouvoir unique, en deux decks de 20 cartes : l'Alliance (gentils) et l'Ombre (méchants). Le camp est tiré au sort, puis chaque joueur retire jusqu'à 2 cartes du deck adverse. Toutes les cartes sont disponibles dès le départ. Une carte posée à l'avant peut attaquer une carte adverse ; à l'arrière, elle est à l'abri. Six héros de soutien n'ont leur pouvoir qu'à l'arrière. Le jeu se joue sur Mac contre l'ordinateur.

## Lancer le jeu

Ouvrir `project.godot` avec [Godot 4.8](https://godotengine.org/download/macos/), puis appuyer sur Lecture.

Au premier lancement, le joueur crée son personnage en choisissant son logo parmi ceux des 40 héros. C'est lui que l'adversaire voit. Il se change ensuite dans Jouer, « Changer d'apparence ».

Le menu propose d'abord un match guidé, contre un adversaire facile et sans chrono. En Entraînement, on choisit ensuite la difficulté et
le style de l'adversaire (Équilibré, Agressif, Économe, Piégeur, ou au hasard). Six défis donnent chacun 100 XP la première fois.

Le parcours aligne huit adversaires de plus en plus forts, chacun représenté par un héros. Une défaite laisse devant le même adversaire. La première victoire
contre chacun rapporte 50 XP de plus, et 200 contre le dernier.

Au clavier pendant un match : la liste des touches est dans Paramètres.

Chaque match terminé rapporte de l'expérience en Entraînement, et plus tard en Décontracté : 100, 120, 150 ou 180 XP pour une victoire
en Facile, Normal, Difficile ou Légende, 40 pour une défaite.
Le niveau du joueur montre sa progression et ne débloque rien.

Chaque niveau, de 2 à 20, donne une récompense visuelle : un titre, un cadre de portrait ou un dos de cartes. S'y ajoutent
deux couleurs de logo tous les 5 niveaux. Elles se choisissent dans Apparence (onglets Couleurs et Récompenses), et ne changent ni les cartes, ni les braises, ni les règles.

## Tester

```sh
godot --headless --import
godot --headless -s res://tests/run_tests.gd   # règles et 200 matchs IA contre IA
godot --headless -s res://tests/idle_match.gd  # les chronos terminent un match sans joueur
godot -s res://tests/ui_smoke.gd               # un match entier à la souris dans l'interface
```

Après avoir changé le texte d'une carte, vérifier qu'il tient partout (avec un dossier, dessine aussi toutes les cartes) :

```sh
godot -s res://tests/cards_gallery.gd -- [dossier]
```

Mesurer l'équilibre entre les deux decks : 500 matchs au niveau Difficile (2), avec l'effet de chaque carte (`detail`) :

```sh
godot --headless -s res://tests/balance.gd -- 500 2 detail
```

Mesurer la difficulté : 600 matchs d'un joueur occasionnel simulé contre le niveau Facile (0), avec l'Alliance :

```sh
godot --headless -s res://tests/difficulty.gd -- 600 0 alliance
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
- Ajouter ou changer un effet : le nom du pouvoir, le texte et le type (`buff` ou `debuff`) sont dans `card_db.gd`, la règle dans `match_state.gd` (`_arrive` pour un effet
  à l'arrivée, `power_of` pour un effet permanent), l'intérêt pour l'ordinateur dans `ai_player.gd`.
- L'attaque directe est dans `match_state.gd` : `play()` pose la carte, puis `attack()` désigne sa cible ou renonce (0). `RIPOSTE` règle la riposte.
- Les soutiens sont la liste `SUPPORTS` de `card_db.gd`. Les styles de l'adversaire (`STYLES`) et les cartes qu'il retire (`THREATS`) sont dans `ai_player.gd` :
  après un changement de Force, mesurer de nouveau l'équilibre, avec Difficile et avec Légende, qui n'achète pas les mêmes cartes (`SHARP_VALUES`).
- `scripts/core/challenges.gd` : les défis. `scripts/core/journey.gd` : les adversaires du parcours. `scripts/ui/coach.gd` : les conseils du match guidé.
- `scripts/core/progress.gd` : difficulté et style choisis, apparence, chrono, résultats, statistiques, défis, expérience et volumes, conservés d'un match à l'autre.
- Ajouter une récompense : son niveau et son nom sont dans `scripts/core/rewards.gd`, son dessin dans `scripts/ui/reward_art.gd`.
- `scripts/ui/` : écrans et animations. La charte (couleurs, polices, décors) est dans `style.gd`, les effets dans `fx.gd`.
  Les règles avancent tout de suite ; `main.gd` joue ensuite l'animation, puis redessine l'écran.
- `assets/` : logos, sons et polices sous licence libre OFL.
- `scripts/ui/sound.gd` : bruitages et musique. Les sons de `assets/sons/` sont calculés par `python3 art/sons/composer.py [noms]`
  (avec numpy et ffmpeg), donc sans licence à suivre.
- `assets/scenes/` : l'illustration de chaque carte, un SVG de 242 × 162 en aplats de couleur, nommé comme sa carte. Pour en changer une, il suffit de
  remplacer son fichier, avec le sujet au centre : les listes n'en montrent que le milieu.
- `assets/logos/` : les logos que les joueurs choisissent comme apparence, un logo SVG par héros, nommé comme sa carte. Une seule couleur (blanc), sans contour ; ce qui est noir dans un masque est un trou,
  où se voit la couleur du camp. Pour en changer un, il suffit de modifier ou de remplacer son fichier (repère de 100 × 100). Pour un nouveau logo, cocher
  Mipmaps > Generate dans l'onglet Importer de Godot.

## Charte graphique

Bleu ciel pour l'Alliance, rose vif et nuit violette pour l'Ombre, jaune pour ce que le joueur peut faire.
Les cartes ont leur propre style, heroic fantasy épuré (`card_view.gd`) : parchemin, filet doré, bande bleu nuit pour l'Alliance ou bordeaux pour l'Ombre,
noms et chiffres en Alegreya, effets en Alegreya Sans.
Ailleurs, titres et chiffres en Kanit italique, textes en M PLUS Rounded, mots japonais en décor en Dela Gothic One.
