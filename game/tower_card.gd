extends Panel

signal upgrade_requested(index: int)
signal upgrade_preview_changed(index: int)
signal range_toggled
signal dismiss_requested

const U := preload("res://game/ui_kit.gd")
const Siege := preload("res://game/siege.gd")
const Arsenal := preload("res://game/arsenal.gd")

var tower_index := -1
var range_toggle: Button
var _tower_id := -1
var _rank := -1
var _boosted := false
var _target_mode := -1
var _last_damage := -1
var _last_kills := -1
var _icon := TextureRect.new()
var _title: Label
var _rank_label: Label
var _values: Array[Label] = []
var _preview: Panel
var _next_rank: Label
var _next_perk: Label
var _price: Label
var _next_values: Array[Label] = []
var _footer := Control.new()
var _effect: Label
var _battery: Label
var _record: Label
var _upgrade: Button
var _model: Siege
var _armed_index := -1
var _range_armed_id := -1
var _preview_index := -1
var _preview_active := false
var _can_preview := false
var _range_held := false
var _range_gain := ""
var _compact := false
var _desktop_rows: Array[Control] = []
var _compact_stats: Label
var _compact_gain: Label
var _close: Button
var _details: Button
var _compact_details: Array[Label] = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	size = Vector2(278, 199)
	add_theme_stylebox_override("panel", U.style(U.BACK, U.GOLD))
	U.box(self, Rect2(1,1,276,37), U.SURFACE)
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	U.place(_icon,self,Rect2(9,5,28,28))
	_title = U.text(self,Rect2(44,4,146,30),"",20,U.INK,true)
	_rank_label = U.text(self,Rect2(192,4,74,30),"",15,U.GOLD)
	_rank_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_desktop_rows.append(U.text(self,Rect2(12,59,60,22),"Current",13,U.SOFT))
	_preview = U.box(self,Rect2(1,84,276,35),Color("#20372e"))
	_next_rank = U.text(_preview,Rect2(11,0,63,18),"",13,U.GREEN)
	_price = U.text(_preview,Rect2(11,16,63,17),"",12,U.GOLD)
	_next_perk = U.text(_preview,Rect2(11,34,253,20),"",13,U.GREEN)
	var captions := ["Damage", "Range", "Reload"]
	for i in captions.size():
		var x := 79 + 66*i
		_desktop_rows.append(U.text(self,Rect2(x,41,65,18),captions[i],13,U.MUTED))
		_values.append(U.text(self,Rect2(x,58,65,24),"",16,U.INK))
		_next_values.append(U.text(_preview,Rect2(x-1,4,65,26),"",16,U.GREEN))
	_footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	U.place(_footer,self,Rect2(0,120,278,78))
	_effect = U.text(_footer,Rect2(12,2,254,22),"",15,U.SOFT)
	_battery = U.text(_footer,Rect2(12,25,254,18),"",13,U.GREEN)
	U.box(_footer, Rect2(12,49,254,1), U.EDGE)
	_record = U.text(_footer,Rect2(12,52,254,23),"",14,U.INK)
	_upgrade = U.button(self,Rect2(12,0,254,30),"Upgrade",_request_upgrade,true,15)
	_upgrade.button_down.connect(_arm_upgrade)
	_upgrade.mouse_entered.connect(_set_preview_active.bind(true))
	_upgrade.mouse_exited.connect(_set_preview_active.bind(false))
	_upgrade.focus_entered.connect(_set_preview_active.bind(true))
	_upgrade.focus_exited.connect(_set_preview_active.bind(false))
	range_toggle = U.button(self,Rect2(12,0,254,44),"Preview range",_toggle_range,false,14)
	range_toggle.name = "PreviewRange"
	range_toggle.toggle_mode = true
	range_toggle.button_down.connect(_arm_range)
	range_toggle.clip_text = true
	range_toggle.tooltip_text = "Show the next rank’s firing range and newly covered road."
	range_toggle.hide()
	_desktop_rows.append_array(_values)
	_desktop_rows.append(_footer)
	_compact_stats = U.text(self,Rect2(9,44,220,39),"",13,U.INK)
	_compact_gain = U.text(self,Rect2(9,121,220,19),"",12,U.GREEN)
	_details = U.button(self,Rect2(123,1,62,44),"Details",_toggle_details,false,14)
	_details.toggle_mode = true
	_details.accessibility_name = "Toggle tower combat details"
	for i in 4:
		var label := U.text(self,Rect2(9,45 + 18*i,217,18),"",13,[U.SOFT, U.GREEN, U.INK, U.GOLD][i])
		label.clip_text = true
		label.hide()
		_compact_details.append(label)
	_close = U.button(self,Rect2(188,1,44,44),"×",func(): dismiss_requested.emit(),false,22)
	_close.tooltip_text = "Close tower card"
	_close.accessibility_name = _close.tooltip_text
	_compact_stats.hide()
	_compact_gain.hide()
	_details.hide()
	_close.hide()
	clip_contents = true
	visibility_changed.connect(_on_visibility_changed)
	_upgrade.hide()
	hide()

