extends Control

const U := preload("res://game/ui_kit.gd")
const Siege := preload("res://game/siege.gd")
const Battlefield := preload("res://game/battlefield.gd")
const WagerPanel := preload("res://game/wager_panel.gd")
const Arsenal := preload("res://game/arsenal.gd")
var tower_choice := 0
var tower_buttons: Array[Button] = []
var targeting_buttons: Array[Button] = []
var targeting_label: Label
const CREST := preload("res://art/icon.png")
var profile_path := "user://march.cfg"
var profile := ConfigFile.new()
var model := Siege.new()
var field := Battlefield.new()
var blackjack_folded := false
var resume_hand: Button
var wager_panel := WagerPanel.new()
var casino_audio := preload("res://game/casino_audio.gd").new()
var payout_popup := preload("res://game/payout_popup.gd").new()
var page := Control.new()
var desktop := Control.new()
var mobile_hud: Control
var _arranging := false
var _layout_queued := false
var _lifecycle_hold := false
var _app_suspended := false
var _resume_pending := false
var overlay: Control
var modal_kind := ""
var wave_value: Label
var health_value: Label
var brass_value: Label
var phase_label: Label
var practice_button: Button
var intel_button: Button
var intel_icon := AtlasTexture.new()
var last_practice_summary := ""
var salvo_status: Label
var queen_tracker := preload("res://game/queen_tracker.gd").new()
var queen_voice := AudioStreamPlayer.new()
var map_title: Label
var brief: Label
var pad_title: Label
var pad_details: Label
var build_button: Button
var speed_button: Button
var sound_button: Button
var selected := -1
var speed := 1
const HUD_SCALES := [0.90, 1.0, 1.15, 1.30]
const HUD_SIZE_NAMES := ["Compact", "Standard", "Large", "Extra large"]
var hud_size_index := 1
var sound_on := true:
	set(value):
		sound_on = value
		casino_audio.enabled = value
var seals := 0
var best_score := 0
var score_value: Label
var best_value: Label
var sell_button: Button
var weapon_voices: Array[AudioStreamPlayer] = []
var weapon_ready_at: Array[float] = []
var bonus_voices: Array[AudioStreamPlayer] = []
var audio_clock := 0.0
var shield_sound_ready := 0.0
const HEAVY_BREACH := preload("res://audio/heavy_breach.wav")
var breach_voice := AudioStreamPlayer.new()
var frost_deflection := AudioStreamPlayer.new()
var mend_chime := AudioStreamPlayer.new()
var mortar_impact := AudioStreamPlayer.new()
var mortar_sound_ready := 0.0
var bridge_button: Button
var bridge := false
var cue_players: Array[AudioStreamPlayer] = []
var sounds: Dictionary = {}
var sound_slot := 0
var last_shot := -1
var spin_click := -1
var tick_cooldown := 0.0
var notice_time := 0.0

