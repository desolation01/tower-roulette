extends RefCounted
## The complete siege simulation. Positions and ranges use battlefield pixels.

signal slot_hazards_triggered(horn: bool, wasp: bool)
signal mortar_landed
signal bolt_contact(point: Vector2, axis: Vector2)
signal gate_health_changed(amount: int)
signal gate_breached(report: Dictionary)
signal shield_broken(point: Vector2)
signal queen_entered(lane: int, entrance: Vector2)
signal queen_defeated(point: Vector2, lane: int)
signal raiders_mended(source: Dictionary, recipients: Array[Dictionary])
signal frost_resisted(enemy: Dictionary)
signal cinderheart_revived(point: Vector2)

const Roulette := preload("res://game/roulette.gd")
const Arsenal := preload("res://game/arsenal.gd")
const MAX_HP := 12
const BREACH_HISTORY_LIMIT := 3
const MAX_LEVEL := 5
const SEAL_INTERVAL := 8
const CLEAN_DEFENSE_GOLD := 2
const REPAIR_COST := 3
const REPAIR_HP := 4
const SPIN_TIME := 5.0
const SHOT_LIFE := 0.19
const BOLT_SPEED := 400.0
const BOLT_HIT_RADIUS := 6.0
const BONUS_SHOT_DELAY := 0.12
const HORN_SCOUTS := 3
const FRENZY_SECONDS := 8.0
const FRENZY_BONUS := 0.35
const STARTING_BRASS := 32
const MAP_SIZE := Vector2(1120, 700)
const KEEP := Vector2(560, 258)
const WEST_PATH: Array[Vector2] = [
	Vector2(-12, 119), Vector2(98, 119), Vector2(130, 87), Vector2(220, 87),
	Vector2(249, 116), Vector2(249, 168), Vector2(220, 197), Vector2(116, 197),
	Vector2(87, 226), Vector2(87, 267), Vector2(116, 296), Vector2(222, 296),
	Vector2(257, 331), Vector2(257, 372), Vector2(220, 409), Vector2(120, 409),
	Vector2(91, 438), Vector2(91, 473), Vector2(121, 503), Vector2(180, 503),
	Vector2(213, 536), Vector2(213, 571), Vector2(181, 603), Vector2(129, 603),
	Vector2(112, 620), Vector2(112, 639), Vector2(132, 659), Vector2(291, 659),
	Vector2(332, 618), Vector2(332, 552), Vector2(370, 514), Vector2(370, 437),
	Vector2(400, 407), Vector2(425, 407), Vector2(461, 443), Vector2(461, 477),
	Vector2(497, 513), Vector2(532, 513), Vector2(560, 485), Vector2(560, 427),
	Vector2(560, 338)
]
const EAST_PATH: Array[Vector2] = [
	Vector2(1132, 86), Vector2(1045, 86), Vector2(1007, 124), Vector2(1007, 171),
	Vector2(966, 212), Vector2(884, 212), Vector2(855, 183), Vector2(855, 142),
	Vector2(826, 113), Vector2(774, 113), Vector2(742, 145), Vector2(742, 239),
	Vector2(781, 278), Vector2(964, 278), Vector2(1007, 321), Vector2(1007, 396),
	Vector2(969, 434), Vector2(843, 434), Vector2(813, 404), Vector2(813, 374),
	Vector2(783, 344), Vector2(719, 344), Vector2(689, 374), Vector2(689, 473),
	Vector2(734, 518), Vector2(839, 518), Vector2(870, 549), Vector2(870, 574),
	Vector2(838, 606), Vector2(684, 606), Vector2(646, 568), Vector2(646, 487),
	Vector2(615, 456), Vector2(589, 456), Vector2(560, 427), Vector2(560, 338)
]
# Each frontier exposes a longer suffix of the permanent roads. A negative start closes that lane.
const FRONTIERS := [
	{"wave":1, "name":"Gate meadow", "bounds":Rect2(288,155,544,340), "west":38, "east":-1},
	{"wave":3, "name":"Western switchbacks", "bounds":Rect2(212,142,736,460), "west":29, "east":-1},
	{"wave":5, "name":"East pass", "bounds":Rect2(100,86,960,600), "west":27, "east":31},
	{"wave":8, "name":"River crossings", "bounds":Rect2(32,32,1056,660), "west":15, "east":16},
	{"wave":12, "name":"Citadel valley", "bounds":Rect2(0,0,1120,700), "west":0, "east":0}
]
var frontier := 0
var west_road: Array[Vector2] = []
var east_road: Array[Vector2] = []

func _open_frontier(index: int) -> void:
	frontier = index
	var district: Dictionary = FRONTIERS[index]
	west_road = WEST_PATH.slice(district.west)
	east_road.clear()
	if district.east >= 0:
		east_road = EAST_PATH.slice(district.east)
	_route_lengths.assign([_route_length(west_road), _route_length(east_road)])

func map_bounds() -> Rect2:
	return FRONTIERS[frontier].bounds

const RIVER: Array[Vector2] = [
	Vector2(184, -15), Vector2(172, 47), Vector2(176, 99), Vector2(161, 151),
	Vector2(167, 199), Vector2(192, 248), Vector2(188, 302), Vector2(173, 354),
	Vector2(177, 407), Vector2(159, 456), Vector2(153, 505), Vector2(139, 548),
	Vector2(151, 604), Vector2(165, 661), Vector2(158, 715)
]
const VILLAGES := [
	Rect2(282, 135, 35, 26),
	Rect2(281, 444, 35, 26),
	Rect2(478, 564, 35, 26),
	Rect2(903, 356, 35, 26),
	Rect2(917, 161, 35, 26),
	Rect2(72, 553, 35, 26),
	Rect2(645, 76, 35, 26),
	Rect2(161, 226, 37, 27), # Watermill
	Rect2(1031, 345, 46, 27), # Quarry
	Rect2(480, 569, 56, 35), # Southern market
]
var positions: Array[Vector2] = []
var tower_ids: Array[int] = []
var _next_tower_id := 0
var _wave_tower_rows: Dictionary[int, Dictionary] = {}
var invested: Array[int] = []
var damage_dealt: Array[int] = []
var kill_counts: Array[int] = []
var gold_tenths := 0
var score := 0
var tower_vouchers: Array[int] = [0,0,0,0,0,0]
var horn_pending := 0
var horn_total := 0
var frenzy_left := 0.0
var lanes: Array[int] = []
const Raids := preload("res://game/raids.gd")
const ACTIVE_LIMIT := 96
var wave_size := 0
var wave_total := 0
var wave_mix := ""
var spawn_interval := 0.8

func _prepare_wave() -> void:
	_wave_clock = 0.0
	_queued_shells.clear()
	_beam_focus.clear()
	_dart_streak.clear()
	_followups.clear()
	_wave_defeated = 0
	wave_escaped = 0
	_wave_tower_rows.clear()
	for i in tower_ids.size():
		_start_tower_record(tower_ids[i], towers[i], positions[i], levels[i])
	horn_total = 0
	horn_pending = 0
	wave_size = Raids.wave_size(wave)
	wave_total = wave_size
	remaining = wave_size
	wave_mix = Raids.mix_for(wave)
	spawn_interval = 0.17 + 0.63 / (1.0 + 0.15*(wave-1))
	_spawn_index = 0
	_spawn_clock = 0.0


func _start_tower_record(id: int, kind: int, point: Vector2, rank: int, sold: bool = false) -> void:
	_wave_tower_rows[id] = {
		"id": id, "kind": kind, "position": point, "rank": rank, "sold": sold,
		"shots": 0, "damage": 0, "kills": 0, "slow_seconds": 0.0,
	}


func wave_towers() -> Array[Dictionary]:
	var snapshot: Array[Dictionary] = []
	var ids := _wave_tower_rows.keys()
	ids.sort()
	for id: int in ids:
		snapshot.append(_wave_tower_rows[id].duplicate())
	return snapshot


