extends Control
## Each column scrolls its own strip and lands on the same nine cells used for scoring.
const Slots := preload("res://game/slots.gd")
const Strip := preload("res://art/slot_symbols.png")
const U := preload("res://game/ui_kit.gd")
const WIN_COLORS := [Color("#ffd36e"),Color("#87ecde"),Color("#ffad9c"),Color("#d4b2ff")]
const OVERVIEW_SECONDS := 1.8
const LINE_SECONDS := 1.65
var machine: Slots
var _showcase_elapsed := 0.0
var _pinned_index := -1
var _pinned_result: Array[Dictionary] = []

func pin_line(index: int) -> void:
	if machine != null and machine.has_result and not machine.active and index >= 0 and index < machine.wins.size():
		if index == _pinned_index and is_same(machine.wins,_pinned_result):
			return
		_pinned_index = index
		_pinned_result = machine.wins
	elif _pinned_index >= 0:
		_pinned_index = -1
		_pinned_result = []
	else:
		return
	_showcase_elapsed = 0.0
	queue_redraw()

func _pin_is_current() -> bool:
	return _pinned_index >= 0 and machine != null and machine.has_result and not machine.active and _pinned_index < machine.wins.size() and is_same(_pinned_result,machine.wins)

# Overview is followed by one pass through every paying line. The panel inherits
# the siege's pause state and is recreated on a table switch.
func _process(delta: float) -> void:
	if _pinned_index >= 0:
		if _pin_is_current():
			return
		pin_line(-1)
	if machine == null or machine.active or not machine.has_result or machine.wins.size() < 2:
		_showcase_elapsed = 0.0
		return
	if not is_visible_in_tree():
		return
	var previous := _featured_line()
	var cycle := OVERVIEW_SECONDS + machine.wins.size()*LINE_SECONDS
	_showcase_elapsed = fposmod(_showcase_elapsed+delta,cycle)
	if _featured_line() != previous:
		queue_redraw()

func _featured_line() -> int:
	if machine == null or machine.active or not machine.has_result or machine.wins.is_empty():
		return -1
	if _pin_is_current():
		return _pinned_index
	if machine.wins.size() == 1:
		return 0
	if _showcase_elapsed < OVERVIEW_SECONDS:
		return -1
	return mini(machine.wins.size()-1, floori((_showcase_elapsed-OVERVIEW_SECONDS)/LINE_SECONDS))

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = MOUSE_FILTER_IGNORE

func _draw() -> void:
	if machine == null:
		return
	var body := Rect2(4,5,size.x-22,size.y-12)
	draw_rect(Rect2(body.position+Vector2(3,4),body.size),Color("#111813"))
	draw_rect(body,Color("#745238"))
	draw_rect(body.grow(-2),Color("#cfaa69"))
	draw_rect(body.grow(-6),Color("#21362d"))
	var grid := Rect2(body.position+Vector2(12,12),body.size-Vector2(24,24))
	var has_lines := machine.has_result and not machine.wins.is_empty()
	if has_lines:
		grid.size.y -= 25
	var cell := grid.size / Slots.SIZE
	for col in Slots.SIZE:
		var position_on_strip := machine.reel_position(col) if machine.active else 0.0
		var top := floori(position_on_strip)
		var fraction := position_on_strip-top
		for row in (Slots.SIZE+1):
			var index := top+row
			var symbol:int
			if machine.active:
				if index >= machine.strips[col].size(): continue
				symbol = machine.strips[col][index]
			else:
				if row >= Slots.SIZE: continue
				symbol = machine.board[row*Slots.SIZE+col]
			var tile := Rect2(grid.position+Vector2(col*cell.x,(row-fraction)*cell.y),cell)
			var visible := tile.grow(-1).intersection(grid)
			if not visible.has_area(): continue
			var paper := Color("#eddbb1")
			if symbol >= Slots.Symbol.HORN:
				paper = Color("#e2ab94")
			draw_rect(visible,paper)
			var extent := floorf(minf(cell.x,cell.y)*0.76)
			var icon := Rect2((tile.get_center()-Vector2.ONE*extent*.5).round(),Vector2.ONE*extent)
			var clipped := icon.intersection(grid)
			if clipped.has_area():
				var uv := 32.0/extent
				draw_texture_rect_region(Strip,clipped,Rect2(Vector2(32*symbol,0)+(clipped.position-icon.position)*uv,clipped.size*uv))
			if machine.coin_cache and symbol == Slots.Symbol.COIN:
				draw_rect(visible.grow(-2),Color("#88602c"),false,4)
				draw_rect(visible.grow(-4),WIN_COLORS[0],false,2)
		var lock_age := machine.elapsed - machine.stop_time(col)
		if machine.active and lock_age >= 0 and lock_age < 0.17:
			draw_rect(Rect2(grid.position+Vector2(col*cell.x,0),Vector2(cell.x,grid.size.y)),Color(U.GOLD,1.0-lock_age/0.17),false,3)
	if has_lines:
		_draw_payouts(grid,cell)
	if machine.has_result:
		for row in Slots.SIZE:
			for col in Slots.SIZE:
				var symbol := machine.board[row*Slots.SIZE+col]
				if symbol == Slots.Symbol.HORN or symbol == Slots.Symbol.WASP:
					var tile := Rect2(grid.position+Vector2(col,row)*cell,cell)
					_draw_hazard_badge(tile,symbol)
	var mid := body.get_center().y
	var knob_y := mid-35.0
	if machine.active:
		knob_y += 54.0*smoothstep(0.0,0.096,machine.elapsed)*(1.0-smoothstep(0.10,0.31,machine.elapsed))
	draw_rect(Rect2(body.end.x,mid+8,10,8),Color("#967448"))
	draw_line(Vector2(size.x-9,mid+11),Vector2(size.x-8,knob_y),Color("#c9ba95"),4)
	draw_circle(Vector2(size.x-8,knob_y),7,Color("#893f3e"))
	draw_rect(Rect2(size.x-11,knob_y-4,4,2),Color("#ffc894"))

