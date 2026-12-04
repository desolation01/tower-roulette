extends Control
## A click-through receipt and pixel coin shower at the center of the game.
signal started(profit: float, jackpot: bool)
signal finished
signal coins_banked(wave: int, waves: int)

const Roulette := preload("res://game/roulette.gd")
const U := preload("res://game/ui_kit.gd")
const IVORY := Color("#fff0c3")
const BRASS := Color("#ecbc69")
const MINT := Color("#80e7bc")
const AMBER := Color("#ffbf4e")
const PALETTES := [Color("#ffda80"), Color("#f5a96b"), Color("#84d0b1"), Color("#fff0bd")]

var _queue: Array[Dictionary] = []
var _receipt: Dictionary = {}
var _age := 0.0
var _duration := 0.0
var _particles: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var balance_anchor: Callable
var _banked_waves := 0
var _gold_coins := 0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	clear()

func present(source: String, outcome: String, paid: float, stake: int, jackpot := false, pocket := -1) -> void:
	if paid <= 0:
		return
	_queue.append({"source":source, "outcome":outcome, "paid":paid, "stake":stake, "jackpot":jackpot, "pocket":pocket})
	if _receipt.is_empty():
		_next()

func clear() -> void:
	_queue.clear()
	_receipt.clear()
	_particles.clear()
	hide()
	set_process(false)

func _next() -> void:
	_receipt = _queue.pop_front()
	_age = 0
	_banked_waves = 0
	var profit := float(_receipt.paid) - int(_receipt.stake)
	_duration = 3.0 if _receipt.jackpot else 2.35 if profit > 0 else 2.0
	_gold_coins = _coin_count(ceili(profit))
	# Every pair of coins has one accompanying sparkle.
	var count := _gold_coins + floori(_gold_coins/2.0)
	_particles.clear()
	for i in count:
		var side := -1 if i % 2 == 0 else 1
		_particles.append({
			"origin": Vector2(side * _rng.randf_range(125, 185), -45),
			"velocity": Vector2(-side * _rng.randf_range(18, 155), -_rng.randf_range(290, 490)),
			"delay": _rng.randf_range(0, 0.14) + (_lock_time() if i % 4 >= 2 else 0.0),
			"lane": fposmod(i*0.618 + _rng.randf_range(-0.025,0.025),1.0),
			"depth": _rng.randf_range(0.38,0.86),
			"wave": (floori(i/3.0)*2 + i%3) % _collection_waves(),
			"spin": _rng.randf_range(7, 12), "color": PALETTES[i % PALETTES.size()]
		})
	show()
	set_process(true)
	queue_redraw()
	started.emit(profit, bool(_receipt.jackpot))

func _process(delta: float) -> void:
	_age += delta
	if not _receipt.is_empty() and float(_receipt.paid) > int(_receipt.stake):
		var previous := _banked_waves
		var waves := _collection_waves()
		while _banked_waves < waves and _age >= _arrival_time(_banked_waves):
			_banked_waves += 1
		if previous != _banked_waves:
			coins_banked.emit(_banked_waves,waves)
	if _age >= _duration:
		if _queue.is_empty():
			clear()
			finished.emit()
		else:
			_next()
	else:
		queue_redraw()

func _coin_count(profit: int) -> int:
	if profit <= 12:
		return maxi(0,profit)
	return mini(96,12 + floori(10.0*log(profit/12.0)/log(2.0)))

func _collection_waves() -> int:
	return clampi(_gold_coins,1,8 if _receipt.jackpot else 6)

func _arrival_time(wave: int) -> float:
	return (1.30 if _receipt.jackpot else 1.10) + wave*0.12

## The wallet has already settled. This is the portion still travelling on screen.
@warning_ignore("integer_division")
func gold_in_flight() -> float:
	var pending := 0
	for queued in _queue:
		if queued.paid > queued.stake:
			pending += roundi(10*(queued.paid-queued.stake))
	if not _receipt.is_empty() and _receipt.paid > _receipt.stake:
		var paid := roundi(10*(_receipt.paid-_receipt.stake))
		var waves := _collection_waves()
		var arrived := (paid/waves)*_banked_waves + (paid%waves)*_banked_waves/waves
		pending += paid-arrived
	return pending/10.0