func dismiss() -> void:
	tower_index = -1
	_tower_id = -1
	_model = null
	hide()

func set_compact(value: bool) -> void:
	if _compact == value:
		return
	_compact = value
	for row in _desktop_rows:
		row.visible = not value
	_details.visible = value
	_icon.position = Vector2(6,10) if value else Vector2(9,5)
	_icon.size = Vector2(22,22) if value else Vector2(28,28)
	_title.clip_text = value
	_title.position = Vector2(31,1) if value else Vector2(44,4)
	_title.size = Vector2(91,25) if value else Vector2(146,30)
	_title.add_theme_font_size_override("font_size", 15 if value else 20)
	_rank_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if value else HORIZONTAL_ALIGNMENT_RIGHT
	_rank_label.position = Vector2(31,22) if value else Vector2(192,4)
	_rank_label.add_theme_font_size_override("font_size", 13 if value else 15)
	_rank_label.size = Vector2(91,18) if value else Vector2(74,30)
	_update_details_page()
	_close.visible = value
	_upgrade.clip_text = value
	_rank = -1

func inspect(model: Siege, index: int, icon: Texture2D) -> void:
	var id := model.tower_ids[index]
	var level := model.levels[index]
	if _model != model or _tower_id != id:
		_details.set_pressed_no_signal(false)
		_update_details_page()
	if tower_index != index or _model != model or _tower_id != id or _rank != level:
		_reset_upgrade()
		_rank = -1
	_model = model
	_tower_id = id
	var boosted := model.boosted_for_pad(index)
	var damage := model.damage_dealt[index]
	var kills := model.kill_counts[index]
	if damage != _last_damage or kills != _last_kills:
		_last_damage = damage
		_last_kills = kills
		_record.text = "%d damage dealt   ·   %d %s" % [damage, kills, "kill" if kills == 1 else "kills"]
		_compact_details[2].text = _record.text
	if index == tower_index and level == _rank and boosted == _boosted and _target_mode == model.targeting[index]:
		if not visible:
			show()
		return
	tower_index = index
	_rank = level
	_boosted = boosted
	_target_mode = model.targeting[index]
	var kind := model.towers[index]
	_icon.texture = icon
	_title.text = Arsenal.NAMES[kind]
	_rank_label.text = "Rank %d" % level
	_set_values(_values, model, index, 0)
	_preview.visible = level < Siege.MAX_LEVEL and not _compact
	if level < Siege.MAX_LEVEL:
		_next_rank.text = "Rank %d" % (level + 1)
		_price.text = "%d gold" % model.upgrade_cost(index)
		_next_perk.text = Arsenal.perk_text(kind,level+1)
		_set_values(_next_values, model, index, 1)
	if _compact:
		_compact_stats.text = "Now   %s dmg · %s · %s" % [_values[0].text,_values[1].text,_values[2].text]
		if level < Siege.MAX_LEVEL:
			_compact_stats.text += "\nNext   %s dmg · %s · %s" % [_next_values[0].text,_next_values[1].text,_next_values[2].text]
	_preview.size.y = 55
	_footer.position.y = 140 if _preview.visible else 84
	_layout_action()
	_effect.text = Arsenal.perk_text(kind,level)
	var lane: String = "Bridge" if model.lanes[index] == -1 else ["West", "East"][model.lanes[index]]
	_battery.text = "%s   ·   Target %s" % [lane, Siege.TARGET_NAMES[_target_mode]] + ("   ·   Bonus fire" if boosted else "")
	_compact_details[0].text = _effect.text
	_compact_details[1].text = _battery.text
	_compact_details[3].text = "Next · "+_next_perk.text if level < Siege.MAX_LEVEL else "Maximum rank"
	show()

func _toggle_details() -> void:
	_update_details_page()
	_layout_action()

func _update_details_page() -> void:
	var details_visible := _compact and _details.button_pressed
	_details.text = "Stats" if details_visible else "Details"
	_compact_stats.visible = _compact and not details_visible
	for label in _compact_details:
		label.visible = details_visible

