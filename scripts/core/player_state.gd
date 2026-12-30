class_name PlayerState
extends RefCounted
## Ce que possède un joueur pendant un match.
## Une carte en main ou gardée est un {"id": String}, avec parfois "kept" (gardée d'une manche à l'autre), "bonus" (Force
## gagnée ou perdue en main), "seen" (révélée à l'adversaire) et "blocked" (injouable cette manche).

var embers := 0
var wins := 0
var loss_streak := 0
var deck_id := ""              ## "alliance" ou "ombre"
var deck: Array[String] = []
var removed: Array[String] = [] ## cartes retirées de ce deck par l'adversaire
var has_banned := false
var kept: Array[Dictionary] = []  ## cartes gardées de la manche précédente
var offer: Array[String] = []     ## cartes proposées à l'achat
var hand: Array[Dictionary] = []
var discard: Array[String] = []   ## héros joués aux manches précédentes, éliminés ou défaussés
var has_bought := false
var passed := false
var spent := 0                 ## braises dépensées cette manche
var kills := 0
var must_play := false         ## Merlin : interdit de passer
var silenced := false          ## Fantôme : la prochaine carte jouée n'aura pas d'effet
var cursed := false            ## Moriarty : la prochaine carte jouée perd 3
var traitor := -1              ## Silver, qui change de camp si le joueur passe maintenant


func copy() -> PlayerState:
	var p := PlayerState.new()
	for key: String in ["embers", "wins", "loss_streak", "deck_id", "has_banned", "has_bought", "passed", "spent", "kills",
			"must_play", "silenced", "cursed", "traitor"]:
		p.set(key, get(key))
	p.deck = deck.duplicate()
	p.hand = hand.duplicate(true)
	p.kept = kept.duplicate(true)
	p.discard = discard.duplicate()
	return p
