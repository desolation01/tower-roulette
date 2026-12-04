extends Control
## A read-only preview of every possible return on the current roulette ticket.
const Roulette := preload("res://game/roulette.gd")
const U := preload("res://game/ui_kit.gd")
const POCKETS := 37
const CATEGORY_NAMES := ["Profit", "Break-even", "Loss"]
const CATEGORY_SIGNS := ["+", "=", "−"]
const CATEGORY_COLORS := [U.GREEN, U.GOLD, U.RED]
const POCKET_FILLS := {"green":Color("#30684c"), "red":Color("#853f37"), "black":Color("#25302b")}

var stake := 0
var returns_by_pocket := PackedInt64Array()
var counts := PackedInt32Array([0,0,0])
var selected_pocket := 0
var pocket_buttons: Array[Button] = []
var returned_label: Label
var net_label: Label
var _stake_label: Label
var _pocket_label: Label
var _summary: Array[Label] = []


func _ready() -> void:
	if pocket_buttons.is_empty():
		show_ticket([])


func show_ticket(ticket: Array) -> void:
	stake = Roulette.total(ticket)
	returns_by_pocket = Roulette.ticket_returns(ticket)
	counts = Roulette.net_counts(returns_by_pocket,stake)
	if pocket_buttons.is_empty():
		_build()
	_stake_label.text = "Total stake   %d gold" % stake
	for category in counts.size():
		var n := counts[category]
		_summary[category].text = "%d / 37   ·   %.2f%%" % [n,100.0*n/POCKETS]
	for pocket in POCKETS:
		var category := _category(returns_by_pocket[pocket]-stake)
		var button := pocket_buttons[pocket]
		button.text = "%d %s" % [pocket,CATEGORY_SIGNS[category]]
		button.accessibility_name = "Pocket %d, %s, %s" % [pocket,Roulette.color_of(pocket),CATEGORY_NAMES[category]]
		button.tooltip_text = "%d gold returned   ·   %s net" % [returns_by_pocket[pocket],_signed(returns_by_pocket[pocket]-stake)]
		var fill: Color = POCKET_FILLS[Roulette.color_of(pocket)]
		U.paint_button(button,fill,U.EDGE,U.INK)
	_inspect(selected_pocket)


func _build() -> void:
	_stake_label = U.text(self,Rect2(0,0,350,26),"",19,U.INK,true)
	var denominator := U.text(self,Rect2(350,0,280,26),"37 equally likely pockets",15,U.SOFT)
	denominator.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for i in CATEGORY_NAMES.size():
		var x := i*212
		U.box(self,Rect2(x,36,206,64),U.RAISED,U.EDGE)
		U.text(self,Rect2(x+12,39,182,25),"%s  %s" % [CATEGORY_SIGNS[i],CATEGORY_NAMES[i]],15,CATEGORY_COLORS[i])
		_summary.append(U.text(self,Rect2(x+12,64,182,30),"",17,U.INK))
	U.text(self,Rect2(0,111,235,29),"Inspect a pocket",19,U.INK,true)
	var hint := U.text(self,Rect2(235,111,395,29),"Hover, click, or use the arrow keys.",14,U.SOFT)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	# The same 12 streets of three used on a roulette table, with zero at the left.
	for pocket in POCKETS:
		var bounds := Rect2(0,148,48,113)
		if pocket > 0:
			var column := (pocket-1)/3
			var row := 2-(pocket-1)%3
			bounds = Rect2(55+column*48,148+row*39,46,35)
		var button := U.button(self,bounds,"",_inspect.bind(pocket),false,15)
		button.name = "Pocket%d" % pocket
		button.focus_mode = Control.FOCUS_ALL
		button.mouse_entered.connect(_inspect.bind(pocket))
		button.focus_entered.connect(_inspect.bind(pocket))
		pocket_buttons.append(button)
	_link_neighbors()

	U.box(self,Rect2(0,273,630,104),U.BACK,U.EDGE)
	_pocket_label = U.text(self,Rect2(14,280,602,26),"",18,U.INK,true)
	U.text(self,Rect2(14,310,298,23),"Gold returned, including stake paid back",14,U.SOFT)
	U.text(self,Rect2(324,310,292,23),"Net after the whole ticket stake",14,U.SOFT)
	returned_label = U.text(self,Rect2(14,336,298,32),"",21,U.INK)
	net_label = U.text(self,Rect2(324,336,292,32),"",21,U.INK)


func _link_neighbors() -> void:
	pocket_buttons[0].focus_neighbor_right = NodePath("../Pocket2")
	for pocket in range(1,POCKETS):
		var button := pocket_buttons[pocket]
		var column := (pocket-1)/3
		var in_street := (pocket-1)%3
		var left := pocket-3 if column > 0 else 0
		button.focus_neighbor_left = NodePath("../Pocket%d"%left)
		if column < 11:
			button.focus_neighbor_right = NodePath("../Pocket%d"%(pocket+3))
		if in_street < 2:
			button.focus_neighbor_top = NodePath("../Pocket%d"%(pocket+1))
		if in_street > 0:
			button.focus_neighbor_bottom = NodePath("../Pocket%d"%(pocket-1))


func _inspect(pocket: int) -> void:
	var previous := pocket_buttons[selected_pocket]
	var previous_fill: Color = POCKET_FILLS[Roulette.color_of(selected_pocket)]
	previous.add_theme_stylebox_override("normal",U.style(previous_fill,U.EDGE))
	selected_pocket = pocket
	var color := Roulette.color_of(pocket)
	var fill: Color = POCKET_FILLS[color]
	pocket_buttons[pocket].add_theme_stylebox_override("normal",U.style(fill,U.INK,2))
	var returned := returns_by_pocket[pocket]
	var net := returned-stake
	_pocket_label.text = "Pocket %d   ·   %s" % [pocket,color.capitalize()]
	returned_label.text = "%d gold" % returned
	net_label.text = "%s gold" % _signed(net)
	net_label.add_theme_color_override("font_color",CATEGORY_COLORS[_category(net)])


func _category(net: int) -> int:
	if net > 0:
		return 0
	return 1 if net == 0 else 2


func _signed(amount: int) -> String:
	if amount > 0:
		return "+%d" % amount
	return "−%d" % absi(amount) if amount < 0 else "0"
