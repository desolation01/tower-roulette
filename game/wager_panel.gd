extends Control
## Shows the current wager and the landed pocket once the spin settles.

const U := preload("res://game/ui_kit.gd")
const Siege := preload("res://game/siege.gd")
const Roulette := preload("res://game/roulette.gd")
signal launch_requested(ticket: Array, lane: int)
signal blackjack_acted(action: String)
signal blackjack_fold_requested
signal slots_pulled
signal voucher_requested(kind: int)
signal ticket_odds_requested
signal report_requested
signal tower_report_requested
signal repair_requested
signal chip_placed
signal option_changed

var model: Siege
const TABLE_SIZE := Vector2(366,863)
const TOUCH_ROW_HEIGHT := 32.0
var _touch_width := TABLE_SIZE.x
var _touch_view_height := 320.0
var _expanded_wheel := true
var _touch_footer_y := 708.0
var touch_layout := false:
	set(enabled):
		if touch_layout == enabled:
			return
		touch_layout = enabled
		if model != null and is_inside_tree():
			render()
var ticket: Array = []
var chip := 1
var stake_input: SpinBox
var lane := 0
var rack: Control
var odds_button: Button
var deploy_button: Button
var repair_button: Button
var report_button: Button
var gate_caption: Label
const SlotView := preload("res://game/slot_view.gd")
const SlotReceipt := preload("res://game/slot_receipt.gd")
const RouletteReceipt := preload("res://game/roulette_receipt.gd")
var reviewing_roulette := false
var roulette_receipt: RouletteReceipt
var last_ticket_button: Button
var reuse_button: Button
const BlackjackTable := preload("res://game/blackjack_table.gd")
var show_blackjack := false
var blackjack_tab: Button
var blackjack_table: BlackjackTable
var blackjack_amount := 4
var show_slots := false
var show_slot_details := true
var pinned_line := -1
var _receipt_scroll := 0
var receipt: SlotReceipt
var receipt_toggle: Button
var _touch_paytable: VBoxContainer
var slot_amount := 1
var slot_max: Button
var slot_input: SpinBox
var slot_view: SlotView
var pull_button: Button
var start_button: Button
var roulette_tab: Button
var slots_tab: Button
const SpinView := preload("res://game/spin_view.gd")
var wheel_view: SpinView
var status_label: Label
var available_label: Label
var chip_buttons: Array[Button] = []
var quick_buttons: Array[Button] = []
var stake_steps: Array[Button] = []
var foes_value: Label
var battle_bar: Panel
var clean_status: Label
var last_hold: Label
var tower_report_button: Button
var last_reward: Label
var _displayed_wave := -1
var horn_status: Label
var frenzy_status: Label

func configure(siege: Siege) -> void:
	model = siege
	show_slots = false
	show_blackjack = false
	reviewing_roulette = false
	show_slot_details = true
	pinned_line = -1
	_receipt_scroll = 0
	slot_amount = 1
	blackjack_amount = 4
	render()