func enemy_counts(for_wave: int = -1) -> Dictionary:
	var number := wave if for_wave < 0 else for_wave
	var total := Raids.wave_size(number)
	var mix := Raids.mix_for(number).to_lower()
	var counts := {}
	for key in Raids.TYPES:
		counts[key] = total / mix.length() * mix.count(key)
	for i in range(total % mix.length()):
		counts[mix[i]] += 1
	if number % 8 == 0:
		counts[mix[(total/2) % mix.length()]] -= 1
		counts.b += 1
	if number == wave:
		counts.s += horn_total
	return counts


## The closest living raider on each road, ordered west then east. Distances follow the road to the gate.
func leading_raiders() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if enemies.is_empty():
		return result
	for lane in 2:
		var road := west_road if lane == 0 else east_road
		if road.is_empty():
			continue
		var to_gate := PackedFloat64Array()
		to_gate.resize(road.size())
		for i in range(road.size()-2, -1, -1):
			to_gate[i] = road[i].distance_to(road[i+1]) + to_gate[i+1]
		var leader: Dictionary = {}
		var closest := INF
		for enemy in enemies:
			if enemy.lane != lane or enemy.hp <= 0 or enemy.segment >= road.size():
				continue
			var segment := int(enemy.segment)
			var distance := road[segment].distance_to(enemy.pos) + to_gate[segment]
			if distance < closest or (distance == closest and enemy.id < leader.id):
				leader = enemy
				closest = distance
		if not leader.is_empty():
			result.append({"lane": lane, "kind": leader.kind, "name": leader.display_name,
				"distance_left": closest, "leak": leader.leak, "id": leader.id})
	return result


## Entrance order only. A full field holds these raiders in place until space opens.
func upcoming_raiders(for_wave: int = -1, limit: int = 4) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var number := wave if for_wave == -1 else for_wave
	if phase == "lost" or number < wave or limit <= 0:
		return result
	var current := number == wave
	var index := _spawn_index if current else 0
	var pending := horn_pending if current else 0
	var horn_index := horn_total - pending if current else 0
	var total := wave_size if current else Raids.wave_size(number)
	var mix := wave_mix if current else Raids.mix_for(number)
	var east_open := not east_road.is_empty()
	if not current:
		for district: Dictionary in FRONTIERS:
			if district.wave > number:
				break
			east_open = district.east >= 0
	for i in mini(limit, pending + total - index):
		var horn := i < pending
		var mark := _scheduled_mark(mix, index, number, total, horn_index + i if horn else -1)
		var stats: Array = Raids.TYPES[mark.to_lower()]
		result.append({"kind": stats[0], "name": stats[4], "lane": _lane_for_mark(mark, east_open), "horn": horn})
		if not horn:
			index += 1
	return result


static func _scheduled_mark(mix: String, index: int, number: int, total: int, horn_index: int) -> String:
	if horn_index >= 0:
		return "s" if horn_index % 2 == 0 else "S"
	return Raids.mark_at(mix, index, number, total)


static func _lane_for_mark(mark: String, east_open: bool) -> int:
	return 1 if east_open and mark != mark.to_lower() else 0


static func path_distance(point:Vector2, path:Array[Vector2]) -> float:
	var best := INF
	for i in range(1,path.size()):
		best = minf(best,point.distance_squared_to(Geometry2D.get_closest_point_to_segment(point,path[i-1],path[i])))
	return sqrt(best)

## Independent line pairs, ordered from the road entrance toward the gate.
static func covered_segments(point: Vector2, reach: float, path: Array[Vector2]) -> PackedVector2Array:
	var covered := PackedVector2Array()
	if reach <= 0.0:
		return covered
	for i in range(1, path.size()):
		var start := path[i - 1]
		var end := path[i]
		var edge := end - start
		var length_sq := edge.x * edge.x + edge.y * edge.y
		if length_sq == 0.0:
			continue
		var offset := point - start
		var cross := edge.x * offset.y - edge.y * offset.x
		var scaled_radius_sq := reach * reach * length_sq
		var chord_sq := scaled_radius_sq - cross * cross
		# Exclude single-point tangencies, including floating-point roundoff.
		if chord_sq <= scaled_radius_sq * 1e-14:
			continue
		var middle := (edge.x * offset.x + edge.y * offset.y) / length_sq
		var half_chord := sqrt(chord_sq) / length_sq
		var enter := maxf(0.0, middle - half_chord)
		var leave := minf(1.0, middle + half_chord)
		if enter < leave:
			var first := start.lerp(end, enter)
			var last := start.lerp(end, leave)
			if first != last:
				covered.append(first)
				covered.append(last)
	return covered

func site_lane(point:Vector2) -> int:
	if bridge_unlocked and path_distance(point,RIVER) < 20: return -1
	return 0 if east_road.is_empty() or path_distance(point,west_road) <= path_distance(point,east_road) else 1

func placement_issue(point:Vector2, kind:int, reserved:int=0) -> String:
	if not can_manage(): return "The siege has ended."
	if kind < 0 or kind >= Arsenal.NAMES.size(): return "Choose a tower."
	if not map_bounds().grow(-12).has_point(point): return "Build inside the open frontier."
	if point.distance_to(KEEP) < 105: return "Keep the citadel and moat clear."
	if minf(path_distance(point,west_road),path_distance(point,east_road)) < 17: return "Leave the road open."
	if minf(path_distance(point,WEST_PATH),path_distance(point,EAST_PATH)) < 17: return "Reserved for a future road."
	if not bridge_unlocked and path_distance(point,RIVER) < 20: return "River construction needs bridgeworks."
	for village:Rect2 in VILLAGES:
		if village.grow(9).has_point(point): return "Leave buildings clear."
	for i in positions.size():
		var spacing: float = Arsenal.FOOTPRINT[kind] + Arsenal.FOOTPRINT[towers[i]]
		if point.distance_squared_to(positions[i]) < spacing * spacing:
			return "Too close to " + Arsenal.NAMES[towers[i]] + "."
	if brass - reserved < build_price(kind): return "Not enough available gold."
	return ""

func build_price(kind:int) -> int:
	return 0 if tower_vouchers[kind] > 0 else tower_price(kind)

# Every 5 waves, building and upgrading each cost 10 gold more.
func price_rise() -> int:
	return (wave-1)/5*10

func tower_price(kind:int) -> int:
	return Arsenal.COST[kind] + price_rise()


func place_tower(point:Vector2, kind:int, reserved:int=0) -> int:
	point = point.round()
	if reserved < 0 or placement_issue(point,kind,reserved) != "": return -1
	var price := build_price(kind)
	brass -= price
	invested.append(price)
	damage_dealt.append(0)
	kill_counts.append(0)
	if tower_vouchers[kind] > 0:
		tower_vouchers[kind] -= 1
	positions.append(point)
	lanes.append(site_lane(point))
	towers.append(kind)
	targeting.append(Target.FIRST)
	levels.append(1)
	_next_tower_id += 1
	tower_ids.append(_next_tower_id)
	_start_tower_record(_next_tower_id, kind, point, 1)
	_cooldowns.append(0.0)
	last_message = "%s built. Choose another tower or send the wave." % Arsenal.NAMES[kind]
	return positions.size()-1

enum Target { FIRST, STRONG, WEAK, MENDER, CHILL }
const TARGET_NAMES := ["First", "Strong", "Weak", "Mender", "Chill"]
var targeting: Array[int] = []
var towers: Array[int] = []
var bets: Array = []
var stake := 0
var boosted_lanes: Array = []
var phase: String = "planning"
var wave: int = 1
var brass: int = STARTING_BRASS
var hp: int = MAX_HP
var breaches: Array[Dictionary] = []
var levels: Array[int] = []
var enemies: Array[Dictionary] = []
var active_queen: Dictionary = {}
var shots: Array[Dictionary] = []
var pocket: int = -1
var won_bet: bool = false
var last_message: String = ""
var remaining: int = 0
var bridge_unlocked: bool = false
var kills: int = 0
var last_wave_result: Dictionary = {}
var _wave_defeated := 0
var wave_escaped := 0
var last_payout: int = 0
var bet_lane: int = 0

