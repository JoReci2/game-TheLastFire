class_name PlayerState
extends RefCounted
## Ce que possède un joueur pendant un match.
## Une carte en main ou gardée est un {"id": String}, avec parfois "kept" (gardée d'une manche à l'autre).

var embers := 0
var wins := 0
var loss_streak := 0
var deck_id := ""              ## "alliance" ou "ombre"
var removed := ""              ## type de pièce retiré par l'adversaire pour tout le match, ou ""
var has_banned := false
var captured: Array[String] = []  ## pièces éliminées à la manche d'avant, absentes de celle-ci
var kept: Array[Dictionary] = []  ## cartes gardées de la manche précédente
var spare: Array[Dictionary] = [] ## cartes non jouées qui n'ont pas trouvé place parmi les cartes gardées
var carried := 0               ## nombre de cartes gardées au début de la manche, que l'adversaire connaît
var offer: Array[String] = []     ## pièces qu'on peut acheter cette manche
var hand: Array[Dictionary] = []
var has_bought := false
var passed := false
var spent := 0                 ## braises dépensées cette manche
var kills := 0                 ## pièces adverses éliminées dans la manche
var fallen: Array[String] = []    ## ses pièces éliminées dans la manche
var hunted := 0                ## pièces adverses éliminées dans le match


## Copie de ce qui sert à finir la manche en cours.
func copy() -> PlayerState:
	var p := PlayerState.new()
	p.spent = spent
	p.kills = kills
	p.passed = passed
	p.hand = hand.duplicate()  # les cartes elles-mêmes ne changent jamais
	return p
