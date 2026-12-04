extends Control
## A read-only settlement receipt. The owning sidebar handles board focus and tower placement.
signal line_selected(index: int)
signal voucher_selected(kind: int)

const Slots := preload("res://game/slots.gd")
const U := preload("res://game/ui_kit.gd")
const SYMBOL_STRIP := preload("res://art/slot_symbols.png")
const RECEIPT_SIZE := Vector2(318,159)

var line_buttons: Array[Button] = []
var voucher_buttons: Dictionary = {}
var selected_line := -1
var scroller: ScrollContainer
var _rows: VBoxContainer


func configure(machine: Slots) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	line_buttons.clear()
	voucher_buttons.clear()
	scroller = null
	_rows = null
	selected_line = -1
	custom_minimum_size = RECEIPT_SIZE
	size = RECEIPT_SIZE
	mouse_filter = Control.MOUSE_FILTER_PASS
	U.box(self,Rect2(Vector2.ZERO,RECEIPT_SIZE),U.BACK,U.EDGE)
	if machine == null or machine.active or not machine.has_result:
		U.text(self,Rect2(10,0,298,39),"Awaiting a settled spin",15,U.SOFT)
		return

	var net := machine.last_return - machine.stake
	_amount(0,"Stake",str(machine.stake),U.INK)
	_amount(1,"Returned",U.gold_amount(machine.last_return),U.GOLD)
	var tint := U.GREEN if net > 0 else U.RED if net < 0 else U.SOFT
	_amount(2,"Net",("+" + U.gold_amount(net)) if net > 0 else ("−%d" % absi(net)) if net < 0 else "0",tint)

	scroller = ScrollContainer.new()
	scroller.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroller.follow_focus = true
	U.place(scroller,self,Rect2(5,43,308,112))
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation",3)
	scroller.add_child(_rows)
	# Put earned actions first so an eight-line board can't hide a free tower.
	for symbol: int in machine.applied_effects:
		var effect: String = machine.applied_effects[symbol]
		match symbol:
			Slots.Symbol.BALLISTA: _add_voucher(effect,1,symbol)
			Slots.Symbol.FROST: _add_voucher(effect,2,symbol)
			Slots.Symbol.HORN, Slots.Symbol.WASP: _add_text(effect,symbol,Color("#ffc398"))
			_: _add_text(effect,symbol,U.GREEN)
	if machine.coin_cache:
		_add_text("Coin cache   ·   %d coins   ·   %d gold" % [machine.board.count(Slots.Symbol.COIN),machine.last_return],Slots.Symbol.COIN,U.GOLD)
	elif machine.paid_pairs > 0:
		var pair_label := "Two horizontal pairs   ·   1.2×" if machine.paid_pairs == 2 else "Middle row pair   ·   1.5×"
		_add_text("%s   ·   %s gold returned" % [pair_label,U.gold_amount(machine.last_return)],-1,U.GOLD)
	elif machine.wins.is_empty():
		_add_text("No paying line   ·   0 gold",-1,U.SOFT)
	for i in machine.wins.size():
		_add_line(i,machine.wins[i],machine.stake)

func set_table_width(width: float) -> void:
	custom_minimum_size.x = width
	size.x = width
	for item in get_children():
		item.position.x *= width / RECEIPT_SIZE.x
		item.size.x *= width / RECEIPT_SIZE.x
	for b: Button in line_buttons + voucher_buttons.values():
		b.custom_minimum_size.y = 54
		b.add_theme_font_size_override("font_size",16)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func update_vouchers(available: Array[int], can_manage: bool) -> void:
	for kind: int in voucher_buttons:
		var b: Button = voucher_buttons[kind]
		var left := available[kind] if kind < available.size() else 0
		b.disabled = not can_manage or left <= 0
		var action := "Place tower" if can_manage else "Siege ended"
		if left <= 0:
			action = "Voucher used"
		b.text = "%s   ·   %s" % [b.get_meta("effect"),action]
		b.tooltip_text = "%s   ·   %d available" % [b.text,left]


func set_selected_line(index: int) -> void:
	selected_line = index if index >= 0 and index < line_buttons.size() else -1
	for i in line_buttons.size():
		var selected := i == selected_line
		var button := line_buttons[i]
		button.set_pressed_no_signal(selected)
		U.paint_button(button,Color("#425546") if selected else U.RAISED,U.GOLD if selected else U.EDGE,U.INK)


func _amount(column: int, caption: String, value: String, tint: Color) -> void:
	var x := 8+column*104
	U.text(self,Rect2(x,2,99,16),caption,12,U.MUTED)
	var label := U.text(self,Rect2(x,17,99,23),value,17,tint)
	label.clip_text = true
	label.mouse_filter = MOUSE_FILTER_PASS
	label.tooltip_text = "%s   ·   %s gold" % [caption,value]
	label.accessibility_name = "%s, %s gold" % [caption,value]


func _symbol(symbol: int) -> AtlasTexture:
	var icon := AtlasTexture.new()
	icon.atlas = SYMBOL_STRIP
	icon.region = Rect2(symbol*32,0,32,32)
	return icon


func _row_button(caption: String, symbol: int) -> Button:
	var b := Button.new()
	b.text = caption
	b.clip_text = true
	b.custom_minimum_size.y = 27
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size",14)
	b.focus_mode = FOCUS_ALL
	b.icon = _symbol(symbol)
	b.texture_filter = TEXTURE_FILTER_NEAREST
	b.add_theme_constant_override("icon_max_width",22)
	U.paint_button(b,U.RAISED,U.EDGE,U.INK)
	_rows.add_child(b)
	return b


func _add_voucher(effect: String, kind: int, symbol: int) -> void:
	var button := _row_button(effect+"   ·   Place tower",symbol)
	button.set_meta("effect",effect)
	button.disabled = true
	button.pressed.connect(func(): voucher_selected.emit(kind))
	voucher_buttons[kind] = button
	U.paint_button(button,Color("#334739"),U.GREEN,U.INK)


func _add_text(caption: String, symbol: int, color: Color) -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 23
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation",5)
	_rows.add_child(row)
	if symbol >= 0:
		var icon := TextureRect.new()
		icon.texture = _symbol(symbol)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size.x = 23
		icon.texture_filter = TEXTURE_FILTER_NEAREST
		icon.mouse_filter = MOUSE_FILTER_IGNORE
		row.add_child(icon)
	var label := Label.new()
	label.add_theme_font_size_override("font_size",14)
	label.add_theme_color_override("font_color",color)
	label.text = caption
	row.add_child(label)


func _add_line(index: int, win: Dictionary, stake: int) -> void:
	var orientation := Slots.line_location(win)
	var caption := "%s   ·   %s %d×   ·   %d gold" % [orientation,Slots.SYMBOLS[win.symbol],win.multiplier,stake*int(win.multiplier)]
	var button := _row_button(caption,win.symbol)
	button.toggle_mode = true
	button.tooltip_text = "%d gold staked × %d = %d gold. Click to highlight the %s." % [stake,win.multiplier,stake*int(win.multiplier),orientation.to_lower()]
	button.accessibility_name = caption + ". Highlight this line."
	button.pressed.connect(func(): line_selected.emit(index))
	line_buttons.append(button)