func _draw() -> void:
	if _receipt.is_empty():
		return
	var leave := smoothstep(_duration - 0.32, _duration, _age)
	var center := (size * 0.5).round()
	var opacity := 1.0 - leave
	var profit := float(_receipt.paid) - int(_receipt.stake)
	if profit <= 0:
		draw_set_transform(center,0,Vector2.ONE)
		_draw_return(profit,opacity)
		return
	# As the coins turn towards the HUD, lift the dimmer and reveal the wallet.
	var collect := smoothstep(_arrival_time(0)-0.40,_arrival_time(0)+0.34,_age)
	draw_rect(Rect2(Vector2.ZERO,size),Color(0.018,0.047,0.042,0.45*opacity*(1.0-collect)))
	var wallet: Vector2 = balance_anchor.call() if balance_anchor.is_valid() else Vector2(size.x*0.65,32)
	_draw_gold_rain(wallet,opacity)
	draw_set_transform(center,0,Vector2.ONE)
	var roulette_win := int(_receipt.pocket) >= 0
	_draw_rays(opacity)
	_draw_win_rings(opacity)
	_draw_shower(opacity)
	_draw_firework(Vector2(-133,-144), _age-0.10, opacity, AMBER)
	_draw_firework(Vector2(132,125), _age-_lock_time(), opacity, MINT)
	if _receipt.jackpot:
		_draw_firework(Vector2(117,-160), _age-0.69, opacity, MINT)
		_draw_firework(Vector2(-113,149), _age-0.83, opacity, AMBER)

	# Let the collector take over after the player has read the win.
	opacity *= 1.0 - smoothstep(_arrival_time(0)-0.08,_arrival_time(0)+0.47,_age)
	var spring := 1.0 - 0.32*exp(-11*_age)*cos(24*_age)
	var lift := -34.0*exp(-10*_age)*cos(21*_age)
	draw_set_transform(center+Vector2(0,roundf(lift)),0,Vector2.ONE*spring)
	_frame(Vector2(201,77), Color("#100f13",opacity), Vector2(0,6))
	_frame(Vector2(201,77), Color("#a46432",opacity))
	_frame(Vector2(198,74), Color(IVORY,opacity))
	_frame(Vector2(194,70), Color("#40654e",opacity))
	_frame(Vector2(189,65), Color("#12372f",opacity))
	_frame(Vector2(184,60), Color("#142d28",opacity))

	for side in [-1,1]:
		for i in 3:
			var x: int = side*(164 + i*8)
			var chevron := PackedVector2Array([Vector2(x,0), Vector2(x+side*5,-6-i*2),
				Vector2(x+side*5,6+i*2)])
			draw_colored_polygon(chevron,Color(BRASS,opacity*(0.55+0.18*i)))
	_draw_wings(opacity)
	if roulette_win:
		_draw_pocket_medal(int(_receipt.pocket),opacity)
	else:
		_draw_crest(opacity)
	var heading := str(_receipt.source)
	if not _receipt.jackpot:
		heading += " WIN"
	_line(heading + "  ·  " + str(_receipt.outcome), -39, ThemeDB.fallback_font, 19, Color(IVORY, opacity))
	var stamp := maxf(0.0, _age - _lock_time())
	var lock_pulse := (1.0-smoothstep(0,0.26,stamp)) if _age >= _lock_time() else 0.0
	var amount := "+%s GOLD" % U.gold_amount(_displayed_win())
	var amount_size := 58 + roundi(13.0*exp(-8*stamp)*sin(24*stamp))
	var baseline := roundi((U.PIXEL.get_ascent(amount_size)-U.PIXEL.get_descent(amount_size))*0.5)
	_line(amount, baseline+5, U.PIXEL, amount_size, Color("#82492b",opacity))
	_line(amount, baseline+2, U.PIXEL, amount_size, Color(AMBER,opacity))
	_line(amount, baseline, U.PIXEL, amount_size, Color(Color("#ffe4a0").lerp(Color.WHITE,lock_pulse),opacity))
	var detail := "%d staked   ·   %s returned" % [_receipt.stake, U.gold_amount(_receipt.paid)]
	_line(detail, 53, ThemeDB.fallback_font, 17, Color("#d0e0cd",opacity))
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	_draw_wallet_pulse(wallet)

## The final chord in each payout fanfare lands at a different time.
func _lock_time() -> float:
	return 0.62 if _receipt.jackpot else 0.24