func render() -> void:
	var review_scroll := 0
	if reviewing_roulette and is_instance_valid(roulette_receipt) and is_instance_valid(roulette_receipt.scroller):
		review_scroll = roulette_receipt.scroller.scroll_vertical
	if is_instance_valid(receipt) and is_instance_valid(receipt.scroller) and model.slots.has_result:
		_receipt_scroll = receipt.scroller.scroll_vertical
	if is_instance_valid(rack):
		remove_child(rack)
		rack.queue_free()
	rack = Control.new()
	rack.mouse_filter = MOUSE_FILTER_IGNORE
	U.place(rack, self, Rect2(Vector2.ZERO,TABLE_SIZE))
	var background := U.box(rack,Rect2(Vector2.ZERO,TABLE_SIZE),U.SURFACE,U.EDGE)
	background.add_theme_stylebox_override("panel",U.felt())
	U.box(rack, Rect2(0, 0, 46, 3), U.GOLD)
	wheel_view = null
	slot_view = null
	blackjack_table = null
	last_ticket_button = null
	roulette_receipt = null
	reuse_button = null
	receipt = null
	receipt_toggle = null
	_touch_paytable = null
	slot_input = null
	pull_button = null
	start_button = null
	available_label = null
	stake_input = null
	deploy_button = null
	odds_button = null
	chip_buttons.clear()
	quick_buttons.clear()
	stake_steps.clear()
	roulette_tab = U.button(rack,Rect2(18,12,105,37),"Roulette",_select_mode.bind(false),false,17)
	slots_tab = U.button(rack,Rect2(128,12,88,37),"Slots",_select_mode.bind(true),false,17)
	blackjack_tab = U.button(rack,Rect2(221,12,117,37),"Blackjack",select_blackjack,false,16)
	var selected := blackjack_tab if show_blackjack else slots_tab if show_slots else roulette_tab
	U.paint_button(selected, U.SURFACE, U.GOLD,U.GOLD)
	if not touch_layout and not show_slots and not show_blackjack and not reviewing_roulette and model.pocket >= 0 and not model.spin_active:
		var fill := Color("#673b34") if Roulette.color_of(model.pocket) == "red" else U.RAISED
		if model.pocket == 0:
			fill = Color("#345c48")
		U.box(rack,Rect2(18,55,320,44),fill,U.GOLD if model.last_payout > model.stake else U.EDGE)
	var paid := model.slots.has_result and model.slots.last_return > model.slots.stake if show_slots else model.last_payout > model.stake
	status_label = U.text(rack,Rect2(24,54,310,47),"",17,U.GOLD if paid else U.INK,false,true)
	if show_blackjack:
		status_label.hide()
		blackjack_table = BlackjackTable.new()
		U.place(blackjack_table,rack,Rect2(20,2 if touch_layout else 68,318,254 if touch_layout else 354))
		blackjack_table.configure(model,Roulette.total(ticket),blackjack_amount,touch_layout)
		blackjack_table.acted.connect(func(action: String): blackjack_acted.emit(action))
		blackjack_table.folded.connect(func(): blackjack_fold_requested.emit())
		blackjack_table.amount_changed.connect(func(value: int): blackjack_amount = value)
		if model.phase == "planning" and not touch_layout:
			start_button = U.button(rack,Rect2(20,666,318,33),"",_launch_from_slots,false,16)
	elif show_slots:
		_slot_machine()
	elif model.spin_active:
		_spinning()
	elif reviewing_roulette and model.pocket >= 0:
		status_label.hide()
		_roulette_result()
		roulette_receipt.scroller.set_deferred("scroll_vertical",review_scroll)
	else:
		_planning()
	U.box(rack, Rect2(20, 708, 318, 1), U.EDGE)
	foes_value = U.text(rack, Rect2(20, 714, 200, 30), "", 18, U.INK, true)
	foes_value.clip_text = true
	clean_status = U.text(rack,Rect2(222,716,116,25),"",14,U.GREEN)
	clean_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	clean_status.mouse_filter = MOUSE_FILTER_PASS
	clean_status.tooltip_text = "Hold the wave without a single breach to earn %d extra gold." % Siege.CLEAN_DEFENSE_GOLD
	U.box(rack, Rect2(20, 748, 318, 5), U.RAISED)
	battle_bar = U.box(rack, Rect2(20, 748, 318, 5), U.GOLD)
	horn_status = _hazard_status(20, Siege.Slots.Symbol.HORN)
	frenzy_status = _hazard_status(180, Siege.Slots.Symbol.WASP)
	gate_caption = U.text(rack, Rect2(20, 786, 170, 28), "Gate repair", 20, U.INK, true)
	report_button = U.button(rack,Rect2(20,782,168,40),"Gate report",func(): report_requested.emit(),false,15)
	report_button.tooltip_text = "Locate approaching raiders, repair the gate, or review the last three breaches."
	repair_button = U.button(rack, Rect2(198, 782, 140, 40), "Repair  ·  %d" % model.REPAIR_COST, func(): repair_requested.emit(), false, 15)
	repair_button.tooltip_text = "Restore up to %d gate health." % model.REPAIR_HP
	last_hold = U.text(rack,Rect2(20,823,218,18),"",12,U.SOFT)
	last_reward = U.text(rack,Rect2(20,841,218,18),"",12,U.GOLD)
	last_hold.clip_text = true
	last_reward.clip_text = true
	var bounds := Rect2(20,825,318,33) if model.last_wave_result.is_empty() else Rect2(240,825,98,33)
	tower_report_button = U.button(rack,bounds,"Tower report",func(): tower_report_requested.emit(),false,14)
	tower_report_button.tooltip_text = "Inspect shots, damage, kills and Frost slows for each turret."
	_displayed_wave = -1
	if touch_layout:
		_expand_touch_rows(background)
	refresh_combat()

func touch_height() -> float:
	return rack.size.y if is_instance_valid(rack) else TABLE_SIZE.y

func set_touch_width(width: float, view_height := 320.0) -> void:
	width = maxf(1.0, floorf(width))
	if is_equal_approx(_touch_width,width) and is_equal_approx(_touch_view_height,view_height):
		return
	_touch_width = width
	_touch_view_height = view_height
	if touch_layout and model != null and is_inside_tree():
		render()

func _table_width(units: float) -> float:
	return units * (_touch_width - 16) / 318.0 if touch_layout else units

func _table_x(x: float) -> float:
	return 8.0 + _table_width(x - 20.0) if touch_layout else x

