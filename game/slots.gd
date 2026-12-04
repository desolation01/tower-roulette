extends RefCounted
## A spin buys the whole board. Only the start of a contiguous run pays in each direction.
const SIZE := 3
enum Symbol { COIN, RUBY, BELL, CLOVER, CROWN, BALLISTA, FROST, HORN, WASP }
const SYMBOLS := ["Coin","Ruby","Bell","Clover","Crown","Ballista","Frost","War horn","Frenzy wasp"]
# Eight equally weighted stops per common symbol, four crowns and one of each enemy.
const LINE_PAY := [4,4,3,4,25,3,3,3,3]
const JACKPOT := 25
const CACHE_PAY := 3
const CACHE_COINS := 3
const DURATION := 3.4
const DIRECTIONS := [Vector2i.RIGHT,Vector2i.DOWN,Vector2i(1,1),Vector2i(-1,1)]

var active := false
var has_result := false
var jackpot := false
var paid_pairs := 0
var coin_cache := false
var stake := 0
var last_return := 0.0
var elapsed := 0.0
var board := PackedInt32Array()
var wins: Array[Dictionary] = []
var applied_effects: Dictionary[int,String] = {}
var effects: PackedStringArray:
	get: return PackedStringArray(applied_effects.values())
var strips: Array[PackedInt32Array] = []

func _init() -> void:
	board.resize(SIZE*SIZE)
	for y in SIZE:
		for x in SIZE:
			board[y*SIZE+x] = (x+2*y) % 7

func start(amount:int, rng:RandomNumberGenerator) -> void:
	stake = amount
	active = true
	has_result = false
	jackpot = false
	paid_pairs = 0
	coin_cache = false
	elapsed = 0.0
	last_return = 0
	wins.clear()
	applied_effects.clear()
	strips.clear()
	for x in SIZE:
		var strip := PackedInt32Array()
		for y in SIZE:
			strip.append(board[y*SIZE+x])
		for i in range(9+x):
			strip.append(_roll(rng))
		for y in SIZE:
			var symbol := _roll(rng)
			board[y*SIZE+x] = symbol
			strip.append(symbol)
		strips.append(strip)

func _roll(rng: RandomNumberGenerator) -> int:
	var stop := rng.randi_range(0,53)
	if stop < 32: return stop / 8
	if stop < 36: return Symbol.CROWN
	if stop < 44: return Symbol.BALLISTA
	if stop < 52: return Symbol.FROST
	return Symbol.HORN if stop == 52 else Symbol.WASP

func stop_time(reel:int) -> float:
	return lerpf(1.48,DURATION,float(reel)/(SIZE-1))

func reel_position(reel:int) -> float:
	if strips.is_empty():
		return 0.0
	var progress := minf(1.0,elapsed/stop_time(reel))
	return (strips[reel].size()-SIZE)*(1.0-pow(1.0-progress,1.65))

func tick(delta:float) -> float:
	if not active or delta <= 0:
		return 0
	elapsed = minf(DURATION,elapsed+delta)
	if elapsed < DURATION-0.000001:
		return 0
	elapsed = DURATION
	active = false
	has_result = true
	_score_board()
	return last_return

func _winning_lines() -> Array[Dictionary]:
	var lines: Array[Dictionary] = []
	var bounds := Rect2i(0,0,SIZE,SIZE)
	for y in SIZE:
		for x in SIZE:
			var start_cell := Vector2i(x,y)
			var symbol := board[y*SIZE+x]
			for direction:Vector2i in DIRECTIONS:
				var previous := start_cell-direction
				if bounds.has_point(previous) and board[previous.y*SIZE+previous.x] == symbol:
					continue
				var cursor := start_cell+direction
				var length := 1
				while bounds.has_point(cursor) and board[cursor.y*SIZE+cursor.x] == symbol:
					length += 1
					cursor += direction
				if length == SIZE:
					var prize:int = LINE_PAY[symbol]
					lines.append({"start":start_cell,"direction":direction,"length":length,"symbol":symbol,"multiplier":prize})
	return lines

static func line_location(line: Dictionary) -> String:
	var start: Vector2i = line.start
	var direction: Vector2i = line.direction
	if direction == Vector2i.RIGHT:
		return ["Top row", "Middle row", "Bottom row"][start.y]
	if direction == Vector2i.DOWN:
		return ["Left column", "Center column", "Right column"][start.x]
	return "Falling diagonal" if direction.x > 0 else "Rising diagonal"

func _score_board() -> void:
	wins = _winning_lines()
	var multiplier := 0
	for line in wins:
		multiplier += int(line.multiplier)
		jackpot = jackpot or line.symbol == Symbol.CROWN
	coin_cache = wins.is_empty() and board.count(Symbol.COIN) >= CACHE_COINS
	paid_pairs = 0
	last_return = stake * (CACHE_PAY if coin_cache else multiplier)
	if wins.is_empty() and not coin_cache:
		paid_pairs = _count_paying_pairs()
		if paid_pairs == 2:
			last_return = stake * 12 / 10.0
		elif paid_pairs == 1:
			last_return = stake * 1.5

## On a three-reel board each row can contribute at most one disjoint pair.
func _count_paying_pairs() -> int:
	var paired_rows := 0
	for row in SIZE:
		var first := row*SIZE
		if board[first] == board[first+1] or board[first+1] == board[first+2]:
			paired_rows += 1
			if paired_rows == 2:
				return 2
	# The center payline is the only qualifying row for a lone pair.
	var center := SIZE + 1
	return 1 if board[center-1] == board[center] or board[center] == board[center+1] else 0

func result_title() -> String:
	if paid_pairs == 2:
		return "TWO HORIZONTAL PAIRS"
	if paid_pairs == 1:
		return "MIDDLE ROW PAIR"
	if coin_cache:
		return "COIN CACHE"
	if jackpot:
		return "CROWN JACKPOT"
	if wins.size() == 1:
		var winner := wins[0]
		return "%d × %s" % [winner.length, SYMBOLS[winner.symbol].to_upper()]
	return "%d WINNING LINES" % wins.size()