func _displayed_win() -> float:
	var profit := float(_receipt.paid) - int(_receipt.stake)
	if _age >= _lock_time():
		return profit
	var progress := smoothstep(0.03,_lock_time(),_age)
	return minf(ceilf(profit)-1,floorf(profit*progress))

## One wave leaves on impact and another follows the final count.
func _draw_win_rings(opacity: float) -> void:
	var rings := 3 if _receipt.jackpot else 2
	for ring in rings:
		var delay := 0.0 if ring == 0 else _lock_time() + (ring-1)*0.18
		var t := (_age - delay) / 0.83
		if t <= 0.0 or t >= 1.0:
			continue
		var spread := 1.0 - pow(1.0-t, 3.0)
		var extent := Vector2(94 + 139*spread, 42 + 121*spread)
		var tint := Color(IVORY if ring % 2 == 0 else MINT, opacity * (1-t)*0.95)
		for segment in 12:
			var start := TAU*(segment/12.0 + 0.045*t)
			var prev := Vector2.from_angle(start)*extent
			for step in range(1,5):
				var point := Vector2.from_angle(start+step*0.086)*extent
				draw_line(prev.round(),point.round(),tint,2.0 + 3.0*(1.0-t))
				prev = point

func _draw_pocket_medal(pocket: int, opacity: float) -> void:
	var t := clampf(_age / 0.32, 0, 1)
	var center := Vector2(0,-80.0 - 18.0*sin(t*PI) + 8.0*(1.0-t)).round()
	var radius := 22.0 + 3.0*sin(t*PI)
	var felt := Color("#32684c") if pocket == 0 else Color("#904439") if Roulette.color_of(pocket) == "red" else Color("#303c38")
	draw_circle(center + Vector2.DOWN*3, radius+2, Color(Color("#493728"),opacity))
	draw_circle(center,radius+2,Color(BRASS,opacity))
	draw_circle(center,radius-1,Color(felt,opacity))
	for i in 12:
		var bearing := Vector2.from_angle(TAU*i/12 + (1.0-t)*0.8)
		draw_line(center+bearing*(radius-3),center+bearing*radius,Color(IVORY,opacity),2)
	if _receipt.jackpot:
		var base := center-Vector2(0,radius)
		var crown := PackedVector2Array([base+Vector2(-16,-11),base+Vector2(-6,-6),
			base+Vector2(0,-18),base+Vector2(6,-6),base+Vector2(16,-11),
			base+Vector2(11,0),base+Vector2(-11,0)])
		draw_colored_polygon(crown,Color(AMBER,opacity))
		draw_line(base-Vector2(11,1),base+Vector2(11,-1),Color(IVORY,opacity),3)
	var font := U.PIXEL
	var baseline := (font.get_ascent(26)-font.get_descent(26))*0.5
	draw_string(font,center+Vector2(-20,roundf(baseline)),str(pocket),HORIZONTAL_ALIGNMENT_CENTER,40,26,Color(IVORY,opacity))

func _draw_return(profit: int, opacity: float) -> void:
	var tint := Color("#edb19c") if profit < 0 else Color("#b4cfcb")
	_frame(Vector2(188,56),Color("#111b1a",opacity),Vector2(0,3))
	_frame(Vector2(188,56),Color(tint.darkened(0.40),opacity))
	_frame(Vector2(186,54),Color("#202d2b",opacity))
	_line("%s  ·  %s" % [_receipt.source,_receipt.outcome],-29,ThemeDB.fallback_font,15,Color("#d1ded8",opacity))
	_line("PARTIAL RETURN" if profit < 0 else "BREAK-EVEN",10,U.PIXEL,32,Color(tint,opacity))
	var detail := "%d staked  ·  %d returned  ·  %d net" % [_receipt.stake,_receipt.paid,profit]
	_line(detail,38,ThemeDB.fallback_font,16,Color("#e9e4d7",opacity))

func _frame(half_size:Vector2, color:Color, offset:=Vector2.ZERO) -> void:
	var w := half_size.x
	var h := half_size.y
	var corners := PackedVector2Array([Vector2(-w+15,-h),Vector2(w-15,-h),
		Vector2(w,-h+15),Vector2(w,h-15),Vector2(w-15,h),Vector2(-w+15,h),
		Vector2(-w,h-15),Vector2(-w,-h+15)])
	for i in corners.size():
		corners[i] += offset
	draw_colored_polygon(corners,color)

