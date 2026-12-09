extends Control
## Touch layout for the existing battlefield and casino. All purchases use the main game's actions.

const U := preload("res://game/ui_kit.gd")
const GAP := 6.0
const BUILD_ROLES := ["Rapid fire", "Piercing", "50% slow", "Area blast", "Chain hits", "Anti-armor"]
const LIFT_SECONDS := 0.32
const SHOP_SLOP := 9.0
const BAR_HEIGHT := 40.0
const NAV_HEIGHT := 44.0
const BUTTON_HEIGHT := 42.0
## Portrait keeps at least the shop row and its heading under the map.
const MIN_TOOLS := 128.0
## Give the hotbar the full width of the landscape battlefield.
const LANDSCAPE_STRIP := 72.0
const MAX_PINCH_ZOOM := 3.0
## Stat plaques are brass on the top rail.
const PLAQUE := Color("#d9b25e")
const PLAQUE_INK := Color("#6b4a1a")
const PLAQUE_RED := Color("#a3261b")

var game
var _casino := false
var _split := false
var _area := Rect2()
var _gesture: ScrollContainer
var _gesture_start := Vector2.ZERO
var _gesture_scroll := 0
var _dragging := false
var _last_selected := -1
var _last_tool := -1
var _shop_finger := -1
var _shop_kind := -1
var _shop_start := Vector2.ZERO
var _shop_pointer := Vector2.ZERO
var _shop_initial_scroll := 0
var _shop_hold := 0.0
var _shop_moved := false
var _shop_lifted := false
var _swallow_shop_mouse := false
var _held_icon := TextureRect.new()
var _compact_shop := false
var _landscape := false
## Landscape: the stats are one line of outlined text over the map.
var _map_stats := RichTextLabel.new()
var _touches := {}
var _pinch_span := 0.0
var _pinching := false
var _bar := HBoxContainer.new()
var _top_rail := Panel.new()
var _bottom_rail := Panel.new()
var _metrics: Array[Label] = []
var gate_button: Button
var gate_feedback: Label
var _gate_caption: Label
var _gate_low: Label
var _gate_feedback_left := 0.0

var _map_frame := Control.new()
var tools_scroll := ScrollContainer.new()
var casino_scroll := ScrollContainer.new()
var _casino_canvas := Control.new()
var _tools := VBoxContainer.new()
var _heading: Label
var _build_stats: Label
var _build_grid := GridContainer.new()
var _build_tile_width := 1.0
var _action_grid := GridContainer.new()
var _map_tools := VBoxContainer.new()
var _status: Button
var _builds: Array[Button] = []
var _sell: Button
var _target: Button
var _speed: Button
var _river: Button
var _nav := HBoxContainer.new()
var field_tab: Button
var casino_tab: Button
var blackjack_tab: Button
var _wide_blackjack: Button
var _folded_hand: Button
var slots_tab: Button
var _casino_modes := HBoxContainer.new()
var _wide_roulette: Button
var _wide_slots: Button
var start_button: Button
var _pause: Button

