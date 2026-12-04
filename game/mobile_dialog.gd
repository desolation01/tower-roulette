extends Control
## The original dialog controls keep their signals and state while their mobile layout reflows.

const U := preload("res://game/ui_kit.gd")
const CLASSIC_VIEW := Vector2(1540,960)
const RETURN_ACTIONS := ["Resume siege","Return to siege","Return to table","Return to building","Return to results","Start a new siege","Keep playing"]

var scroller := ScrollContainer.new()
var back_button: Button
var _shell: Panel
var _body := Control.new()
var _header := Control.new()
var _paging := Control.new()
var _caption: Label
var _paging_label: Label
var _left: Button
var _right: Button
var _return_action: Button
var _queue: Control
var _queue_minimum := Vector2.ZERO
var _chrome: Array[Control] = []
var _items: Array[Control] = []
var _original: Dictionary[Control, Rect2] = {}
var _wrap: Dictionary[Label, int] = {}
var _kind := ""
var _classic_size := Vector2.ZERO
var _compact := false
var _safe := Rect2()
var _collected := false
var _touch_origin := Vector2.INF
var _touch_scroller: ScrollContainer
var _touch_vertical := true
var _touch_offset := 0


func build(kind: String, title: String, panel_size: Vector2) -> Control:
	_kind = kind
	_classic_size = panel_size
	mouse_filter = Control.MOUSE_FILTER_STOP
	var veil := U.box(self,Rect2(),Color(0.02,0.045,0.035,0.86))
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shell = U.box(self,Rect2(Vector2.ZERO,panel_size),U.SURFACE,U.EDGE,2)
	_shell.mouse_filter = Control.MOUSE_FILTER_STOP
	U.place(scroller,_shell,Rect2(Vector2.ZERO,panel_size))
	scroller.follow_focus = true
	scroller.accessibility_name = "Dialog contents"
	scroller.add_child(_body)
	_body.mouse_filter = Control.MOUSE_FILTER_PASS
	_body.custom_minimum_size = panel_size
	_body.size = panel_size
	_chrome.append(U.box(_body,Rect2(0,0,90,4),U.GOLD))
	_chrome.append(U.text(_body,Rect2(32,24,590,25),"ROULETTE CITADEL",14,U.GOLD))
	_chrome.append(U.text(_body,Rect2(32,61,602,60),title,38,U.INK,true))
	_shell.add_child(_header)
	_header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption = U.text(_header,Rect2(),title,22,U.INK,true,false)
	back_button = U.button(_header,Rect2(),"Back",_go_back,false,16)
	back_button.name = "DialogBack"
	_shell.add_child(_paging)
	_paging.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_left = U.button(_paging,Rect2(),"‹",_page.bind(-1),false,22)
	_right = U.button(_paging,Rect2(),"›",_page.bind(1),false,22)
	_left.accessibility_name = "Scroll contents left"
	_right.accessibility_name = "Scroll contents right"
	_paging_label = U.text(_paging,Rect2(),"Scroll sideways",14,U.SOFT)
	_paging_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	scroller.get_h_scroll_bar().value_changed.connect(_page_state)
	_header.hide()
	_paging.hide()
	_collect.call_deferred()
	return _body


func _collect() -> void:
	if not is_inside_tree():
		return
	for child in _body.get_children():
		if child in _chrome or not child is Control:
			continue
		_items.append(child)
		_save_layout(child)
		if _kind == "intel" and child.has_method("show_order"):
			_queue = child
			_queue_minimum = _queue.custom_minimum_size
		if child is Panel or child == _queue:
			for inner in child.get_children():
				if inner is Control:
					_save_layout(inner)
		if child is Button and child.text in RETURN_ACTIONS:
			_return_action = child
	_items.sort_custom(_earlier)
	if _return_action != null:
		var title := _return_action.text
		back_button.text = "New siege" if _kind == "end" else "Resume" if title == "Resume siege" else "Back"
		back_button.tooltip_text = title
		back_button.accessibility_name = title
	_collected = true
	_apply_layout()


func _save_layout(control: Control) -> void:
	_original[control] = control.get_rect()
	if control is Label:
		_wrap[control as Label] = control.autowrap_mode


func _earlier(first: Control, second: Control) -> bool:
	var a := _original[first].position
	var b := _original[second].position
	return a.y < b.y if a.y != b.y else a.x < b.x


func arrange(compact: bool, safe: Rect2) -> void:
	if _compact == compact and _safe == safe and _collected:
		return
	_compact = compact
	_safe = safe
	if _collected:
		_apply_layout()