func _ready() -> void:
	if FileAccess.file_exists(profile_path) and profile.load(profile_path) == OK:
		seals = maxi(0, int(profile.get_value("campaign", "seals", 0)))
		best_score = maxi(0, int(profile.get_value("campaign", "best_score", 0)))
		bridge = bool(profile.get_value("campaign", "bridge", false))
		sound_on = bool(profile.get_value("settings", "sound", true))
		var previous_size := int(profile.get_value("settings","hud_size",1))
		var initial_size := 3 if previous_size == 2 else 1
		hud_size_index = clampi(int(profile.get_value("settings","hud_scale_choice",initial_size)),0,HUD_SCALES.size()-1)
	for cue in ["tap","build","upgrade","upgrade_master","tick","coin","leak","clear","victory","defeat","queen_horn","frontier_open","shield_break","place_chip","gate_repair","card_slide","card_flip"]:
		sounds[cue] = load("res://audio/%s.wav" % cue)
	for i in 6:
		var player := AudioStreamPlayer.new()
		add_child(player)
		cue_players.append(player)
	for weapon: String in Arsenal.NAMES:
		var voice := AudioStreamPlayer.new()
		voice.stream = load("res://audio/fire_%s.wav" % weapon.to_lower())
		voice.max_polyphony = 2
		voice.volume_db = -13.5
		page.add_child(voice)
		weapon_voices.append(voice)
		var echo := AudioStreamPlayer.new()
		echo.stream = voice.stream
		echo.volume_db = -16.0
		echo.pitch_scale = 1.18
		page.add_child(echo)
		bonus_voices.append(echo)
		weapon_ready_at.append(0.0)
	add_child(page)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.add_child(casino_audio)
	mortar_impact.stream = preload("res://audio/mortar_impact.wav")
	mortar_impact.volume_db = -12.0
	mortar_impact.max_polyphony = 2
	page.add_child(mortar_impact)
	mend_chime.stream = preload("res://audio/mender_pulse.wav")
	mend_chime.volume_db = -10.0
	page.add_child(mend_chime)
	frost_deflection.stream = preload("res://audio/frost_resist.wav")
	frost_deflection.volume_db = -11
	page.add_child(frost_deflection)
	model.frost_resisted.connect(_frost_resisted)
	model.raiders_mended.connect(_raiders_mended)
	model.mortar_landed.connect(_mortar_landed)
	model.slot_hazards_triggered.connect(casino_audio.hazards)
	page.add_child(desktop)
	desktop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	desktop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	U.box(desktop, Rect2(0, 0, 1540, 960), U.BACK)
	U.box(desktop, Rect2(0, 0, 1540, 69), Color("#19221e"))
	U.box(desktop, Rect2(0, 69, 1540, 1), U.EDGE)
	var crest := TextureRect.new()
	crest.texture = CREST
	crest.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	crest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	crest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	U.place(crest, desktop, Rect2(28, 10, 50, 50))
	U.text(desktop, Rect2(90, 10, 338, 48), "Roulette Citadel", 32, U.INK, true)
	wave_value = _stat(455, "ENDLESS WAVE", U.INK)
	health_value = _stat(591, "GATE", U.GREEN)
	brass_value = _stat(725, "GOLD", U.GOLD)
	U.button(desktop, Rect2(902, 16, 72, 37), "Guide", _open_help)
	sound_button = U.button(desktop, Rect2(982, 16, 90, 37), "Sound on", _toggle_sound, false, 14)
	speed_button = U.button(desktop, Rect2(1080, 16, 61, 37), "1×", _toggle_speed)
	U.button(desktop, Rect2(1149, 16, 99, 37), "Pause", _open_pause)
	score_value = _stat(1270, "SCORE", U.GOLD)
	best_value = _stat(1412, "BEST", U.SOFT)
	map_title = U.text(desktop, Rect2(24, 74, 422, 38), "", 32, U.INK, true)
	brief = U.text(desktop, Rect2(24, 109, 868, 25), "", 15, U.SOFT)
	phase_label = U.text(desktop, Rect2(880, 82, 250, 26), "", 14, U.GOLD)
	phase_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	brief.clip_text = true
	salvo_status = U.text(desktop,Rect2(780,109,350,25),"",14,U.GOLD)
	salvo_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	salvo_status.mouse_filter = Control.MOUSE_FILTER_PASS
	salvo_status.tooltip_text = "Marked towers fire a second shot at enemies on a boosted road. Bridge towers share either road's bonus."
	bridge_button = U.button(desktop,Rect2(445,79,181,32),"Unlock bridges  ·  1 seal",_unlock_bridge,false,14)
	bridge_button.tooltip_text = "Spend one campaign seal to build turrets on the river in this and future sieges."
	var zoom_button := U.button(desktop, Rect2(634,79,132,32), "Zoom in", func(): field.set_zoom(field.zoom == 1.0, field.size/2),false,14)
	zoom_button.tooltip_text = "Zoom in to see the overview. Click it to jump to another part of the valley."
	field.zoom_changed.connect(func(close_up:bool): zoom_button.text = "Show full map" if close_up else "Zoom in")
	intel_button = U.button(desktop,Rect2(773,79,150,32),"Enemy intel",_open_intel,false,14)
	intel_icon.region = Rect2(0,0,48,48)
	intel_button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	intel_button.add_theme_constant_override("icon_max_width",26)
	practice_button = U.button(desktop,Rect2(932,79,198,32),"Practice wave 1",_open_practice,false,15)
	U.box(desktop, Rect2(18, 138, 1124, 704), U.EDGE)
	U.place(field, desktop, Rect2(20, 140, 1120, 700))
	field.tower_selected.connect(_select_tower)
	field.citadel_selected.connect(_open_blackjack)
	field.ground_selected.connect(_leave_card_table)
	field.tower_card.upgrade_requested.connect(_upgrade_tower)
	field.tower_card.range_toggled.connect(_cue.bind("tap"))
	field.build_requested.connect(_place_tower)
	field.shop_drop_requested.connect(_place_tower)
	model.queen_entered.connect(_queen_arrived)
	model.queen_defeated.connect(_queen_defeated)
	U.place(queen_tracker,desktop,Rect2(20,74,418,60))
	queen_tracker.locate_requested.connect(field.locate_queen)
	queen_voice.stream = preload("res://audio/queen_defeated.wav")
	queen_voice.volume_db = -7.0
	page.add_child(queen_voice)
	model.shield_broken.connect(_shield_broken)
	model.gate_health_changed.connect(field.flash_gate)
	model.gate_breached.connect(_gate_breached)
	page.add_child(breach_voice)
	breach_voice.volume_db = -6
	field.cancel_requested.connect(_stop_placing)
	U.box(desktop, Rect2(18, 850, 1124, 101), U.SURFACE, U.EDGE)
	pad_title = U.text(desktop, Rect2(30, 854, 265, 38), "", 24, U.INK, true)
	pad_details = U.text(desktop, Rect2(306, 851, 612, 45), "", 15, U.SOFT)
	targeting_label = U.text(desktop,Rect2(310,856,81,34),"Target",16,U.SOFT)
	var descriptions := ["Furthest along its route", "Highest remaining HP and shield", "Lowest remaining HP and shield", "Target a Mender in range. Otherwise fire at the raider furthest along its route.", "Spread frost across raiders. Prioritize the shortest remaining slow, then the raider furthest along its route."]
	var strip := HBoxContainer.new()
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_theme_constant_override("separation",8)
	U.place(strip,desktop,Rect2(382,856,528,34))
	var targeting_group := ButtonGroup.new()
	for i in Siege.TARGET_NAMES.size():
		var button := U.button(strip,Rect2(),Siege.TARGET_NAMES[i],_set_targeting.bind(i),false,16)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.toggle_mode = true
		button.button_group = targeting_group
		button.tooltip_text = descriptions[i]
		if i == Siege.Target.MENDER:
			var portrait := AtlasTexture.new()
			portrait.atlas = Battlefield.UNITS["healer"]
			portrait.region = Rect2(0,0,48,48)
			button.icon = portrait
			button.add_theme_constant_override("icon_max_width",24)
		targeting_buttons.append(button)
	sell_button = U.button(desktop, Rect2(928,856,197,34), "", _sell_tower, false, 15)
	sell_button.tooltip_text = "Recover half of all gold spent building and upgrading this tower."
	build_button = U.button(desktop, Rect2(887, 899, 238, 40), "", _build, false, 16)
	for i in Arsenal.NAMES.size():
		var b := U.button(desktop,Rect2(28+i*143,899,137,40),"%s · %d" % [Arsenal.NAMES[i],Arsenal.COST[i]],_choose_tower.bind(i),false,15)
		b.tooltip_text = "%s. Build for %d gold." % [Arsenal.ROLE[i],Arsenal.COST[i]]
		b.icon = Battlefield.TOWERS[i]
		b.add_theme_constant_override("icon_max_width",18)
		tower_buttons.append(b)
	U.place(wager_panel, desktop, Rect2(1154, 88, 366, 863))
	resume_hand = U.button(desktop,Rect2(1154,88,366,52),"Open Blackjack",_open_blackjack,true,17)
	resume_hand.hide()
	wager_panel.blackjack_fold_requested.connect(_fold_blackjack)
	wager_panel.blackjack_acted.connect(_blackjack_action)
	wager_panel.launch_requested.connect(_deploy)
	wager_panel.repair_requested.connect(_repair)
	wager_panel.report_requested.connect(_open_gate_report)
	wager_panel.tower_report_requested.connect(_open_tower_report)
	wager_panel.ticket_odds_requested.connect(_open_ticket_odds)
	wager_panel.option_changed.connect(func(): _cue("tap"); _refresh())
	wager_panel.chip_placed.connect(func(): _cue("place_chip"); _refresh())
	wager_panel.slots_pulled.connect(func(): casino_audio.pull(); _refresh())
	wager_panel.voucher_requested.connect(_choose_reward_tower)
	page.add_child(payout_popup)
	payout_popup.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	payout_popup.balance_anchor = _payout_balance_anchor
	payout_popup.started.connect(casino_audio.payout)
	payout_popup.coins_banked.connect(_coins_banked)
	payout_popup.finished.connect(_check_end_screen)
	_new_run()
	get_window().size_changed.connect(_queue_layout)
	resized.connect(_queue_layout)
	_arrange_window()
	if "--blackjack" in OS.get_cmdline_user_args():
		_open_blackjack()

func _open_blackjack() -> void:
	blackjack_folded = false
	wager_panel.show()
	resume_hand.hide()
	wager_panel.select_blackjack()
	if is_instance_valid(mobile_hud):
		mobile_hud.show_casino()
		mobile_hud.casino_scroll.scroll_vertical = 0

func blackjack_resume_text() -> String:
	var hand := model.blackjack
	if hand.phase == "player":
		return "Resume hand · %d vs %s" % [hand.total(hand.player),hand.card_label(hand.dealer[0])]
	return "Open Blackjack"

func _fold_blackjack() -> void:
	blackjack_folded = true
	resume_hand.text = blackjack_resume_text()
	if is_instance_valid(mobile_hud):
		mobile_hud.show_siege()
	else:
		wager_panel.hide()
		resume_hand.show()

func _leave_card_table() -> void:
	if wager_panel.show_blackjack and model.blackjack.phase == "player" and not blackjack_folded:
		_fold_blackjack()