func configure(main) -> void:
	game = main
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var background := U.box(self, Rect2(), U.BACK)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.add_theme_stylebox_override("panel", U.felt())
	for rail in [_top_rail, _bottom_rail]:
		rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rail.add_theme_stylebox_override("panel", U.plate(U.RAISED, U.SHADOW, false, 2, 4))
		add_child(rail)
	add_child(_bar)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.add_theme_constant_override("separation", 3)
	for title in ["WAVE", "GATE", "GOLD", "SCORE"]:
		var cell := Panel.new()
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_theme_stylebox_override("panel", U.plate(PLAQUE, U.SHADOW, false, 4, 3))
		_bar.add_child(cell)
		var face: Control = cell
		if title == "GATE":
			cell.size_flags_stretch_ratio = 1.8
			cell.custom_minimum_size.x = 114
			gate_button = _button(cell, "", game._open_gate_report)
			gate_button.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			U.paint_button(gate_button, PLAQUE, U.EDGE, U.DARK)
			gate_button.tooltip_text = "Open gate report"
			face = gate_button
		var caption := U.text(face, Rect2(), title, 11, PLAQUE_INK)
		caption.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		caption.offset_left = 7
		caption.offset_top = 0
		caption.offset_bottom = 14
		var value := U.text(face, Rect2(), "", 18, U.DARK, true)
		value.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		value.offset_left = 7
		value.offset_right = -3
		value.offset_top = 13
		value.offset_bottom = -5
		value.clip_text = true
		_metrics.append(value)
		if title == "GATE":
			_gate_caption = caption
			gate_feedback = U.text(face, Rect2(), "", 11, U.INK)
			gate_feedback.add_theme_constant_override("outline_size", 4)
			gate_feedback.add_theme_color_override("font_outline_color", U.SHADOW)
			gate_feedback.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
			gate_feedback.offset_left = 42
			gate_feedback.offset_right = -3
			gate_feedback.offset_top = 0
			gate_feedback.offset_bottom = 14
			gate_feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			gate_feedback.clip_text = true
			gate_feedback.hide()
			_gate_caption.anchor_right = 0
			_gate_caption.offset_left = 4
			_gate_caption.offset_right = 42
			_gate_low = U.text(face, Rect2(), "LOW", 11, PLAQUE_RED)
			_gate_low.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
			_gate_low.offset_left = -33
			_gate_low.offset_right = -3
			_gate_low.offset_top = 12
			_gate_low.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			_gate_low.hide()
	game.model.gate_health_changed.connect(_gate_health_changed)
	game.model.gate_breached.connect(_gate_breached)
	add_child(_map_frame)
	_map_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_frame.clip_contents = true
	game.field.rotate_portrait = true
	game.field.reparent(_map_frame, false)
	game.field.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	game.field.show()
	_setup_scroll(tools_scroll)
	_setup_scroll(casino_scroll)
	tools_scroll.add_child(_tools)
	_tools.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tools.add_theme_constant_override("separation", 5)
	# One dock under the map: a status line, then the shop or the pinned tower's actions.
	_status = _button(_tools, "", _open_status)
	_status.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_status.clip_text = false # Sized to its text when floating on the map.
	_status.custom_minimum_size.y = 34
	_status.add_theme_font_size_override("font_size", 14)
	U.paint_button(_status, Color(U.BACK, 0.85), U.EDGE, U.INK)
	_heading = _label(_tools, 17, U.INK, true)
	_heading.clip_text = true
	_build_stats = _label(_tools, 14, U.SOFT)
	_build_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_grid(_action_grid)
	_sell = _button(_action_grid, "", game._sell_tower)
	_target = _button(_action_grid, "", _next_target)
	_target.tooltip_text = "Change which raider this tower shoots first."
	_grid(_build_grid)
	for i in game.tower_buttons.size():
		var build := _button(_build_grid, "", game._choose_tower.bind(i))
		# Towers are dealt as cards; unaffordable ones show the red card back.
		U.paint_button(build, U.CREAM, U.EDGE, U.DARK)
		build.add_theme_stylebox_override("disabled", U.plate(Color("#8c1f1f"), U.SHADOW))
		build.add_theme_color_override("font_disabled_color", Color("#f3c8b8"))
		build.icon = game.tower_buttons[i].icon
		build.add_theme_constant_override("icon_max_width", 30)
		build.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		build.toggle_mode = true
		# Reserve enough width for the icon and all three text lines, including the full price.
		var font := build.get_theme_font("font")
		var font_size := build.get_theme_font_size("font_size")
		var inset := 30 + build.get_theme_constant("h_separation") + 6
		for line in [game.Arsenal.NAMES[i], BUILD_ROLES[i], "999 gold", "FREE"]:
			var line_width := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			_build_tile_width = maxf(_build_tile_width, ceilf(line_width) + inset)
		_builds.append(build)
	_river = _button(_tools, "Unlock river  ·  1 seal", game._unlock_bridge)
	# Speed and zoom float over the map's top-right corner.
	_map_frame.add_child(_map_tools)
	_map_tools.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_tools.add_theme_constant_override("separation", 6)
	_speed = _map_button("1×", _toggle_speed)
	_map_frame.add_child(_map_stats)
	_map_stats.bbcode_enabled = true
	_map_stats.fit_content = true
	_map_stats.scroll_active = false
	_map_stats.autowrap_mode = TextServer.AUTOWRAP_OFF
	_map_stats.add_theme_font_size_override("normal_font_size", 14)
	_map_stats.clip_contents = true
	_map_stats.add_theme_constant_override("outline_size", 6)
	_map_stats.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_map_stats.tooltip_text = "Open gate report"
	_map_stats.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and not gate_button.disabled:
			game._open_gate_report())
	add_child(_casino_modes)
	_casino_modes.add_theme_constant_override("separation", 4)
	_wide_roulette = _button(_casino_modes, "Wheel", _open_game.bind(false))
	_wide_slots = _button(_casino_modes, "Slots", _open_game.bind(true))
	_wide_blackjack = _button(_casino_modes, "Blackjack", game._open_blackjack)
	_folded_hand = _button(self, "Resume hand", game._open_blackjack)
	_folded_hand.hide()
	casino_scroll.add_child(_casino_canvas)
	_casino_canvas.mouse_filter = Control.MOUSE_FILTER_PASS
	_casino_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	game.wager_panel.reparent(_casino_canvas, false)
	game.wager_panel.position = Vector2.ZERO
	game.wager_panel.touch_layout = true
	game.wager_panel.show()
	add_child(_nav)
	_nav.add_theme_constant_override("separation", 4)
	field_tab = _button(_nav, "Siege", show_siege)
	casino_tab = _button(_nav, "Wheel", _open_game.bind(false))
	casino_tab.accessibility_name = "Roulette"
	slots_tab = _button(_nav, "Slots", _open_game.bind(true))
	blackjack_tab = _button(_nav, "Blackjack", game._open_blackjack)
	for button: Button in [field_tab, casino_tab, slots_tab, blackjack_tab, _wide_roulette, _wide_slots, _wide_blackjack]:
		button.add_theme_font_size_override("font_size",13)
	blackjack_tab.size_flags_stretch_ratio = 1.35
	_wide_blackjack.size_flags_stretch_ratio = 1.35
	for tab in [field_tab, casino_tab, slots_tab, blackjack_tab, _wide_roulette, _wide_slots, _wide_blackjack]:
		tab.toggle_mode = true
	start_button = _button(_nav, "Start wave", _start, true)
	start_button.add_theme_font_size_override("font_size", 13)
	_pause = _button(_nav, "Ⅱ", game._open_pause)
	_pause.tooltip_text = "Pause siege"
	_pause.accessibility_name = "Pause siege"
	_pause.size_flags_horizontal = Control.SIZE_FILL
	_pause.custom_minimum_size.x = 40
	add_child(_held_icon)
	_held_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_held_icon.size = Vector2(40,40)
	_held_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_held_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_held_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_held_icon.hide()
	refresh()