func _draw_payouts(grid: Rect2, cell: Vector2) -> void:
	var featured := _featured_line()
	var pinned := _pin_is_current()
	if featured >= 0 and machine.wins.size() > 1:
		var winner := machine.wins[featured]
		var winning_cells: Array[Vector2i] = []
		for step in int(winner.length):
			winning_cells.append(winner.start + winner.direction*step)
		for y in Slots.SIZE:
			for x in Slots.SIZE:
				if Vector2i(x,y) not in winning_cells:
					draw_rect(Rect2(grid.position+Vector2(x,y)*cell,cell).grow(-1),Color("#14241e70"))
		if pinned:
			for i in machine.wins.size():
				if i == featured:
					continue
				var other := machine.wins[i]
				var start := grid.position+(Vector2(other.start)+Vector2.ONE*0.5)*cell
				var end := start+Vector2(other.direction)*cell*(int(other.length)-1)
				draw_line(start,end,Color("#4b433875"),2)
	for i in machine.wins.size():
		if featured >= 0 and i != featured:
			continue
		var win := machine.wins[i]
		var tint: Color = WIN_COLORS[i % WIN_COLORS.size()]
		var first := grid.position+(Vector2(win.start)+Vector2.ONE*0.5)*cell
		var last: Vector2 = first + Vector2(win.direction)*cell*(int(win.length)-1)
		draw_line(first,last,Color("#473a36"),5)
		draw_line(first,last,tint,3)
		for step in int(win.length):
			var center := first + Vector2(win.direction)*cell*step
			draw_rect(Rect2(center-cell*0.5+Vector2(2,2),cell-Vector2(4,4)),tint,false,2)
			draw_circle(center,3,tint)
	var caption := "All %d lines   ·   %d gold total" % [machine.wins.size(),machine.last_return]
	if featured >= 0:
		var line := machine.wins[featured]
		var location := "Line %d/%d" % [featured+1,machine.wins.size()]
		if pinned:
			location = Slots.line_location(line)
		var payout := machine.stake*int(line.multiplier)
		caption = "%s  ·  %s %d×  ·  %d gold" % [location,Slots.SYMBOLS[line.symbol],line.multiplier,payout]
		if ThemeDB.fallback_font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x > grid.size.x:
			caption = "%s  ·  %d gold" % [location,payout]
	draw_string(ThemeDB.fallback_font,Vector2(grid.position.x,grid.end.y+18),caption,HORIZONTAL_ALIGNMENT_CENTER,grid.size.x,14,U.INK)

func _draw_hazard_badge(tile: Rect2, symbol: int) -> void:
	# Lettered pennants remain readable when the two danger colors look alike.
	var at := Vector2(tile.end.x-18,tile.position.y+2).round()
	draw_colored_polygon(PackedVector2Array([at,at+Vector2(16,0),at+Vector2(16,18),at+Vector2(8,14),at+Vector2(0,18)]),Color("#412934"))
	var glyph := [5,5,7,5,5] if symbol == Slots.Symbol.HORN else [17,17,21,21,10]
	var width := 3 if symbol == Slots.Symbol.HORN else 5
	var left := 8-width
	for y in glyph.size():
		for x in width:
			if int(glyph[y]) & (1 << (width-1-x)):
				draw_rect(Rect2(at+Vector2(left+x*2,2+y*2),Vector2(2,2)),Color("#ffe8ba"))