const Blackjack := preload("res://game/blackjack.gd")
var blackjack := Blackjack.new()
const Slots := preload("res://game/slots.gd")
var slots := Slots.new()
var _rng := RandomNumberGenerator.new()
var spin_origin := -PI / 2.0
var spin_active := false
var _elapsed_spin: float = 0.0
var _rolled_pocket: int = 0
var _cooldowns: Array[float] = []
var _wave_clock := 0.0
var _followups: Array[Dictionary] = []
var _queued_shells: Array[Dictionary] = []
var _last_mortar_barrel: Dictionary[int, int] = {}
var _beam_focus: Dictionary[int, Dictionary] = {}
var _dart_streak: Dictionary[int, Dictionary] = {}
var _spawn_index: int = 0
var _spawn_clock: float = 0.0
var _route_lengths: Array[float] = []
var _next_enemy_id: int = 0
var _next_shot_id: int = 0
var _foe_points := PackedVector2Array()
var _foe_points_valid := false
## The same raiders as Vector2(x, index), sorted by x, so a tower scans only the slice within its reach.
var _foe_by_x: Array[Vector2] = []
## The longest step any raider took since its previous_pos, which bounds a bolt's x slice.
var _foe_step_max := 0.0
## Each raider's previous_pos (its pos before its first step), in `enemies` order like _foe_points.
var _foe_previous := PackedVector2Array()


func _init() -> void:
	reset()


func reset(bridge: bool = false, rng_seed: int = -1) -> void:
	if rng_seed < 0:
		_rng.randomize()
	else:
		_rng.seed = rng_seed
	slots = Slots.new()
	blackjack = Blackjack.new()
	bridge_unlocked = bridge
	phase = "planning"
	spin_active = false
	wave = 1
	brass = STARTING_BRASS
	hp = MAX_HP
	breaches.clear()
	kills = 0
	last_wave_result = {}
	invested.clear()
	damage_dealt.clear()
	kill_counts.clear()
	gold_tenths = 0
	score = 0
	tower_vouchers.fill(0)
	frenzy_left = 0.0
	positions.clear()
	tower_ids.clear()
	_last_mortar_barrel.clear()
	_next_tower_id = 0
	lanes.clear()
	levels.clear()
	towers.clear()
	targeting.clear()
	bets.clear()
	boosted_lanes.clear()
	stake = 0
	_cooldowns.resize(levels.size())
	_cooldowns.fill(0.0)
	_open_frontier(0)
	enemies.clear()
	_foe_points_valid = false
	active_queen = {}
	shots.clear()
	pocket = -1
	_rolled_pocket = 0
	_elapsed_spin = 0.0
	_spawn_index = 0
	_spawn_clock = 0.0
	_next_enemy_id = 0
	_next_shot_id = 0
	bet_lane = 0
	won_bet = false
	last_payout = 0
	_prepare_wave()
	last_message = "Choose your first tower and place it near a road."


func wave_brief() -> String:
	if frontier + 1 < FRONTIERS.size():
		var next: Dictionary = FRONTIERS[frontier+1]
		if east_road.is_empty() and next.east >= 0:
			return "Defend the west road. A second entrance opens in the east on wave %d." % next.wave
		var approach := "One road to the gate" if east_road.is_empty() else "Two roads to defend"
		return "%s   ·   Wave %d opens %s." % [approach, next.wave, next.name]
	return Raids.brief(wave)


func upgrade_cost(index:int) -> int:
	if index < 0 or index >= levels.size() or levels[index] >= MAX_LEVEL: return 0
	return ceili(Arsenal.COST[towers[index]] * Arsenal.UPGRADE_RATIOS[levels[index]-1]) + price_rise()

func _stat_rank(index: int, ranks_ahead: int) -> int:
	return clampi(levels[index] + maxi(0, ranks_ahead), 1, MAX_LEVEL)

func tower_range(index: int, ranks_ahead: int = 0) -> float:
	return Arsenal.REACH[towers[index]] + (_stat_rank(index, ranks_ahead) - 1) * 5

func tower_damage(index: int, ranks_ahead: int = 0) -> int:
	if towers[index] == 0:
		return Arsenal.DART_POWER[_stat_rank(index,ranks_ahead)-1]
	return roundi(Arsenal.POWER[towers[index]] * (1 + 0.55 * (_stat_rank(index, ranks_ahead) - 1)))

func tower_reload(index: int, ranks_ahead: int = 0) -> float:
	if towers[index] == 3:
		return Arsenal.MORTAR_CYCLE[_stat_rank(index,ranks_ahead)-1]
	if towers[index] == 0:
		return Arsenal.DART_CADENCE[_stat_rank(index,ranks_ahead)-1]
	return Arsenal.RELOAD[towers[index]] * pow(0.86, _stat_rank(index, ranks_ahead) - 1)

func upgrade(index:int, reserved:int=0) -> bool:
	var cost := upgrade_cost(index)
	if cost <= 0 or not can_manage() or reserved < 0 or brass - reserved < cost: return false
	brass -= cost
	invested[index] += cost
	levels[index] += 1
	_wave_tower_rows[tower_ids[index]].rank = levels[index]
	last_message = "%s upgraded to rank %d." % [Arsenal.NAMES[towers[index]],levels[index]]
	return true

func _credit_tenths(amount: int) -> void:
	var total := gold_tenths+amount
	brass += total/10
	gold_tenths = total%10

func gold_text(whole: int) -> String:
	return str(whole) + (".%d" % gold_tenths if gold_tenths else "")

func gold_shortfall_text(cost: int, available: int) -> String:
	if available >= cost:
		return "0"
	var shortfall := cost - available
	return "%d.%d" % [shortfall-1,10-gold_tenths] if gold_tenths else str(shortfall)


func sale_price_text(index: int) -> String:
	return str(invested[index] / 2) + (".5" if invested[index] % 2 == 1 else "")


func sell(index: int) -> bool:
	if not can_manage() or index < 0 or index >= positions.size():
		return false
	var name_of_tower: String = Arsenal.NAMES[towers[index]]
	var price := sale_price_text(index)
	# Each unit of invested gold refunds one half-gold piece.
	_credit_tenths(invested[index]*5)
	_wave_tower_rows[tower_ids[index]].sold = true
	_last_mortar_barrel.erase(tower_ids[index])
	tower_ids.remove_at(index)
	positions.remove_at(index)
	towers.remove_at(index)
	targeting.remove_at(index)
	lanes.remove_at(index)
	levels.remove_at(index)
	invested.remove_at(index)
	damage_dealt.remove_at(index)
	kill_counts.remove_at(index)
	_cooldowns.remove_at(index)
	for i in range(_followups.size() - 1, -1, -1):
		var followup := _followups[i]
		if followup.pad == index:
			_followups.remove_at(i)
		elif followup.pad > index:
			followup.pad -= 1
	for shot in shots:
		if shot.pad == index:
			shot.pad = -1
		elif shot.pad > index:
			shot.pad -= 1
	last_message = "%s sold for %s gold." % [name_of_tower, price]
	return true


func _change_gate_health(amount: int) -> int:
	var previous := hp
	hp = clampi(hp + amount,0,MAX_HP)
	var applied := hp - previous
	if applied != 0:
		gate_health_changed.emit(applied)
	return applied

func _breach_gate(enemy: Dictionary) -> void:
	wave_escaped += 1
	if enemy.kind == "boss" or hp <= int(enemy.leak):
		active_queen = {}
	var damage := -_change_gate_health(-int(enemy.leak))
	var fatal := hp == 0
	if fatal:
		phase = "lost"
		last_message = "The gate fell during wave %d." % wave
	var report := {
		"wave": wave, "kind": enemy.kind, "name": enemy.display_name,
		"lane": enemy.lane, "damage": damage, "fatal": fatal,
	}
	if breaches.size() == BREACH_HISTORY_LIMIT:
		breaches.pop_front()
	breaches.append(report)
	gate_breached.emit(report)