func _setup_scroll(scroller: ScrollContainer) -> void:
	add_child(scroller)
	scroller.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroller.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroller.scroll_deadzone = 9
	scroller.follow_focus = true

func _label(parent: Control, font_size: int, color: Color, pixel := false) -> Label:
	var label := U.text(parent, Rect2(), "", font_size, color, pixel)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label

func _map_button(caption: String, action: Callable) -> Button:
	var button := U.button(_map_tools, Rect2(), caption, action, false, 14)
	button.custom_minimum_size = Vector2(46, 46)
	U.chip(button, Color("#1d1d1d"))
	return button

func _grid(grid: GridContainer) -> void:
	_tools.add_child(grid)
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 5)
	grid.add_theme_constant_override("v_separation", 5)

func _button(parent: Control, caption: String, action: Callable, primary := false) -> Button:
	var button := U.button(parent, Rect2(), caption, action, primary, 15)
	button.custom_minimum_size = Vector2(0, BUTTON_HEIGHT)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.clip_text = true
	return button

func arrange(area: Rect2) -> void:
	if _area != area:
		_cancel_shop_touch()
	_area = area
	position = area.position
	size = area.size
	if game == null or size.x < 1 or size.y < 1:
		return
	var margin := 5.0
	var width := maxf(1, size.x - margin * 2)
	var casino_area: Rect2
	var field_area: Rect2
	var tool_area: Rect2
	_landscape = size.x > size.y * 1.3
	if _landscape:
		# Stats and the casino fill the left column; the map takes the right,
		# with the tower strip, Start and Pause along its bottom edge.
		var column := clampf(width * 0.4, minf(270, width * 0.48), 440)
		_bounds(_casino_modes, Rect2(margin, 2, column, BUTTON_HEIGHT))
		casino_area = Rect2(margin, BUTTON_HEIGHT + 6, column, maxf(1, size.y - BUTTON_HEIGHT - 9))
		var right := Rect2(margin + column + GAP, 2, maxf(1, width - column - GAP), maxf(1, size.y - 5))
		var strip := minf(LANDSCAPE_STRIP, right.size.y * 0.3)
		field_area = Rect2(right.position, Vector2(right.size.x, maxf(1, right.size.y - strip - GAP)))
		tool_area = Rect2(right.position.x, field_area.end.y + GAP, right.size.x, strip)
		_split = true
		_compact_shop = true
	else:
		_bounds(_bar, Rect2(margin, 2, width, BAR_HEIGHT))
		_bounds(_nav, Rect2(margin, size.y - NAV_HEIGHT - 3, width, NAV_HEIGHT))
		var body := Rect2(margin, BAR_HEIGHT + 6, width, maxf(1, size.y - BAR_HEIGHT - NAV_HEIGHT - 15))
		_split = false
		field_area = body
		var turned_height: float = body.size.x * game.field.MAP_SIZE.x / game.field.MAP_SIZE.y
		field_area.size.y = clampf(turned_height, 100, maxf(100, body.size.y - MIN_TOOLS))
		if _casino:
			# Keep the live road in reach while opening a machine directly below it.
			field_area.size.y = clampf(body.size.y * 0.46, 90, maxf(90, body.size.y - 185))
		tool_area = Rect2(body.position.x, field_area.end.y + GAP, body.size.x, maxf(1, body.end.y - field_area.end.y - GAP))
		casino_area = tool_area
		_compact_shop = true
	var action_home := _casino_modes if _landscape else _nav
	if start_button.get_parent() != action_home:
		start_button.reparent(action_home, false)
		_pause.reparent(action_home, false)
	_nav.visible = not _landscape
	_top_rail.visible = not _landscape
	_bottom_rail.visible = not _landscape
	_bounds(_top_rail, Rect2(0, 0, size.x, BAR_HEIGHT + 5))
	_bounds(_bottom_rail, Rect2(0, size.y - NAV_HEIGHT - 9, size.x, NAV_HEIGHT + 9))
	_bounds(_map_frame, field_area)
	_bar.visible = not _landscape
	_map_stats.visible = _landscape
	_map_stats.position = Vector2(8, 6)
	_map_stats.size.x = maxf(1, field_area.size.x - 80)
	var status_home: Control = _map_frame if _landscape else _tools
	if _status.get_parent() != status_home:
		_status.reparent(status_home, false)
		if not _landscape:
			_tools.move_child(_status, 0)
	_place_status()
	_map_tools.reset_size()
	_map_tools.position = Vector2(field_area.size.x - _map_tools.size.x - 6, 6)
	_bounds(tools_scroll, tool_area)
	# The shop is one row of icon-and-price tiles.
	for build in _builds:
		build.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP if _compact_shop else VERTICAL_ALIGNMENT_CENTER
		build.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER if _compact_shop else HORIZONTAL_ALIGNMENT_LEFT
		build.alignment = HORIZONTAL_ALIGNMENT_CENTER if _compact_shop else HORIZONTAL_ALIGNMENT_LEFT
		build.custom_minimum_size.y = 68 if _compact_shop else BUTTON_HEIGHT
		build.add_theme_font_size_override("font_size", 13 if _compact_shop else 15)
	_build_grid.columns = 6
	_action_grid.columns = 2
	_bounds(casino_scroll, casino_area)
	_bounds(_folded_hand, Rect2(casino_area.position, Vector2(casino_area.size.x, BUTTON_HEIGHT)))
	var scrollbar_width := casino_scroll.get_v_scroll_bar().get_combined_minimum_size().x
	game.wager_panel.scale = Vector2.ONE
	game.wager_panel.set_touch_width(floorf(casino_area.size.x - scrollbar_width),casino_area.size.y)
	_sync_casino_height()
	_update_pages()