func _expand_touch_rows(background: Control) -> void:
	# Reflow the footer before measuring the additional height of each touch row.
	var extra_rows := 0.0
	roulette_tab.hide()
	slots_tab.hide()
	blackjack_tab.hide()
	# The Gate button in the HUD bar opens the same report and repair, and the HUD's
	# Start button launches the wave, so the touch table leaves out both duplicates.
	for item in [gate_caption, report_button, repair_button, deploy_button, start_button]:
		if is_instance_valid(item):
			item.hide()
	var gate_row := 46.0
	extra_rows -= gate_row
	for item in rack.get_children():
		if item.position.y >= 800:
			item.position.y -= gate_row
	if show_blackjack:
		var shift := 708.0 - (blackjack_table.size.y+12)
		for item in rack.get_children():
			if item.position.y >= 708:
				item.position.y -= shift
		extra_rows -= shift
	elif is_instance_valid(stake_input):
		extra_rows += _touch_footer_y - 708.0
		for item in rack.get_children():
			if item.position.y >= 708:
				item.position.y += _touch_footer_y - 708.0
	elif is_instance_valid(slot_input):
		# Reels, wager and lever share the first panel. Receipts and paytable follow.
		var paytable_growth := 0.0
		if is_instance_valid(_touch_paytable):
			paytable_growth = _touch_paytable.get_combined_minimum_size().y - 161.0
		extra_rows += paytable_growth - 275.0
		for item in rack.get_children():
			if item.position.y >= 666:
				item.position.y += paytable_growth - 275.0
			elif item.position.y >= 455:
				item.position.y -= 275.0
			elif item is Label and item.position.y == 330:
				item.position = Vector2(20,152)
		slot_view.position = Vector2(17,3)
		slot_view.size = Vector2(127,143)
		slot_input.position = Vector2(183,35)
		slot_input.size = Vector2(94,37)
		slot_input.get_line_edit().alignment = HORIZONTAL_ALIGNMENT_CENTER
		for i in 2:
			var step := -1 if i == 0 else 1
			var b := U.button(rack,Rect2(142 if i == 0 else 302,35,36,37),"−" if i == 0 else "+",func(): slot_input.value += step,false,17)
			b.accessibility_name = "Decrease stake" if i == 0 else "Increase stake"
			stake_steps.append(b)
		available_label.position = Vector2(142,4)
		available_label.size = Vector2(196,29)
		slot_max.position = Vector2(142,78)
		slot_max.size = Vector2(53,40)
		pull_button.position = Vector2(200,78)
		pull_button.size = Vector2(138,40)
		status_label.position = Vector2(142,118)
		status_label.size = Vector2(196,28)
		status_label.add_theme_font_size_override("font_size",13)
		status_label.clip_text = true
	elif is_instance_valid(wheel_view):
		status_label.position = Vector2(24,3)
		wheel_view.position = Vector2(23,46)
		var wheel_height := clampf(_touch_view_height-54,96,250)
		wheel_view.size = Vector2(316,wheel_height)
		for item in rack.get_children():
			if item.position.y >= 500:
				item.position.y -= 439-wheel_height
		extra_rows -= 439-wheel_height
	elif reviewing_roulette:
		for item in rack.get_children():
			if item.position.y >= 50:
				item.position.y -= 50
		extra_rows -= 50

	# Each original row can contain several controls. Add its extra height once.
	var gaps := {}
	for item in rack.get_children():
		if (item is Button or item is SpinBox) and item.visible:
			var row_height := float(item.get_meta("row_height",item.size.y))
			var extra := maxf(0,TOUCH_ROW_HEIGHT-row_height)
			if extra > 0:
				var end_y: float = item.position.y+row_height
				gaps[end_y] = maxf(gaps.get(end_y,0.0),extra)
	var row_ends := gaps.keys()
	row_ends.sort()
	for item in rack.get_children():
		if item == background:
			continue
		var offset := 0.0
		for end_y: float in row_ends:
			if end_y > item.position.y:
				break
			offset += gaps[end_y]
		item.position.y += offset
		var original_x: float = item.position.x
		item.position.x = maxf(0, _table_x(original_x))
		if item is TextureRect:
			item.size.x = minf(item.size.y, _table_width(item.size.x))
		elif item is RouletteReceipt or item is SlotReceipt:
			item.set_table_width(_table_width(318))
		else:
			item.size.x = maxf(1.0, _table_width(item.size.x))
		if item is Button or item is SpinBox:
			item.size.y = maxf(item.size.y,TOUCH_ROW_HEIGHT)
		if item is Button:
			item.add_theme_font_size_override("font_size", maxi(14, item.get_theme_font_size("font_size")))
	var height := TABLE_SIZE.y + extra_rows
	for extra: float in gaps.values():
		height += extra
	rack.size = Vector2(_touch_width,height)
	background.size = rack.size
	size = rack.size

func _select_mode(slots_requested: bool) -> void:
	if not show_blackjack and slots_requested == show_slots:
		return
	show_blackjack = false
	show_slots = slots_requested
	render()
	option_changed.emit()


func select_blackjack() -> void:
	if show_blackjack: return
	show_blackjack = true
	show_slots = false
	render()
	option_changed.emit()


