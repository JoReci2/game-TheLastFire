class_name PlayerState
extends RefCounted
## Ce que possède un joueur pendant un match.

var embers := 0
var wins := 0
var loss_streak := 0
var deck_id := ""              ## "alliance" ou "ombre"
var deck: Array[String] = []
var removed: Array[String] = [] ## cartes retirées de ce deck par l'adversaire
var has_banned := false
var kept: Array[String] = []   ## cartes gardées de la manche précédente
var offer: Array[String] = []  ## cartes proposées à l'achat
var hand: Array[String] = []
var has_bought := false
var passed := false
var spent := 0                 ## braises dépensées cette manche
var bought := 0                ## nombre de cartes achetées cette manche
var kills := 0
var spies := 0
var trades := 0
var thefts := 0
var seeds := 0