func set_upgrade_action(pinned: bool, price: int, available: int, can_manage: bool) -> void:
	if not pinned or tower_index < 0 or not is_visible_in_tree():
		if _upgrade.visible:
			_reset_upgrade()
		return
	var capped := _rank >= Siege.MAX_LEVEL
	var shortfall := maxi(0, price - available)
	_can_preview = can_manage and not capped and price > 0
	if range_toggle.visible != _can_preview:
		_clear_range_toggle()
		range_toggle.visible = _can_preview
		_layout_action()
	_upgrade.disabled = not _can_preview or shortfall > 0
	if _upgrade.disabled:
		_armed_index = -1
	if capped:
		_upgrade.text = "Maximum rank · %d" % Siege.MAX_LEVEL
	elif not can_manage:
		_upgrade.text = "Upgrades closed"
	elif shortfall > 0:
		_upgrade.text = "Upgrade · %d gold · Need %s more" % [price, _model.gold_shortfall_text(price, available)]
	else:
		_upgrade.text = "Upgrade · %d gold" % price
	if _compact:
		if capped:
			_upgrade.text = "Max rank"
		elif shortfall > 0 and can_manage:
			_upgrade.text = "Need %s gold" % _model.gold_shortfall_text(price, available)
		elif can_manage:
			_upgrade.text = "Upgrade %dg" % price
	_upgrade.mouse_default_cursor_shape = Control.CURSOR_ARROW if _upgrade.disabled else Control.CURSOR_POINTING_HAND
	if not _upgrade.visible:
		_upgrade.show()
		_layout_action()
	_update_upgrade_preview()

func _layout_action() -> void:
	if _compact:
		size.x = 234
		var action_top := 121 if _details.button_pressed else 85
		_upgrade.position = Vector2(6,action_top)
		_upgrade.size = Vector2(116,44)
		range_toggle.position = Vector2(125,action_top)
		range_toggle.size = Vector2(103,44)
		_compact_gain.visible = _range_held and not _range_gain.is_empty()
		_compact_gain.position.y = action_top + 44
		size.y = action_top
		if _upgrade.visible:
			size.y += 66 if _compact_gain.visible else 49
		return
	_compact_gain.hide()
	size.x = 278
	_upgrade.position.x = 12
	_upgrade.size = Vector2(254,30)
	range_toggle.position.x = 12
	range_toggle.size = Vector2(254,44)
	var content_bottom := _footer.position.y + _footer.size.y
	_price.visible = not _upgrade.visible
	_next_rank.position.y = 8 if _upgrade.visible else 0
	_upgrade.position.y = content_bottom + 2
	var bottom := _upgrade.position.y + _upgrade.size.y
	range_toggle.position.y = bottom + 4
	if range_toggle.visible:
		bottom = range_toggle.position.y + range_toggle.size.y
	size.y = bottom + 9 if _upgrade.visible else content_bottom + 1

func set_range_gain(text: String) -> void:
	if _range_gain == text:
		return
	_range_gain = text
	_refresh_range_caption()

func _refresh_range_caption() -> void:
	range_toggle.text = "Hide range" if _range_held else "Preview range"
	if _compact:
		_compact_gain.text = _range_gain
		_layout_action()
		return
	if _range_held and not _range_gain.is_empty():
		range_toggle.text += "\n" + _range_gain

func _clear_range_toggle() -> void:
	_range_armed_id = -1
	_range_held = false
	range_toggle.set_pressed_no_signal(false)
	_refresh_range_caption()

func _arm_range() -> void:
	_range_armed_id = _tower_id if _can_preview else -1

func _toggle_range() -> void:
	if _range_armed_id == _tower_id and _tower_id >= 0 and range_toggle.is_visible_in_tree() and _can_preview and _matches_tower():
		_range_held = not _range_held
		range_toggled.emit()
	_range_armed_id = -1
	range_toggle.set_pressed_no_signal(_range_held)
	_refresh_range_caption()
	_update_upgrade_preview()

func _reset_upgrade() -> void:
	_armed_index = -1
	_can_preview = false
	_preview_active = false
	_range_gain = ""
	_clear_range_toggle()
	range_toggle.hide()
	_upgrade.hide()
	if _upgrade.has_focus():
		_upgrade.release_focus()
	_update_upgrade_preview()
	_layout_action()

func _on_visibility_changed() -> void:
	if not is_visible_in_tree() and _upgrade.visible:
		_reset_upgrade()

func _arm_upgrade() -> void:
	_armed_index = tower_index if not _upgrade.disabled else -1

func _request_upgrade() -> void:
	var index := _armed_index
	_armed_index = -1
	if index < 0 or index != tower_index or _upgrade.disabled or not _upgrade.is_visible_in_tree():
		return
	if _matches_tower():
		upgrade_requested.emit(index)

func _matches_tower() -> bool:
	if _model == null or not _model.can_manage() or tower_index < 0 or tower_index >= _model.tower_ids.size():
		return false
	return _model.tower_ids[tower_index] == _tower_id and _model.levels[tower_index] == _rank

func _set_preview_active(active: bool) -> void:
	_preview_active = active
	_update_upgrade_preview()

func _update_upgrade_preview() -> void:
	var index := -1
	if _can_preview and _upgrade.is_visible_in_tree() and (_preview_active or _range_held):
		index = tower_index
	if index != _preview_index:
		_preview_index = index
		upgrade_preview_changed.emit(index)

func _set_values(labels: Array[Label], model: Siege, index: int, ahead: int) -> void:
	labels[0].text = str(model.tower_damage(index, ahead))
	labels[1].text = "%d px" % model.tower_range(index, ahead)
	labels[2].text = "%.2f s" % model.tower_reload(index, ahead)