func _slot_machine() -> void:
	slot_view = SlotView.new()
	slot_view.machine = model.slots
	U.place(slot_view,rack,Rect2(15,102,330,223))
	_caption(330,"STAKE   ·   ABOUT 46% OF SPINS PAY GOLD")
	slot_input = SpinBox.new()
	slot_input.min_value = 1
	slot_input.max_value = model.slots.stake if model.slots.active else maxi(1,model.brass-Roulette.total(ticket))
	slot_input.value = model.slots.stake if model.slots.active else clampi(slot_amount,1,int(slot_input.max_value))
	slot_input.update_on_text_changed = true
	slot_input.suffix = "gold"
	U.place(slot_input,rack,Rect2(20,355,131,39))
	_style_stake(slot_input)
	slot_input.value_changed.connect(func(v:float): slot_amount=int(v))
	available_label = U.text(rack,Rect2(164,355,174,39),"",16,U.GOLD)
	slot_max = U.button(rack,Rect2(20,407,63,49),"Max",func(): slot_input.value = slot_input.max_value)
	pull_button = U.button(rack,Rect2(89,407,249,49),"Pull reels",_pull_slots,true,18)
	var reserved := Roulette.total(ticket)
	if reserved > 0:
		U.text(rack,Rect2(20,458,318,18),"%d gold reserved for roulette" % reserved,13,U.MUTED)
	if model.slots.has_result:
		receipt_toggle = U.button(rack,Rect2(209,474,129,26),"Paytable" if show_slot_details else "Spin details",_toggle_slot_details,false,14)
	if model.slots.has_result and show_slot_details:
		_caption(479,"LAST SPIN")
		receipt = SlotReceipt.new()
		U.place(receipt,rack,Rect2(20,503,318,159))
		receipt.configure(model.slots)
		receipt.scroller.set_deferred("scroll_vertical",_receipt_scroll)
		receipt.line_selected.connect(_select_slot_line)
		receipt.voucher_selected.connect(func(kind:int): voucher_requested.emit(kind))
		receipt.set_selected_line(pinned_line)
		slot_view.pin_line(pinned_line)
	else:
		_caption(479,"THREE IN LINE · 3× MIN")
		_slot_paytable()
	if model.phase == "planning":
		start_button = U.button(rack,Rect2(20,666,318,33),"",_launch_from_slots,false,16)

func _toggle_slot_details() -> void:
	show_slot_details = not show_slot_details
	pinned_line = -1
	render()
	receipt_toggle.grab_focus()
	option_changed.emit()

func _select_slot_line(index: int) -> void:
	pinned_line = -1 if index == pinned_line else index
	receipt.set_selected_line(pinned_line)
	slot_view.pin_line(pinned_line)

func _slot_paytable() -> void:
	if touch_layout:
		_touch_paytable = VBoxContainer.new()
		_touch_paytable.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_touch_paytable.add_theme_constant_override("separation",3)
		U.place(_touch_paytable,rack,Rect2(20,501,318,0))
	_slot_rule(501, [], "Adjacent middle-row pair", "1.5×")
	_slot_rule(519, [], "Adjacent pairs in two rows", "1.2×")
	_slot_rule(537, [0,1,3], "Coin, ruby or clover", "4×")
	_slot_rule(555, [4], "Three crowns", "25×")
	_slot_rule(573, [2], "Bell", "3× + 3 gate HP")
	_slot_rule(591, [5,6], "Ballista or Frost", "3× + free tower")
	_slot_rule(609, [0], "%d+ coins, no line win" % model.Slots.CACHE_COINS, "%d× coin cache" % model.Slots.CACHE_PAY)
	_slot_rule(627, [7], "Any war horn", "+%d enemy scouts" % Siege.HORN_SCOUTS)
	_slot_rule(645, [8], "Any frenzy wasp", "Enemies +%d%% for %ds" % [roundi(100 * Siege.FRENZY_BONUS), Siege.FRENZY_SECONDS])

func _symbol_icon(parent: Control, symbol: int, bounds: Rect2) -> void:
	var art := AtlasTexture.new()
	art.atlas = SlotView.Strip
	art.region = Rect2(symbol*32,0,32,32)
	var icon := TextureRect.new()
	icon.texture = art
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	U.place(icon,parent,bounds)

func _hazard_status(x: int, symbol: int) -> Label:
	var label := U.text(rack,Rect2(x+23,756,138,23),"",14,Color("#ffc398"))
	_symbol_icon(label,symbol,Rect2(-23,2,20,20))
	return label

func _slot_rule(y:int, symbols:Array, label:String, reward:String) -> void:
	if is_instance_valid(_touch_paytable):
		var row := U.box(_touch_paytable,Rect2(),U.BACK)
		row.custom_minimum_size.y = 50
		for i in symbols.size():
			_symbol_icon(row,symbols[i],Rect2(5+i*15,13,24,24))
		U.text(row,Rect2(63,1,195,24),label,16,U.INK)
		U.text(row,Rect2(63,23,195,24),reward,16,U.GOLD)
		return
	for i in symbols.size():
		_symbol_icon(rack,symbols[i],Rect2(20+i*14,y+2,17,17))
	var text_x := 24+14*symbols.size()
	U.text(rack,Rect2(text_x,y,177,18),label,14,U.SOFT)
	var value := U.text(rack,Rect2(193,y,145,18),reward,14,U.GOLD)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _launch_from_slots() -> void:
	if model.phase == "planning":
		launch_requested.emit(ticket,lane)


func _pull_slots() -> void:
	if not show_slots or not is_instance_valid(slot_input):
		return
	if model.start_slots(int(slot_input.value),Roulette.total(ticket)):
		pinned_line = -1
		_receipt_scroll = 0
		show_slot_details = true
		slots_pulled.emit()
		render()