func _blackjack_action(action: String) -> void:
	var hand := model.blackjack
	_cue("card_flip" if hand.phase == "settled" else "tap" if action == "new" else "card_slide")
	if hand.phase == "settled" and hand.returned_halves > 2 * hand.stake:
		var natural := hand.result == "Blackjack!"
		var outcome := "NATURAL 21" if natural else "%d vs %d" % [hand.total(hand.player),hand.total(hand.dealer)]
		payout_popup.present("BLACKJACK",outcome,hand.returned_halves / 2.0,hand.stake,natural)
	_refresh()

func _payout_balance_anchor() -> Vector2:
	var target: Vector2 = mobile_hud.gold_anchor() if is_instance_valid(mobile_hud) else U.digit_center(brass_value)
	return payout_popup.get_global_transform().affine_inverse() * target

func displayed_gold() -> String:
	return U.compact_amount(maxf(0,model.brass + model.gold_tenths/10.0 - payout_popup.gold_in_flight()))

func _coins_banked(wave: int, waves: int) -> void:
	brass_value.text = displayed_gold()
	if is_instance_valid(mobile_hud):
		mobile_hud.refresh_gold()
	if wave == 1 or wave == waves:
		casino_audio.bank(wave == waves)

func _queue_layout() -> void:
	if not _layout_queued:
		_layout_queued = true
		_arrange_window.call_deferred()

func _arrange_window() -> void:
	_layout_queued = false
	if _arranging or not is_inside_tree():
		return
	var window := get_window()
	var pixels := window.size
	if pixels.x <= 0 or pixels.y <= 0:
		return
	_arranging = true
	var android := OS.has_feature("android")
	var compact := uses_adaptive_layout(pixels,android)
	var design := Vector2i(1540,960)
	if compact:
		var dpi := DisplayServer.screen_get_dpi(window.current_screen) if android else 160
		design = touch_design_size(pixels,dpi,HUD_SCALES[hud_size_index])
	if window.content_scale_size != design:
		window.content_scale_size = design
	var aspect := Window.CONTENT_SCALE_ASPECT_EXPAND if compact else Window.CONTENT_SCALE_ASPECT_KEEP
	if window.content_scale_aspect != aspect:
		window.content_scale_aspect = aspect
	if compact:
		if mobile_hud == null:
			desktop.hide()
			mobile_hud = preload("res://game/mobile_hud.gd").new()
			page.add_child(mobile_hud)
			mobile_hud.configure(self)
			page.move_child(payout_popup,-1)
		var area := mobile_safe_rect()
		mobile_hud.arrange(area)
		mobile_hud.refresh()
		payout_popup.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		var effect_scale := minf(1.0,minf(area.size.x/470.0,area.size.y/260.0))
		payout_popup.position = area.position
		payout_popup.size = area.size / maxf(0.01,effect_scale)
		payout_popup.scale = Vector2.ONE * effect_scale
	elif mobile_hud != null:
		wager_panel.touch_layout = false
		field.rotate_portrait = false
		_restore_desktop_control(field,Rect2(20,140,1120,700))
		_restore_desktop_control(wager_panel,Rect2(1154,88,366,863))
		mobile_hud.hide()
		mobile_hud.queue_free()
		mobile_hud = null
		desktop.show()
		wager_panel.visible = not blackjack_folded
		resume_hand.visible = blackjack_folded
		payout_popup.scale = Vector2.ONE
		payout_popup.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_refresh()
	if is_instance_valid(overlay):
		overlay.call("arrange",mobile_hud != null,mobile_safe_rect())
	_arranging = false

static func uses_adaptive_layout(pixels: Vector2i, android: bool) -> bool:
	return android or pixels.x < 1050 or pixels.y < 620 or pixels.x < 1.25*pixels.y or pixels.x > 2.15*pixels.y

static func touch_design_size(pixels: Vector2i, dpi: int, magnification := 1.0) -> Vector2i:
	var density := clampf((dpi if dpi > 0 else 160)/160.0,0.75,5.0)
	density = minf(density*magnification,mini(pixels.x,pixels.y)/280.0)
	return Vector2i((Vector2(pixels)/density).round())

func mobile_safe_rect() -> Rect2:
	var bounds := Rect2(Vector2.ZERO,size)
	if not OS.has_feature("android") or not bounds.has_area():
		return bounds
	var window := get_window()
	var safe := Rect2(DisplayServer.get_display_safe_area())
	var screen_window := Rect2(Vector2(window.position),Vector2(window.size))
	return safe_logical_bounds(bounds,screen_window,safe)

static func safe_logical_bounds(bounds: Rect2, screen_window: Rect2, safe: Rect2) -> Rect2:
	var visible := screen_window.intersection(safe)
	if not visible.has_area():
		return bounds
	var factor := bounds.size/screen_window.size
	return Rect2(bounds.position+(visible.position-screen_window.position)*factor,visible.size*factor)

func _restore_desktop_control(control: Control, bounds: Rect2) -> void:
	control.reparent(desktop,false)
	control.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	control.scale = Vector2.ONE
	control.position = bounds.position
	control.size = bounds.size
	control.show()

func _stat(x: int, caption: String, color: Color) -> Label:
	U.box(desktop, Rect2(x - 14, 19, 1, 31), U.EDGE)
	U.text(desktop, Rect2(x, 11, 118, 18), caption, 11, U.MUTED)
	return U.text(desktop, Rect2(x, 29, 124, 29), "", 23, color, true)

func _save() -> void:
	profile.set_value("campaign", "bridge", bridge)
	profile.set_value("campaign", "seals", seals)
	best_score = maxi(best_score, model.score)
	profile.set_value("campaign", "best_score", best_score)
	profile.set_value("settings", "sound", sound_on)
	profile.set_value("settings", "hud_scale_choice", hud_size_index)
	if profile.save(profile_path) != OK:
		push_warning("Could not save campaign progress to " + profile_path)

func _cue(name_of_cue: String) -> void:
	if not sound_on or cue_players.is_empty():
		return
	var player := cue_players[sound_slot]
	sound_slot = (sound_slot + 1) % cue_players.size()
	player.stream = sounds[name_of_cue]
	player.volume_db = -5
	player.play()

func _exit_tree() -> void:
	if model.score > best_score:
		_save()


func _play_weapons(delta: float) -> void:
	audio_clock += delta
	for shot in model.shots:
		if shot.id <= last_shot:
			continue
		last_shot = shot.id
		if not shot.primary or not sound_on:
			continue
		var kind := int(shot.type)
		if shot.get("bonus_shot",false):
			if not bonus_voices[kind].playing:
				bonus_voices[kind].play()
		elif audio_clock >= weapon_ready_at[kind]:
			weapon_voices[kind].play()
			weapon_ready_at[kind] = audio_clock + (0.045 if kind == 0 else 0.075)


func _toggle_speed() -> void:
	speed = 2 if speed == 1 else 1
	field.animation_speed = speed
	speed_button.text = "%d×" % speed
	_cue("tap")

func _toggle_sound() -> void:
	sound_on = not sound_on
	casino_audio.silence()
	mortar_impact.stop()
	mend_chime.stop()
	frost_deflection.stop()
	breach_voice.stop()
	queen_voice.stop()
	for player in cue_players + weapon_voices + bonus_voices:
		player.stop()
	if sound_on and model.slots.active:
		casino_audio.pull(model.slots.elapsed)
	sound_button.text = "Sound on" if sound_on else "Sound off"
	_save()
	_cue("tap")

