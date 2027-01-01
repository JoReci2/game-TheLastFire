# TheLastFire

Jeu de cartes 1v1 inspiré des échecs et du Gwent, avec une économie entre les manches inspirée de Counter-Strike et Valorant.
L'Alliance (pièces blanches) et l'Ombre (pièces noires) ont la même armée : 1 Roi, 1 Dame, 2 Tours, 2 Fous, 2 Cavaliers et 8 Pions. Le camp est tiré au sort, puis chaque joueur peut retirer un type de pièce à l'adversaire, sauf les Pions.

| Pièce | Coût | Force | Pouvoir |
| --- | --- | --- | --- |
| Roi | 4 | 6 | +2 aux autres pièces de son camp. S'il tombe, la manche est perdue (échec et mat) |
| Dame | 5 | 6 | Attaque deux fois |
| Tour | 3 | 5 | À l'avant, l'ennemi doit l'attaquer en premier |
| Fou | 2 | 4 | Posé à l'arrière, il attaque quand même, sans riposte |
| Cavalier | 2 | 5 | Saute l'avant ennemi et peut attaquer l'arrière |
| Pion | 0 | 2 | S'il élimine une pièce, sa Force passe à 6 |

Une pièce posée à l'avant peut attaquer une pièce adverse ; à l'arrière, elle est à l'abri. Une pièce éliminée manque à la manche suivante, puis revient. Les règles complètes sont dans le menu du jeu. Le jeu se joue sur Mac contre l'ordinateur.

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

Mesurer l'équilibre : 300 matchs au niveau Difficile (2), avec l'effet de chaque type retiré et le poids de celui qui commence :

```sh
godot --headless -s res://tests/balance.gd -- 300 2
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

- `scripts/core/` : règles, pièces et adversaire, sans affichage. Équilibrer une pièce (coût, Force, texte) : `card_db.gd`. Équilibrer
  l'économie et les chronos : constantes de `match_state.gd`.
- Les pouvoirs sont dans `match_state.gd` : `charges` (Fou), `reach` (Tour et Cavalier), `attack` (Dame), `_fight` (Pion) et `power_of` (Roi).
- `play()` pose la pièce, puis `attack()` désigne sa cible ou renonce (0). `RIPOSTE` règle la riposte.
- L'ordinateur (`ai_player.gd`) imagine plusieurs fins de manche sur des copies du match et garde le coup qui gagne le plus souvent. `thought` règle
  le nombre de fins imaginées, `noise` et `mistakes` ses erreurs. Il ne regarde jamais la main du joueur.
- `scripts/core/heroes.gd` : les 40 héros dont le logo sert d'apparence aux joueurs et aux adversaires du parcours. Ils ne sont plus des cartes.
- `scripts/core/challenges.gd` : les défis. `scripts/core/journey.gd` : les adversaires du parcours. `scripts/ui/coach.gd` : les conseils du match guidé.
- `scripts/core/progress.gd` : difficulté et style choisis, apparence, chrono, résultats, statistiques, défis, expérience et volumes, conservés d'un match à l'autre.
- Ajouter une récompense : son niveau et son nom sont dans `scripts/core/rewards.gd`, son dessin dans `scripts/ui/reward_art.gd`.
- `scripts/ui/` : écrans et animations. La charte (couleurs, polices, décors) est dans `style.gd`, les effets dans `fx.gd`.
  Les règles avancent tout de suite ; `main.gd` joue ensuite l'animation, puis redessine l'écran.
- `assets/` : logos, sons et polices sous licence libre OFL.
- `scripts/ui/sound.gd` : bruitages et musique. Les sons de `assets/sons/` sont calculés par `python3 art/sons/composer.py [noms]`
  (avec numpy et ffmpeg), donc sans licence à suivre.
- `assets/scenes/` : l'illustration de chaque carte, un SVG de 242 × 162 en aplats de couleur par pièce et par camp (`dame_alliance.svg`, `dame_ombre.svg`).
  Pour en changer une, il suffit de remplacer son fichier, avec le sujet au centre : les listes n'en montrent que le milieu.
- `assets/logos/` : les logos que les joueurs choisissent comme apparence, un logo SVG par héros, plus un par pièce (`piece_…`) pour le menu et la fin de manche. Une seule couleur (blanc), sans contour ; ce qui est noir dans un masque est un trou,
  où se voit la couleur du camp. Pour en changer un, il suffit de modifier ou de remplacer son fichier (repère de 100 × 100). Pour un nouveau logo, cocher
  Mipmaps > Generate dans l'onglet Importer de Godot.

## Charte graphique

Bleu ciel pour l'Alliance, rose vif et nuit violette pour l'Ombre, jaune pour ce que le joueur peut faire.
Les cartes ont leur propre style, heroic fantasy épuré (`card_view.gd`) : parchemin, filet doré, bande bleu nuit pour l'Alliance ou bordeaux pour l'Ombre,
noms et chiffres en Alegreya, effets en Alegreya Sans.
Ailleurs, titres et chiffres en Kanit italique, textes en M PLUS Rounded, mots japonais en décor en Dela Gothic One.