func _refresh_slots(available: int) -> void:
	var machine := model.slots
	if is_instance_valid(receipt):
		receipt.update_vouchers(model.tower_vouchers,model.can_manage())
	slot_view.queue_redraw()
	slot_input.max_value = machine.stake if machine.active else maxi(1,available)
	slot_input.editable = not machine.active and model.can_manage()
	slot_max.disabled = not slot_input.editable or available < 1
	pull_button.disabled = machine.active or not model.can_manage() or available < int(slot_input.value)
	pull_button.text = "Reels spinning" if machine.active else "Pull reels"
	pull_button.tooltip_text = "Each spin has the same odds at every stake. Gold payouts include the stake."
	if machine.active:
		status_label.text = "Reels in motion   ·   %d gold in play" % machine.stake
	elif machine.has_result:
		var result := "%s   ·   %s gold" % [machine.result_title(),U.gold_amount(machine.last_return)] if machine.last_return > 0 else "No gold won"
		status_label.text = result
		if not machine.effects.is_empty():
			var summary := str(machine.effects[0])
			if machine.effects.size() > 1:
				summary += "   ·   +%d more" % (machine.effects.size()-1)
			status_label.text += "\n" + summary
			status_label.tooltip_text = "\n".join(machine.effects)
			status_label.mouse_filter = Control.MOUSE_FILTER_PASS
	else:
		status_label.text = "8 paylines" if touch_layout else "Three across, down or diagonally pay 3× or more.\nEnemy icons trigger anywhere."
	available_label.text = "Available %s" % model.gold_text(available)
	available_label.tooltip_text = "%d gold reserved on the roulette table." % Roulette.total(ticket)
	if is_instance_valid(start_button):
		start_button.text = "Start siege" if ticket.is_empty() else "Spin roulette & start siege"


func _amount(kind: String) -> int:
	var sum := 0
	for bet in ticket:
		if bet.kind == kind:
			sum += int(bet.amount)
	return sum

func _place(kind: String, number: int) -> void:
	if kind not in Roulette.OUTSIDE or not model.can_manage() or model.spin_active: return
	if is_instance_valid(stake_input):
		chip = int(stake_input.value)
	if chip < 1 or chip > model.brass - Roulette.total(ticket): return
	show_slots = false
	show_blackjack = false
	reviewing_roulette = false
	ticket.append({"kind":kind,"pick":number,"amount":chip})
	render()
	chip_placed.emit()

func _bet_choices(y: int, row_height: int) -> void:
	for i in Roulette.OUTSIDE.size():
		var kind: String = Roulette.OUTSIDE[i]
		var title := "1–18" if kind == "low" else "19–36" if kind == "high" else kind.capitalize()
		var bounds := Rect2(20+(i%2)*163,y+floori(i/2.0)*(row_height+5),155,row_height)
		var amount := _amount(kind)
		var b := U.button(rack,bounds,title,_place.bind(kind,0),false,16)
		_bet_cell(b,kind,amount)
		b.tooltip_text = "%s · %d gold placed · 18 of 37 pockets · Returns 2× including stake" % [title,amount]
		b.accessibility_name = b.tooltip_text
		chip_buttons.append(b)

## A gold-lined table cell; the placed stake sits on it as a chip.
func _bet_cell(b: Button, kind: String, amount: int) -> void:
	var states := {"normal":0.0,"hover":0.1,"pressed":0.22,"hover_pressed":0.22,"disabled":0.0}
	for key in states:
		var line := U.style(Color(U.GOLD,states[key] + (0.12 if amount else 0.0)),Color("#f6dc96") if amount else U.GOLD,2)
		if key == "disabled":
			line.border_color = Color(U.GOLD,0.35)
		b.add_theme_stylebox_override(key,line)
	for key in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color"]:
		b.add_theme_color_override(key,U.INK)
	b.draw.connect(func():
		var h := b.size.y
		if kind in ["red","black"]:
			var c := Vector2(18,h*0.5)
			var r := minf(9.0,h*0.28)
			var diamond := PackedVector2Array([c+Vector2(0,-r),c+Vector2(r*1.3,0),c+Vector2(0,r),c+Vector2(-r*1.3,0)])
			b.draw_colored_polygon(diamond,U.CHIP_RED if kind == "red" else Color("#101010"))
			b.draw_polyline(diamond + PackedVector2Array([diamond[0]]),U.CREAM if kind == "black" else U.SHADOW,1.0)
		if amount:
			var r := h*0.5-4
			var c := Vector2(b.size.x-r-6,h*0.5)
			U.draw_chip(b,c,r,U.CHIP_RED,false)
			var font: Font = U.PIXEL
			var px := clampi(roundi(r*0.9),9,14)
			var text := str(amount)
			var at := c + Vector2(-r,px*0.35)
			b.draw_string_outline(font,at,text,HORIZONTAL_ALIGNMENT_CENTER,r*2,px,3,U.SHADOW)
			b.draw_string(font,at,text,HORIZONTAL_ALIGNMENT_CENTER,r*2,px,U.INK))