## In landscape the status line floats in the map's bottom-left corner.
func _place_status() -> void:
	if not _landscape:
		return
	_status.size = _status.get_combined_minimum_size()
	_status.position = Vector2(6, _map_frame.size.y - _status.size.y - 6)

func _bounds(control: Control, rect: Rect2) -> void:
	control.position = rect.position.round()
	control.size = rect.size.round()

func show_siege() -> void:
	if game.wager_panel.show_blackjack and game.model.blackjack.phase == "player":
		game.blackjack_folded = true
	_casino = false
	if not _area.has_area(): return
	arrange(_area)

func _open_game(slots: bool) -> void:
	game.blackjack_folded = false
	game.wager_panel.show()
	game.wager_panel._select_mode(slots)
	show_casino()
	casino_scroll.scroll_vertical = 0

func show_casino() -> void:
	_cancel_shop_touch()
	_casino = true
	if not _area.has_area(): return
	arrange(_area)

func is_casino() -> bool:
	return _casino and not _split

func _update_pages() -> void:
	_map_frame.show()
	tools_scroll.visible = _split or not _casino
	_casino_modes.visible = _split
	_folded_hand.visible = _split and game.blackjack_folded
	_folded_hand.text = game.blackjack_resume_text()
	casino_scroll.visible = (_split or _casino) and not game.blackjack_folded
	field_tab.visible = not _split
	casino_tab.visible = not _split
	slots_tab.visible = not _split
	blackjack_tab.visible = not _split
	field_tab.set_pressed_no_signal(not _casino)
	_update_mode_buttons()
	_refresh_start()