func _new_run() -> void:
	blackjack_folded = false
	resume_hand.hide()
	wager_panel.show()
	if is_instance_valid(mobile_hud):
		mobile_hud.show_siege()
	blackjack_folded = false
	last_practice_summary = ""
	payout_popup.clear()
	casino_audio.silence()
	mortar_impact.stop()
	mend_chime.stop()
	frost_deflection.stop()
	breach_voice.stop()
	queen_voice.stop()
	_close_overlay()
	if model.score > best_score:
		_save()
	for voice in weapon_voices + bonus_voices:
		voice.stop()
	weapon_ready_at.fill(0.0)
	shield_sound_ready = 0.0
	mortar_sound_ready = 0.0
	model.reset(bridge)
	if is_instance_valid(mobile_hud):
		mobile_hud.clear_gate_feedback()
	_update_queen_tracker()
	selected = -1
	speed = 1
	last_shot = -1
	spin_click = -1
	tick_cooldown = 0.0
	notice_time = 0
	field.configure(model)
	field.selected_pad = selected
	field.animation_speed = speed
	tower_choice = 0
	field.preview_type = -1
	wager_panel.ticket.clear()
	wager_panel.chip = 1
	wager_panel.lane = 0
	wager_panel.configure(model)
	speed_button.text = "1×"
	sound_button.text = "Sound on" if sound_on else "Sound off"
	_refresh()

func _select_tower(index: int) -> void:
	_leave_card_table()
	selected = index
	field.selected_pad = index
	field.preview_type = -1
	_cue("tap")
	_refresh()

func _stop_placing() -> void:
	field.preview_type = -1
	_refresh()

func _choose_tower(index: int) -> void:
	_leave_card_table()
	if not model.can_manage(): return
	selected = -1
	field.selected_pad = -1
	tower_choice = index
	field.preview_type = index
	_cue("tap")
	_refresh()

func _choose_reward_tower(kind: int) -> void:
	if not is_instance_valid(overlay) and kind in [1,2] and model.tower_vouchers[kind] > 0:
		if is_instance_valid(mobile_hud):
			mobile_hud.show_siege()
		_choose_tower(kind)

func _place_tower(point:Vector2, kind: int = -1) -> void:
	if is_instance_valid(overlay):
		return
	if kind < 0:
		kind = field.preview_type
	var reserved := model.Roulette.total(wager_panel.ticket)
	var index := model.place_tower(point,kind,reserved)
	if index < 0:
		model.last_message = model.placement_issue(point,kind,reserved)
		notice_time = 2.5
		_refresh()
		return
	field.add_tower()
	_select_tower(index)
	_cue("build")
	_after_purchase()

func _build() -> void:
	if field.preview_type >= 0:
		_stop_placing()
	elif selected >= 0:
		_upgrade_tower(selected)

func _upgrade_tower(index: int) -> void:
	if index < 0 or index != selected or field.preview_type >= 0 or is_instance_valid(overlay):
		return
	if model.upgrade(index,model.Roulette.total(wager_panel.ticket)):
		field.flash_upgrade(index)
		_cue("upgrade_master" if model.levels[index] == Siege.MAX_LEVEL else "upgrade")
		_after_purchase()

func _set_targeting(mode: int) -> void:
	if model.set_targeting(selected,mode):
		_cue("tap")
		_refresh()

func _sell_tower() -> void:
	if not model.sell(selected):
		return
	field.remove_tower(selected)
	selected = -1
	_cue("coin")
	_after_purchase()


func _unlock_bridge() -> void:
	if seals < 1 or bridge:
		return
	seals -= 1
	bridge = true
	model.bridge_unlocked = true
	model.last_message = "River building unlocked for this and future sieges."
	_save()
	_cue("coin")
	_after_purchase()

func _repair() -> void:
	if model.brass - model.Roulette.total(wager_panel.ticket) >= model.REPAIR_COST and model.repair():
		_cue("gate_repair")
		_after_purchase()

func _after_purchase() -> void:
	notice_time = 3.0
	wager_panel.render()
	_refresh()

func _deploy(ticket: Array, lane: int) -> void:
	if is_instance_valid(overlay):
		return
	var accepted := model.start_wave(ticket,lane) if model.phase == "planning" else model.start_spin(ticket,lane)
	if not accepted:
		return
	wager_panel.ticket.clear()
	wager_panel.reviewing_roulette = false
	spin_click = -1
	tick_cooldown = 0.0
	notice_time = 0
	_cue("tap")
	wager_panel.render()
	_refresh()

func _refresh_salvo_status() -> void:
	salvo_status.visible = model.phase == "combat" and not model.boosted_lanes.is_empty()
	brief.size.x = 745 if salvo_status.visible else 868
	if not salvo_status.visible:
		return
	var side := "All" if model.boosted_lanes.size() == 2 else "West" if model.boosted_lanes[0] == 0 else "East"
	var count := 0
	for i in model.towers.size():
		if model.boosted_for_pad(i):
			count += 1
	salvo_status.text = "%s bonus fire  ·  %d %s  ·  until wave end" % [side,count,"tower" if count == 1 else "towers"]

func _refresh() -> void:
	_refresh_raid_button()
	_refresh_salvo_status()
	bridge_button.visible = seals > 0 and not bridge and model.can_manage()
	map_title.text = model.FRONTIERS[model.frontier].name
	wave_value.text = str(model.wave)
	score_value.text = U.compact_amount(model.score)
	best_value.text = U.compact_amount(maxi(model.score, best_score))
	sell_button.visible = selected >= 0 and field.preview_type < 0
	targeting_label.visible = sell_button.visible
	pad_details.visible = not sell_button.visible
	for i in targeting_buttons.size():
		var button := targeting_buttons[i]
		button.visible = sell_button.visible and (i != Siege.Target.CHILL or model.towers[selected] == 2)
		if button.visible:
			var active := model.targeting[selected] == i
			button.set_pressed_no_signal(active)
			button.disabled = not model.can_manage()
			U.paint_button(button,U.GOLD if active else U.RAISED,U.GOLD if active else U.EDGE,U.BACK if active else U.INK)
	if sell_button.visible:
		sell_button.text = "Sell  ·  %s gold" % model.sale_price_text(selected)
		sell_button.disabled = not model.can_manage()
	health_value.text = "%d / %d" % [model.hp, model.MAX_HP]
	health_value.add_theme_color_override("font_color",U.RED if model.hp <= model.REPAIR_HP else U.GREEN)
	brass_value.text = displayed_gold()
	brief.text = model.last_message if notice_time > 0 else model.wave_brief()
	practice_button.visible = model.phase == "planning"
	practice_button.disabled = model.slots.active or model.spin_active
	practice_button.tooltip_text = "Practice opens when the reels or wheel settle." if practice_button.disabled else "Try your current defenses before starting the siege. Your gold and gate health are safe."
	phase_label.visible = not practice_button.visible
	phase_label.text = {"planning":"◆   PREPARATION","combat":"◆   UNDER SIEGE","lost":"◆   GATE BREACHED"}[model.phase]
	var free_gold := model.brass - model.Roulette.total(wager_panel.ticket)
	field.reserved = model.Roulette.total(wager_panel.ticket)
	for i in tower_buttons.size():
		var b := tower_buttons[i]
		b.text = "%s · %d" % [Arsenal.NAMES[i],model.tower_price(i)] if model.tower_vouchers[i] == 0 else "%s · FREE" % Arsenal.NAMES[i]
		b.tooltip_text = Arsenal.ROLE[i] + (" · %d free builds" % model.tower_vouchers[i] if model.tower_vouchers[i] > 0 else " · %d gold" % model.tower_price(i))
		b.disabled = not model.can_manage() or free_gold < model.build_price(i)
		U.paint_button(b,U.RAISED,U.GOLD if i == field.preview_type else U.EDGE,U.INK)
	build_button.disabled = not model.can_manage()
	if field.preview_type >= 0:
		pad_title.text = "Place "+Arsenal.NAMES[tower_choice]
		pad_details.text = "Aim to highlight roads in range   ·   Click to build   ·   Right-click to cancel"
		if OS.has_feature("android"):
			pad_details.text = "Tap a site to preview its range. Tap it again to build."
		build_button.text = "Cancel placement"
	elif selected >= 0:
		var cost := model.upgrade_cost(selected)
		pad_title.text = "%s   ·   Rank %d" % [Arsenal.NAMES[model.towers[selected]],model.levels[selected]]
		build_button.text = "Fully upgraded" if cost == 0 else "Upgrade  ·  %d gold"%cost
		build_button.disabled = build_button.disabled or cost == 0 or free_gold < cost
	else:
		pad_title.text = "Build a tower"
		if model.phase == "planning" and model.towers.is_empty():
			pad_details.text = "Try two Ballistas along the west road for %d gold, then practice the wave." % (2 * model.tower_price(1))
		else:
			pad_details.text = "Hover for turret stats. Click a turret to pin its card and upgrade it."
			if OS.has_feature("android"):
				pad_details.text = "Tap a turret to inspect or upgrade it. Tap it again to close its card."
		build_button.text = "Select a tower"
		build_button.disabled = true
	wager_panel.refresh_combat()
	if is_instance_valid(mobile_hud):
		mobile_hud.refresh()