func _apply_layout() -> void:
	var focus := get_viewport().gui_get_focus_owner()
	for chrome in _chrome:
		chrome.visible = not _compact
	if _return_action != null:
		_return_action.visible = not _compact
	_header.visible = _compact
	if not _compact:
		size = CLASSIC_VIEW
		_shell.position = ((size-_classic_size)*0.5).round()
		_shell.size = _classic_size
		_paging.hide()
		scroller.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroller.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroller.position = Vector2.ZERO
		scroller.size = _classic_size
		scroller.scroll_horizontal = 0
		scroller.scroll_vertical = 0
		for label: Label in _wrap:
			label.autowrap_mode = _wrap[label] as TextServer.AutowrapMode
		if _queue != null:
			_queue.custom_minimum_size = _queue_minimum
		for control: Control in _original:
			control.position = _original[control].position
			control.size = _original[control].size
		_body.custom_minimum_size = _classic_size
		_body.size = _classic_size
		if focus == back_button and _return_action != null:
			_return_action.grab_focus()
		return

	size = get_parent_control().size
	var bounds := _safe.grow(-6)
	var width := minf(bounds.size.x, _classic_size.x+12)
	var inner := maxf(1,width-36)
	var back_width := 98.0 if _kind == "end" else 84.0
	_caption.position = Vector2(10,4)
	var caption_h := _fit_label(_caption, maxf(1,width-back_width-32), 43)
	var head_h := maxf(60,caption_h+8)
	back_button.size = Vector2(back_width,52)
	back_button.position = Vector2(width-back_width-9,(head_h-52)*0.5)
	_header.size = Vector2(width,head_h)

	var body_size := _layout_contents(inner)
	var paging := body_size.x > inner+1
	var foot_h := 53.0 if paging else 0.0
	var height := minf(bounds.size.y,head_h+body_size.y+foot_h+14)
	_shell.size = Vector2(width,height)
	_shell.position = (bounds.position+(bounds.size-_shell.size)*0.5).round()
	scroller.position = Vector2(9,head_h+2)
	scroller.size = Vector2(width-18,maxf(1,height-head_h-foot_h-8))
	scroller.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if paging else ScrollContainer.SCROLL_MODE_DISABLED
	scroller.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_body.custom_minimum_size = body_size
	_body.size = body_size
	_paging.visible = paging
	if paging:
		_paging.position = Vector2(9,height-foot_h)
		_paging.size = Vector2(width-18,foot_h)
		_left.position = Vector2.ZERO
		_left.size = Vector2(52,50)
		_right.position = Vector2(_paging.size.x-52,0)
		_right.size = Vector2(52,50)
		_paging_label.position = Vector2(54,0)
		_paging_label.size = Vector2(_paging.size.x-108,50)
		_page_state.call_deferred(0.0)
	if focus == _return_action:
		back_button.grab_focus()


func _fit_label(label: Label, width: float, min_height: float) -> float:
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size = Vector2(width,1)
	label.size.y = maxf(min_height,label.get_combined_minimum_size().y)
	return label.size.y


func _layout_contents(width: float) -> Vector2:
	var y := 4.0
	var widest := width
	var two_columns := width >= 678
	var intel_column := 0
	var card_height := 0.0
	for item in _items:
		if item == _return_action:
			continue
		if _kind == "intel" and item is Panel:
			var cell_w := floorf((width-8)*0.5) if two_columns else width
			item.position = Vector2(intel_column*(cell_w+8),y)
			var height := _intel_card(item,cell_w)
			card_height = maxf(card_height,height)
			if two_columns and intel_column == 0:
				intel_column = 1
			else:
				intel_column = 0
				y += card_height+6
				card_height = 0
			continue
		item.position = Vector2(0,y)
		if item is Label:
			y += _fit_label(item,width,24)
		elif item is Button:
			item.size = Vector2(width, maxf(52,_original[item].size.y))
			y += item.size.y
		elif item is Panel and _kind in ["end","gate_report"]:
			y += _breach_card(item,width)
		elif item == _queue:
			y += _layout_queue(width)
		else:
			# The roulette grid, ledger and practice field keep native text
			# and cell sizes. The fixed paging arrows expose the rest on narrow phones.
			item.size = _original[item].size
			widest = maxf(widest,item.size.x)
			y += item.size.y
		y += 10
	return Vector2(widest,y+card_height+3)