func _touch_betting() -> void:
	var available := model.brass - Roulette.total(ticket)
	var wheel := SpinView.new()
	wheel.model = model
	wheel.mouse_filter = MOUSE_FILTER_IGNORE
	wheel.mark_ticket(ticket)
	wheel.thumbnail = true
	U.place(wheel,rack,Rect2(18,2,103,74))
	var zoom_button := U.button(rack,Rect2(20,74,98,28),"Hide wheel" if _expanded_wheel else "View wheel",func():
		_expanded_wheel = not _expanded_wheel
		render(),false,13)
	zoom_button.accessibility_name = zoom_button.text
	available_label = U.text(rack,Rect2(124,4,214,21),"",14,U.GOLD)
	stake_input = SpinBox.new()
	stake_input.update_on_text_changed = true
	stake_input.min_value = 1
	stake_input.max_value = maxi(1,available)
	stake_input.value = clampi(chip,1,maxi(1,available))
	chip = int(stake_input.value)
	stake_input.suffix = "gold"
	U.place(stake_input,rack,Rect2(167,29,126,36))
	_style_stake(stake_input)
	stake_input.get_line_edit().alignment = HORIZONTAL_ALIGNMENT_CENTER
	stake_input.value_changed.connect(func(v:float): chip=int(v))
	for i in 2:
		var step := -1 if i == 0 else 1
		var b := U.button(rack,Rect2(124 if i == 0 else 298,29,40,36),"−" if i == 0 else "+",func(): stake_input.value += step,true,17)
		b.accessibility_name = "Decrease stake" if i == 0 else "Increase stake"
		stake_steps.append(b)
	for i in 3:
		var amount: int = [1,5,available][i]
		var b := U.button(rack,Rect2(124 + i*72,68,69,32),["1","5","Max"][i],func(): stake_input.value = model.brass-Roulette.total(ticket) if i == 2 else amount,false,14)
		_stake_chip(b,i)
		quick_buttons.append(b)
	_caption(106,"CHOOSE A BET   ·   RETURNS 2×")
	_bet_choices(128,35)
	var y := 250
	_caption(y,"BONUS FIRE ON A WIN")
	for i in 2:
		var b := U.button(rack,Rect2(20+163*i,y+21,155,34),"West road" if i==0 else "East road",func():lane=i;render();option_changed.emit(),false,14)
		b.disabled = i == 1 and model.east_road.is_empty()
		if b.disabled:
			b.text = "East · wave 5"
		if i == lane:
			U.paint_button(b,U.SURFACE,U.GOLD,U.GOLD)
	y += 61
	var undo := U.button(rack,Rect2(20,y,155,35),"Undo chip",func():ticket.pop_back();render();option_changed.emit(),false,14)
	undo.disabled = ticket.is_empty()
	odds_button = U.button(rack,Rect2(183,y,155,35),"Ticket odds",func():ticket_odds_requested.emit(),false,14)
	odds_button.disabled = ticket.is_empty()
	y += 41
	if model.pocket >= 0:
		last_ticket_button = U.button(rack,Rect2(20,y,318,35),"Last spin receipt",_set_roulette_review.bind(true),false,14)
		y += 40
	status_label.position = Vector2(20,y)
	status_label.size = Vector2(318,41)
	status_label.add_theme_font_size_override("font_size",14)
	_touch_footer_y = y+46
	if _expanded_wheel:
		var height := clampf(_touch_view_height-14,108,248)
		for control in rack.get_children():
			if control != wheel and control != rack.get_child(0):
				control.position.y += height+6
		wheel.thumbnail = false
		wheel.position = Vector2(20,2)
		wheel.size = Vector2(318,height)
		_touch_footer_y += height+6

## The stake readout is a dark inlay framed in gold.
func _style_stake(input: SpinBox) -> void:
	var field := input.get_line_edit()
	var inlay := U.style(Color(U.SHADOW,0.55),U.GOLD,2)
	inlay.set_corner_radius_all(4)
	for key in ["normal","focus","read_only"]:
		field.add_theme_stylebox_override(key,inlay)
	field.add_theme_font_override("font",U.PIXEL)
	field.add_theme_color_override("font_color",U.GOLD)

## Quick stakes are poker chips: white 1, red 5, black Max.
func _stake_chip(b: Button, i: int) -> void:
	U.chip(b,[Color("#e9e4d8"),U.CHIP_RED,Color("#1d1d1d")][i],Color("#2b5fa8") if i == 0 else U.INK)