func _update_mode_buttons() -> void:
	var slots: bool = game.wager_panel.show_slots
	var cards: bool = game.wager_panel.show_blackjack
	blackjack_tab.text = "Resume" if game.model.blackjack.phase == "player" and (not cards or not _casino) else "Blackjack"
	blackjack_tab.tooltip_text = game.blackjack_resume_text()
	blackjack_tab.set_pressed_no_signal(_casino and cards)
	_wide_blackjack.set_pressed_no_signal(cards and not game.blackjack_folded)
	casino_tab.set_pressed_no_signal(_casino and not slots and not cards)
	slots_tab.set_pressed_no_signal(_casino and slots)
	_wide_roulette.set_pressed_no_signal(not slots and not cards)
	_wide_slots.set_pressed_no_signal(slots)
	for tab: Button in [field_tab, casino_tab, slots_tab, blackjack_tab, _wide_roulette, _wide_slots, _wide_blackjack]:
		if not tab.has_meta("painted_active") or tab.get_meta("painted_active") != tab.button_pressed:
			tab.set_meta("painted_active", tab.button_pressed)
			U.paint_button(tab, U.SURFACE if tab.button_pressed else U.RAISED, U.GOLD if tab.button_pressed else U.EDGE, U.GOLD if tab.button_pressed else U.INK)

func _sync_casino_height() -> void:
	var height := ceilf(game.wager_panel.touch_height() * game.wager_panel.scale.y)
	if _casino_canvas.custom_minimum_size.y != height:
		_casino_canvas.custom_minimum_size = Vector2(0, height)

func _process(delta: float) -> void:
	if game != null and _map_frame.is_visible_in_tree():
		# The pinned tower card must receive taps even when it opens in a HUD corner.
		var card: Control = game.field.tower_card
		var bounds := card.get_global_rect() if card.is_visible_in_tree() else Rect2()
		_map_tools.visible = not bounds.intersects(_map_tools.get_global_rect())
		if _landscape:
			_map_stats.visible = not bounds.intersects(_map_stats.get_global_rect())
			_status.visible = game.field.preview_type < 0 and not bounds.intersects(_status.get_global_rect())
	if _shop_finger >= 0:
		if is_instance_valid(game.overlay) or not tools_scroll.is_visible_in_tree() or not game.model.can_manage():
			_cancel_shop_touch()
		elif not _shop_lifted and not _shop_moved and _shop_hold < LIFT_SECONDS:
			_shop_hold += delta
			if _shop_hold >= LIFT_SECONDS:
				_lift_shop_tower()
	if _gate_feedback_left > 0:
		_gate_feedback_left -= delta
		if _gate_feedback_left <= 0:
			clear_gate_feedback()
	if game != null and casino_scroll.visible:
		_sync_casino_height()

func _gate_health_changed(amount: int) -> void:
	if amount > 0:
		_set_gate_feedback("Repair +%d" % amount, U.GREEN)
	elif amount < 0:
		_set_gate_feedback("%d HP" % amount, U.RED)

func _gate_breached(report: Dictionary) -> void:
	var road := "West" if int(report.lane) == 0 else "East"
	_set_gate_feedback("%s −%d" % [road, int(report.damage)], U.RED)

func _set_gate_feedback(message: String, color: Color) -> void:
	_gate_feedback_left = 4.0
	gate_feedback.text = message
	gate_feedback.add_theme_color_override("font_color", color)
	gate_feedback.show()
	_refresh_gate()

func clear_gate_feedback() -> void:
	_gate_feedback_left = 0.0
	gate_feedback.hide()
	gate_feedback.text = ""
	_refresh_gate()

func _refresh_gate() -> void:
	var m = game.model
	var low: bool = m.hp <= m.REPAIR_HP
	gate_button.disabled = not m.can_manage()
	_gate_caption.text = "GATE" if gate_button.disabled else "GATE  ›"
	_gate_low.visible = low
	_metrics[1].offset_right = -35 if low else -3
	_metrics[1].text = "%d/%d" % [m.hp, m.MAX_HP]
	_metrics[1].add_theme_color_override("font_color", PLAQUE_RED if low else U.DARK)
	_refresh_map_stats()
	gate_button.accessibility_name = "Gate report. %d of %d HP." % [m.hp, m.MAX_HP]
	if gate_feedback.visible:
		gate_button.accessibility_name += " " + gate_feedback.text