func repair() -> bool:
	if not can_manage() or brass < REPAIR_COST or hp >= MAX_HP:
		return false
	brass -= REPAIR_COST
	var restored := _change_gate_health(REPAIR_HP)
	last_message = "The masons restored %d gate health." % restored
	return true


func can_manage() -> bool:
	return phase in ["planning", "combat"]


## Fork the prepared defenses and settled rewards into a private, wager-free battle.
func practice_copy() -> RefCounted:
	if phase != "planning" or spin_active or slots.active:
		return null
	var practice = get_script().new()
	practice.wave = wave
	practice._open_frontier(frontier)
	practice._prepare_wave()
	practice.bridge_unlocked = bridge_unlocked
	practice.positions.assign(positions)
	practice.tower_ids.assign(tower_ids)
	practice._next_tower_id = _next_tower_id
	practice._wave_tower_rows = _wave_tower_rows.duplicate(true)
	practice.lanes.assign(lanes)
	practice.towers.assign(towers)
	practice.levels.assign(levels)
	practice.targeting.assign(targeting)
	practice.invested.assign(invested)
	practice.damage_dealt.assign(damage_dealt)
	practice.kill_counts.assign(kill_counts)
	practice._cooldowns.assign(_cooldowns)
	practice._last_mortar_barrel = _last_mortar_barrel.duplicate()
	practice.hp = hp
	practice.brass = brass
	practice.gold_tenths = gold_tenths
	practice.kills = kills
	practice.score = score
	practice.tower_vouchers.assign(tower_vouchers)
	practice.boosted_lanes.assign(boosted_lanes)
	practice.horn_total = horn_total
	practice.horn_pending = horn_pending
	practice.wave_total = wave_total
	practice.remaining = remaining
	practice.frenzy_left = frenzy_left
	practice._rng.seed = _rng.seed
	practice._rng.state = _rng.state
	practice.start_wave([], 0)
	return practice


func start_wave(ticket: Array, lane: int) -> bool:
	if phase != "planning" or lane not in [0, 1]:
		return false
	if not ticket.is_empty() and not start_spin(ticket, lane):
		return false
	phase = "combat"
	last_message = "The first column is on the move."
	return true


func deal_blackjack(amount: int, reserved: int = 0) -> bool:
	if not can_manage() or blackjack.phase == "player" or reserved < 0 or amount < 1 or amount > brass - reserved:
		return false
	brass -= amount
	blackjack.deal(amount,_rng)
	_pay_finished_hand()
	return true


func clear_blackjack_result() -> bool:
	if blackjack.phase != "settled":
		return false
	blackjack = Blackjack.new()
	return true


func hit_blackjack() -> bool:
	if not can_manage() or blackjack.phase != "player":
		return false
	blackjack.hit()
	_pay_finished_hand()
	return true


func stand_blackjack() -> bool:
	if not can_manage() or blackjack.phase != "player":
		return false
	blackjack.stand()
	_pay_finished_hand()
	return true


func can_double_blackjack(reserved: int = 0) -> bool:
	return can_manage() and blackjack.phase == "player" and blackjack.player.size() == 2 and reserved >= 0 and brass - reserved >= blackjack.stake


func double_blackjack(reserved: int = 0) -> bool:
	if not can_double_blackjack(reserved):
		return false
	brass -= blackjack.stake
	blackjack.stake *= 2
	blackjack.hit(true)
	_pay_finished_hand()
	return true


func _pay_finished_hand() -> void:
	if blackjack.phase == "settled":
		_credit_tenths(blackjack.returned_halves * 5)


func start_slots(amount: int, reserved: int = 0) -> bool:
	if not can_manage() or slots.active or reserved < 0 or amount < 1 or amount > brass - reserved:
		return false
	brass -= amount
	slots.start(amount, _rng)
	return true


func start_spin(ticket: Array, lane: int) -> bool:
	if not can_manage() or spin_active or ticket.is_empty() or lane not in [0, 1]:
		return false
	if lane == 1 and east_road.is_empty():
		return false
	var cost := 0
	for bet in ticket:
		if bet is not Dictionary or bet.get("amount") is not int or bet.amount < 1 or bet.amount > brass - cost:
			return false
		if bet.get("kind") not in Roulette.OUTSIDE:
			return false
		cost += int(bet.amount)
	bets = ticket.duplicate(true)
	stake = cost
	brass -= cost
	bet_lane = lane
	_elapsed_spin = 0.0
	spin_origin = -PI/2 + Roulette.ORDER.find(pocket)*TAU/37 if pocket >= 0 else -PI/2
	_rolled_pocket = _rng.randi_range(0, 36)
	spin_active = true
	pocket = -1
	last_payout = 0
	won_bet = false
	return true


func spin_progress() -> float:
	return clampf(_elapsed_spin / SPIN_TIME, 0.0, 1.0)


func rim_angle() -> float:
	# One full counter-turn; pockets are back at their betting positions before the ball seats.
	return -TAU * smoothstep(0.065, 0.90, spin_progress()) if spin_active else 0.0


func spin_angle(progress: float = -1.0) -> float:
	var p := spin_progress() if progress < 0 else clampf(progress, 0.0, 1.0)
	const WINDUP := 0.065
	const PULL := 0.23
	if p < WINDUP:
		return spin_origin - PULL * smoothstep(0.0, WINDUP, p)
	# Integrate the speed curve so travel stays continuous at launch, cruise and braking.
	var t := (p - WINDUP) / (1.0 - WINDUP)
	const RAMP := 0.16
	const BRAKE := 0.43
	const END_DISTANCE := RAMP * 0.5 + (BRAKE - RAMP) + (1.0 - BRAKE) / 3.0
	var distance: float
	if t < RAMP:
		distance = t * t / (2.0 * RAMP)
	elif t < BRAKE:
		distance = t - RAMP * 0.5
	else:
		var remaining := (1.0 - t) / (1.0 - BRAKE)
		distance = END_DISTANCE - (1.0 - BRAKE) / 3.0 * remaining * remaining * remaining
	var target := -PI/2 + Roulette.ORDER.find(_rolled_pocket)*TAU/37
	var arc := 7 * TAU + fposmod(target - spin_origin, TAU)
	return spin_origin - PULL + (arc + PULL) * distance / END_DISTANCE


func boosted_for_pad(index: int) -> bool:
	if phase != "combat" or boosted_lanes.is_empty() or index < 0 or index >= levels.size():
		return false
	return lanes[index] == -1 or lanes[index] in boosted_lanes


func tick(delta: float, battle_speed: float = 1.0) -> void:
	if delta <= 0.0:
		return
	# Apply a slot result precisely when the last reel locks, even on a long frame.
	var first := minf(delta,slots.DURATION-slots.elapsed) if slots.active else 0.0
	if slots.active:
		_tick_roulette_and_combat(first,battle_speed)
		var award := slots.tick(first)
		_credit_tenths(roundi(award*10))
		if not slots.active and can_manage():
			_apply_slot_board()
	_tick_roulette_and_combat(delta-first,battle_speed)


func _apply_slot_board() -> void:
	var repairs := 0
	var ballistas := 0
	var frost := 0
	for line in slots.wins:
		match int(line.symbol):
			Slots.Symbol.BELL: repairs += 3
			Slots.Symbol.BALLISTA: ballistas += 1
			Slots.Symbol.FROST: frost += 1
	if ballistas > 0:
		tower_vouchers[1] += ballistas
		slots.applied_effects[Slots.Symbol.BALLISTA] = "%d free Ballista" % ballistas
	if frost > 0:
		tower_vouchers[2] += frost
		slots.applied_effects[Slots.Symbol.FROST] = "%d free Frost" % frost
	if repairs > 0:
		var restored := _change_gate_health(repairs)
		slots.applied_effects[Slots.Symbol.BELL] = "+%d gate HP" % restored if restored > 0 else "Gate at full health"
	var horn := slots.board.has(Slots.Symbol.HORN)
	var wasp := slots.board.has(Slots.Symbol.WASP)
	if horn:
		horn_pending += HORN_SCOUTS
		horn_total += HORN_SCOUTS
		wave_total += HORN_SCOUTS
		remaining += HORN_SCOUTS
		slots.applied_effects[Slots.Symbol.HORN] = "+%d enemy scouts" % HORN_SCOUTS
	if wasp:
		frenzy_left = FRENZY_SECONDS
		slots.applied_effects[Slots.Symbol.WASP] = "Enemies %d%% faster for %ds" % [roundi(100 * FRENZY_BONUS), FRENZY_SECONDS]
	if horn or wasp:
		slot_hazards_triggered.emit(horn, wasp)