## Unsimulated time. The battle steps from _process at most 60 times a second: a phone held at 30 fps
## then runs one tick and one HUD refresh per frame, where 60 Hz physics ran two. Capped like physics catch-up.
var _sim_debt := 0.0

func _process(frame_delta: float) -> void:
	_sim_debt = minf(_sim_debt + frame_delta, 8.0 / 60.0)
	if _sim_debt < 1.0 / 60.0 - 0.0001:
		return
	var delta := _sim_debt
	_sim_debt = 0.0
	if _lifecycle_hold:
		return
	if _resume_pending:
		_resume_pending = false
		# Build controls on a foreground frame, when the window is usable again.
		if not is_instance_valid(overlay) and (model.phase == "combat" or model.spin_active or model.slots.active or model.blackjack.phase == "player"):
			_open_pause()
		return
	if is_instance_valid(overlay) or not is_node_ready():
		return
	if notice_time > 0:
		notice_time -= delta
		if notice_time <= 0:
			brief.text = model.wave_brief()
	if model.phase != "combat" and not model.spin_active and not model.slots.active:
		return
	var before := model.phase
	var previous_wave := model.wave
	var previous_frontier := model.frontier
	var was_spinning := model.spin_active
	var slots_were_active := model.slots.active
	var reel_time := model.slots.elapsed
	var reel_tooth := floori(model.slots.reel_position(model.slots.SIZE-1)*2.0)
	var score_before := model.score
	var frenzy_before := ceili(model.frenzy_left)
	var hp_before := model.hp
	var foes_before := model.remaining
	var waiting_before := model.horn_pending
	model.tick(delta, speed)
	_refresh_raid_button()
	_update_queen_tracker()
	if slots_were_active:
		casino_audio.reels(model.slots, reel_time, reel_tooth)
	if model.spin_active:
		var click := floori((model.spin_angle()-model.rim_angle())*37/TAU)
		tick_cooldown = maxf(0, tick_cooldown - delta)
		if spin_click != click and tick_cooldown <= 0:
			tick_cooldown = 0.06
			spin_click = click
			_cue("tick")
	_play_weapons(delta)
	var settled := was_spinning and not model.spin_active
	var slots_settled: bool = slots_were_active and not model.slots.active
	if settled or slots_settled:
		if settled and model.last_payout > 0:
			var pocket := "%d %s" % [model.pocket, model.Roulette.color_of(model.pocket)]
			payout_popup.present("ROULETTE", pocket.to_upper(), model.last_payout, model.stake, false, model.pocket)
		if slots_settled and model.slots.last_return > 0:
			var reels := model.slots
			payout_popup.present("SLOTS", reels.result_title(), reels.last_return, reels.stake, reels.jackpot)
		if settled and model.last_payout == 0 and not slots_settled:
			_cue("tap")
		wager_panel.render()
	elif model.spin_active or model.slots.active:
		wager_panel.refresh_combat()
	if previous_frontier != model.frontier:
		field.reveal_frontier(previous_frontier)
		wager_panel.render()
	if previous_wave != model.wave:
		notice_time = 3.0
		var earned := (model.wave-1) / model.SEAL_INTERVAL - (previous_wave-1) / model.SEAL_INTERVAL
		seals += earned
		_save()
		if previous_frontier != model.frontier or not queen_voice.playing:
			_cue("frontier_open" if previous_frontier != model.frontier else "victory" if earned > 0 else "clear")
	if before != model.phase and model.phase == "lost":
		_save()
		_cue("defeat")
	if slots_settled and not model.slots.effects.is_empty():
		model.last_message = "Slots   ·   " + "   ·   ".join(model.slots.effects)
		notice_time = 5.0
	if frenzy_before != ceili(model.frenzy_left) or settled or slots_settled or previous_wave != model.wave or before != model.phase or foes_before != model.remaining or hp_before != model.hp or score_before != model.score:
		_refresh()
	elif waiting_before != model.horn_pending:
		wager_panel.refresh_combat()
	if is_instance_valid(mobile_hud):
		mobile_hud.refresh_live()
	_check_end_screen()


func _mortar_landed() -> void:
	if sound_on and audio_clock >= mortar_sound_ready:
		mortar_impact.play()
		mortar_sound_ready = audio_clock + 0.08

func _shield_broken(point: Vector2) -> void:
	field.mark_shield_break(point)
	if sound_on and audio_clock >= shield_sound_ready:
		_cue("shield_break")
		shield_sound_ready = audio_clock + 0.12

func _raiders_mended(source: Dictionary, recipients: Array[Dictionary]) -> void:
	field.mark_mend(source,recipients)
	if sound_on and not mend_chime.playing:
		mend_chime.play()

func _frost_resisted(enemy: Dictionary) -> void:
	field.mark_frost_resist(enemy)
	if sound_on and not frost_deflection.playing:
		frost_deflection.play()

