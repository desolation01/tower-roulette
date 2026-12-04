extends Control
## Face-up cards, visible totals and one action row for the current hand.
const U := preload("res://game/ui_kit.gd")
const Siege := preload("res://game/siege.gd")
const Cards := preload("res://game/blackjack.gd")
const FELT := Color("#214838")
const PAPER := Color("#f4e4bc")
const PIP_RED := Color("#a63c37")
const PIP_BLACK := Color("#23382f")
signal acted(action: String)
signal folded
signal amount_changed(value: int)

var model: Siege
var reserved := 0
var amount := 4
var compact := false
var _wallet: Label
var _status: Label
var _fold: Button
var _primary: Button
var _secondary: Button
var _third: Button
var _stake: SpinBox
var _phase := ""
var _motion := 1.0
var _animate_row := ""

func configure(game: Siege, chips: int, value: int, small: bool) -> void:
	model = game
	reserved = chips
	amount = value
	compact = small
	mouse_filter = MOUSE_FILTER_PASS
	_wallet = U.text(self,Rect2(),"",14,U.GOLD)
	_wallet.clip_text = true
	_status = U.text(self,Rect2(),"",14,U.INK,false,true)
	_fold = U.button(self,Rect2(),"Hide",func(): folded.emit(),false,15)
	_fold.tooltip_text = "Return to the battlefield. Your hand stays at the table."
	_fold.accessibility_name = "Hide blackjack table and return to siege"
	_primary = U.button(self,Rect2(),"",_first,true,16)
	_secondary = U.button(self,Rect2(),"",_second,false,16)
	_third = U.button(self,Rect2(),"",_third_action,false,16)
	_stake = SpinBox.new()
	_stake.min_value = 1
	_stake.suffix = "gold"
	_stake.accessibility_name = "Blackjack stake in gold"
	add_child(_stake)
	_stake.update_on_text_changed = true
	_stake.get_line_edit().alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stake.value_changed.connect(func(v: float): amount = int(v); amount_changed.emit(amount); refresh())
	resized.connect(_layout)
	refresh()
	_layout()

func _layout() -> void:
	if model == null: return
	var w := size.x
	var y := _action_y()
	_position(_wallet,0,0,w-63,32)
	_position(_fold,w-58,0,58,32)
	_position(_status,1,y-46,w-2,45)
	if _phase == "player":
		var third := floorf((w-10)/3)
		_position(_primary,0,y,third,38)
		_position(_secondary,third+5,y,third,38)
		_position(_third,(third+5)*2,y,w-2*(third+5),38)
	elif _phase == "idle":
		var stake_width := floorf(w*0.45)
		_position(_stake,0,y,stake_width,38)
		_position(_primary,stake_width+6,y,w-stake_width-6,38)
	else:
		_position(_primary,0,y,w,38)
	queue_redraw()

func _position(node: Control,x: float,y: float,w: float,h: float) -> void:
	node.position = Vector2(x,y)
	node.size = Vector2(maxf(1,w),h)

func _action_y() -> int:
	return 214 if compact else 312

func refresh() -> void:
	if model == null: return
	var hand := model.blackjack
	var available := model.brass-reserved
	var changed: bool = hand.phase != _phase
	_phase = hand.phase
	_wallet.text = "Available %s gold" % model.gold_text(available)
	_wallet.tooltip_text = "%d gold reserved on roulette" % reserved
	_third.visible = _phase == "player"
	_secondary.visible = _third.visible
	_stake.visible = _phase == "idle"
	_primary.disabled = not model.can_manage()
	match _phase:
		"idle":
			_stake.max_value = maxi(1,available)
			_stake.set_value_no_signal(clampi(amount,1,int(_stake.max_value)))
			_primary.text = "Deal · %d" % int(_stake.value)
			_primary.disabled = not model.can_manage() or available < 1
			_status.text = "Stake · Natural pays 3:2. Dealer stands on all 17s."
		"player":
			_primary.text = "Hit"
			_secondary.text = "Stand"
			_secondary.disabled = not model.can_manage()
			_third.text = "Double · %d" % hand.stake
			_third.disabled = not model.can_double_blackjack(reserved)
			_third.tooltip_text = "Double the stake, draw one card, then stand."
			if hand.player.size() == 2 and available < hand.stake:
				_third.tooltip_text = "Need %d more gold to double." % (hand.stake-available)
			_status.text = "Stake %d gold · Your move" % hand.stake
		"settled":
			_primary.text = "New hand"
			var returned := float(hand.returned_halves)/2.0
			var net := returned-hand.stake
			var sign_text := "+" if net > 0 else ""
			_status.text = "%s · Stake %d\nReturned %s gold · Net %s%s" % [hand.result,hand.stake,U.gold_amount(returned),sign_text,U.gold_amount(net)]
	if _phase != "idle":
		var cards_text := PackedStringArray()
		for card in hand.player:
			cards_text.append(Cards.card_label(card))
		var dealer_text := PackedStringArray()
		for i in hand.dealer.size():
			dealer_text.append("hidden" if i == 1 and _phase == "player" else Cards.card_label(hand.dealer[i]))
		_status.accessibility_name = "%s. Dealer %s. Your cards %s, total %d." % [_status.text,", ".join(dealer_text),", ".join(cards_text),hand.total(hand.player)]
	else:
		_status.accessibility_name = _status.text
	if changed:
		_layout()
	queue_redraw()