func _tick_roulette_and_combat(delta:float, battle_speed:float) -> void:
	# Resolve combat up to the exact settlement time before granting bonus fire.
	var spin_step := minf(delta, SPIN_TIME - _elapsed_spin) if spin_active else 0.0
	if spin_active:
		_tick_combat(spin_step * battle_speed)
		_elapsed_spin += spin_step
		if _elapsed_spin >= SPIN_TIME - 0.000001:
			_settle_bet()
	_tick_combat((delta - spin_step) * battle_speed)


func _tick_combat(seconds: float) -> void:
	while seconds > 0.000001 and phase == "combat":
		var step := minf(seconds, 1.0 / 30.0)
		_combat_step(step)
		seconds -= step


func _settle_bet() -> void:
	pocket = _rolled_pocket
	spin_active = false
	last_payout = Roulette.pocket_return(bets, pocket)
	won_bet = last_payout > 0
	if won_bet and bet_lane not in boosted_lanes:
		boosted_lanes.append(bet_lane)
	brass += last_payout
	last_message = "%d %s. Staked %d gold, returned %d." % [pocket, Roulette.color_of(pocket), stake, last_payout]
	if won_bet: last_message += " Bonus fire is active."

func _combat_step(delta: float) -> void:
	_wave_clock += delta
	_spawn_clock = maxf(-delta, _spawn_clock - delta)
	while (horn_pending > 0 or _spawn_index < wave_size) and _spawn_clock <= 0.0 and enemies.size() < ACTIVE_LIMIT:
		var horn := horn_pending > 0
		var mark := _scheduled_mark(wave_mix, _spawn_index, wave, wave_size, horn_total - horn_pending if horn else -1)
		if horn:
			horn_pending -= 1
		else:
			_spawn_index += 1
		_spawn(mark, horn)
		_spawn_clock += spawn_interval
	for i in range(enemies.size() - 1, -1, -1):
		var enemy := enemies[i]
		if _advance(enemy, delta):
			enemies.remove_at(i)
			_foe_points_valid = false
			remaining -= 1
			_breach_gate(enemy)
			if phase == "lost":
				return
	_advance_shots(delta)
	# Follow-ups are enqueued in firing order with a fixed delay. A miss expires here.
	while not _followups.is_empty() and _followups[0].due <= _wave_clock + 0.000001:
		var followup: Dictionary = _followups.pop_front()
		_fire(followup.pad, followup.lane, true)
	for i in levels.size():
		var overshoot := clampf(delta-_cooldowns[i],0.0,delta) if _cooldowns[i] > 0 else 0.0
		_cooldowns[i] = maxf(0.0, _cooldowns[i] - delta)
		if levels[i] == 0 or _cooldowns[i] > 0.000001:
			continue
		if _fire(i):
			_cooldowns[i] = tower_reload(i)
			if towers[i] == 0:
				if levels[i] >= 2 and _dart_streak[tower_ids[i]].hits >= 4:
					_cooldowns[i] *= 0.8
				_cooldowns[i] = maxf(0.0,_cooldowns[i]-overshoot)
			if towers[i] != 3 and boosted_for_pad(i):
				var lane := int(boosted_lanes[0]) if boosted_lanes.size() == 1 else -1
				_followups.append({"pad": i, "lane": lane, "due": _wave_clock + BONUS_SHOT_DELAY})
	frenzy_left = maxf(0.0,frenzy_left-delta)
	if remaining == 0:
		_finish_wave()


func _spawn(mark: String, horn_scout := false) -> void:
	var lane := _lane_for_mark(mark, not east_road.is_empty())
	var path := west_road if lane == 0 else east_road
	var stats: Array = Raids.TYPES[mark.to_lower()]
	var kind: String = stats[0]
	var hit_points := Raids.health(stats[1],wave)
	var speed := float(stats[2]) * (1.0 + 0.35*(wave-1)/(wave+9.0))
	var leak := int(stats[3])
	_next_enemy_id += 1
	_foe_points_valid = false
	enemies.append({
		"id": _next_enemy_id, "pos": path[0], "hp": hit_points, "max_hp": hit_points,
		"kind": kind, "display_name": stats[4], "horn_scout": horn_scout, "lane": lane, "segment": 1, "slow": 0.0, "shield": 18 if kind == "nautilus" else 12 if kind == "shield" else 0, "shield_wait": 3.0, "heal_clock": 1.8, "angle": 0.0, "speed": speed, "leak": leak,
		"distance": 0.0, "progress": 0.0, "facing": 1 if lane == 0 else -1,
	})

	if kind == "boss":
		active_queen = enemies.back()
		queen_entered.emit(lane, path[0])
	match kind:
		"bastion": enemies.back().plates = 3
		"phasefox": enemies.back().phase_time = 0.0
		"thornhide": enemies.back().quills_lost = 0
		"lanternmoth": enemies.back().ward_time = 2.4
		"cinderheart": enemies.back().ember_seed = true
		"hourglass": enemies.back().sand_time = 4.0
		"eclipse": enemies.back().last_weapon = -1


func _advance(enemy: Dictionary, delta: float) -> bool:
	enemy.previous_pos = enemy.pos
	enemy.step_time = delta
	var lane := int(enemy["lane"])
	var path := west_road if lane == 0 else east_road
	var chilled_time := minf(delta, enemy.slow)
	enemy.slow -= chilled_time
	var kind: String = enemy.kind
	match kind:
		"phasefox":
			enemy.phase_time = fposmod(float(enemy.phase_time)+delta,3.0)
		"hourglass":
			enemy.sand_time -= delta-chilled_time
			if enemy.sand_time <= 0.0:
				enemy.sand_time += 4.0
				enemy.hp = mini(enemy.max_hp,enemy.hp+ceili(enemy.max_hp*0.08))
		"lanternmoth":
			enemy.ward_time -= delta
			if enemy.ward_time <= 0.0:
				enemy.ward_time += 2.4
				for ally in enemies:
					if ally.id != enemy.id and ally.lane == lane and enemy.pos.distance_squared_to(ally.pos) <= 46*46:
						ally.shield = maxi(18,ally.shield)
	if kind == "healer":
		enemy.heal_clock -= delta
		if enemy.heal_clock <= 0:
			enemy.heal_clock = 1.8
			var recipients: Array[Dictionary] = []
			for ally in enemies:
				if ally.id != enemy.id and ally.lane == lane and ally.hp < ally.max_hp and enemy.pos.distance_squared_to(ally.pos) < 33 * 33:
					ally.hp = mini(ally.max_hp, ally.hp + 3)
					recipients.append(ally)
			if not recipients.is_empty():
				raiders_mended.emit(enemy, recipients)
	if kind == "nautilus" and enemy.shield < 18:
		enemy.shield_wait -= delta
		if enemy.shield_wait <= 0.0:
			enemy.shield = 18
	# Each timer contributes only for the part of this step for which it is active.
	var frenzy_time := minf(delta, frenzy_left)
	var movement_time := delta - Arsenal.FROST_SLOW_FRACTION * chilled_time
	movement_time += FRENZY_BONUS * (frenzy_time - Arsenal.FROST_SLOW_FRACTION * minf(chilled_time, frenzy_time))
	var speed := float(enemy.speed)
	if kind == "thornhide":
		speed *= 1.0 + 0.1*int(enemy.quills_lost)
	if kind == "ember" and enemy.hp * 2 <= enemy.max_hp:
		speed *= 1.85
	var step_distance := speed * movement_time
	var travel := step_distance
	var distance_travelled := float(enemy["distance"]) + travel
	enemy["distance"] = distance_travelled
	enemy["progress"] = distance_travelled / _route_lengths[lane]
	var pos: Vector2 = enemy["pos"]
	var segment := int(enemy["segment"])
	while segment < path.size():
		var target := path[segment]
		var distance := pos.distance_to(target)
		if distance > 0.001: enemy.angle = pos.angle_to_point(target)
		if distance > 0.000001 and absf(target.x - pos.x) > 0.01:
			enemy["facing"] = 1 if target.x > pos.x else -1
		if travel < distance:
			pos = pos.move_toward(target, travel)
			break
		pos = target
		travel -= distance
		segment += 1
	enemy["segment"] = segment
	enemy["pos"] = pos
	_foe_points_valid = false
	var arrived := segment >= path.size()
	if chilled_time > 0.0 and _wave_tower_rows.has(enemy.get("slow_source", -1)):
		if arrived and travel > 0.0:
			# Clip the final partial step to the instant the raider crossed the gate.
			var road_travelled := step_distance - travel
			var slow_speed := speed * (1.0 - Arsenal.FROST_SLOW_FRACTION)
			var fast_time := minf(chilled_time, frenzy_time)
			var fast_speed := slow_speed * (1.0 + FRENZY_BONUS)
			var time_to_gate := minf(fast_time, road_travelled / fast_speed)
			time_to_gate += maxf(0.0, road_travelled - fast_time * fast_speed) / slow_speed
			chilled_time = minf(chilled_time, time_to_gate)
		_wave_tower_rows[enemy.slow_source].slow_seconds += chilled_time
	return arrived