func _gate_breached(report: Dictionary) -> void:
	var lane := "west" if int(report.lane) == 0 else "east"
	model.last_message = "%s breached the %s road. Gate lost %d HP." % [report.name,lane,report.damage]
	notice_time = 3.0
	if not sound_on:
		return
	breach_voice.process_mode = Node.PROCESS_MODE_ALWAYS if report.fatal else Node.PROCESS_MODE_INHERIT
	var heavy: bool = report.kind in ["tank","boss"]
	if breach_voice.playing and (not heavy or breach_voice.stream == HEAVY_BREACH):
		return
	breach_voice.stream = HEAVY_BREACH if heavy else sounds["leak"]
	breach_voice.play()

func _update_queen_tracker() -> void:
	queen_tracker.track(model.active_queen)
	map_title.visible = not queen_tracker.visible
	brief.visible = not queen_tracker.visible

func _queen_defeated(point: Vector2, lane: int) -> void:
	field.mark_queen_defeat(point,lane)
	if sound_on:
		queen_voice.play()
	model.last_message = "Siege queen defeated on the %s road." % ("west" if lane == 0 else "east")
	notice_time = 3.0

func _queen_arrived(lane: int, entrance: Vector2) -> void:
	field.mark_queen_entry(entrance)
	_cue("queen_horn")
	model.last_message = "Siege queen on the %s road   ·   8 gate damage if she breaks through" % ("west" if lane == 0 else "east")
	brief.text = model.last_message
	notice_time = 4.0

func _check_end_screen() -> void:
	if model.phase == "lost" and not model.spin_active and not model.slots.active and not payout_popup.visible and not is_instance_valid(overlay):
		_end_screen()


func _modal(kind: String, title: String, panel_size := Vector2(664,445)) -> Control:
	if is_instance_valid(mobile_hud):
		mobile_hud.cancel_shop_drag()
	_close_overlay()
	modal_kind = kind
	var dialog := preload("res://game/mobile_dialog.gd").new()
	overlay = dialog
	add_child(dialog)
	page.process_mode = Node.PROCESS_MODE_DISABLED
	var panel := dialog.build(kind,title,panel_size)
	dialog.arrange(mobile_hud != null,mobile_safe_rect())
	return panel

func _close_overlay() -> void:
	if is_instance_valid(overlay):
		remove_child(overlay)
		overlay.queue_free()
		overlay = null
	page.process_mode = Node.PROCESS_MODE_INHERIT
	modal_kind = ""

func _open_ticket_odds() -> void:
	if wager_panel.ticket.is_empty() or model.spin_active or not model.can_manage():
		return
	var panel := _modal("ticket_odds","Ticket odds",Vector2(694,566))
	var view := preload("res://game/ticket_odds.gd").new()
	U.place(view,panel,Rect2(32,115,630,385))
	view.show_ticket(wager_panel.ticket)
	U.button(panel,Rect2(32,509,630,42),"Return to table",_close_ticket_odds,true)
	view.pocket_buttons[0].grab_focus()

func _close_ticket_odds() -> void:
	_close_overlay()
	if is_instance_valid(wager_panel.odds_button) and wager_panel.odds_button.is_visible_in_tree():
		wager_panel.odds_button.grab_focus()

func _open_practice() -> void:
	var sim := model.practice_copy() as Siege
	if sim == null:
		return
	var panel := _modal("practice","Practice wave %d" % sim.wave,Vector2(864,582))
	U.text(panel,Rect2(32,115,800,26),"Your current towers and gate at 2× speed. Roulette chips stay on the table.",16,U.SOFT)
	if not last_practice_summary.is_empty():
		var prior := U.text(panel,Rect2(557,58,275,56),"Previous practice\n"+last_practice_summary,15,U.SOFT)
		prior.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var starting_kills := sim.kills
	var view := preload("res://game/practice_view.gd").new()
	U.place(view,panel,Rect2(32,150,800,360))
	var replay := U.button(panel,Rect2(32,525,244,42),"Replay wave",_open_practice,false,16)
	replay.disabled = true
	view.finished.connect(func():
		var escaped := sim.wave_escaped if sim.phase == "lost" else int(sim.last_wave_result.escaped)
		last_practice_summary = "%d stopped   ·   %d breached" % [sim.kills-starting_kills,escaped]
		replay.disabled = false
	)
	U.button(panel,Rect2(288,525,544,42),"Return to building",_close_overlay,true).grab_focus()
	view.start(sim)

func _open_help() -> void:
	var panel := _modal("guide", "Field guide")
	var lines := [
		"1. Select a tower and choose open ground to build. Select a built tower and use Preview range to see the road its next rank adds. Sell for half your total investment.",
		"2. Set a chip value and choose Odd, Even, Black, Red, 1–18 or 19–36. Each winning chip returns twice its stake. Zero loses all bets.",
		"3. Survive endless waves. Score from kills and wave clears. Every eighth clear earns a seal for river building. Zoom in and drag to pan."
	]
	for i in lines.size():
		U.text(panel, Rect2(32, 122 + 71 * i, 600, 62), lines[i], 17, U.SOFT, false, true)
	if model.can_manage() and not bridge and seals > 0:
		U.button(panel, Rect2(32, 318, 600, 36), "Unlock river building  ·  1 seal", func(): _unlock_bridge(); _open_help())
	U.button(panel, Rect2(32, 364, 600, 49), "Return to siege", _close_overlay, true).grab_focus()

func _refresh_raid_button() -> void:
	var in_battle := model.phase == "combat"
	intel_button.size.x = 223 if in_battle else 150
	var incoming: Array[Dictionary] = []
	if in_battle:
		incoming = model.upcoming_raiders(model.wave,1)
	if incoming.is_empty():
		intel_button.text = "Enemy intel"
		intel_button.accessibility_name = "Enemy intel"
		intel_button.icon = null
		intel_button.tooltip_text = "Inspect the marching order and enemy tactics."
		return
	var foe: Dictionary = incoming[0]
	var road := "west" if foe.lane == 0 else "east"
	var caption := "Next %s · %s" % [road,"Horn scout" if foe.horn else foe.name]
	if intel_button.text != caption:
		intel_icon.atlas = Battlefield.UNITS[foe.kind]
		intel_button.icon = intel_icon
		intel_button.text = caption
		intel_button.accessibility_name = "Enemy intel. " + caption
		intel_button.tooltip_text = "Next at the %s entrance. Open Enemy intel to inspect the marching order." % road

func _open_intel(next_wave := false) -> void:
	var number := model.wave + int(next_wave)
	var counts := model.enemy_counts(number)
	var roster: Array[String] = []
	for key: String in model.Raids.TYPES:
		if counts[key] > 0:
			roster.append(key)
	var rows := ceili(roster.size()/2.0)
	var panel := _modal("intel", "Wave %d" % number, Vector2(746, 365+rows*65))
	var switch_wave := U.button(panel,Rect2(526,58,188,40),"Current wave" if next_wave else "Scout wave %d" % (number+1),_open_intel.bind(not next_wave),false,16)
	switch_wave.grab_focus()
	var roster_size := model.Raids.wave_size(number) + (0 if next_wave else model.horn_total)
	U.text(panel,Rect2(32,119,685,24),"%d scheduled raiders    ·    %s" % [roster_size, model.Raids.brief(number)],15,U.SOFT)
	var queue := preload("res://game/raid_queue.gd").new()
	U.place(queue,panel,Rect2(32,150,682,94))
	queue.show_order(model.upcoming_raiders(number),not next_wave)
	queue.entrance_requested.connect(_inspect_entrance)
	for i in roster.size():
		var key := roster[i]
		var stats: Array = model.Raids.TYPES[key]
		var x := 32 + i%2 * 347
		var y := 253 + floori(i/2.0) * 65
		var card := U.box(panel,Rect2(x,y,335,59),U.RAISED,U.GOLD if key=="b" else U.EDGE)
		var portrait := TextureRect.new()
		var art := AtlasTexture.new()
		art.atlas = Battlefield.UNITS[stats[0]]
		art.region = Rect2(0,0,48,48)
		portrait.texture = art
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		U.place(portrait,card,Rect2(3,5,48,48))
		U.text(card,Rect2(54,3,205,23),"%s  ×%d" % [stats[4],counts[key]],16,U.INK)
		var hp := U.text(card,Rect2(235,3,90,23),"%d HP" % model.Raids.health(stats[1],number),14,U.GOLD)
		hp.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		U.text(card,Rect2(54,28,272,26),stats[5],14,U.SOFT)
	U.button(panel,Rect2(32,panel.size.y-80,682,48),"Return to siege",_close_overlay,true)