func _planning() -> void:
	if touch_layout:
		_touch_betting()
		return
	var available := model.brass - Roulette.total(ticket)
	_caption(101,"CHIP VALUE")
	if model.pocket >= 0:
		last_ticket_button = U.button(rack,Rect2(205,100,133,22),"Spin receipt",_set_roulette_review.bind(true),false,14)
	stake_input = SpinBox.new()
	stake_input.update_on_text_changed = true
	stake_input.min_value = 1
	stake_input.max_value = maxi(1,available)
	stake_input.value = clampi(chip,1,maxi(1,available))
	chip = int(stake_input.value)
	stake_input.suffix = "gold"
	U.place(stake_input,rack,Rect2(20,123,155,34))
	_style_stake(stake_input)
	stake_input.value_changed.connect(func(v:float): chip=int(v))
	for i in 3:
		var amount: int = [1,5,available][i]
		var b := U.button(rack,Rect2(185+i*53,123,49,34),["1","5","Max"][i],func(): stake_input.value=model.brass-Roulette.total(ticket) if i == 2 else amount)
		_stake_chip(b,i)
		quick_buttons.append(b)
	var preview := SpinView.new()
	preview.model = model
	preview.mouse_filter = MOUSE_FILTER_IGNORE
	preview.mark_ticket(ticket)
	U.place(preview,rack,Rect2(20,166,318,170))
	_caption(346,"CHOOSE A BET   ·   RETURNS 2×")
	_bet_choices(370,44)
	_caption(522,"BONUS FIRE ON A WIN")
	for i in 2:
		var count := model.lanes.count(i) + model.lanes.count(-1)
		var text := "%s  ·  %d %s" % [["West","East"][i],count,"tower" if count == 1 else "towers"]
		var b := U.button(rack,Rect2(20+i*163,543,155,32),text,func(): lane=i;option_changed.emit();render(),false,15)
		b.tooltip_text = "A winning bet gives these towers a follow-up shot on this road until the wave ends. Bridge towers count on either side."
		if i == 1 and model.east_road.is_empty():
			b.text = "East · wave 5"
			b.disabled = true
		if i==lane: U.paint_button(b,U.SURFACE,U.GOLD,U.GOLD)
	available_label = U.text(rack,Rect2(20,583,210,30),"",15,U.GOLD)
	var undo := U.button(rack,Rect2(232,581,106,32),"Undo chip",func(): ticket.pop_back();option_changed.emit();render(),false,14)
	undo.disabled = ticket.is_empty()
	var spin_width := 318 if ticket.is_empty() else 181
	deploy_button = U.button(rack,Rect2(20,625,spin_width,49),"",submit,true,16)
	if ticket.is_empty():
		U.text(rack,Rect2(20,630 if touch_layout else 680,320,19),"Zero loses all six bets.",13,U.MUTED)
	else:
		var odds_bounds := Rect2(20,625,318,49) if touch_layout else Rect2(209,625,129,49)
		odds_button = U.button(rack,odds_bounds,"Ticket odds",func(): ticket_odds_requested.emit(),false,16)
		odds_button.tooltip_text = "Inspect all 37 outcomes before spinning."
		var stake := Roulette.total(ticket)
		var profitable := Roulette.net_counts(Roulette.ticket_returns(ticket),stake)[0]
		U.text(rack,Rect2(20,680,320,19),"%d of 37 pockets earn a net profit." % profitable,14,U.SOFT)


func _set_roulette_review(open: bool) -> void:
	reviewing_roulette = open
	render()
	if is_instance_valid(last_ticket_button):
		last_ticket_button.grab_focus()
	option_changed.emit()

func _roulette_result() -> void:
	roulette_receipt = RouletteReceipt.new()
	U.place(roulette_receipt,rack,Rect2(20,59,318,526))
	roulette_receipt.show_result(model)
	reuse_button = U.button(rack,Rect2(20,606,318,39),"",_reuse_ticket,false,16)
	last_ticket_button = U.button(rack,Rect2(20,656,318,40),"Back to bets",_set_roulette_review.bind(false),true,16)

func _reusable_kinds() -> bool:
	return not model.bets.is_empty() and model.bets.all(func(bet: Dictionary) -> bool: return bet.get("kind","") in Roulette.OUTSIDE)

func _reuse_ticket() -> void:
	if model.spin_active or model.pocket < 0 or not model.can_manage() or not ticket.is_empty() or model.brass < model.stake or not _reusable_kinds():
		return
	ticket = model.bets.duplicate(true)
	lane = model.bet_lane
	reviewing_roulette = false
	render()
	if is_instance_valid(odds_button):
		odds_button.grab_focus()
	chip_placed.emit()

func _caption(y: int, caption: String) -> void:
	U.text(rack, Rect2(20, y, 318 if touch_layout else 288, 18), caption, 14 if touch_layout else 12, U.GREEN)

func _spinning() -> void:
	wheel_view = SpinView.new()
	wheel_view.model = model
	wheel_view.mark_ticket(model.bets)
	wheel_view.mouse_filter = MOUSE_FILTER_IGNORE
	U.place(wheel_view,rack,Rect2(23,145,320,320))
	U.text(rack,Rect2(25,502,312,38),"%d gold in play" % model.stake,24,U.GOLD,true)
	var counts := Roulette.net_counts(wheel_view.payouts,model.stake)
	U.text(rack,Rect2(25,551,312,30),"Net outcomes across all 37 pockets",15,U.SOFT)
	var titles := ["Profit","Even","Loss"]
	var colors := [U.GREEN,U.GOLD,U.RED]
	for i in counts.size():
		U.text(rack,Rect2(25+104*i,583,103,27),"%s  %d" % [titles[i],counts[i]],16,colors[i])
	U.text(rack,Rect2(25,620,312,46),"The wheel marks the %d pockets that return gold." % wheel_view.covered.count(1),14,U.MUTED,false,true)


func _refresh_wave_result() -> void:
	var result := model.last_wave_result
	if result.is_empty() or _displayed_wave == int(result.wave):
		return
	_displayed_wave = result.wave
	tower_report_button.position.x = _table_x(240)
	tower_report_button.size.x = _table_width(98)
	last_hold.text = "Wave %d held   ·   %d stopped   ·   %d breached" % [result.wave,result.defeated,result.escaped]
	last_reward.text = "+%d gold" % (int(result.base_gold)+int(result.clean_gold))
	if result.clean_gold > 0:
		last_reward.text += " (%d bonus)" % result.clean_gold
	last_reward.text += "   ·   +%d score" % result.score_bonus
	if result.seal:
		last_reward.text += "   ·   +1 seal"