func set_targeting(index: int, mode: int) -> bool:
	if not can_manage() or index < 0 or index >= towers.size() or mode < 0 or mode >= TARGET_NAMES.size():
		return false
	if mode == Target.CHILL and towers[index] != 2:
		return false
	targeting[index] = mode
	return true


## Raider positions in `enemies` order, so range scans skip dictionary lookups for distant raiders.
## Every change to `enemies` or a raider's position clears `_foe_points_valid`.
func _foe_positions() -> PackedVector2Array:
	if not _foe_points_valid:
		_foe_points.resize(enemies.size())
		_foe_by_x.resize(enemies.size())
		_foe_previous.resize(enemies.size())
		_foe_step_max = 0.0
		for i in enemies.size():
			_foe_points[i] = enemies[i].pos
			_foe_previous[i] = enemies[i].get("previous_pos", _foe_points[i])
			_foe_by_x[i] = Vector2(_foe_points[i].x, i)
			_foe_step_max = maxf(_foe_step_max, _foe_previous[i].distance_to(_foe_points[i]))
		_foe_by_x.sort()
		_foe_points_valid = true
	return _foe_points


## Raiders of one lane within radius of center, in `enemies` order, found from the x-sorted slice.
## A fresh array, so callers may hit and remove them while iterating.
func _foes_near(center: Vector2, radius: float, lane: int) -> Array[Dictionary]:
	var points := _foe_positions()
	var picked := PackedInt32Array()
	for k in range(_foe_by_x.bsearch(Vector2(center.x - radius - 1.0, -1.0)), _foe_by_x.size()):
		if _foe_by_x[k].x > center.x + radius + 1.0:
			break
		var i := int(_foe_by_x[k].y)
		if enemies[i].lane == lane and center.distance_squared_to(points[i]) <= radius*radius:
			picked.append(i)
	picked.sort()
	var found: Array[Dictionary] = []
	for i in picked:
		found.append(enemies[i])
	return found


func primary_target(index: int, bonus_lane: int = -1) -> Dictionary:
	var best: Dictionary = {}
	var best_priority := -INF
	var best_progress := -INF
	var origin := positions[index]
	var reach := tower_range(index)
	var reach_sq := reach * reach
	var mode := targeting[index]
	var points := _foe_positions()
	var best_index := -1
	# The extra pixel keeps float rounding at the slice edge from dropping a raider the distance test accepts.
	for k in range(_foe_by_x.bsearch(Vector2(origin.x - reach - 1.0, -1.0)), _foe_by_x.size()):
		if _foe_by_x[k].x > origin.x + reach + 1.0:
			break
		var i := int(_foe_by_x[k].y)
		if origin.distance_squared_to(points[i]) > reach_sq:
			continue
		var enemy := enemies[i]
		if bonus_lane >= 0 and enemy.lane != bonus_lane:
			continue
		var progress := float(enemy.progress)
		var priority := progress
		if mode == Target.MENDER:
			priority = 1.0 if enemy.kind == "healer" else 0.0
		elif mode == Target.CHILL:
			priority = -INF if enemy.kind == "glacier" else -float(enemy.slow)
		elif mode != Target.FIRST:
			var durability := int(enemy.hp) + int(enemy.shield)
			priority = durability if mode == Target.STRONG else -durability
		# Slices run in x order: on a full tie the lowest index still wins, as in a scan by index.
		if priority > best_priority or (priority == best_priority and (progress > best_progress or (progress == best_progress and i < best_index))):
			best = enemy
			best_priority = priority
			best_progress = progress
			best_index = i
	return best


func _fire(index: int, bonus_lane: int = -1, bonus_shot: bool = false) -> bool:
	var target := primary_target(index, bonus_lane)
	if target.is_empty():
		if not bonus_shot:
			_beam_focus.erase(tower_ids[index])
			_dart_streak.erase(tower_ids[index])
		return false
	var kind := towers[index]
	var rank := levels[index]
	var power := tower_damage(index)
	var origin := positions[index]
	match kind:
		0:
			var previous: Dictionary = _dart_streak.get(tower_ids[index],{})
			var hits := int(previous.get("hits",0))+1 if previous.get("target",-1) == target.id else 1
			_dart_streak[tower_ids[index]] = {"target":target.id,"hits":hits}
			var frequency: int = Arsenal.TRACER_EVERY[rank-1]
			var round_event := _record_shot(index,origin,target,0,bonus_shot)
			if frequency > 0 and hits % frequency == 0:
				power *= 3 if rank == 5 else 2
				round_event.tracer = true
			_hit_enemy(target,kind,power,index)
		1:
			return _launch_bolt(index,target,bonus_shot)
		4:
			_fire_chain(index,target,power,bonus_shot)
		2:
			var shot := _record_shot(index,origin,target,0,bonus_shot)
			var radius: float = Arsenal.FROST_RADII[rank-1]
			shot.pulse_radius = radius
			for foe in _foes_near(target.pos, radius, target.lane):
				_hit_enemy(foe,kind,power,index)
		3:
			var targets := _fan_targets(index,target,rank)
			_launch_shell(index,target,bonus_shot,power)
			for i in range(1,rank):
				_queued_shells.append({"owner":tower_ids[index],"target":targets[i % targets.size()],
					"delay":Arsenal.MORTAR_SPACING*i,"damage":power})
			if boosted_for_pad(index):
				var lane := int(boosted_lanes[0]) if boosted_lanes.size() == 1 else -1
				_queued_shells.append({"owner":tower_ids[index],"bonus_lane":lane,
					"delay":Arsenal.MORTAR_SPACING*rank,"damage":power})
		5:
			var focus: Dictionary = _beam_focus.get(tower_ids[index],{})
			var stacks := mini(3,int(focus.get("stacks",0))+1) if focus.get("target",-1) == target.id else 0
			_beam_focus[tower_ids[index]] = {"target":target.id,"stacks":stacks}
			_record_shot(index,origin,target,0,bonus_shot)
			power += stacks*3*(rank-1)
			if rank == 5 and target.hp*4 < target.max_hp:
				power = roundi(power*1.25)
			if rank >= 4 and stacks == 3:
				var split := _prism_target(target)
				if not split.is_empty():
					_record_shot(index,target.pos,split,1,bonus_shot)
					_hit_enemy(split,kind,roundi(power*0.4),index)
			_hit_enemy(target,kind,power,index)
	return true