func _draw_rays(opacity:float) -> void:
	var flare := 1.0 - smoothstep(0.17,1.24,_age)
	if flare <= 0 or _age <= 0.001: return
	var spread := 1.0 - pow(1.0-clampf(_age/0.22,0,1),3)
	for i in 20:
		var angle := TAU*i/20 - 0.08 + _age*0.07
		var direction := Vector2.from_angle(angle)
		var edge := direction * Vector2(222,193) * (0.76+0.12*(i%3)) * spread
		var base := edge * 0.30
		var flank := direction.orthogonal()*(9 + (i%3)*3)
		var tint := MINT if i%4 == 0 else AMBER
		draw_colored_polygon(PackedVector2Array([base-flank*0.24,edge-flank,edge+flank*0.42,base+flank*0.24]),Color(tint,0.31*flare*opacity))
		var tip := edge+direction*7
		draw_line((edge-direction*18).round(),tip.round(),Color(tint,0.87*flare*opacity),3)

## The feathers unfold from behind the numbered seal, leaving the face clear.
func _draw_wings(opacity: float) -> void:
	var spread := smoothstep(0.015,0.27,_age)
	if spread <= 0: return
	var root := Vector2(0,-76)
	for side: int in [-1,1]:
		for feather in 3:
			var reach := 113.0-feather*23.0
			var rise := 40.0-feather*13.0
			var extension := Vector2(side*spread,0.55+0.45*spread)
			var outer := root+Vector2(reach,-rise)*extension
			var heel := root+Vector2(reach-14,-rise+16)*extension
			var inner := root+Vector2(12,7+feather*2)*extension
			var ridge := root+Vector2(reach*0.53,-rise*0.35)*extension
			draw_colored_polygon(PackedVector2Array([inner,outer,heel]),Color(Color("#a76b38"),opacity))
			draw_colored_polygon(PackedVector2Array([inner,outer,ridge]),Color(IVORY,opacity))
			draw_line(outer,heel,Color(BRASS,opacity),3)

func _draw_crest(opacity:float) -> void:
	var center := Vector2(0,-78)
	var gold := Color(BRASS,opacity)
	draw_circle(center,16,Color(Color("#654628"),opacity))
	draw_circle(center,14,gold)
	draw_circle(center,11,Color(Color("#654628"),opacity))
	if _receipt.jackpot:
		var crown := PackedVector2Array([center+Vector2(-9,-4),center+Vector2(-4,0),
			center+Vector2(0,-7),center+Vector2(4,0),center+Vector2(9,-4),
			center+Vector2(6,5),center+Vector2(-6,5)])
		draw_colored_polygon(crown,Color(IVORY,opacity))
		draw_rect(Rect2(center+Vector2(-6,7),Vector2(12,2)),gold)
	else:
		var diamond := PackedVector2Array([center+Vector2(0,-8),center+Vector2(6,0),
			center+Vector2(0,8),center+Vector2(-6,0)])
		draw_colored_polygon(diamond,Color(IVORY,opacity))

func _line(value:String, baseline:int, font:Font, font_size:int, tint:Color) -> void:
	while font_size > 10 and font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x > 331:
		font_size -= 1
	draw_string(font,Vector2(-168,baseline),value,HORIZONTAL_ALIGNMENT_CENTER,336,font_size,tint)

func _draw_firework(origin:Vector2, t:float, opacity:float, color:Color) -> void:
	if t < 0 or t >= 0.76:
		return
	var progress := t / 0.76
	var radius := 4 + 42 * (1.0-pow(1.0-progress,2))
	var fade := opacity * (1.0-smoothstep(0.46,1.0,progress))
	for ray in 12:
		var axis := Vector2.from_angle(TAU*ray/12)
		var tip := origin + axis * radius + Vector2(0,progress*progress*12)
		draw_line((tip-axis*7).round(),tip.round(),Color(color,fade),2)
		draw_rect(Rect2(tip.round(),Vector2(3,3)),Color(IVORY,fade))

func _draw_shower(opacity:float) -> void:
	# Small stars lift from the seal while the gold itself falls from overhead.
	for i in range(2,_particles.size(),3):
		var p := _particles[i]
		var t := _age - float(p.delay)
		if t <= 0 or t > 1.30:
			continue
		var pos: Vector2 = (p.origin + p.velocity*t + Vector2(0,310*t*t)).round()
		var alpha := opacity * (1.0 - smoothstep(0.7,1.30,t))
		var arm := 4 + 3*absf(cos(t*p.spin+i))
		draw_line(pos-Vector2.RIGHT*arm,pos+Vector2.RIGHT*arm,Color(Color(p.color),alpha),2)
		draw_line(pos-Vector2.DOWN*arm,pos+Vector2.DOWN*arm,Color(Color(p.color),alpha),2)
		draw_rect(Rect2(pos-Vector2(2,2),Vector2(4,4)),Color(IVORY,alpha))