func _layout_queue(width: float) -> float:
	var columns := clampi(floori((width+6)/172.0),1,4)
	var cell_w := floorf((width-6*(columns-1))/columns)
	var top := 0.0
	var count := 0
	_queue.custom_minimum_size = Vector2.ZERO
	for child in _queue.get_children():
		if child is Label:
			child.position = Vector2(0,top)
			top += _fit_label(child,width,21)+3
		elif child is Control:
			child.position = Vector2((count%columns)*(cell_w+6),top+(count/columns)*69)
			child.size = Vector2(cell_w,63)
			count += 1
	_queue.size = Vector2(width,top+ceili(float(count)/columns)*69)
	return _queue.size.y


func _intel_card(card: Panel, width: float) -> float:
	var name_label := card.get_child(1) as Label
	var hp_label := card.get_child(2) as Label
	var detail := card.get_child(3) as Label
	var hp_width := maxf(63,hp_label.get_minimum_size().x)
	hp_label.position.x = width-hp_width-8
	hp_label.size.x = hp_width
	var name_height := _fit_label(name_label,maxf(1,hp_label.position.x-58),24)
	detail.position.y = name_height+4
	var detail_height := _fit_label(detail,maxf(1,width-61),22)
	card.size = Vector2(width,maxf(56,detail.position.y+detail_height+5))
	return card.size.y


func _breach_card(card: Panel, width: float) -> float:
	var name_label := card.get_child(1) as Label
	var detail := card.get_child(2) as Label
	var action := card.get_child(3) as Control
	var compact := width < 530
	var text_width := width-72 if compact else width-210
	var name_height := _fit_label(name_label,text_width,24)
	detail.position.y = 5+name_height
	var detail_height := _fit_label(detail,text_width,23)
	var h := maxf(61,detail.position.y+detail_height+5)
	if compact:
		action.position = Vector2(64,h)
		action.size = Vector2(width-72,52 if action is Button else 24)
		h += action.size.y+5
	else:
		action.position = Vector2(width-131,9)
		action.size = Vector2(122,48)
	card.size = Vector2(width,h)
	return h


func _go_back() -> void:
	if is_instance_valid(_return_action) and not _return_action.disabled:
		_return_action.pressed.emit()


func _page(direction: int) -> void:
	scroller.scroll_horizontal += direction * maxi(1,roundi(scroller.size.x*0.82))


func _page_state(_value: float) -> void:
	if not is_inside_tree() or not _paging.visible:
		return
	var bar := scroller.get_h_scroll_bar()
	_left.disabled = bar.value <= bar.min_value+0.5
	_right.disabled = bar.value+bar.page >= bar.max_value-0.5


func _input(event: InputEvent) -> void:
	if not _compact or not _collected:
		return
	if event is InputEventMouseButton and event.device == InputEvent.DEVICE_ID_EMULATION and event.button_index == MOUSE_BUTTON_LEFT:
		if not event.pressed and _touch_scroller != null:
			_touch_scroller.propagate_notification(Control.NOTIFICATION_SCROLL_END)
		_touch_scroller = null
		_touch_origin = Vector2.INF
		if event.pressed and scroller.get_global_rect().has_point(event.position) and not get_viewport().gui_get_hovered_control() is ScrollBar:
			_touch_origin = event.position
	elif event is InputEventMouseMotion and event.device == InputEvent.DEVICE_ID_EMULATION and _touch_origin.is_finite():
		var movement: Vector2 = event.position-_touch_origin
		if _touch_scroller == null and movement.length() > 9:
			_touch_vertical = absf(movement.y) >= absf(movement.x)
			_touch_scroller = _swipe_target(movement.y)
			if _touch_scroller != null:
				_touch_offset = _touch_scroller.scroll_vertical if _touch_vertical else _touch_scroller.scroll_horizontal
				# Cancel the original button press once a tap becomes a swipe.
				_touch_scroller.propagate_notification(Control.NOTIFICATION_SCROLL_BEGIN)
		if _touch_scroller != null:
			if _touch_vertical:
				_touch_scroller.scroll_vertical = _touch_offset - roundi(movement.y)
			else:
				_touch_scroller.scroll_horizontal = _touch_offset - roundi(movement.x)
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and _touch_scroller != null:
		get_viewport().set_input_as_handled()


func _swipe_target(vertical_motion: float) -> ScrollContainer:
	if not _touch_vertical:
		return scroller if scroller.get_h_scroll_bar().visible else null
	for inner: ScrollContainer in _body.find_children("*","ScrollContainer",true,false):
		var bar := inner.get_v_scroll_bar()
		if bar.visible and inner.get_global_rect().has_point(_touch_origin):
			if (vertical_motion < 0 and bar.value+bar.page < bar.max_value) or (vertical_motion > 0 and bar.value > bar.min_value):
				return inner
	return scroller if scroller.get_v_scroll_bar().visible else null