func _prism_target(primary: Dictionary) -> Dictionary:
	var closest: Dictionary = {}
	var best := 32.0*32.0
	var best_index := -1
	var center: Vector2 = primary.pos
	var points := _foe_positions()
	# Slices run in x order: among the closest, the lowest index wins, as in a scan by index.
	for k in range(_foe_by_x.bsearch(Vector2(center.x - 33.0, -1.0)), _foe_by_x.size()):
		if _foe_by_x[k].x > center.x + 33.0:
			break
		var i := int(_foe_by_x[k].y)
		var foe := enemies[i]
		if foe.id == primary.id or foe.lane != primary.lane:
			continue
		var distance: float = center.distance_squared_to(points[i])
		if distance < best or (distance == best and (closest.is_empty() or i < best_index)):
			closest = foe
			best = distance
			best_index = i
	return closest


## Secondary rounds fan to the closest pack members within the turret's range.
func _fan_targets(index: int, first: Dictionary, limit: int) -> Array[Dictionary]:
	var targets: Array[Dictionary] = [first]
	if limit == 1:
		return targets
	var center: Vector2 = first.pos
	var radius := tower_range(index)
	var neighbors: Array[Dictionary] = []
	# The sort below fully orders them (distance, then id), so the gathering order does not matter.
	for foe in _foes_near(positions[index], radius, first.lane):
		if foe.id != first.id:
			neighbors.append(foe)
	neighbors.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		var da := center.distance_squared_to(a.pos)
		var db := center.distance_squared_to(b.pos)
		return da < db or (da == db and int(a.id) < int(b.id))
	)
	for i in mini(neighbors.size(),limit-1):
		targets.append(neighbors[i])
	return targets


func _fire_chain(index: int, first: Dictionary, power: int, bonus_shot: bool) -> void:
	var rank := levels[index]
	var hops := rank+2
	var reach := float(Arsenal.STORM_RELAY[rank-1])
	var origin := positions[index]
	var victims: Array[Dictionary] = [first]
	var start: Vector2 = first.pos
	var points := _foe_positions()
	var struck := {enemies.find(first): true}
	for hop in hops:
		var nearest := -1
		var distance_sq := reach*reach
		# Slices run in x order: among the nearest, the lowest index wins, as in a scan by index.
		for k in range(_foe_by_x.bsearch(Vector2(start.x - reach - 1.0, -1.0)), _foe_by_x.size()):
			if _foe_by_x[k].x > start.x + reach + 1.0:
				break
			var i := int(_foe_by_x[k].y)
			if struck.has(i) or enemies[i].lane != first.lane:
				continue
			var length_sq := (points[i]-start).length_squared()
			if length_sq < distance_sq or (length_sq == distance_sq and i < nearest):
				nearest = i
				distance_sq = length_sq
		if nearest < 0:
			break
		struck[nearest] = true
		victims.append(enemies[nearest])
		start = points[nearest]
	start = origin
	for i in victims.size():
		var foe := victims[i]
		_record_shot(index,start,foe,i,bonus_shot)
		_hit_enemy(foe,towers[index],power,index)
		start = foe.pos


## The next queued shell of every mounted mortar, keyed by pad index, from one pass over the queue.
## A pad whose next shell has no target maps to an empty dictionary.
func mortar_next_chambers() -> Dictionary:
	var next := {}
	for pending in _queued_shells:
		var index := tower_ids.find(pending.owner)
		if index < 0 or next.has(index):
			continue
		var target := _queued_shell_target(index,pending)
		next[index] = {} if target.is_empty() else {"target":target.pos, "delay":pending.delay,
			"barrel":(_last_mortar_barrel.get(pending.owner,-1) + 1) % levels[index]}
	return next

func _queued_shell_target(index: int, pending: Dictionary) -> Dictionary:
	if pending.has("bonus_lane"):
		return primary_target(index,pending.bonus_lane)
	return pending.target

func _launch_shell(index: int,target: Dictionary,bonus_shot: bool,power: int) -> Dictionary:
	var owner := tower_ids[index]
	var rank := levels[index]
	var barrel := (int(_last_mortar_barrel.get(owner,-1)) + 1) % rank
	_last_mortar_barrel[owner] = barrel
	var pad := positions[index]
	var drum_angle := pad.angle_to_point(target.pos) + TAU * barrel / rank
	var muzzle := pad + Arsenal.mortar_bore_offset(rank,barrel).rotated(drum_angle)
	var shell := _record_shot(index,muzzle,target,0,bonus_shot)
	shell.age = 0.0
	shell.damage = power
	shell.impact_lane = target.lane
	shell.round_index = barrel
	shell.mortar_angle = drum_angle
	shell.firing_record = _wave_tower_rows[tower_ids[index]]
	return shell


func _record_shot(index: int, origin: Vector2, target: Dictionary, hop: int, bonus_shot: bool = false) -> Dictionary:
	_next_shot_id += 1
	if hop == 0:
		_wave_tower_rows[tower_ids[index]].shots += 1
	var shot := {"id":_next_shot_id, "from":origin, "to":target.pos, "life":SHOT_LIFE,
		"pad":index, "primary":hop == 0, "hop":hop, "target_id":target.id,
		"boosted":boosted_for_pad(index), "bonus_shot":bonus_shot, "type":towers[index]}
	shots.append(shot)
	return shot


func _advance_shots(delta: float) -> void:
	# Only mounted guns can dispatch another shell. Airborne shells keep their
	# landing coordinates and firing record and finish their flight after a sale.
	for pending in _queued_shells.duplicate():
		var delay: float = pending.delay
		if delay > delta + 0.000001:
			pending.delay = delay-delta
			continue
		_queued_shells.erase(pending)
		var index := tower_ids.find(pending.owner)
		if index >= 0:
			var target := _queued_shell_target(index,pending)
			if not target.is_empty():
				var shell := _launch_shell(index,target,pending.has("bonus_lane"),pending.damage)
				shell.age = -delay
	for i in range(shots.size()-1, -1, -1):
		var shot := shots[i]
		var type: int = shot.type
		if type == 1 and shot.has("axis"):
			if _advance_bolt(shot,delta):
				shots.remove_at(i)
			continue
		if type != 3:
			shot.life -= delta
			if shot.life <= 0:
				shots.remove_at(i)
			continue
		var previous_age: float = shot.age
		shot.age += delta
		if previous_age < Arsenal.MORTAR_FLIGHT and shot.age >= Arsenal.MORTAR_FLIGHT:
			mortar_landed.emit()
			# Resolve the blast against occupants of the ground position chosen at launch.
			for enemy in _foes_near(shot.to, Arsenal.MORTAR_RADIUS, shot.impact_lane):
				_hit_enemy(enemy, 3, shot.damage, shot.pad, shot.firing_record)
		if shot.age >= Arsenal.MORTAR_FLIGHT + Arsenal.MORTAR_IMPACT:
			shots.remove_at(i)


