extends Control
## Presents one wave's recorded totals while checking inspection against the current map.
signal tower_requested(id: int)

const U := preload("res://game/ui_kit.gd")
const Arsenal := preload("res://game/arsenal.gd")
const Battlefield := preload("res://game/battlefield.gd")
const REPORT_SIZE := Vector2(706,367)
# Columns share their horizontal bounds in the header and every scrolled row.
const STATS := [
	["Rank",190,54], ["Shots",250,74], ["Damage",334,92],
	["Kills",437,70], ["Slowed (s)",519,158]
]
var scroller: ScrollContainer
var _list: VBoxContainer
var live_buttons: Dictionary = {}


func show_towers(rows: Array[Dictionary], live_ids: Array[int], can_locate: bool = true) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	live_buttons.clear()
	scroller = null
	_list = null
	size = REPORT_SIZE
	custom_minimum_size = REPORT_SIZE
	mouse_filter = MOUSE_FILTER_PASS
	if rows.is_empty():
		U.box(self,Rect2(0,0,706,73),U.BACK,U.EDGE)
		U.text(self,Rect2(16,8,674,58),"No towers recorded for this wave.",17,U.SOFT)
		return
	if can_locate:
		U.text(self,Rect2(2,0,410,24),"Select a standing tower to inspect it.",15,U.SOFT)
	var order_note := U.text(self,Rect2(412,0,291,24),"Highest damage first",14,U.MUTED)
	order_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	U.box(self,Rect2(0,30,706,28),U.RAISED,U.EDGE)
	U.text(self,Rect2(9,30,178,28),"Tower",14,U.GREEN)
	for stat in STATS:
		_stat_label(self,stat,30,28,stat[0],14,U.GREEN)

	scroller = ScrollContainer.new()
	scroller.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroller.follow_focus = true
	U.place(scroller,self,Rect2(0,61,706,272))
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation",2)
	scroller.add_child(_list)
	var live := {}
	for id in live_ids:
		live[id] = true
	var ordered := rows.duplicate()
	ordered.sort_custom(_earlier_row)
	for row in ordered:
		_add_row(row,live.has(row.id) and not row.sold,can_locate)

	U.text(self,Rect2(2,338,700,25),"Slowed totals the seconds each enemy spent moving at reduced speed.",14,U.SOFT)


func _earlier_row(a: Dictionary, b: Dictionary) -> bool:
	if a.damage != b.damage:
		return a.damage > b.damage
	if a.kills != b.kills:
		return a.kills > b.kills
	return a.id < b.id


func _add_row(row: Dictionary, live: bool, can_locate: bool) -> void:
	var id := int(row.id)
	var kind := int(row.kind)
	var point: Vector2 = row.position
	var tower_name: String = Arsenal.NAMES[kind]
	var where := "(%d, %d)" % [roundi(point.x),roundi(point.y)]
	var slowed := _seconds(row.slow_seconds)
	var status := "Standing" if live else "Sold"
	var description := "%s %s, %s. Rank %d, %d shots, %d damage, %d kills, %s seconds slowed." % [
		tower_name,where,status,row.rank,row.shots,row.damage,row.kills,slowed]
	var card: Control
	if live and can_locate:
		var b := Button.new()
		b.focus_mode = FOCUS_ALL
		b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		b.accessibility_name = description + " View tower."
		b.tooltip_text = "Inspect %s at %s" % [tower_name,where]
		b.pressed.connect(func(): tower_requested.emit(id))
		U.paint_button(b,U.RAISED,U.EDGE,U.INK)
		live_buttons[id] = b
		card = b
	else:
		var panel := Panel.new()
		panel.add_theme_stylebox_override("panel",U.style(U.BACK,U.EDGE))
		panel.mouse_filter = MOUSE_FILTER_PASS
		panel.accessibility_name = description
		card = panel
	card.custom_minimum_size = Vector2(682,43)
	_list.add_child(card)
	var icon := TextureRect.new()
	icon.texture = Battlefield.TOWERS[kind]
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.texture_filter = TEXTURE_FILTER_NEAREST
	icon.mouse_filter = MOUSE_FILTER_IGNORE
	U.place(icon,card,Rect2(6,4,35,35))
	U.text(card,Rect2(47,2,140,20),tower_name,16,U.INK)
	var location := where if live else "Sold   ·   " + where
	U.text(card,Rect2(47,22,142,18),location,13,U.SOFT if live else U.RED)
	var values := [str(row.rank),str(row.shots),str(row.damage),str(row.kills),slowed]
	for i in STATS.size():
		_stat_label(card,STATS[i],0,43,values[i],16,U.INK)


func _stat_label(parent: Control, stat: Array, y: int, height: int, value: String, font_size: int, color: Color) -> void:
	var label := U.text(parent,Rect2(stat[1],y,stat[2],height),value,font_size,color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.clip_text = true


func _seconds(seconds: float) -> String:
	if seconds <= 0:
		return "0"
	if seconds < 0.1:
		return "<0.1"
	return "%.1f" % seconds
