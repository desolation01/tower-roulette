extends RefCounted
## European wheel, clockwise from the green zero. Returns include the stake.
const ORDER: Array[int] = [0,32,15,19,4,21,2,25,17,34,6,27,13,36,11,30,8,23,10,5,24,16,33,1,20,14,31,9,22,18,29,7,28,12,35,3,26]
const OUTSIDE := ["odd","even","black","red","low","high"]

static func color_of(n: int) -> String:
	if n == 0: return "green"
	return "red" if ORDER.find(n) % 2 == 1 else "black"

static func matches(kind: String, _pick: int, landed: int) -> bool:
	if landed < 1 or landed > 36: return false
	match kind:
		"odd": return landed % 2 == 1
		"even": return landed % 2 == 0
		"low": return landed <= 18
		"high": return landed >= 19
		"black","red": return kind == color_of(landed)
	return false

static func return_multiplier(kind: String) -> int:
	return 2 if kind in OUTSIDE else 0

## Gross return on a pocket, including the stake on every winning chip.
static func pocket_return(ticket: Array, pocket: int) -> int:
	var payout := 0
	for bet in ticket:
		if matches(bet.kind,0,pocket):
			payout += int(bet.amount) * return_multiplier(bet.kind)
	return payout

static func _bet_label(kind: String) -> String:
	match kind:
		"low": return "1–18"
		"high": return "19–36"
	return kind.capitalize()

## Group identical chips once. Within the winners and losers, first placement determines order.
static func ticket_breakdown(ticket: Array, pocket: int) -> Array[Dictionary]:
	var groups := {}
	for bet in ticket:
		var kind: String = bet.kind
		if kind not in OUTSIDE: continue
		if not groups.has(kind):
			groups[kind] = {"kind":kind, "pick":0, "label":_bet_label(kind),
				"stake":0, "multiplier":return_multiplier(kind), "returned":0}
		groups[kind].stake += int(bet.amount)
	var winners: Array[Dictionary] = []
	var losers: Array[Dictionary] = []
	for row: Dictionary in groups.values():
		row.returned = int(row.stake) * int(row.multiplier) if matches(row.kind,0,pocket) else 0
		if row.returned > 0:
			winners.append(row)
		else:
			losers.append(row)
	winners.append_array(losers)
	return winners

static func ticket_returns(ticket: Array) -> PackedInt64Array:
	var payouts := PackedInt64Array()
	payouts.resize(37)
	for pocket in payouts.size():
		payouts[pocket] = pocket_return(ticket, pocket)
	return payouts

## Counts pockets that turn a profit, break even, or lose gold on the entire ticket.
static func net_counts(payouts: PackedInt64Array, stake: int) -> PackedInt32Array:
	var counts := PackedInt32Array([0,0,0])
	for payout in payouts:
		if payout > stake:
			counts[0] += 1
		elif payout == stake:
			counts[1] += 1
		else:
			counts[2] += 1
	return counts

static func total(ticket: Array) -> int:
	var sum := 0
	for entry in ticket: sum += int(entry.amount)
	return sum