func _hit_enemy(victim: Dictionary, type: int, damage: int, source_index: int = -1, firing_record: Dictionary = {}) -> void:
	if victim.kind == "armored" and type not in [1,5]: damage = maxi(1, damage - 2)
	match victim.kind:
		"bastion":
			if victim.plates > 0 and type not in [1,5]:
				victim.plates -= 1
				return
		"phasefox":
			if victim.phase_time >= 1.9 and type != 3:
				damage = maxi(1,ceili(damage*0.25))
		"thornhide":
			victim.quills_lost = mini(5,victim.quills_lost+1)
		"rivetdrake":
			if victim.hp*2 > victim.max_hp and type not in [3,5]:
				damage = maxi(1,ceili(damage*0.5))
		"glasswyrm":
			damage = mini(damage,12)
		"stormray":
			if type == 4:
				victim.shield = mini(maxi(30,victim.shield),victim.shield+damage)
				return
		"eclipse":
			if victim.last_weapon == type:
				damage = maxi(1,ceili(damage*0.4))
			victim.last_weapon = type
	var absorbed := mini(damage, victim.shield)
	var health_lost := mini(damage - absorbed, victim.hp)
	if type == 5 and source_index >= 0 and levels[source_index] >= 3:
		absorbed += mini(victim.shield-absorbed, damage/2)
	var row: Dictionary = {}
	if source_index >= 0:
		damage_dealt[source_index] += absorbed + health_lost
		row = _wave_tower_rows[tower_ids[source_index]]
	elif not firing_record.is_empty():
		# A sold mortar's shell can land after its pad is reused or a new wave begins.
		if not _wave_tower_rows.has(firing_record.id):
			_start_tower_record(firing_record.id, firing_record.kind, firing_record.position, firing_record.rank, true)
		row = _wave_tower_rows[firing_record.id]
	if not row.is_empty():
		row.damage += absorbed + health_lost
	victim.shield -= absorbed
	if absorbed > 0 and victim.shield == 0:
		shield_broken.emit(victim.pos)
	victim.hp -= health_lost
	victim.shield_wait = 3.0
	if victim.hp == 0 and victim.kind == "cinderheart" and victim.ember_seed:
		victim.ember_seed = false
		victim.hp = ceili(victim.max_hp*0.35)
		victim.slow = 0.0
		cinderheart_revived.emit(victim.pos)
		return
	if victim.hp > 0:
		if type == 2:
			if victim.kind == "glacier":
				frost_resisted.emit(victim)
			else:
				var duration: float = Arsenal.FROST_TIMES[levels[source_index]-1] if source_index >= 0 else Arsenal.FROST_DURATION
				victim.slow = maxf(victim.slow,duration)
				victim.slow_source = row.get("id", -1)
		return
	if source_index >= 0:
		kill_counts[source_index] += 1
	if not row.is_empty():
		row.kills += 1
	enemies.erase(victim)
	_foe_points_valid = false
	remaining -= 1
	if victim.kind == "carrier":
		_release_brood(victim)
	kills += 1
	_wave_defeated += 1
	score += int(victim.max_hp) + 5*int(victim.leak)
	if kills % 5 == 0: brass += 1
	if victim.kind == "boss":
		active_queen = {}
		queen_defeated.emit(victim.pos, victim.lane)


func _release_brood(parent: Dictionary) -> void:
	for i in 2:
		_spawn("m" if parent.lane == 0 else "M")
		var child := enemies.back() as Dictionary
		for key in ["pos","segment","distance","progress","angle","facing"]:
			child[key] = parent[key]
		child.speed *= 0.92 if i == 0 else 1.08
	wave_total += 2
	remaining += 2


func _finish_wave() -> void:
	var income := 9 + 2 * wave
	var clean_gold := CLEAN_DEFENSE_GOLD if wave_escaped == 0 else 0
	var score_bonus := 50 * wave
	var seal_earned := wave % SEAL_INTERVAL == 0
	brass += income + clean_gold
	score += score_bonus
	var tower_report := wave_towers()
	for row in tower_report:
		row.make_read_only()
	tower_report.make_read_only()
	last_wave_result = {
		"wave": wave, "defeated": _wave_defeated, "escaped": wave_escaped,
		"base_gold": income, "clean_gold": clean_gold, "score_bonus": score_bonus,
		"seal": seal_earned, "towers": tower_report,
	}
	boosted_lanes.clear()
	last_message = "Wave %d held. +%d gold" % [wave, income + clean_gold]
	if clean_gold > 0:
		last_message += " (%d for a clean hold)" % clean_gold
	last_message += " and +%d score." % score_bonus
	if seal_earned:
		last_message += " Brass seal earned."
	wave += 1
	var expands := frontier + 1 < FRONTIERS.size() and wave >= int(FRONTIERS[frontier+1].wave)
	if expands:
		_open_frontier(frontier+1)
		last_message += " %s is open." % FRONTIERS[frontier].name
	_prepare_wave()
	if expands:
		_spawn_clock = 3.0


func _route_length(path: Array[Vector2]) -> float:
	var distance := 0.0
	for i in range(1, path.size()):
		distance += path[i - 1].distance_to(path[i])
	return distance

## Lead by one flight time using the raider's last movement. The heading stays
## fixed after the string releases, so a turn or a sudden slow can dodge the shot.
func _launch_bolt(index: int, target: Dictionary, bonus_shot: bool) -> bool:
	var origin := positions[index]
	var position_now: Vector2 = target.pos
	var aim := position_now
	var dt := float(target.get("step_time",0.0))
	if dt > 0.0:
		var velocity: Vector2 = (position_now - Vector2(target.previous_pos)) / dt
		aim += velocity * origin.distance_to(position_now) / BOLT_SPEED
	var axis := origin.direction_to(aim)
	if axis == Vector2.ZERO:
		axis = Vector2.from_angle(target.angle)
	var bolt := _record_shot(index,origin,target,0,bonus_shot)
	bolt.axis = axis
	bolt.to = origin
	bolt.age = 0.0
	bolt.range_left = tower_range(index) + 36.0
	bolt.hits_left = levels[index] + 1
	bolt.hit_ids = {}
	bolt.damage = tower_damage(index)
	bolt.firing_record = _wave_tower_rows[tower_ids[index]]
	return true


func _advance_bolt(bolt: Dictionary, delta: float) -> bool:
	if delta <= 0.0:
		return false
	var travel := minf(BOLT_SPEED*delta,bolt.range_left)
	var start: Vector2 = bolt.to
	var sweep: Vector2 = bolt.axis * travel
	var duration_fraction := travel / (BOLT_SPEED*delta)
	var contacts: Array[Dictionary] = []
	var points := _foe_positions()
	var reach := travel + BOLT_HIT_RADIUS
	# Only raiders within reach plus the longest raider step on x can pass the lead test below.
	var span := reach + _foe_step_max + 1.0
	for k in range(_foe_by_x.bsearch(Vector2(start.x - span, -1.0)), _foe_by_x.size()):
		if _foe_by_x[k].x > start.x + span:
			break
		var i := int(_foe_by_x[k].y)
		var previous := _foe_previous[i]
		# A raider farther than the arrow's travel plus its own step cannot meet it during this step.
		var lead := start.distance_to(points[i]) - reach
		if lead > 0.0 and lead * lead > previous.distance_squared_to(points[i]):
			continue
		var foe := enemies[i]
		if bolt.hit_ids.has(foe.id):
			continue
		# Sweep the arrow relative to the moving body; two objects crossing
		# between updates still collide even if both endpoints were clear.
		var offset := start - previous
		var relative: Vector2 = sweep - (points[i]-previous)*duration_fraction
		var c := offset.length_squared() - BOLT_HIT_RADIUS*BOLT_HIT_RADIUS
		var time := 0.0
		if c > 0:
			var a := relative.length_squared()
			var b := offset.dot(relative)
			var discriminant := b*b-a*c
			if a <= 0.000001 or b >= 0 or discriminant < 0:
				continue
			time = (-b-sqrt(discriminant))/a
			if time > 1:
				continue
		contacts.append({"time":time,"foe":foe})
	contacts.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		return a.time < b.time if a.time != b.time else a.foe.id < b.foe.id)
	bolt.age += delta
	for contact in contacts:
		var foe: Dictionary = contact.foe
		bolt.hit_ids[foe.id] = true
		var prior_id := _next_enemy_id
		_hit_enemy(foe,1,bolt.damage,bolt.pad,bolt.firing_record)
		# Brood released inside the shaft have already been pierced as the carrier.
		for child_id in range(prior_id+1,_next_enemy_id+1):
			bolt.hit_ids[child_id] = true
		bolt_contact.emit(start+sweep*float(contact.time),bolt.axis)
		bolt.hits_left -= 1
		if bolt.hits_left == 0:
			return true
	bolt.to = start+sweep
	bolt.range_left -= travel
	return bolt.range_left <= 0.0