func _first() -> void:
	match _phase:
		"idle":
			if model.deal_blackjack(int(_stake.value),reserved): _announce("deal")
		"player":
			if model.hit_blackjack(): _announce("hit")
		"settled":
			if model.clear_blackjack_result(): _announce("new")

func _second() -> void:
	if _phase == "player" and model.stand_blackjack(): _announce("stand")

func _third_action() -> void:
	if _phase == "player" and model.double_blackjack(reserved): _announce("double")

func _announce(action: String) -> void:
	_motion = 0
	_animate_row = action
	set_process(true)
	refresh()
	acted.emit(action)

func _process(delta: float) -> void:
	if _motion >= 1:
		set_process(false)
		return
	_motion = minf(1,_motion + delta*5)
	queue_redraw()

func _draw() -> void:
	if model == null: return
	var field := Rect2(0,36,size.x,130 if compact else 226)
	draw_rect(field,FELT)
	draw_rect(field,U.EDGE,false,1)
	var row_h := field.size.y*0.5
	draw_line(Vector2(8,36+row_h),Vector2(size.x-8,36+row_h),Color("#58735c"))
	var hand := model.blackjack
	for row in 2:
		var cards: Array[int] = hand.dealer if row == 0 else hand.player
		var hide_hole: bool = row == 0 and hand.phase == "player"
		var name_text := "Dealer" if row == 0 else "You"
		var y := field.position.y+row*row_h
		var label_y := y+17
		var total_text := ""
		if not cards.is_empty():
			total_text = "Shows %d" % mini(10,cards[0]%13+1) if hide_hole else "Total %d" % hand.total(cards)
			if hide_hole and cards[0]%13 == 0: total_text = "Shows A"
		draw_string(get_theme_default_font(),Vector2(9,label_y),name_text,HORIZONTAL_ALIGNMENT_LEFT,-1,14,U.INK)
		draw_string(get_theme_default_font(),Vector2(0,label_y),total_text,HORIZONTAL_ALIGNMENT_RIGHT,size.x-9,14,U.GOLD)
		var ch := row_h-24
		var cw := floorf(ch*0.71)
		if cards.is_empty():
			for slot in 2:
				draw_rect(Rect2(10+slot*(cw+5),y+21,cw,ch),Color("#66836c"),false,1)
		else:
			var stride := minf(cw+5,(size.x-20-cw)/maxi(1,cards.size()-1))
			for i in cards.size():
				var drop := 0.0
				if (_animate_row == "deal" or (i == cards.size()-1 and (row == 1 or hand.phase == "settled"))):
					drop = 5.0*(1.0-_motion)
				var rect := Rect2(10+floorf(i*stride),y+21-drop,cw,ch)
				_card(rect,cards[i],hide_hole and i == 1)

func _card(r: Rect2,card: int,hidden: bool) -> void:
	draw_rect(Rect2(r.position+Vector2(2,2),r.size),Color("#182a22"))
	draw_rect(r,Color("#baa373") if hidden else PAPER)
	if hidden:
		draw_rect(r.grow(-2),Color("#385747"))
		var mid := r.get_center()
		var d := r.size.x*0.22
		draw_polyline(PackedVector2Array([mid+Vector2.UP*d,mid+Vector2.RIGHT*d,mid+Vector2.DOWN*d,mid+Vector2.LEFT*d,mid+Vector2.UP*d]),U.GOLD,2)
		return
	var suit := card/13
	var glyph: String = Cards.SUITS[suit]
	var rank_text: String = Cards.RANKS[card%13]
	var color := PIP_RED if suit in [1,2] else PIP_BLACK
	var font := get_theme_default_font()
	draw_string(font,r.position+Vector2(3,17 if compact else 23),rank_text,HORIZONTAL_ALIGNMENT_LEFT,-1,15 if compact else 22,color)
	draw_string(font,r.position+Vector2(0,r.size.y-4),glyph,HORIZONTAL_ALIGNMENT_CENTER,r.size.x,17 if compact else 30,color)