func refresh_combat() -> void:
	_refresh_wave_result()
	var available := model.brass - Roulette.total(ticket)
	roulette_tab.text = "Roulette  •" if model.spin_active else "Roulette"
	slots_tab.text = "Slots  •" if model.slots.active else "Slots"
	blackjack_tab.text = "Blackjack •" if model.blackjack.phase == "player" else "Blackjack"
	if show_blackjack:
		blackjack_table.reserved = Roulette.total(ticket)
		blackjack_table.refresh()
		if is_instance_valid(start_button):
			start_button.text = "Start siege" if ticket.is_empty() else "Spin roulette & start siege"
	elif show_slots:
		_refresh_slots(available)
	elif model.spin_active:
		status_label.text = "Ball in motion   ·   %d s" % maxi(1,ceili(model.SPIN_TIME*(1.0-model.spin_progress())))
		if is_instance_valid(wheel_view):
			wheel_view.queue_redraw()
	else:
		if model.pocket < 0:
			status_label.text = "Choose a chip, then place your bets."
		else:
			status_label.text = "%d %s   ·   %d gold returned\n%+d net on %d gold staked" % [model.pocket,Roulette.color_of(model.pocket),model.last_payout,model.last_payout-model.stake,model.stake]
	if is_instance_valid(stake_input):
		stake_input.max_value = maxi(1,available)
		available_label.text = "Bet %d   ·   Available %s" % [Roulette.total(ticket),model.gold_text(available)]
		for b in chip_buttons:
			b.disabled = available <= 0 or not model.can_manage()
		for i in quick_buttons.size():
			quick_buttons[i].disabled = available < (5 if i == 1 else 1)
	if not stake_steps.is_empty():
		var input := slot_input if show_slots else stake_input
		stake_steps[0].disabled = not input.editable or input.value <= input.min_value
		stake_steps[1].disabled = not input.editable or input.value >= input.max_value
	if is_instance_valid(deploy_button):
		if model.phase == "planning":
			deploy_button.text = "Start siege" if ticket.is_empty() else "Spin & start siege"
		else:
			deploy_button.text = "Place chips to spin" if ticket.is_empty() else "Spin  ·  %d gold" % Roulette.total(ticket)
		deploy_button.disabled = not model.can_manage() or (model.phase != "planning" and ticket.is_empty())
	if is_instance_valid(reuse_button):
		reuse_button.disabled = not model.can_manage() or not ticket.is_empty() or model.brass < model.stake or not _reusable_kinds()
		reuse_button.text = "Copy bets to table  ·  %d gold" % model.stake
		if not _reusable_kinds():
			reuse_button.text = "Previous bets unavailable"
		elif not ticket.is_empty():
			reuse_button.text = "Current ticket already has chips"
		elif model.brass < model.stake:
			reuse_button.text = "Need %d more gold to reuse" % (model.stake-model.brass)
		reuse_button.tooltip_text = "Copy the original chips and road to an empty ticket. Review or undo chips before spinning."
	foes_value.text = ("Wave %d · %d raiders" if touch_layout else "Wave %d   ·   %d raiders") % [model.wave, model.remaining]
	clean_status.visible = model.can_manage()
	clean_status.text = "Clean hold +%d gold" % Siege.CLEAN_DEFENSE_GOLD if model.wave_escaped == 0 else "%d breached" % model.wave_escaped
	if touch_layout and model.wave_escaped == 0:
		clean_status.text = "Clean +%d gold" % Siege.CLEAN_DEFENSE_GOLD
	clean_status.add_theme_color_override("font_color",U.GREEN if model.wave_escaped == 0 else U.RED)
	horn_status.visible = model.horn_pending > 0 and model.can_manage()
	if horn_status.visible:
		horn_status.text = "%d %s queued" % [model.horn_pending, "scout" if model.horn_pending == 1 else "scouts"]
	frenzy_status.visible = model.frenzy_left > 0 and model.can_manage()
	if frenzy_status.visible:
		frenzy_status.position.x = _table_x(203 if horn_status.visible else 43)
		frenzy_status.text = "+%d%% speed  ·  %ds" % [roundi(100 * Siege.FRENZY_BONUS), ceili(model.frenzy_left)]
	battle_bar.size.x = _table_width(318) * model.remaining / maxi(1,model.wave_total)
	report_button.visible = not touch_layout and (model.phase == "combat" or not model.breaches.is_empty())
	report_button.disabled = not model.can_manage()
	gate_caption.visible = not touch_layout and not report_button.visible
	var heal := mini(model.REPAIR_HP, model.MAX_HP-model.hp)
	repair_button.text = "Full health" if heal == 0 else "+%d HP  ·  %d gold" % [heal,model.REPAIR_COST]
	repair_button.disabled = not model.can_manage() or heal == 0 or available < model.REPAIR_COST


func submit() -> void:
	if show_blackjack:
		return
	if show_slots:
		_pull_slots()
		return
	if reviewing_roulette:
		return
	if model.can_manage() and not model.spin_active and (model.phase == "planning" or not ticket.is_empty()):
		launch_requested.emit(ticket,lane)