func _inspect_entrance(lane: int) -> void:
	_close_overlay()
	if is_instance_valid(mobile_hud):
		mobile_hud.show_siege()
	if field.focus_entrance(lane):
		_cue("tap")


func _raider_row(parent: Control, y: int, kind: String, enemy_name: String, detail: String, edge: Color) -> Panel:
	var row := U.box(parent,Rect2(32,y,600,60),U.RAISED,edge)
	var art := AtlasTexture.new()
	art.atlas = Battlefield.UNITS[kind]
	art.region = Rect2(0,0,48,48)
	var portrait := TextureRect.new()
	portrait.texture = art
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	U.place(portrait,row,Rect2(5,6,48,48))
	U.text(row,Rect2(64,4,345,27),enemy_name,19,U.INK)
	U.text(row,Rect2(64,32,390,23),detail,15,U.SOFT)
	return row

func _breach_row(parent: Control, y: int, report: Dictionary, allow_jump: bool) -> void:
	var lane := "West road" if int(report.lane) == 0 else "East road"
	var detail := "%s   ·   Wave %d   ·   −%d gate HP" % [lane,report.wave,report.damage]
	var row := _raider_row(parent,y,report.kind,report.name,detail,U.RED if report.fatal else U.EDGE)
	if allow_jump:
		U.button(row,Rect2(466,11,120,38),"View road",_inspect_breach_road.bind(int(report.lane)),false,15)
	else:
		var fatal := U.text(row,Rect2(454,14,132,31),"Fatal breach",16,U.RED)
		fatal.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

func _inspect_breach_road(lane: int) -> void:
	_close_overlay()
	if is_instance_valid(mobile_hud):
		mobile_hud.show_siege()
	field.focus_breach_road(lane)

func _open_tower_report(previous := false) -> void:
	var result := model.last_wave_result
	previous = previous and not result.is_empty()
	var wave := int(result.wave) if previous else model.wave
	var panel := _modal("tower_report","Wave %d tower report" % wave,Vector2(770,600))
	var summary: String
	if previous:
		summary = "%d stopped · %d breached · +%d gold · +%d score" % [result.defeated,result.escaped,int(result.base_gold)+int(result.clean_gold),result.score_bonus]
		if result.clean_gold > 0:
			summary += " · %d clean-hold gold included" % result.clean_gold
		if result.seal:
			summary += " · +1 seal"
	else:
		summary = "%d stopped · %d breached · %d raiders left" % [model.wave_total-model.remaining-model.wave_escaped,model.wave_escaped,model.remaining]
	U.text(panel,Rect2(32,121,700,31),summary,17,U.SOFT)
	var ledger := preload("res://game/tower_report.gd").new()
	U.place(ledger,panel,Rect2(32,158,706,367))
	var rows: Array[Dictionary] = result.towers if previous else model.wave_towers()
	ledger.show_towers(rows,model.tower_ids,model.phase != "lost")
	ledger.tower_requested.connect(_inspect_report_tower)
	if not result.is_empty():
		var label := "Current wave" if previous else "Last held wave"
		U.button(panel,Rect2(32,537,205,42),label,_open_tower_report.bind(not previous))
	var back := "Return to results" if model.phase == "lost" else "Return to siege"
	U.button(panel,Rect2(250,537,488,42),back,_close_tower_report,true).grab_focus()

func _inspect_report_tower(id: int) -> void:
	var index := model.tower_ids.find(id)
	if index >= 0 and model.can_manage():
		_close_overlay()
		if is_instance_valid(mobile_hud):
			mobile_hud.show_siege()
		_select_tower(index)
		field.focus_tower(index)

func _close_tower_report() -> void:
	if model.phase == "lost":
		_end_screen()
	else:
		_close_overlay()
		wager_panel.tower_report_button.grab_focus()

func _open_gate_report() -> void:
	if not model.can_manage():
		return
	var leaders := model.leading_raiders()
	var height := 320 + maxi(1,leaders.size())*66 + model.breaches.size()*66
	var panel := _modal("gate_report","Gate report",Vector2(664,height))
	var health := U.text(panel,Rect2(32,119,310,30),"",20,U.INK,true)
	var funds := U.text(panel,Rect2(32,159,600,24),"",15,U.SOFT)
	var repair := U.button(panel,Rect2(354,119,278,39),"",_repair,false,16)
	repair.pressed.connect(_refresh_gate_report.bind(health,funds,repair))
	_refresh_gate_report(health,funds,repair)
	U.text(panel,Rect2(32,184,600,26),"Closest to the gate on each road",18,U.INK,true)
	var y := 215
	for foe: Dictionary in leaders:
		var road := "West" if foe.lane == 0 else "East"
		var detail := "%s road · %d px left · %d gate damage" % [road,ceili(foe.distance_left),foe.leak]
		var row := _raider_row(panel,y,foe.kind,foe.name,detail,Battlefield.WEST if foe.lane == 0 else Battlefield.EAST)
		var locate := U.button(row,Rect2(466,11,120,38),"Locate",_inspect_gate_raider.bind(foe.id),false,15)
		locate.accessibility_name = "Locate %s on the %s road" % [foe.name,road.to_lower()]
		y += 66
	if leaders.is_empty():
		U.text(panel,Rect2(32,y,600,37),"No raiders on the roads.",16,U.SOFT)
		y += 47
	var heading := "Recent breaches" if not model.breaches.is_empty() else "No breaches recorded"
	U.text(panel,Rect2(32,y,600,26),heading,18,U.SOFT)
	y += 30
	for i in model.breaches.size():
		_breach_row(panel,y,model.breaches[model.breaches.size()-1-i],true)
		y += 66
	U.button(panel,Rect2(32,height-62,600,42),"Return to siege",_close_overlay,true).grab_focus()