func _refresh_map_stats() -> void:
	var m = game.model
	var low: bool = m.hp <= m.REPAIR_HP
	var text := "WAVE %d   GATE [color=#%s]%d/%d[/color]" % [m.wave, (U.RED if low else U.INK).to_html(false), m.hp, m.MAX_HP]
	if gate_feedback.visible:
		var tint: Color = gate_feedback.get_theme_color("font_color")
		text += " [color=#%s]%s[/color]" % [tint.to_html(false), gate_feedback.text]
	text += "   GOLD [color=#%s]%s[/color]   SCORE %s" % [U.GOLD.to_html(false), game.displayed_gold(), U.compact_amount(m.score)]
	_map_stats.text = text

func refresh_gold() -> void:
	_metrics[2].text = game.displayed_gold()
	if _landscape:
		_refresh_map_stats()

func gold_anchor() -> Vector2:
	if not _landscape:
		return U.digit_center(_metrics[2])
	var line := _map_stats.get_parsed_text()
	var gold_start := line.find("GOLD ") + "GOLD ".length()
	var font := _map_stats.get_theme_font("normal_font")
	var px := _map_stats.get_theme_font_size("normal_font_size")
	var before := font.get_string_size(line.left(gold_start),HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var width := font.get_string_size(game.displayed_gold(),HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var x := minf(_map_stats.size.x-4,before+width*0.5)
	return _map_stats.get_global_transform() * Vector2(x,_map_stats.get_line_height(0)*0.5)

func _start() -> void:
	if game.model.phase == "planning":
		game.wager_panel._launch_from_slots()
	else:
		game.wager_panel.submit()

func _refresh_start() -> void:
	var panel = game.wager_panel
	var pending: bool = not panel.ticket.is_empty()
	var combat_spin: bool = game.model.phase == "combat" and pending and casino_scroll.visible and not panel.show_slots and not panel.show_blackjack and not panel.reviewing_roulette
	start_button.visible = game.model.phase == "planning" or combat_spin
	start_button.disabled = game.model.spin_active
	var narrow := size.x < 430 or _landscape
	if combat_spin:
		var amount: int = game.model.Roulette.total(panel.ticket)
		start_button.text = "Spin\n%d gold" % amount if narrow else "Spin %d gold" % amount
	elif pending:
		start_button.text = "Spin +\nstart" if narrow else "Spin + start"
	else:
		start_button.text = "Start\nwave" if narrow else "Start wave"

func _open_status() -> void:
	if not game.model.active_queen.is_empty():
		game.field.locate_queen()
	else:
		game._open_intel()

func _next_target() -> void:
	if game.selected < 0:
		return
	var count: int = game.targeting_buttons.size()
	var current: int = game.model.targeting[game.selected]
	for step in range(1, count):
		var mode := (current + step) % count
		if game.targeting_buttons[mode].visible:
			game._set_targeting(mode)
			return

func _toggle_speed() -> void:
	game._toggle_speed()
	refresh()

func refresh() -> void:
	if game == null: return
	var m = game.model
	_metrics[0].text = str(m.wave)
	_refresh_gate()
	_metrics[2].text = game.displayed_gold()
	_metrics[3].text = U.compact_amount(m.score)
	_refresh_map_stats()
	for i in _builds.size():
		var source: Button = game.tower_buttons[i]
		var build := _builds[i]
		var cost: int = m.build_price(i)
		var price := "%d gold" % cost if cost > 0 else "FREE"
		build.text = (price.replace(" gold", "g")) if _compact_shop else "%s\n%s\n%s" % [game.Arsenal.NAMES[i], price, BUILD_ROLES[i]]
		build.accessibility_name = "%s, %s. %s." % [game.Arsenal.NAMES[i], price, game.Arsenal.ROLE[i]]
		build.disabled = source.disabled
		build.tooltip_text = source.tooltip_text
		build.set_pressed_no_signal(game.field.preview_type == i)
	var selecting: bool = game.field.preview_type >= 0
	var tower: bool = game.selected >= 0 and not selecting
	if _last_selected != game.selected or _last_tool != game.field.preview_type:
		tools_scroll.scroll_vertical = 0
		_last_selected = game.selected
		_last_tool = game.field.preview_type
	_heading.text = game.pad_title.text
	# In landscape the strip holds only the shop; the map's placement tip shows the stats.
	_heading.visible = (selecting and not _landscape) or tower
	_build_stats.visible = selecting and not _landscape
	if selecting:
		var kind: int = game.field.preview_type
		_build_stats.text = "%s · %d dmg · %d px · %.2f s\nDrag it onto the map, or tap a site twice." % [
			game.Arsenal.ROLE[kind], game.Arsenal.POWER[kind], game.Arsenal.REACH[kind], game.Arsenal.RELOAD[kind]]
	_action_grid.visible = tower
	_build_grid.visible = not tower
	_sell.text = game.sell_button.text
	_sell.disabled = game.sell_button.disabled
	if tower:
		var mode: int = m.targeting[game.selected]
		_target.text = "Target · %s  ›" % game.targeting_buttons[mode].text
		_target.disabled = not m.can_manage()
	refresh_live()
	_river.visible = game.seals > 0 and not game.bridge and m.can_manage() and not tower
	_river.tooltip_text = "Unlock river building for one seal."
	_speed.text = game.speed_button.text
	_update_mode_buttons()
	_refresh_start()
	_pause.disabled = m.phase == "lost"

func refresh_live() -> void:
	var m = game.model
	_status.visible = game.field.preview_type < 0
	var line := ""
	if not m.active_queen.is_empty():
		line = "Siege queen  %s  ·  Locate  ›" % game.queen_tracker.health.text
	elif m.phase == "combat":
		var upcoming: String = game.intel_button.text
		line = (upcoming if upcoming.begins_with("Next ") else "All raiders have entered") + "  ›"
	else:
		line = "Wave %d raiders  ›" % m.wave
	if game.salvo_status.visible:
		line += "\n" + game.salvo_status.text
	_status.text = line
	_status.tooltip_text = game.intel_button.tooltip_text
	_place_status()

func _shop_tile_at(point: Vector2) -> int:
	if not tools_scroll.is_visible_in_tree() or not tools_scroll.get_global_rect().has_point(point):
		return -1
	for i in _builds.size():
		if _builds[i].is_visible_in_tree() and _builds[i].get_global_rect().has_point(point):
			return i
	return -1

func _field_local(point: Vector2) -> Vector2:
	return game.field.get_global_transform_with_canvas().affine_inverse() * point

func _lift_shop_tower() -> void:
	if _builds[_shop_kind].disabled or not game.field.begin_shop_drag(_shop_kind):
		return
	_shop_lifted = true
	# A quick swipe may already have moved the list before crossing onto the map.
	tools_scroll.scroll_vertical = _shop_initial_scroll
	_held_icon.texture = _builds[_shop_kind].icon
	_move_shop_ghost()

func _move_shop_ghost() -> void:
	var local := _field_local(_shop_pointer)
	game.field.update_shop_drag(local)
	_held_icon.visible = not Rect2(Vector2.ZERO,game.field.size).has_point(local)
	_held_icon.position = get_global_transform_with_canvas().affine_inverse() * _shop_pointer - Vector2(20,48)

func _cancel_shop_touch() -> void:
	if _shop_lifted:
		game.field.end_shop_drag(Vector2(-1,-1),false)
	_shop_finger = -1
	_shop_lifted = false
	_held_icon.hide()

func cancel_shop_drag() -> bool:
	if _shop_finger < 0:
		return false
	_cancel_shop_touch()
	return true

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_EXIT_TREE]:
		# Android can cancel a gesture without sending the final finger releases.
		_touches.clear()
		_pinching = false
		_pinch_span = 0.0
		_swallow_shop_mouse = false
		if _dragging and is_instance_valid(_gesture):
			_gesture.propagate_notification(Control.NOTIFICATION_SCROLL_END)
		_dragging = false
		_gesture = null
		if _shop_finger >= 0 and is_instance_valid(game) and is_instance_valid(game.field):
			_cancel_shop_touch()

func _handle_shop_touch(event: InputEvent) -> bool:
	if event is InputEventScreenTouch:
		if event.pressed:
			if _shop_finger >= 0:
				return true
			if is_instance_valid(game.overlay):
				return false
			var kind := _shop_tile_at(event.position)
			if kind < 0:
				return false
			_shop_kind = kind
			_shop_finger = event.index
			_shop_start = event.position
			_shop_pointer = event.position
			_shop_initial_scroll = tools_scroll.scroll_vertical
			_shop_hold = 0.0
			_shop_moved = false
			_swallow_shop_mouse = true
			return true
		if _shop_finger < 0:
			return false
		if event.index == _shop_finger:
			var available: bool = not event.canceled and not is_instance_valid(game.overlay) and game.model.can_manage()
			if _shop_lifted:
				_shop_lifted = false
				game.field.end_shop_drag(_field_local(event.position),available)
			elif available and not _shop_moved and _shop_start.distance_to(event.position) <= SHOP_SLOP:
				if _shop_tile_at(event.position) == _shop_kind and not _builds[_shop_kind].disabled:
					game._choose_tower(_shop_kind)
			_cancel_shop_touch()
		return true
	if event is InputEventScreenDrag and _shop_finger >= 0:
		if event.index != _shop_finger:
			return true
		_shop_pointer = event.position
		var travel := _shop_pointer - _shop_start
		if travel.length() > SHOP_SLOP:
			_shop_moved = true
		if _shop_lifted:
			_move_shop_ghost()
		elif _shop_moved:
			if game.field.get_global_rect().has_point(_shop_pointer):
				_lift_shop_tower()
			else:
				tools_scroll.scroll_vertical = _shop_initial_scroll - roundi(travel.y / tools_scroll.get_global_transform_with_canvas().get_scale().y)
		return true
	# The touch stream above owns its matching mouse emulation, including the
	# release if the OS delivers it after the finger has already been cleared.
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_swallow_shop_mouse = _shop_finger >= 0 or (not is_instance_valid(game.overlay) and _shop_tile_at(event.position) >= 0)
			elif _swallow_shop_mouse:
				_swallow_shop_mouse = false
				return true
			return _swallow_shop_mouse
		if event is InputEventMouseMotion and (_swallow_shop_mouse or _shop_finger >= 0):
			return true
	return false

func _input(event: InputEvent) -> void:
	if game == null or not is_visible_in_tree():
		return
	if _handle_pinch(event):
		get_viewport().set_input_as_handled()
		return
	if _handle_shop_touch(event):
		get_viewport().set_input_as_handled()
		return
	# Buttons and SpinBoxes consume pointer drags. Capture a vertical swipe before
	# it edits a stake or releases a bet; ordinary taps still reach the original controls.
	if event is InputEventMouseButton and event.device == InputEvent.DEVICE_ID_EMULATION and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_gesture = _scroll_at(event.position)
			_gesture_start = event.position
			_dragging = false
			if _gesture:
				_gesture_scroll = _gesture.scroll_vertical
		else:
			if _dragging and is_instance_valid(_gesture):
				_gesture.propagate_notification(Control.NOTIFICATION_SCROLL_END)
			_dragging = false
			_gesture = null
	elif event is InputEventMouseMotion and event.device == InputEvent.DEVICE_ID_EMULATION and is_instance_valid(_gesture):
		var motion: Vector2 = event.position - _gesture_start
		if not _dragging and absf(motion.y) > 9 and absf(motion.y) > absf(motion.x):
			_dragging = true
			_gesture.propagate_notification(Control.NOTIFICATION_SCROLL_BEGIN)
		if _dragging:
			_gesture.scroll_vertical = _gesture_scroll - roundi(motion.y / _gesture.get_global_transform_with_canvas().get_scale().y)
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and _dragging:
		get_viewport().set_input_as_handled()

## Two fingers on the map zoom it around their midpoint; the map ignores those fingers as taps or pans.
func _handle_pinch(event: InputEvent) -> bool:
	if event is InputEventScreenTouch:
		if event.pressed:
			if is_instance_valid(game.overlay) or not _map_frame.is_visible_in_tree() or not _map_frame.get_global_rect().has_point(event.position):
				return _pinching
			_touches[event.index] = event.position
			if _touches.size() == 2:
				_pinching = true
				_pinch_span = _finger_span()
				game.field.cancel_press()
			return _pinching
		_touches.erase(event.index)
		_pinch_span = _finger_span() if _touches.size() >= 2 else 0.0
		if _pinching and _touches.is_empty():
			_pinching = false
			return true
		return _pinching
	if event is InputEventScreenDrag and _touches.has(event.index):
		_touches[event.index] = event.position
		if _touches.size() >= 2 and _pinch_span > 0:
			var span := _finger_span()
			var middle: Vector2 = (_touches.values()[0] + _touches.values()[1]) * 0.5
			game.field.zoom_by(span / _pinch_span, _field_local(middle), MAX_PINCH_ZOOM)
			_pinch_span = span
		return _pinching
	# While pinching, the emulated mouse would pan or tap the map.
	return _pinching and event.device == InputEvent.DEVICE_ID_EMULATION and (event is InputEventMouseButton or event is InputEventMouseMotion)

func _finger_span() -> float:
	var points := _touches.values()
	return points[0].distance_to(points[1]) if points.size() >= 2 else 0.0

func _scroll_at(screen: Vector2) -> ScrollContainer:
	for pane: ScrollContainer in [casino_scroll, tools_scroll]:
		if pane.is_visible_in_tree() and pane.get_global_rect().has_point(screen):
			if pane == casino_scroll:
				# A slot/roulette receipt can scroll independently inside the casino.
				for inside in game.wager_panel.rack.find_children("*", "ScrollContainer", true, false):
					if inside.is_visible_in_tree() and inside.get_v_scroll_bar().visible and inside.get_global_rect().has_point(screen):
						return inside
			if pane.get_v_scroll_bar().visible:
				return pane
	return null