func _coin_position(p: Dictionary, t: float, arrival: float, wallet: Vector2) -> Vector2:
	var lane := float(p.lane)
	var x := lerpf(0.06,0.94,lane)*size.x
	var catch := Vector2(x,float(p.depth)*size.y)
	var drift := clampf(size.x*0.08,18,70)*sin(lane*TAU)
	var launch := 0.035 + lane*0.14 + int(p.wave)*0.025
	var gather := arrival-0.57
	if t <= gather:
		var fall := clampf((t-launch)/(gather-launch),0,1)
		return Vector2(x + drift*(1.0-fall),lerpf(-16,catch.y,fall*fall))
	var flight := clampf((t-gather)/(arrival-gather),0,1)
	# Carry the downward velocity into the bend, then sweep up into the digits.
	var bend := Vector2(clampf(catch.x+drift,12,size.x-12),minf(size.y-10,catch.y+size.y*0.19))
	var approach := Vector2(lerpf(catch.x,wallet.x,0.53),lerpf(catch.y,wallet.y,0.88))
	return catch.bezier_interpolate(bend,approach,wallet,flight)

func _draw_gold_rain(wallet: Vector2, opacity: float) -> void:
	var magnification := clampf(size.x/640.0,1.0,1.5)
	for i in _particles.size():
		if i%3 == 2: continue
		var p := _particles[i]
		var arrival := _arrival_time(int(p.wave))
		if _age >= arrival: continue
		var at := _coin_position(p,_age,arrival,wallet)
		if at.y < -10: continue
		var flight := clampf((_age-arrival+0.57)/0.57,0,1)
		if flight > 0.04:
			var trail := _coin_position(p,_age-0.05,arrival,wallet)
			var mid := _coin_position(p,_age-0.024,arrival,wallet)
			draw_line(trail,mid,Color(AMBER,0.38*opacity),2*magnification)
			draw_line(mid,at,Color(IVORY,0.85*opacity),3*magnification)
		var coin_scale := magnification*lerpf(1.0,0.43,smoothstep(0.58,1,flight))
		_draw_coin(at,cos(_age*p.spin+i),coin_scale,opacity)

func _draw_coin(at: Vector2, turn: float, coin_scale: float, opacity: float) -> void:
	var w := roundf((2.0+absf(turn)*5.0)*coin_scale)
	var h := roundf(7.0*coin_scale)
	var cut := maxf(1,roundf(2*coin_scale))
	var edge := Color("#8b4e25",opacity)
	var face := Color(AMBER if turn>0 else BRASS,opacity)
	var pos := at.round()
	draw_rect(Rect2(pos+Vector2(-w,-h+cut),Vector2(2*w,2*h-cut)),edge)
	draw_rect(Rect2(pos+Vector2(-w+cut,-h),Vector2(maxf(1,2*w-2*cut),2*h+cut)),edge)
	draw_rect(Rect2(pos+Vector2(-w,-h+cut),Vector2(2*w-cut,2*h-2*cut)),face)
	draw_rect(Rect2(pos+Vector2(-w+cut,-h),Vector2(maxf(1,2*w-2*cut),cut)),Color(IVORY,opacity))
	if w > 2*cut:
		draw_rect(Rect2(pos+Vector2(-cut*0.5,-h*0.45),Vector2(cut,h*0.9)),Color(IVORY,opacity))

func _draw_wallet_pulse(wallet: Vector2) -> void:
	if _banked_waves == 0: return
	var t := (_age-_arrival_time(_banked_waves-1))/0.34
	if t < 0 or t >= 1: return
	var fade := 1.0-smoothstep(0.08,1.0,t)
	var radius := lerpf(12,33,1.0-pow(1.0-t,2.0))
	draw_arc(wallet,radius,0,TAU,32,Color(IVORY,fade*0.9),2)
	for i in 6:
		var axis := Vector2.from_angle(TAU*i/6)
		draw_line(wallet+axis*(radius+2),wallet+axis*(radius+7),Color(AMBER,fade),3)
