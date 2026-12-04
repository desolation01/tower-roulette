extends RefCounted
## One player against a dealer who stands on all 17s. Card IDs are suit * 13 + rank.
const RANKS := ["A","2","3","4","5","6","7","8","9","10","J","Q","K"]
const SUITS := ["♠","♥","♦","♣"]

var phase := "idle"
var player: Array[int] = []
var dealer: Array[int] = []
var stake := 0
var returned_halves := 0
var result := ""
var _deck: Array[int] = []


static func card_label(card: int) -> String:
	return RANKS[card % 13] + SUITS[card / 13]


static func total(cards: Array) -> int:
	var value := 0
	var has_ace := false
	for card: int in cards:
		var rank := card % 13 + 1
		value += mini(rank,10)
		if rank == 1:
			has_ace = true
	if has_ace and value <= 11:
		value += 10
	return value


func deal(amount: int, rng: RandomNumberGenerator) -> void:
	player.clear()
	dealer.clear()
	stake = amount
	returned_halves = 0
	result = ""
	phase = "player"
	_deck.assign(range(52))
	for i in range(51,0,-1):
		var j := rng.randi_range(0,i)
		var previous := _deck[i]
		_deck[i] = _deck[j]
		_deck[j] = previous
	for i in 2:
		player.append(_deck.pop_back())
		dealer.append(_deck.pop_back())
	var natural := total(player) == 21
	var dealer_natural := total(dealer) == 21
	if natural and dealer_natural:
		_finish("Push",2)
	elif natural:
		_finish("Blackjack!",5)
	elif dealer_natural:
		_finish("Dealer blackjack",0)


func hit(doubled: bool = false) -> void:
	player.append(_deck.pop_back())
	var score := total(player)
	if score > 21:
		_finish("Bust",0)
	elif score == 21 or doubled:
		stand()


func stand() -> void:
	while total(dealer) < 17:
		dealer.append(_deck.pop_back())
	var house := total(dealer)
	var score := total(player)
	if house > 21 or score > house:
		_finish("You win",4)
	elif house == score:
		_finish("Push",2)
	else:
		_finish("Dealer wins",0)


func _finish(outcome: String, halves_per_gold: int) -> void:
	phase = "settled"
	result = outcome
	returned_halves = stake * halves_per_gold
