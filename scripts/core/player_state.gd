class_name PlayerState
extends RefCounted
## Ce que possède un joueur pendant un match.
## Une carte en main ou gardée est un {"id": String}, avec parfois "kept" (gardée d'une manche à l'autre), "bonus" (Force
## gagnée en main) et "seen" (révélée à l'adversaire).

var embers := 0
var wins := 0
var loss_streak := 0
var deck_id := ""              ## "alliance" ou "ombre"
var deck: Array[String] = []
var removed: Array[String] = [] ## cartes retirées de ce deck par l'adversaire
var has_banned := false
var kept: Array[Dictionary] = []  ## cartes gardées de la manche précédente
var spare: Array[Dictionary] = [] ## cartes non jouées qui n'ont pas trouvé place parmi les cartes gardées
var returned := 0              ## premières cartes gardées revenues seules (Baba Yaga), qu'on ne peut pas échanger
var offer: Array[String] = []     ## cartes proposées à l'achat
var hand: Array[Dictionary] = []
var discard: Array[String] = []   ## héros joués aux manches précédentes, éliminés ou défaussés
var has_bought := false
var passed := false
var spent := 0                 ## braises dépensées cette manche
var kills := 0                 ## cartes adverses éliminées dans la manche
var fallen: Array[String] = []    ## ses cartes éliminées dans la manche
var hunted := 0                ## cartes adverses éliminées dans le match
var silenced := false          ## Fantôme : la prochaine carte jouée n'aura pas d'effet
var scared := 0                ## Cavalier sans tête : nombre de cartes à venir qui n'osent pas attaquer


func copy() -> PlayerState:
	var p := PlayerState.new()
	for key: String in ["embers", "wins", "loss_streak", "deck_id", "has_banned", "has_bought", "passed", "spent", "kills",
			"silenced", "scared"]:
		p.set(key, get(key))
	p.deck = deck.duplicate()
	p.hand = hand.duplicate(true)
	p.kept = kept.duplicate(true)
	p.discard = discard.duplicate()
	return p