func _refresh_gate_report(health: Label, funds: Label, repair: Button) -> void:
	var reserved := model.Roulette.total(wager_panel.ticket)
	var available := model.brass - reserved
	var restored := mini(model.REPAIR_HP,model.MAX_HP-model.hp)
	health.text = "Gate %d / %d HP" % [model.hp,model.MAX_HP]
	health.add_theme_color_override("font_color",U.RED if model.hp <= model.REPAIR_HP else U.INK)
	funds.text = "%s gold available" % model.gold_text(available)
	if reserved > 0:
		funds.text += " · %d reserved for roulette" % reserved
	repair.disabled = restored == 0 or available < model.REPAIR_COST
	repair.text = "Gate at full health" if restored == 0 else "Repair +%d HP · %d gold" % [restored,model.REPAIR_COST]
	if restored > 0 and available < model.REPAIR_COST:
		repair.text = "Repair needs %s more gold" % model.gold_shortfall_text(model.REPAIR_COST, available)

func _inspect_gate_raider(id: int) -> void:
	_close_overlay()
	if is_instance_valid(mobile_hud):
		mobile_hud.show_siege()
	if field.focus_raider(id):
		_cue("tap")

func _open_pause() -> void:
	if model.phase == "lost":
		return
	var has_hud_size := is_instance_valid(mobile_hud)
	var panel := _modal("pause", "Siege paused", Vector2(664,506) if has_hud_size else Vector2(664,445))
	U.text(panel, Rect2(32, 132, 600, 55), "Wave %d     ·     Gate %d / %d     ·     %s gold" % [model.wave, model.hp, model.MAX_HP, model.gold_text(model.brass)], 19, U.SOFT)
	U.button(panel, Rect2(32, 216, 600, 50), "Resume siege", _close_overlay, true).grab_focus()
	U.button(panel, Rect2(32, 287, 292, 47), "Field guide", _open_help)
	U.button(panel, Rect2(339, 287, 293, 47), "Restart siege", _confirm_restart)
	if has_hud_size:
		# The touch HUD keeps only map actions on screen; settings and practice live here.
		var size_button := U.button(panel, Rect2(32,354,292,47), "", _cycle_hud_size)
		size_button.name = "HudSize"
		size_button.text = "HUD size  ·  " + HUD_SIZE_NAMES[hud_size_index]
		var sound := U.button(panel, Rect2(339,354,293,47), sound_button.text, func(): pass)
		sound.pressed.connect(func(): _toggle_sound(); sound.text = sound_button.text)
		var last_row: Array[Array] = []
		if model.phase == "planning" and not practice_button.disabled:
			last_row.append(["Practice wave %d" % model.wave, _open_practice])
		if OS.has_feature("android"):
			last_row.append(["Exit game", _confirm_exit])
		var width := (600 - 15 * (last_row.size() - 1)) / maxf(1, last_row.size())
		for i in last_row.size():
			U.button(panel, Rect2(32 + i * (width + 15), 418, width, 47), last_row[i][0], last_row[i][1])
	elif OS.has_feature("android"):
		U.button(panel, Rect2(32, 418, 600, 47), "Exit game", _confirm_exit)

func _cycle_hud_size() -> void:
	hud_size_index = (hud_size_index+1) % HUD_SCALES.size()
	var button := overlay.find_child("HudSize",true,false) as Button
	button.text = "HUD size  ·  " + HUD_SIZE_NAMES[hud_size_index]
	_save()
	_arrange_window()

func _confirm_exit() -> void:
	var panel := _modal("exit", "Exit Roulette Citadel?")
	U.text(panel, Rect2(32,132,600,105), "Exiting ends this siege. Your best score, seals, and bridge unlock are saved.", 19, U.SOFT, false, true)
	U.button(panel, Rect2(32,362,292,50), "Keep playing", _open_pause, true).grab_focus()
	U.button(panel, Rect2(340,362,292,50), "Exit game", _exit_game)

func _exit_game() -> void:
	_save()
	get_tree().quit()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
		_navigate_back(true)
		return
	if not is_node_ready():
		return
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			if what == NOTIFICATION_APPLICATION_PAUSED:
				_app_suspended = true
			_lifecycle_hold = true
			_resume_pending = true
			field.cancel_press()
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN:
			if what == NOTIFICATION_APPLICATION_RESUMED:
				_app_suspended = false
			if not _app_suspended:
				_lifecycle_hold = false
				_queue_layout()

func _confirm_restart() -> void:
	var panel := _modal("restart", "Restart this siege?")
	U.text(panel, Rect2(32, 132, 600, 105), "Start wave one with a fresh treasury and gate. Your campaign seals and bridge unlock carry over.", 19, U.SOFT, false, true)
	U.button(panel, Rect2(32, 362, 292, 50), "Resume siege", _close_overlay).grab_focus()
	U.button(panel, Rect2(340, 362, 292, 50), "Restart", _new_run, true)

func _end_screen() -> void:
	var panel := _modal("end", "The gate has fallen",Vector2(664,507))
	U.button(panel,Rect2(460,65,172,40),"Tower report",_open_tower_report,false,16)
	var summary := "Reached wave %d   ·   %d raiders stopped" % [model.wave, model.kills]
	U.text(panel, Rect2(32, 118, 600, 39), summary, 20, U.SOFT)
	U.text(panel, Rect2(32, 162, 600, 44), "Score %d     ·     Best %d" % [model.score, maxi(best_score,model.score)], 24, U.GOLD,true)
	if not model.breaches.is_empty():
		_breach_row(panel,217,model.breaches.back(),false)
	if model.pocket >= 0:
		U.text(panel, Rect2(32, 290, 600, 28), "Roulette   ·   %d %s   ·   %d gold returned" % [model.pocket, model.Roulette.color_of(model.pocket), model.last_payout], 16, U.SOFT)
	if model.slots.has_result:
		U.text(panel, Rect2(32, 318, 600, 28), "Slots   ·   %s gold returned" % U.gold_amount(model.slots.last_return), 16, U.SOFT)
	if not bridge and seals > 0:
		U.button(panel, Rect2(32, 358, 600, 48), "Unlock river building  ·  1 seal", func(): _unlock_bridge(); _end_screen())
	elif bridge:
		U.text(panel, Rect2(32, 357, 580, 48), "You can build on the river. River towers benefit from either road’s winning wager.", 17, U.GREEN)
	U.button(panel, Rect2(32, 429, 600, 50), "Start a new siege", _new_run, true).grab_focus()

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if event.is_action_pressed("pause_siege"):
		_navigate_back(false)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("send_wave") and not is_instance_valid(overlay):
		wager_panel.submit()
		get_viewport().set_input_as_handled()

func _navigate_back(android_back: bool) -> void:
	if is_instance_valid(mobile_hud) and mobile_hud.cancel_shop_drag():
		return
	if is_instance_valid(overlay):
		match modal_kind:
			"end":
				if android_back:
					_exit_game()
			"ticket_odds": _close_ticket_odds()
			"tower_report": _close_tower_report()
			"exit": _open_pause()
			_: _close_overlay()
		return
	var casino_visible := wager_panel.is_visible_in_tree()
	if casino_visible and wager_panel.show_blackjack and not blackjack_folded:
		_fold_blackjack()
	elif casino_visible and wager_panel.reviewing_roulette and not wager_panel.show_slots:
		wager_panel._set_roulette_review(false)
	elif android_back and is_instance_valid(mobile_hud) and mobile_hud.is_casino():
		mobile_hud.show_siege()
	elif field.preview_type >= 0:
		_stop_placing()
	elif android_back and selected >= 0:
		_select_tower(-1)
	else:
		_open_pause()
