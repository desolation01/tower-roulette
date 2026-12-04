extends Control
## Review a settled spin without consulting the current wave's active lane bonuses.

const U := preload("res://game/ui_kit.gd")
const Siege := preload("res://game/siege.gd")
const Roulette := preload("res://game/roulette.gd")
const RECEIPT_SIZE := Vector2(318,526)
const POCKET_COLORS := {"red": Color("#823f36"), "black": Color("#333a35"), "green": Color("#30684c")}

var scroller: ScrollContainer
var _list: VBoxContainer


func show_result(model: Siege) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	scroller = null
	_list = null
	custom_minimum_size = RECEIPT_SIZE
	size = RECEIPT_SIZE
	mouse_filter = Control.MOUSE_FILTER_PASS
	U.box(self,Rect2(Vector2.ZERO,RECEIPT_SIZE),U.BACK,U.EDGE)
	if model == null or model.spin_active or model.pocket < 0 or model.bets.is_empty():
		U.text(self,Rect2(14,10,290,32),"No settled ticket",18,U.SOFT,true)
		return

	var rows := Roulette.ticket_breakdown(model.bets,model.pocket)
	var winners: Array[Dictionary] = []
	var misses: Array[Dictionary] = []
	for row: Dictionary in rows:
		if row.returned > 0:
			winners.append(row)
		else:
			misses.append(row)

	_draw_pocket(model.pocket)
	_draw_amounts(model.stake,model.last_payout)
	U.box(self,Rect2(9,156,300,44),U.SURFACE)
	U.box(self,Rect2(9,156,3,44),U.GOLD if not winners.is_empty() else U.EDGE)
	U.text(self,Rect2(21,157,276,17),"Bonus fire earned",13,U.SOFT)
	var roads := "West road" if model.bet_lane == 0 else "East road"
	U.text(self,Rect2(21,173,276,24),"None this spin" if winners.is_empty() else roads,16,U.INK)

	scroller = ScrollContainer.new()
	scroller.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroller.focus_mode = Control.FOCUS_ALL
	scroller.accessibility_name = "Settled bets"
	U.place(scroller,self,Rect2(9,208,300,309))
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation",2)
	scroller.add_child(_list)
	_add_group("Winning bets",winners,U.GREEN)
	_add_group("Missed bets",misses,U.SOFT)

func set_table_width(width: float) -> void:
	custom_minimum_size.x = width
	size.x = width
	for item in get_children():
		item.position.x *= width / RECEIPT_SIZE.x
		item.size.x *= width / RECEIPT_SIZE.x
	if _list != null:
		for row in _list.get_children():
			for item in row.get_children():
				item.size.x = minf(item.size.x, width-43.0)


func _draw_pocket(pocket: int) -> void:
	var color := Roulette.color_of(pocket)
	U.box(self,Rect2(1,1,316,78),U.SURFACE)
	# Stepped corners and contrasting rim match the chips on the table.
	U.box(self,Rect2(14,12,61,52),U.GOLD)
	U.box(self,Rect2(10,17,69,42),U.GOLD)
	U.box(self,Rect2(16,14,57,48),POCKET_COLORS[color])
	U.box(self,Rect2(12,19,65,38),POCKET_COLORS[color])
	var number := U.text(self,Rect2(12,14,65,48),str(pocket),26,U.INK,true)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	U.text(self,Rect2(90,10,215,25),"Settled ticket",20,U.INK,true)
	U.text(self,Rect2(90,38,215,24),"%s pocket" % color.capitalize(),16,U.SOFT)


func _draw_amounts(stake: int, returned: int) -> void:
	var net := returned - stake
	var signed_net := "+%d" % net if net > 0 else ("−%d" % absi(net) if net < 0 else "0")
	var tint := U.GREEN if net > 0 else (U.RED if net < 0 else U.SOFT)
	var values := [str(stake),str(returned),signed_net]
	var colors := [U.INK,U.GOLD,tint]
	# Very large wagers get full-width values so every gold piece stays visible.
	var stacked := maxi(values[0].length(),maxi(values[1].length(),values[2].length())) > 8
	for i in 3:
		var caption: String = ["Stake","Returned","Net gold"][i]
		if stacked:
			var y := 82 + i * 23
			U.text(self,Rect2(14,y,94,22),caption,14,U.SOFT)
			var value := U.text(self,Rect2(108,y,195,22),values[i],15,colors[i])
			value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		else:
			var x := 14 + i * 101
			if i > 0:
				U.box(self,Rect2(x-7,94,1,42),U.EDGE)
			U.text(self,Rect2(x,84,91,22),caption,14,U.SOFT)
			U.text(self,Rect2(x,107,94,32),values[i],17,colors[i])


func _add_group(caption: String, rows: Array[Dictionary], tint: Color) -> void:
	var heading := U.box(_list,Rect2(),U.RAISED)
	heading.custom_minimum_size.y = 29
	U.text(heading,Rect2(8,1,260,27),"%s  ·  %d" % [caption,rows.size()],15,tint,true)
	for bet in rows:
		var entry := Control.new()
		entry.mouse_filter = Control.MOUSE_FILTER_IGNORE
		entry.custom_minimum_size.y = 49
		_list.add_child(entry)
		U.text(entry,Rect2(8,1,265,24),bet.label,15,U.INK)
		var calculation := "%d gold at %d×   ·   %d returned" % [bet.stake,bet.multiplier,bet.returned]
		var detail := U.text(entry,Rect2(8,24,265,22),calculation,13,tint)
		var width := detail.get_theme_font("font").get_string_size(calculation,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x
		if width > 265:
			# Keep large amounts fully readable in two lines.
			entry.custom_minimum_size.y += 21
			detail.text = "%d gold at %d×" % [bet.stake,bet.multiplier]
			U.text(entry,Rect2(8,45,265,21),"%d returned" % bet.returned,13,tint)
		U.box(entry,Rect2(8,entry.custom_minimum_size.y-1,266,1),U.EDGE)
