extends Control
## Draws the overhead siege at its native 1120x700 pixel resolution in the available UI rectangle.

signal build_requested(point:Vector2)
signal shop_drop_requested(point: Vector2, kind: int)
signal cancel_requested
signal citadel_selected
signal ground_selected
signal tower_selected(index: int)

const Siege = preload("res://game/siege.gd")
const Terrain: Texture2D = preload("res://art/battlefield.png")
const FrontierCover := preload("res://art/frontier_meadows.png")
const Ballista: Texture2D = preload("res://art/ballista.png")
const TurretFX := preload("res://game/turret_fx.gd")
var overview := preload("res://game/overview_map.gd").new()
var tower_card := preload("res://game/tower_card.gd").new()
const Arsenal := preload("res://game/arsenal.gd")
var coverage := preload("res://game/road_coverage.gd").new()
const UPGRADE_REACH := Color("#ffdf77")
var _upgrade_preview := -1
var _upgrade_edges := PackedVector2Array()
var _upgrade_gain := ""
var _upgrade_center := Vector2.INF
var _upgrade_reach := -1.0
var _upgrade_frontier := -1
var placement_tip := Label.new()
var _placement_valid := false
var _placement_tint := Color.WHITE
var _dismissed_pad := -1
var _hover_grace := 0.0
var _card_left := false
const Payout: Texture2D = preload("res://art/fx/pocket_payout.png")
const CINDER_REBIRTH := preload("res://art/fx/cinderheart_rebirth.png")
const REBIRTH_DURATION := 0.8
## Effect budget: past this many live salvo effects, crowded sieges paint only a share of them.
const SALVO_BUDGET := 120
var _rebirths: Array[Dictionary] = []

const WheelFX := preload("res://game/wheel_fx.gd")
const Roulette := preload("res://game/roulette.gd")
const TOWERS := [preload("res://art/dart.png"),Ballista,preload("res://art/frost.png"),preload("res://art/mortar.png"),preload("res://art/storm.png"),preload("res://art/sunspire.png")]
const TOWER_SHEETS := [preload("res://art/dart_anim.png"), preload("res://art/ballista_anim.png"), preload("res://art/frost_anim.png"), preload("res://art/mortar_anim.png"), preload("res://art/storm_anim.png"), preload("res://art/sunspire_anim.png")]
const UNITS := {"scout":preload("res://art/scout_anim.png"), "runner":preload("res://art/runner_anim.png"), "swarm":preload("res://art/swarm_anim.png"), "armored":preload("res://art/armored_anim.png"), "shield":preload("res://art/shield_anim.png"), "healer":preload("res://art/healer_anim.png"), "tank":preload("res://art/tank_anim.png"), "boss":preload("res://art/boss_anim.png"),
	"ember": preload("res://art/ember_anim.png"), "glacier": preload("res://art/glacier_anim.png"), "nautilus": preload("res://art/nautilus_anim.png"), "carrier": preload("res://art/carrier_anim.png"),
	"bastion": preload("res://art/bastion_anim.png"),
	"phasefox": preload("res://art/phasefox_anim.png"),
	"thornhide": preload("res://art/thornhide_anim.png"),
	"rivetdrake": preload("res://art/rivetdrake_anim.png"),
	"lanternmoth": preload("res://art/lanternmoth_anim.png"),
	"glasswyrm": preload("res://art/glasswyrm_anim.png"),
	"cinderheart": preload("res://art/cinderheart_anim.png"),
	"stormray": preload("res://art/stormray_anim.png"),
	"hourglass": preload("res://art/hourglass_anim.png"),
	"eclipse": preload("res://art/eclipse_anim.png")
}
const UNIT_WIDTH := {"scout":19,"runner":18,"swarm":14,"armored":24,"shield":25,"healer":26,"tank":32,"boss":40, "ember":24, "glacier":30, "nautilus":29, "carrier":34,
	"bastion":32, "phasefox":28, "thornhide":32, "rivetdrake":36, "lanternmoth":32, "glasswyrm":39, "cinderheart":41, "stormray":36, "hourglass":34, "eclipse":41}
const TOUCH_DRAG_DISTANCE := 14.0
const TOUCH_CONFIRM_DISTANCE := 30.0
var _touch_site := Vector2.INF
var _shop_drag_kind := -1
var preview_type := -1:
	set(value):
		_touch_site = Vector2.INF
		preview_type = value
var reserved := 0
var cursor := Vector2(-100,-100)
var cursor_inside := false
const MAP_SIZE := Siege.MAP_SIZE
const WHEEL := Siege.KEEP
const WHEEL_RADII := Vector2(85,85)
const IVORY := Color("#fff0bf")
const INK := Color("#20252b")
const GOLD := Color("#e4b46b")
const WEST := Color("#e6a576")
const EAST := Color("#82bcb1")
const LOCKED := Color("#888d87")
const MOTES: Array[Vector2] = [
	Vector2(26, 70), Vector2(81, 72), Vector2(16, 145), Vector2(68, 161),
	Vector2(126, 64), Vector2(200, 49), Vector2(256, 135), Vector2(289, 104),
	Vector2(178, 165), Vector2(312, 149)
]
# Tiny numerals remain aligned with the wheel and foundations when the window scales.
const GLYPHS := {
	"0": [7,5,5,5,7], "9": [7,5,7,1,7], "1": [2, 6, 2, 2, 7], "2": [6, 1, 2, 4, 7], "3": [6, 1, 2, 1, 6],
	"4": [5, 5, 7, 1, 1], "5": [7, 4, 6, 1, 6], "6": [3, 4, 7, 5, 7],
	"7": [7, 1, 2, 2, 2], "8": [7, 5, 7, 5, 7],
	"W": [5, 5, 5, 7, 5], "E": [7, 4, 6, 4, 7],
}

var model: Siege
var selected_pad: int = -1:
	set(value):
		if value != selected_pad:
			set_upgrade_preview(-1)
		if value < 0 and selected_pad >= 0:
			_dismissed_pad = selected_pad
			_hover_grace = 0.0
			tower_card.dismiss()
		selected_pad = value
		queue_redraw()
var animation_speed: float = 1.0

var _hovered_pad := -1
var _clock := 0.0
signal zoom_changed(zoomed: bool)
var zoom := 1.0
var view_origin := Vector2.ZERO
## Set by the touch HUD: a tall frame shows the valley turned 90° clockwise (west at the top, gate on the left).
var rotate_portrait := false
var rotated := false
var _drag_start := Vector2.ZERO
var _drag_origin := Vector2.ZERO
var _last_field_size := Vector2.ZERO
var _pressed := false
var _dragged := false
var _was_spinning := false
var _gate_amount := 0
var _gate_feedback_left := 0.0
var _road_focus_lane := -1
var _road_focus_point := Vector2.ZERO
var _road_focus_direction := Vector2.RIGHT
var _road_focus_left := 0.0
var _focus_is_entrance := false
var _payout_at := -10.0
var _shield_bursts: Array[Dictionary] = []
const FRONTIER_REVEAL_TIME := 2.7
var _new_roads: Dictionary = {}
var _frontier_at := 0.0
const MEND_LIFE := 0.58
const MAX_MEND_PULSES := 8
const MAX_MEND_THREADS := 6
var _mend_pulses: Array[Dictionary] = []
const FROST_RESIST_LIFE := 0.85
var _frost_resists: Dictionary = {}
var _resist_caption_id := -1
var _resist_caption_until := 0.0
var _queen_entry := Vector2.ZERO
var _queen_flash := 0.0
var _focused_raider: Dictionary = {}
var _raider_focus_until := 0.0
var _fallen_crown := Vector2.ZERO
var _fallen_crown_lane := 0
var _fallen_crown_until := 0.0
const CROWN_SHATTER_TIME := 1.05
var _current_angle := -PI / 2.0
var _salvos: Array[Dictionary] = []
var _last_visual_id := -1
var _last_fire_time: Array[float] = []
var _last_mortar_barrel: Array[int] = []
var _facing: Array[float] = []
var _bolt_impacts: Array[Dictionary] = []
var _rank_effect_at: Array[float] = []
const UPGRADE_DURATION := 0.72


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	add_child(overview)
	overview.position = Vector2(9,9)
	overview.center_requested.connect(_center_camera)
	overview.zoom_out_requested.connect(fit_frontier)
	overview.mouse_entered.connect(_on_mouse_exited)
	overview.resized.connect(_fit_overview)
	add_child(tower_card)
	tower_card.dismiss_requested.connect(func(): tower_selected.emit(-1))
	tower_card.upgrade_preview_changed.connect(set_upgrade_preview)
	placement_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	placement_tip.add_theme_font_size_override("font_size",14)
	var box := preload("res://game/ui_kit.gd").style(Color("#18251ff5"),Color("#708471"))
	box.content_margin_left = 9
	box.content_margin_right = 9
	box.content_margin_top = 4
	box.content_margin_bottom = 4
	placement_tip.add_theme_stylebox_override("normal",box)
	add_child(placement_tip)
	placement_tip.hide()
	mouse_exited.connect(_on_mouse_exited)
	resized.connect(_on_field_resized)
	_on_field_resized()


func configure(siege: Siege) -> void:
	_shop_drag_kind = -1
	if model != null and model.bolt_contact.is_connected(_bolt_contact):
		model.bolt_contact.disconnect(_bolt_contact)
	if model != null and model.cinderheart_revived.is_connected(_mark_rebirth):
		model.cinderheart_revived.disconnect(_mark_rebirth)
	model = siege
	model.bolt_contact.connect(_bolt_contact)
	model.cinderheart_revived.connect(_mark_rebirth)
	_rebirths.clear()
	_bolt_impacts.clear()
	set_upgrade_preview(-1)
	_upgrade_frontier = -1
	overview.model = siege
	_shield_bursts.clear()
	_new_roads.clear()
	_mend_pulses.clear()
	_frost_resists.clear()
	_resist_caption_id = -1
	_resist_caption_until = 0.0
	_queen_flash = 0.0
	_focused_raider = {}
	_raider_focus_until = 0.0
	_fallen_crown_until = 0.0
	tower_card.dismiss()
	_dismissed_pad = -1
	_hover_grace = 0.0
	_on_mouse_exited()
	_was_spinning = model.spin_active
	_pressed = false
	fit_frontier()
	_gate_feedback_left = 0.0
	_gate_amount = 0
	overview.gate_pulse = 0.0
	_payout_at = -10.0
	_current_angle = -PI / 2.0
	_salvos.clear()
	_last_visual_id = -1
	_last_fire_time.resize(model.levels.size())
	_last_fire_time.fill(-10.0)
	_last_mortar_barrel.resize(model.levels.size())
	_last_mortar_barrel.fill(-1)
	_facing.resize(model.levels.size())
	_facing.fill(0)
	_rank_effect_at.resize(model.levels.size())
	_rank_effect_at.fill(-UPGRADE_DURATION)
	queue_redraw()


func add_tower() -> void:
	_last_fire_time.append(-10.0)
	_last_mortar_barrel.append(-1)
	_facing.append(-PI / 4.0)
	_rank_effect_at.append(_clock)

func remove_tower(index: int) -> void:
	_last_fire_time.remove_at(index)
	_last_mortar_barrel.remove_at(index)
	_facing.remove_at(index)
	_rank_effect_at.remove_at(index)
	selected_pad = -1
	_hovered_pad = -1
	queue_redraw()


func _process(delta: float) -> void:
	if model == null:
		return
	_clock += delta * animation_speed
	while not _rebirths.is_empty() and _clock - float(_rebirths.front().at) >= REBIRTH_DURATION:
		_rebirths.pop_front()
	while not _bolt_impacts.is_empty() and _clock-float(_bolt_impacts.front().at) >= 0.18:
		_bolt_impacts.pop_front()
	if not _focused_raider.is_empty() and (_clock >= _raider_focus_until or _focused_raider.hp <= 0 or not model.enemies.has(_focused_raider)):
		_focused_raider = {}
	if not _new_roads.is_empty() and _clock-_frontier_at >= FRONTIER_REVEAL_TIME:
		_new_roads.clear()
	while not _shield_bursts.is_empty() and _clock - float(_shield_bursts.front().at) >= 0.36:
		_shield_bursts.pop_front()
	while not _mend_pulses.is_empty() and _clock - float(_mend_pulses.front().at) >= MEND_LIFE:
		_mend_pulses.pop_front()
	if not _frost_resists.is_empty():
		for id in _frost_resists.keys():
			if _clock-float(_frost_resists[id]) >= 1.65:
				_frost_resists.erase(id)
	_queen_flash = maxf(0.0, _queen_flash-delta)
	if _was_spinning and not model.spin_active and model.last_payout > model.stake:
		_payout_at = _clock
	_was_spinning = model.spin_active
	if animation_speed > 0.0:
		_road_focus_left = maxf(0.0, _road_focus_left-delta)
	_gate_feedback_left = maxf(0.0,_gate_feedback_left-delta)
	overview.gate_pulse = _gate_feedback_left * signi(_gate_amount)
	_update_wheel()
	_observe_shots()
	_update_tower_card(delta)
	_update_placement_tip()
	if overview.visible:
		overview.camera = Rect2(view_origin,_visible_size())
		if not _focused_raider.is_empty():
			_fit_overview(_raider_marker_rect(),_card_rect() if tower_card.visible else Rect2())
		overview.queue_redraw()
	
	queue_redraw()

func _update_tower_card(delta: float) -> void:
	if _shop_drag_kind >= 0:
		tower_card.dismiss()
		return
	var index := selected_pad
	var over_card := tower_card.visible and _card_rect().has_point(get_local_mouse_position())
	if index < 0 and preview_type < 0 and not _dragged:
		if over_card:
			index = tower_card.tower_index
		elif _hovered_pad >= 0 and _hovered_pad != _dismissed_pad:
			index = _hovered_pad
		elif tower_card.visible and _hover_grace > 0:
			index = tower_card.tower_index
			_hover_grace -= delta
	if index < 0 or index >= model.positions.size():
		tower_card.dismiss()
		return
	var scale_on_map := Vector2.ONE*_map_scale()
	var anchor := _to_screen(model.positions[index])
	if not Rect2(Vector2.ZERO,size).has_point(anchor):
		tower_card.dismiss()
		return
	if _hovered_pad == index or over_card:
		_hover_grace = 0.22
	if tower_card.tower_index != index:
		var point := model.positions[index]
		var nearest := INF
		for road: Array in [model.west_road, model.east_road]:
			for i in range(1,road.size()):
				var edge := Geometry2D.get_closest_point_to_segment(point,road[i-1],road[i])
				var distance := point.distance_squared_to(edge)
				if distance < nearest:
					nearest = distance
					_card_left = _screen_direction(edge-point).x > 0
	tower_card.inspect(model, index, TOWERS[model.towers[index]])
	tower_card.set_upgrade_action(index == selected_pad,model.upgrade_cost(index),model.brass-reserved,model.can_manage())
	tower_card.set_range_gain(upgrade_gain_text(index) if _upgrade_preview == index else "")
	var factor := minf(1.0,minf((size.x-8)/tower_card.size.x,(size.y-8)/tower_card.size.y))
	tower_card.scale = Vector2.ONE*maxf(0.01,factor)
	var card_size := tower_card.size*tower_card.scale
	var gap := (17 + 2 * (model.levels[index]-1)) * scale_on_map.x + 3
	var x := anchor.x + gap
	var left := anchor.x - gap - card_size.x
	if x + card_size.x > size.x - 4 or (_card_left and left >= 4):
		x = left
	var preferred := Vector2(x,anchor.y-card_size.y/2)
	if x < 4 and anchor.x+gap+card_size.x > size.x-4:
		var top := anchor.y-gap-card_size.y
		preferred = Vector2(anchor.x-card_size.x/2,top if anchor.y > size.y/2 else anchor.y+gap)
	tower_card.position = preferred.clamp(Vector2(4,4),size-card_size-Vector2(4,4)).round()
	var target_rect := _raider_marker_rect()
	if _card_rect().intersects(target_rect):
		# A centered raider can leave less than a card's width on either side of a phone.
		var room := Vector2(maxf(target_rect.position.x,size.x-target_rect.end.x),maxf(target_rect.position.y,size.y-target_rect.end.y))-Vector2(6,6)
		var fit := clampf(maxf(room.x/card_size.x,room.y/card_size.y),0.1,1.0)
		tower_card.scale *= fit
		card_size *= fit
		var opposite := size-card_size-Vector2(4,4)
		var fallback := tower_card.position
		for corner in [Vector2(4,4),Vector2(opposite.x,4),Vector2(4,opposite.y),opposite]:
			var candidate := Rect2(corner,card_size)
			if not candidate.intersects(target_rect):
				fallback = corner
				if not candidate.has_point(anchor):
					break
		tower_card.position = fallback
	if overview.visible and tower_card._compact:
		if target_rect.has_area():
			_fit_overview(target_rect,_card_rect().expand(anchor))
		else:
			_fit_overview(_card_rect().expand(anchor))
	# Let the pointer cross the gap at any speed.
	var edge := anchor.clamp(tower_card.position, _card_rect().end)
	var bridge := Rect2(anchor, Vector2.ZERO).expand(edge).grow(6.0)
	if bridge.has_point(get_local_mouse_position()):
		_hover_grace = 0.22

func _card_rect() -> Rect2:
	return Rect2(tower_card.position,tower_card.size*tower_card.scale)


func _update_wheel() -> void:
	if model.spin_active:
		_current_angle = model.spin_angle()
	elif model.pocket >= 0:
		_current_angle = _pocket_angle(model.pocket)


func _observe_shots() -> void:
	# Shots are appended in id order, so the unseen ones are the tail after the last seen id.
	var first_new := model.shots.size()
	while first_new > 0 and int(model.shots[first_new - 1].id) > _last_visual_id:
		first_new -= 1
	for n in range(first_new, model.shots.size()):
		var shot := model.shots[n]
		var id := int(shot.id)
		_last_visual_id = id
		var kind := int(shot.type)
		var primary := bool(shot.primary)
		var source: Vector2 = shot.from
		var target: Vector2 = shot.to
		var index := int(shot.pad)
		var fired_at := _clock - (Siege.SHOT_LIFE - float(shot.life))
		if kind == 3 or shot.has("axis"):
			fired_at = _clock - float(shot.age)
		if primary and index >= 0 and index < _facing.size():
			_last_fire_time[index] = fired_at
			if kind == 3:
				_last_mortar_barrel[index] = shot.round_index
				_facing[index] = shot.mortar_angle
			else:
				_facing[index] = Vector2(shot.axis).angle() if shot.has("axis") else source.angle_to_point(target)
		if kind == 3 or shot.has("axis"):
			continue # The live projectile is painted directly from its simulated position.
		var delay := 0.0
		if not primary:
			delay = TurretFX.FLIGHT[1] if kind == 1 else 0.035 * int(shot.get("hop",1))
		# Hops of one chain are recorded back to back, so id - hop names the chain for the effect budget.
		_salvos.append({"id":id, "group":id-int(shot.get("hop",0)), "type":kind, "primary":primary, "at":fired_at+delay,
			"bonus_shot":bool(shot.get("bonus_shot",false)),
			"pulse_radius":float(shot.get("pulse_radius",0)),
			"tracer":bool(shot.get("tracer",false)),
			"from":source, "to":target, "target_id":int(shot.get("target_id",-1))})
	if _salvos.is_empty():
		return
	var live_positions := {}
	for enemy in model.enemies:
		live_positions[enemy.id] = enemy.pos
	for i in range(_salvos.size()-1,-1,-1):
		var salvo := _salvos[i]
		var kind := int(salvo.type)
		var age := _clock-float(salvo.at)
		if age > TurretFX.FLIGHT[kind]+TurretFX.IMPACT[kind]:
			_salvos.remove_at(i)
		elif age <= TurretFX.FLIGHT[kind] and live_positions.has(salvo.target_id):
			salvo.to = live_positions[salvo.target_id]


func _world_point(local:Vector2) -> Vector2:
	return view_origin + _unturn(local) * _visible_size() / _view_size()

# The camera works in an unturned view of _view_size(); these map it to and from the control.
func _view_size() -> Vector2:
	return Vector2(size.y,size.x) if rotated else size

func _turn(view: Vector2) -> Vector2:
	return Vector2(size.x-view.y,view.x) if rotated else view

func _unturn(local: Vector2) -> Vector2:
	return Vector2(local.y,size.x-local.x) if rotated else local

func _screen_direction(world: Vector2) -> Vector2:
	return Vector2(-world.y,world.x) if rotated else world

func _map_scale() -> float:
	return _view_size().x/_visible_size().x

func _to_screen(world: Vector2) -> Vector2:
	return _turn((world-view_origin)*_map_scale())

func _world_xform() -> Transform2D:
	var scale_on_map := Vector2.ONE*_map_scale()
	var camera := Transform2D(0.0,scale_on_map,0.0,-view_origin*scale_on_map)
	return Transform2D(PI/2,Vector2(size.x,0))*camera if rotated else camera

func _visible_size() -> Vector2:
	return _extent_for(_view_size())

func _extent_for(area: Vector2) -> Vector2:
	var bounds := model.map_bounds().size if model != null else MAP_SIZE
	if area.x <= 0 or area.y <= 0:
		return bounds / zoom
	var aspect := area.aspect()
	return Vector2(maxf(bounds.x,bounds.y*aspect),maxf(bounds.y,bounds.x/aspect))/zoom

func _clamp_origin(origin: Vector2) -> Vector2:
	var bounds := model.map_bounds()
	var travel := bounds.size-_visible_size()
	var margin := travel.min(Vector2.ZERO)*0.5
	return bounds.position+margin+(origin-bounds.position).clamp(Vector2.ZERO,travel.max(Vector2.ZERO))

func _on_field_resized() -> void:
	if size.x <= 0 or size.y <= 0:
		return
	var previous := _last_field_size
	# Turn only when that shows the whole valley larger.
	rotated = rotate_portrait and minf(size.x/MAP_SIZE.y,size.y/MAP_SIZE.x) > minf(size.x/MAP_SIZE.x,size.y/MAP_SIZE.y)
	_last_field_size = _view_size()
	var compact := size.x < 700 or size.y < 445
	tower_card.set_compact(compact)
	overview.set_view(compact,rotated)
	if model == null:
		return
	var center := model.map_bounds().get_center() if previous == Vector2.ZERO or zoom == 1.0 else view_origin+_extent_for(previous)*0.5
	_pressed = false
	_dragged = false
	_center_camera(center)
	_update_tower_card(0)
	overview.camera = Rect2(view_origin,_visible_size())
	_fit_overview(_raider_marker_rect(),_card_rect() if tower_card.visible else Rect2())
	overview.queue_redraw()

func _fit_overview(avoid := Rect2(), other := Rect2()) -> void:
	if size.x <= 0 or size.y <= 0 or not overview.is_node_ready():
		return
	var inset := Vector2(5,5) if size.x < 700 or size.y < 445 else Vector2(9,9)
	var factor := minf(1.0,minf((size.x-2*inset.x)/overview.size.x,(size.y-2*inset.y)/overview.size.y))
	overview.scale = Vector2.ONE*maxf(0.01,factor)
	var extent := overview.size*overview.scale
	var far := (size-extent-inset).max(inset)
	overview.position = overview.position.clamp(inset,far)
	var current := Rect2(overview.position,extent)
	if not current.intersects(avoid) and not current.intersects(other):
		return
	var fallback := overview.position
	for corner in [inset,Vector2(far.x,inset.y),Vector2(inset.x,far.y),far]:
		var candidate := Rect2(corner,extent)
		if not candidate.intersects(avoid):
			fallback = corner
			if not candidate.intersects(other):
				break
	overview.position = fallback

func _center_camera(point: Vector2) -> void:
	view_origin = _clamp_origin(point-_visible_size()/2)
	_on_mouse_exited()
	queue_redraw()

func focus_tower(index: int) -> bool:
	if model == null or index < 0 or index >= model.positions.size() or size.x <= 0 or size.y <= 0:
		return false
	var site := model.positions[index]
	_pressed = false
	_dragged = false
	_road_focus_left = 0.0
	set_zoom(true,size*0.5)
	_center_camera(site)
	_update_tower_card(0.0)
	var scale_on_map := Vector2.ONE*_map_scale()
	var anchor := _to_screen(site)
	var radius := (17.0+2.0*(model.levels[index]-1))*scale_on_map
	var tower_rect := Rect2(anchor-radius,2.0*radius)
	if tower_card.visible and tower_card.tower_index == index:
		# Frame the combined tower and stat card, preserving room on the card's chosen side.
		var center := tower_rect.merge(_card_rect()).get_center()
		_center_camera(_world_point(center))
		_update_tower_card(0.0)
		tower_rect.position = _to_screen(site)-radius
		tower_rect = tower_rect.merge(_card_rect())
	# Edge towers can sit directly under the overview when the camera is fully clamped.
	_fit_overview(tower_rect)
	overview.camera = Rect2(view_origin,_visible_size())
	overview.queue_redraw()
	return true

func locate_queen() -> bool:
	return model != null and not model.active_queen.is_empty() and focus_raider(model.active_queen.id)

func focus_raider(id: int) -> bool:
	if model == null or size.x <= 0 or size.y <= 0:
		return false
	for enemy in model.enemies:
		if enemy.id == id and enemy.hp > 0:
			_focused_raider = enemy
			_raider_focus_until = _clock+2.3
			_road_focus_left = 0.0
			_pressed = false
			_dragged = false
			set_zoom(true,size*0.5)
			_center_camera(enemy.pos)
			_update_tower_card(0.0)
			_fit_overview(_raider_marker_rect(),_card_rect() if tower_card.visible else Rect2())
			overview.camera = Rect2(view_origin,_visible_size())
			overview.queue_redraw()
			return true
	return false

func focus_entrance(lane: int) -> bool:
	if model == null or lane not in [0,1] or size.x <= 0 or size.y <= 0:
		return false
	var road := model.west_road if lane == 0 else model.east_road
	if road.size() < 2:
		return false
	var edge := road[1]-road[0]
	# The outermost spawn points are beyond the valley. Mark the first stretch on screen.
	var point := road[0]+edge.normalized()*minf(32.0,edge.length()*0.5)
	_show_road_focus(lane,point,edge.normalized(),true)
	return true

func focus_breach_road(lane: int) -> void:
	if model == null or lane not in [0, 1] or size.x <= 0 or size.y <= 0:
		return
	var road := model.west_road if lane == 0 else model.east_road
	if road.size() < 3:
		return
	# The last edge is the common gate approach. Frame the middle of the
	# currently open road before that junction, including the meadow's one edge.
	var distance := 0.0
	for i in range(1,road.size()-1):
		distance += road[i-1].distance_to(road[i])
	var remaining := distance*0.5
	for i in range(1,road.size()-1):
		var edge := road[i] - road[i-1]
		var length := edge.length()
		if remaining > length:
			remaining -= length
			continue
		_show_road_focus(lane,road[i-1]+edge.normalized()*remaining,edge.normalized(),false)
		return

func _show_road_focus(lane: int, point: Vector2, direction: Vector2, entrance: bool) -> void:
	_road_focus_lane = lane
	_road_focus_point = point
	_road_focus_direction = direction
	_road_focus_left = 2.8
	_focus_is_entrance = entrance
	_pressed = false
	_dragged = false
	set_zoom(true,size*0.5)
	_center_camera(point)
	overview.camera = Rect2(view_origin,_visible_size())
	overview.queue_redraw()

func fit_frontier() -> void:
	_road_focus_left = 0.0
	_focus_is_entrance = false
	_touch_site = Vector2.INF
	overview.hide()
	zoom = 1.0
	view_origin = _clamp_origin(model.map_bounds().position)
	_pressed = false
	_dragged = false
	_update_hover(get_local_mouse_position())
	zoom_changed.emit(false)
	queue_redraw()

func reveal_frontier(previous: int) -> void:
	fit_frontier()
	_new_roads.clear()
	if previous < 0 or previous >= model.frontier:
		return
	_frontier_at = _clock
	var old: Dictionary = Siege.FRONTIERS[previous]
	var district: Dictionary = Siege.FRONTIERS[model.frontier]
	for lane in ["west","east"]:
		var start: int = district[lane]
		var stop: int = old[lane]
		if start < 0 or start == stop:
			continue
		var route := Siege.WEST_PATH if lane == "west" else Siege.EAST_PATH
		if stop < 0:
			stop = route.size()-1
		var prefix := PackedVector2Array(route.slice(start,stop+1))
		var length := 0.0
		for i in range(1,prefix.size()):
			length += prefix[i-1].distance_to(prefix[i])
		_new_roads[lane] = {"points":prefix, "length":length}
	queue_redraw()

func set_zoom(close_up:bool, anchor:Vector2) -> void:
	_zoom_to(2.0 if close_up else 1.0, anchor, true)

## Pinch zoom: scale the current zoom, keeping the world point under anchor fixed.
func zoom_by(factor: float, anchor: Vector2, most := 3.0) -> void:
	var target := clampf(zoom*factor,1.0,most)
	if not is_equal_approx(target,zoom):
		_zoom_to(1.0 if target < 1.02 else target, anchor, false)

func cancel_press() -> void:
	_pressed = false
	_dragged = false
	_touch_site = Vector2.INF

func _zoom_to(value: float, anchor: Vector2, reset_overview: bool) -> void:
	if model == null or size.x <= 0 or size.y <= 0:
		return
	_touch_site = Vector2.INF
	var point := _world_point(anchor)
	var was_close := zoom > 1
	zoom = value
	view_origin = _clamp_origin(point-_unturn(anchor)*_visible_size()/_view_size())
	_update_hover(get_local_mouse_position())
	var close_up := zoom > 1
	if reset_overview or close_up != was_close:
		overview.position = Vector2(9,9)
		zoom_changed.emit(close_up)
	overview.visible = close_up
	overview.camera = Rect2(view_origin,_visible_size())
	queue_redraw()


func _update_hover(local:Vector2) -> void:
	cursor = _world_point(local).round()
	cursor_inside = Rect2(Vector2.ZERO,size).has_point(local) and model.map_bounds().has_point(_world_point(local))
	_hovered_pad = _hit_pad(cursor) if cursor_inside else -1
	if _hovered_pad != _dismissed_pad:
		_dismissed_pad = -1
	mouse_default_cursor_shape = Control.CURSOR_DRAG if _dragged else Control.CURSOR_CROSS if preview_type >= 0 else Control.CURSOR_POINTING_HAND if _hovered_pad >= 0 else Control.CURSOR_ARROW


func _gui_input(event: InputEvent) -> void:
	if _shop_drag_kind >= 0 or model == null or size.x <= 0 or size.y <= 0:
		return
	# Android's primary finger supplies mouse events as well as raw touch events.
	# Use the emulated mouse stream once so map interactions and native buttons agree.
	var from_touch := event.device == InputEvent.DEVICE_ID_EMULATION
	if event is InputEventMouseMotion:
		if _pressed and (zoom > 1 or from_touch):
			var distance:Vector2 = event.position - _drag_start
			var threshold := TOUCH_DRAG_DISTANCE if from_touch else 5.0
			if _dragged or distance.length() > threshold:
				_dragged = true
				_touch_site = Vector2.INF
				if zoom > 1:
					view_origin = _clamp_origin(_drag_origin-(_unturn(distance)-_unturn(Vector2.ZERO))/_map_scale())
		_update_hover(event.position)
		queue_redraw()
	elif event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed:
					set_zoom(event.button_index == MOUSE_BUTTON_WHEEL_UP,event.position)
					accept_event()
			MOUSE_BUTTON_RIGHT:
				if event.pressed and preview_type >= 0:
					cancel_requested.emit()
					accept_event()
			MOUSE_BUTTON_LEFT:
				if event.pressed:
					_drag_start = event.position
					_drag_origin = view_origin
					_pressed = true
					_dragged = false
				else:
					var is_tap := not from_touch or _drag_start.distance_to(event.position) <= TOUCH_DRAG_DISTANCE
					if _pressed and not _dragged and is_tap and not event.canceled and Rect2(Vector2.ZERO,size).has_point(event.position):
						if from_touch and preview_type >= 0 and model.can_manage():
							_update_hover(event.position)
							if cursor_inside:
								_tap_build_site(event.position)
						else:
							_select_at(event.position,from_touch)
					elif from_touch:
						_touch_site = Vector2.INF
					_pressed = false
					_dragged = false
					_update_hover(event.position)

func _tap_build_site(local: Vector2) -> void:
	# Confirm the original world point even when the second tap lands a few pixels away.
	if _touch_site.is_finite():
		var anchor := _to_screen(_touch_site)
		if local.distance_to(anchor) <= TOUCH_CONFIRM_DISTANCE and model.placement_issue(_touch_site,preview_type,reserved).is_empty():
			var site := _touch_site
			_touch_site = Vector2.INF
			build_requested.emit(site)
			accept_event()
			return
	_touch_site = cursor if model.placement_issue(cursor,preview_type,reserved).is_empty() else Vector2.INF
	_update_placement_tip()
	queue_redraw()
	accept_event()

func begin_shop_drag(kind: int) -> bool:
	if _shop_drag_kind >= 0 or model == null or not model.can_manage() or kind < 0 or kind >= TOWERS.size():
		return false
	_shop_drag_kind = kind
	_pressed = false
	_dragged = false
	_on_mouse_exited()
	tower_card.dismiss()
	return true

func update_shop_drag(local: Vector2) -> void:
	if _shop_drag_kind < 0:
		return
	var over_map := overview.visible and Rect2(overview.position,overview.size*overview.scale).has_point(local)
	if over_map or not is_visible_in_tree() or not Rect2(Vector2.ZERO,size).has_point(local):
		_on_mouse_exited()
		return
	_update_hover(local)
	_update_placement_tip()
	queue_redraw()

func end_shop_drag(local: Vector2, commit: bool) -> bool:
	if _shop_drag_kind < 0:
		return false
	var kind := _shop_drag_kind
	var drop := false
	if commit:
		update_shop_drag(local)
		drop = cursor_inside and model.placement_issue(cursor,kind,reserved).is_empty()
	var site := cursor
	_shop_drag_kind = -1
	_on_mouse_exited()
	if drop:
		shop_drop_requested.emit(site,kind)
	return drop

func _select_at(local: Vector2, from_touch := false) -> void:
	var point := _world_point(local)
	if not model.map_bounds().has_point(point):
		return
	var touch_radius := 12.0/_map_scale() if from_touch else 0.0
	var index := _hit_pad(point,touch_radius)
	if preview_type >= 0 and model.can_manage():
		build_requested.emit(point.round())
		accept_event()
	elif index >= 0:
		tower_selected.emit(-1 if selected_pad == index else index)
		accept_event()
	elif point.distance_to(WHEEL) <= WHEEL_RADII.x:
		citadel_selected.emit()
		accept_event()
	else:
		ground_selected.emit()



func _hit_pad(point: Vector2, minimum_radius := 0.0) -> int:
	var closest := -1
	var best := INF
	for i in model.positions.size():
		var center := model.positions[i]
		var distance := point.distance_squared_to(center)
		var hit_radius := maxf(14+2*(model.levels[i]-1),minimum_radius)
		if distance <= hit_radius*hit_radius and distance < best:
			closest = i
			best = distance
	return closest


func _on_mouse_exited() -> void:
	_touch_site = Vector2.INF
	placement_tip.hide()
	cursor_inside=false
	_hovered_pad = -1
	_dismissed_pad = -1
	queue_redraw()


var _xform := Transform2D.IDENTITY

func _draw() -> void:
	if size.x <= 0 or size.y <= 0:
		return
	_xform = _world_xform()
	# With the whole map on screen every unit and shot passes the view culls below, so they are skipped.
	_whole_map = Rect2(view_origin,_visible_size()).encloses(Rect2(Vector2.ZERO, MAP_SIZE))
	draw_set_transform_matrix(_xform)
	TurretFX.world = _xform
	_sprite_atlas()
	var frame := floori(_clock*5.5)%12
	draw_texture_rect_region(Terrain,Rect2(Vector2.ZERO,MAP_SIZE),Rect2(Vector2(frame%3,floori(frame/3.0))*MAP_SIZE,MAP_SIZE))
	if model == null:
		return
	if model.frontier < Siege.FRONTIERS.size()-1:
		var tile := Vector2(model.frontier%2, floori(model.frontier/2.0))
		draw_texture_rect_region(FrontierCover,Rect2(Vector2.ZERO,MAP_SIZE),Rect2(tile*MAP_SIZE,MAP_SIZE))
	_draw_motes()
	_draw_wildlife()
	_draw_wheel()
	for lane in (1 if model.east_road.is_empty() else 2):
		var road := model.west_road if lane == 0 else model.east_road
		var tint := WEST if lane == 0 else EAST
		if model.phase == "planning":
			_draw_lane_hint(road, tint)
		var flag := road[0] + Vector2(-6,-13)
		flag = flag.clamp(model.map_bounds().position+Vector2(4,3), model.map_bounds().end-Vector2(16,12))
		var road_key := "west" if lane == 0 else "east"
		if _new_roads.has(road_key):
			_draw_frontier_reveal(_new_roads[road_key],flag,road_key,tint)
		_draw_entry(flag, "W" if lane == 0 else "E", tint, 1 if lane == 0 else -1)
	var inspected := tower_card.tower_index
	var kind := _shop_drag_kind if _shop_drag_kind >= 0 else preview_type
	if kind < 0 and inspected >= 0 and inspected < model.positions.size():
		_draw_range(inspected)
	elif kind >= 0 and placement_tip.visible:
		_draw_preview(kind)
	_draw_rebirths()
	_draw_units()
	if selected_pad >= 0 and model.phase == "combat":
		var target := model.primary_target(selected_pad)
		if not target.is_empty():
			_draw_target_marker(target)
	_draw_shield_bursts()
	_draw_mend_pulses()
	if _queen_flash > 0.0:
		_draw_queen_entry()
	if _clock < _fallen_crown_until:
		_draw_fallen_crown()
	# Muzzle flashes, then shot bodies, then impacts: each layer's atlas cels batch together.
	# Live shells and bolts come last so they stay visible over earlier blasts. A shell's own blast starts after it lands.
	# Each on-screen shot joins only the layers it draws in, as event and age pairs, so no pass revisits idle shots.
	# Layer 3 holds live shells (painted as bodies) and bolts. 72 px covers the widest blast and shell arc.
	var shot_view := Rect2(view_origin,_visible_size()).grow(72.0)
	var layered: Array[Array] = [[], [], [], []]
	for shot in model.shots:
		if (shot.type == 3 or shot.has("axis")) and (_whole_map or shot_view.intersects(Rect2(shot.from,Vector2.ZERO).expand(shot.to))):
			var age: float = shot.age
			var live := TurretFX.live_layers(shot, age) if shot.type == 3 else 2
			if live & 1:
				layered[0].append_array([shot, age])
			if live & 4:
				layered[2].append_array([shot, age])
			if live & 2:
				layered[3].append_array([shot, age])
	# Over budget, a fixed share of salvos is skipped. A golden-ratio hash of the chain id keeps the choice
	# stable for a salvo's whole life and whole chains together; quarter steps keep the share from shifting every frame.
	var keep := 1.0 if _salvos.size() <= SALVO_BUDGET else maxf(0.25, floorf(4.0*SALVO_BUDGET/_salvos.size())/4.0)
	for salvo in _salvos:
		if keep < 1.0 and fmod(int(salvo.group)*0.618034, 1.0) >= keep:
			continue
		if _whole_map or shot_view.intersects(Rect2(salvo.from,Vector2.ZERO).expand(salvo.to)):
			var age := _clock-float(salvo.at)
			var live := TurretFX.live_layers(salvo, age)
			for layer in 3:
				if live & (1 << layer):
					layered[layer].append_array([salvo, age])
	for layer in 4:
		var events: Array = layered[layer]
		for i in range(0, events.size(), 2):
			if layer < 3:
				TurretFX.paint(self, events[i], events[i+1], layer)
			elif events[i].type == 3:
				TurretFX.paint(self, events[i], events[i+1], 1)
			else:
				_draw_bolt(events[i])
		if layer == 3:
			for impact in _bolt_impacts:
				var t := (_clock-float(impact.at))/0.18
				var point: Vector2 = impact.point
				var axis: Vector2 = impact.axis
				for side in [-1,1]:
					var ray := axis.rotated(side*0.8)
					draw_line(point+ray*(2+6*t),point+ray*(5+9*t),Color("#ffca75",1-t),2)
	var payout_age := _clock - _payout_at
	if payout_age >= 0 and payout_age < 1.1 and not model.spin_active:
		_draw_winning_pocket(payout_age)
	_draw_field_margins()
	if _gate_feedback_left > 0:
		_draw_gate_feedback()
	if _road_focus_left > 0:
		_draw_road_focus()
	if not _focused_raider.is_empty():
		_draw_raider_focus()

func _draw_field_margins() -> void:
	var bounds := model.map_bounds()
	var shown := Rect2(_to_screen(bounds.position),Vector2.ZERO).expand(_to_screen(bounds.end))
	var start := shown.position.clamp(Vector2.ZERO,size)
	var end := shown.end.clamp(Vector2.ZERO,size)
	if start.length_squared() < 0.001 and end.distance_squared_to(size) < 0.001:
		return
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	var edge := Color("#17251e")
	if start.x > 0:
		draw_rect(Rect2(0,0,start.x,size.y),edge)
	if end.x < size.x:
		draw_rect(Rect2(end.x,0,size.x-end.x,size.y),edge)
	if start.y > 0:
		draw_rect(Rect2(0,0,size.x,start.y),edge)
	if end.y < size.y:
		draw_rect(Rect2(0,end.y,size.x,size.y-end.y),edge)
	draw_set_transform_matrix(_world_xform())

func _draw_road_focus() -> void:
	var point := _to_screen(_road_focus_point).round()
	if not Rect2(Vector2.ZERO,size).has_point(point):
		return
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	var fade := smoothstep(0.0,0.42,_road_focus_left)
	var tint := Color(WEST if _road_focus_lane == 0 else EAST,fade)
	var direction := _screen_direction(_road_focus_direction).normalized()
	var lateral := direction.orthogonal()
	var tip := point+direction*8
	var arrow := PackedVector2Array([tip-direction*9+lateral*5,tip,tip-direction*9-lateral*5])
	draw_polyline(arrow,Color(INK,fade),5)
	draw_polyline(arrow,tint,2)
	var title := "West road" if _road_focus_lane == 0 else "East road"
	if _focus_is_entrance:
		var forward := direction*(10+3*sin(_road_focus_left*6))
		var leading := PackedVector2Array([arrow[0]+forward,arrow[1]+forward,arrow[2]+forward])
		draw_polyline(leading,Color(INK,fade),5)
		draw_polyline(leading,tint,2)
		title = "West entrance" if _road_focus_lane == 0 else "East entrance"
	var font := ThemeDB.fallback_font
	var width := ceilf(font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x)+14
	var label := Rect2((point-Vector2(width/2,37)).clamp(Vector2(2,2),size-Vector2(width+2,25)),Vector2(width,22))
	draw_rect(label,Color(INK,0.95*fade))
	draw_rect(Rect2(label.position,Vector2(3,label.size.y)),tint)
	draw_string(font,label.position+Vector2(8,16),title,HORIZONTAL_ALIGNMENT_LEFT,-1,15,tint)


func _draw_frontier_reveal(road: Dictionary, flag: Vector2, lane: String, tint: Color) -> void:
	var elapsed := _clock-_frontier_at
	var fade := 1.0-smoothstep(1.75,FRONTIER_REVEAL_TIME,elapsed)
	var points: PackedVector2Array = road.points
	draw_polyline(points,Color(tint,0.39*fade),7)
	var length: float = road.length
	var band := minf(96.0,length*0.27)
	var head := minf(1,elapsed/1.65)*(length+band)
	var distance := 0.0
	for i in range(1,points.size()):
		var a := points[i-1]
		var b := points[i]
		var segment := a.distance_to(b)
		var start := maxf(head-band-distance,0)
		var end := minf(head-distance,segment)
		if start < end:
			var from := a.lerp(b,start/segment)
			var to := a.lerp(b,end/segment)
			draw_line(from,to,Color(tint,0.9*fade),6)
			draw_line(from,to,Color(IVORY,0.95*fade),2)
		distance += segment
	var anchor := _to_screen(flag+Vector2(6,4))
	if not Rect2(Vector2.ZERO,size).grow(8).has_point(anchor):
		return
	# Entrance labels stay legible at full-valley zoom and avoid the viewport edge.
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	var pulse := fmod(elapsed*1.55,1.0)
	draw_arc(anchor,9+13*pulse,0,TAU,32,Color(tint,(1-pulse)*fade),2)
	var caption := lane.capitalize()+" road"
	var label := Rect2(Vector2(clampf(anchor.x-42,2,size.x-86),clampf(anchor.y-37,2,size.y-23)).round(),Vector2(84,21))
	draw_rect(label,Color(INK,fade*.94))
	draw_rect(Rect2(label.position,Vector2(3,21)),Color(tint,fade))
	draw_string(ThemeDB.fallback_font,label.position+Vector2(4,15),caption,HORIZONTAL_ALIGNMENT_CENTER,77,14,Color(IVORY,fade))
	draw_set_transform_matrix(_world_xform())

func flash_gate(amount: int) -> void:
	if _gate_feedback_left > 0.84 and signi(amount) == signi(_gate_amount):
		_gate_amount += amount
	else:
		_gate_amount = amount
	_gate_feedback_left = 1.0
	overview.gate_pulse = signi(amount)

func _draw_gate_feedback() -> void:
	var elapsed := 1.0 - _gate_feedback_left
	var healing := _gate_amount > 0
	var color := Color("#aaefbd") if healing else Color("#ff967a")
	var gate: Vector2 = model.west_road.back()
	var t := minf(1.0,elapsed/0.45)
	draw_arc(gate,5+18*t,0,TAU,24,Color(color,1-t),2)
	var alpha := 1.0-smoothstep(0.68,1.0,elapsed)
	for i in 5:
		var outward := Vector2.from_angle(-PI+i*PI/4)
		var spark := (gate + outward*(7+12*t) + Vector2.UP*8*t).round()
		draw_rect(Rect2(spark,Vector2(3,1)),Color(color,alpha*(1-t)))
		if healing:
			draw_rect(Rect2(spark+Vector2(1,-1),Vector2(1,3)),Color(color,alpha*(1-t)))
	var caption := "%+d HP" % _gate_amount
	var center := (_to_screen(gate)+Vector2(0,-18-15*t)).round()
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	draw_rect(Rect2(center-Vector2(37,13),Vector2(74,24)),Color(INK,0.92*alpha))
	draw_string(ThemeDB.fallback_font,center+Vector2(-36,6),caption,HORIZONTAL_ALIGNMENT_CENTER,72,16,Color(color,alpha))


func _draw_motes() -> void:
	for i in MOTES.size():
		var phase := _clock * 0.70 + i * 2.18
		var strength := maxf(0.0, sin(phase))
		if strength < 0.3:
			continue
		var p := (MOTES[i] + Vector2(sin(phase * 0.8) * 3.0, cos(phase * 0.6) * 2.0)).round()
		draw_rect(Rect2(p, Vector2.ONE), Color(1.0, 0.91, 0.64, 0.35 + strength * 0.5))


func _draw_wildlife() -> void:
	# A mallard and two ducklings paddle between the bends south of the bridge.
	for i in 3:
		var lap := _clock * 0.21 - i * 0.49
		var pos := Vector2(189 - 2.0 * sin(lap) + 5.0 * cos(lap), 272 + 13 * sin(lap)).round()
		var direction := 1 if cos(lap) >= 0 else -1
		var wake := pos - Vector2(0, direction * (3 + i % 2))
		draw_line(wake - Vector2(2, direction), wake, Color("#82b0a6"))
		draw_line(wake, wake + Vector2(2, -direction), Color("#82b0a6"))
		var width := 4 if i == 0 else 2
		draw_rect(Rect2(pos.x - 1, pos.y - 1, width, width), Color("#dbbf92") if i == 0 else Color("#d3ac69"))
		draw_rect(Rect2(pos + Vector2(0, direction * 2), Vector2(2,2)), Color("#314f42") if i == 0 else Color("#b68a55"))
		draw_rect(Rect2(pos + Vector2(1, direction * 3), Vector2.ONE), GOLD)
	var clearings := [Vector2(282,168), Vector2(825,200), Vector2(491,604), Vector2(65,293)]
	for i in clearings.size():
		var t := _clock + i * 2.7
		var pos: Vector2 = (clearings[i] + Vector2(7 * sin(t * 0.8), 3 * sin(t * 1.6))).round()
		var wing := 1 if sin(t * 12) > 0 else 2
		var tint := Color("#ffd395") if i % 2 == 0 else Color("#d5b2e2")
		draw_rect(Rect2(pos - Vector2(wing, 1), Vector2(wing, 2)), tint)
		draw_rect(Rect2(pos + Vector2(1, -1), Vector2(wing, 1)), tint)
		draw_rect(Rect2(pos, Vector2(1, 2)), INK)
	# A flock crosses the northern treeline, with a rest between passages.
	var flight := fmod(_clock + 2.0, 39.0)
	if flight > 32.0:
		return
	for i in 5:
		var x := flight * 38.0 - 43 - i * 7
		var y := 27 + 6 * sin(flight * 0.41) + absf(i - 2) * 3
		var at := Vector2(x,y).round()
		var wing := roundi(2 * sin(flight * 6.5 - i * 1.8))
		draw_line(at + Vector2(-4,7),at + Vector2(2,7),Color("#293e3255"))
		draw_line(at + Vector2(-3,wing-1),at,INK)
		draw_line(at,at + Vector2(3,wing-1),INK)
		draw_rect(Rect2(at + Vector2(1,0),Vector2(2,1)),Color("#e7d4a9"))


func _pocket_angle(number: int) -> float:
	return -PI / 2.0 + Roulette.ORDER.find(number) * TAU / 37.0


func _ball_at(angle: float) -> Vector2:
	return (WHEEL + Vector2(cos(angle), sin(angle)) * WHEEL_RADII * 0.98).round()

func _draw_winning_pocket(age: float) -> void:
	var world_angle := _current_angle - (PI/2 if rotated else 0.0)
	var ball := _ball_at(world_angle)
	var gather := 1.0 - smoothstep(0.0,0.38,age)
	var fade := 1.0 - smoothstep(0.48,1.1,age)
	for side: int in [-1,1]:
		var a := world_angle + side*PI*gather
		var b := a + side*(0.05 + 1.12*gather)
		draw_arc(WHEEL,80,minf(a,b),maxf(a,b),16,Color("#ffe8a1",fade),3)
		draw_circle(WHEEL + Vector2.from_angle(a)*80,2.5,Color("#fff8da",fade))
	var wave := fposmod(age,0.38)/0.38
	draw_arc(ball,4+15*wave,0,TAU,20,Color("#86edba",(1.0-wave)*fade),2)
	if age < 0.8:
		_draw_frame(Payout, Vector2i(48,42), 4, int(age*20), ball, Vector2(24,30))


func _draw_wheel() -> void:
	var rim := model.rim_angle()
	var center := _to_screen(WHEEL)
	var radius := WHEEL_RADII.x*_map_scale()
	draw_set_transform_matrix(Transform2D.IDENTITY)
	for i in Roulette.ORDER.size():
		var angle := -PI/2 + i*TAU/37 + rim
		WheelFX.draw_pocket(self,center,angle,radius*0.63,radius*0.95,i)
	WheelFX.draw_numbers(self,center,radius,rim)
	if model.spin_active:
		var p := model.spin_progress()
		var energy := smoothstep(0.065,0.22,p) * (1.0-smoothstep(0.46,0.90,p))
		WheelFX.draw_rotor(self,center,radius*0.57,_current_angle-model.spin_origin,energy)
	WheelFX.draw_ball(self,model,center,radius,0.98,maxf(1.5,radius*0.027))
	draw_set_transform_matrix(_world_xform())


func mark_shield_break(point: Vector2) -> void:
	_shield_bursts.append({"pos":point, "at":_clock})

func _mark_rebirth(point: Vector2) -> void:
	_rebirths.append({"point":point, "at":_clock})
	queue_redraw()

func _draw_rebirths() -> void:
	for burst in _rebirths:
		var frame := clampi(int((_clock-float(burst.at))*16/REBIRTH_DURATION),0,15)
		var source := Rect2((frame%4)*64,(frame/4)*40,64,40)
		# PixelFX's ground pivot is the center of the ring, below its flame tips.
		draw_texture_rect_region(CINDER_REBIRTH,Rect2(Vector2(burst.point)-Vector2(32,29),Vector2(64,40)),source)

func mark_mend(source: Dictionary, recipients: Array[Dictionary]) -> void:
	if recipients.is_empty():
		return
	var healed := PackedInt64Array()
	for ally in recipients:
		healed.append(ally.id)
	if _mend_pulses.size() >= MAX_MEND_PULSES:
		_mend_pulses.pop_front()
	_mend_pulses.append({"caster":source.id, "healed":healed, "at":_clock})
	queue_redraw()

func _draw_mend_pulses() -> void:
	if _mend_pulses.is_empty():
		return
	var visible_enemies := {}
	var bounds := Rect2(view_origin,_visible_size()).grow(36.0)
	for enemy in model.enemies:
		if bounds.has_point(enemy.pos):
			visible_enemies[enemy.id] = enemy.pos
	var crosses := {}
	for pulse in _mend_pulses:
		var t := clampf((_clock-float(pulse.at))/MEND_LIFE,0,1)
		var fade := 1.0-smoothstep(0.48,1.0,t)
		var has_caster := visible_enemies.has(pulse.caster)
		var origin: Vector2 = visible_enemies.get(pulse.caster,Vector2.ZERO)
		if has_caster:
			var radius := 6.0+5.0*t
			for i in 4:
				var a := i*PI/2+t*.45
				draw_arc(origin,radius,a+.12,a+.94,5,Color("#ea8bdf",fade),2)
		var threads := 0
		for id: int in pulse.healed:
			if not visible_enemies.has(id):
				continue
			crosses[id] = t
			if not has_caster or threads >= MAX_MEND_THREADS:
				continue
			threads += 1
			var target: Vector2 = visible_enemies[id]
			var crest := origin.lerp(target,.5)+Vector2.UP*minf(8,origin.distance_to(target)*.24)
			var points := PackedVector2Array([origin.round()])
			for step in range(1,5):
				points.append(origin.bezier_interpolate(crest,crest,target,step/4.0).round())
			TurretFX.polyline(self,points,[Color("#6e346f",fade*.85),Color("#e49bce",fade)],[3.0,1.0])
			var bead := origin.bezier_interpolate(crest,crest,target,minf(1,t*1.8))
			draw_rect(Rect2(bead.round(),Vector2(2,2)),Color("#fff0df",fade))
	# A cluster can receive several pulses at once. Keep one legible cross per ally.
	for id: int in crosses:
		var t: float = crosses[id]
		var tip: Vector2 = (visible_enemies[id]+Vector2(5,-6-7*t)).round()
		var tint := Color("#ffb7e7",1.0-smoothstep(.52,1.0,t))
		draw_rect(Rect2(tip+Vector2(-3,0),Vector2(7,2)),tint)
		draw_rect(Rect2(tip+Vector2(-1,-2),Vector2(2,6)),tint)

func _draw_shield_bursts() -> void:
	for burst in _shield_bursts:
		var t := clampf((_clock - float(burst.at))/0.36,0.0,1.0)
		var p: Vector2 = burst.pos
		var fade := 1.0 - smoothstep(0.5,1.0,t)
		for i in 6:
			var normal := Vector2.from_angle(TAU*i/6.0)
			var side := normal.orthogonal()
			var tip := (p + normal*(11+13*t) + Vector2.DOWN*(5*t*t)).round()
			draw_colored_polygon(PackedVector2Array([tip+normal*3,tip+side*2-normal*2,tip-side*2]),Color("#9af1ef",fade))
			draw_line(tip+side*2-normal*2,tip-side*2,Color("#478ca3",fade),1)

func mark_queen_entry(entrance: Vector2) -> void:
	var visible_land := model.map_bounds().grow(-22)
	_queen_entry = entrance.clamp(visible_land.position,visible_land.end)
	_queen_flash = 1.4

func mark_queen_defeat(point: Vector2, lane: int) -> void:
	_queen_flash = 0.0
	if _focused_raider.get("kind","") == "boss":
		_focused_raider = {}
	_fallen_crown = point
	_fallen_crown_lane = lane
	_fallen_crown_until = _clock+CROWN_SHATTER_TIME
	queue_redraw()

func _raider_marker_rect() -> Rect2:
	if _focused_raider.is_empty():
		return Rect2()
	var scale_on_map := Vector2.ONE*_map_scale()
	var left := _raider_focus_until-_clock
	var half_width := maxf(11.0,UNIT_WIDTH.get(_focused_raider.kind,20)*scale_on_map.x*0.5+3)+sin(left*6)
	# Raiders can spawn just beyond the map. Keep the brackets at that entrance until they enter.
	var bounds := model.map_bounds().grow(-(half_width+2)/scale_on_map.x)
	var point: Vector2 = _focused_raider.pos.clamp(bounds.position,bounds.end)
	var center := _to_screen(point).round()
	return Rect2(center-Vector2.ONE*half_width,Vector2.ONE*2*half_width)

func _draw_raider_focus() -> void:
	var left := _raider_focus_until-_clock
	var alpha := smoothstep(0.0,0.40,left)
	var marker := _raider_marker_rect()
	if not marker.intersects(Rect2(Vector2.ZERO,size)):
		return
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	for i in 4:
		var side := Vector2(1 if i%2 else -1,1 if i>=2 else -1)
		var point := (marker.get_center()+side*marker.size*.5).round()
		var corner := PackedVector2Array([point-Vector2(side.x*6,0),point,point-Vector2(0,side.y*6)])
		draw_polyline(corner,Color(INK,alpha),4)
		draw_polyline(corner,Color(GOLD,alpha),2)

func _draw_fallen_crown() -> void:
	var t := clampf(1.0-(_fallen_crown_until-_clock)/CROWN_SHATTER_TIME,0.0,1.0)
	var split := smoothstep(0.16,1.0,t)
	var fade := 1.0-smoothstep(0.55,1.0,t)
	var accent := WEST if _fallen_crown_lane == 0 else EAST
	var origin := _fallen_crown+Vector2.UP*(8+7*sin(PI*t))
	var shards := [
		PackedVector2Array([Vector2(-11,-7),Vector2(-5,-2),Vector2(-3,-4),Vector2(-3,4),Vector2(-9,4)]),
		PackedVector2Array([Vector2(-3,-4),Vector2(0,-10),Vector2(3,-4),Vector2(3,4),Vector2(-3,4)]),
		PackedVector2Array([Vector2(3,-4),Vector2(5,-2),Vector2(11,-7),Vector2(9,4),Vector2(3,4)])]
	for i in 3:
		var side := float(i-1)
		var drift := Vector2(side*15*split,(8*side*side-4)*split)
		var points := PackedVector2Array()
		for local: Vector2 in shards[i]:
			points.append((origin+drift+local.rotated(side*split*.67)).round())
		draw_colored_polygon(points,Color(GOLD if i!=1 else IVORY,fade))
		draw_line(points[-2],points[-1],Color(accent,fade),2)
	for i in 7:
		var normal := Vector2.from_angle(i*TAU/7.0-.5)
		var p := (_fallen_crown+normal*(8+19*split)+Vector2.DOWN*6*t*t).round()
		draw_rect(Rect2(p,Vector2(2,2)),Color(IVORY if i%2==1 else accent,fade*split))

func _draw_queen_entry() -> void:
	var t := 1.0 - _queen_flash/1.4
	var fade := 1.0 - smoothstep(0.62,1.0,t)
	var gold := Color(IVORY,fade)
	var red := Color("#de815e", fade)
	for i in 2:
		var phase := t*1.5 - i*0.28
		if phase < 0 or phase > 1: continue
		draw_arc(_queen_entry,7+22*phase,0,TAU,20,Color(red,fade*(1-phase)),2)
	var p := (_queen_entry + Vector2(0,-13-5*t)).round()
	draw_colored_polygon(PackedVector2Array([p+Vector2(-8,-4),p+Vector2(-4,-1),p+Vector2(0,-7),p+Vector2(4,-1),p+Vector2(8,-4),p+Vector2(6,3),p+Vector2(-6,3)]),gold)
	draw_rect(Rect2(p+Vector2(-6,4),Vector2(12,2)),red)

func _draw_lane_hint(path: Array[Vector2], color: Color) -> void:
	# Marching chevrons point from each entrance toward the keep during preparation.
	for segment in range(1,path.size(),2):
		var a: Vector2 = path[segment - 1]
		var b: Vector2 = path[segment]
		var direction := (b - a).normalized()
		var place := a.lerp(b, 0.30 + 0.45 * fmod(_clock * 0.43, 1.0)).round()
		var side := direction.orthogonal()
		var tint := Color(color, 0.73)
		draw_line((place - direction * 2 + side * 2).round(), place, tint, 1)
		draw_line((place - direction * 2 - side * 2).round(), place, tint, 1)


func _draw_entry(pos: Vector2, letter: String, color: Color, direction: int) -> void:
	draw_rect(Rect2(pos, Vector2(12, 8)), INK)
	draw_rect(Rect2(pos, Vector2(12, 1)), color.darkened(0.16))
	_glyph(letter, pos + Vector2(2, 2), IVORY)
	var x := 8 if direction > 0 else 9
	draw_rect(Rect2(pos + Vector2(x - direction, 3), Vector2(1, 3)), color)
	draw_rect(Rect2(pos + Vector2(x, 4), Vector2.ONE), color)


func _draw_target_marker(enemy: Dictionary) -> void:
	var center: Vector2 = enemy.pos.round()
	var radius := float(UNIT_WIDTH[enemy.kind]) / 2.0 + 3
	for x in [-1, 1]:
		for y in [-1, 1]:
			var corner := center + Vector2(x,y)*radius
			var bracket := PackedVector2Array([corner-Vector2(x*4,0),corner,corner-Vector2(0,y*4)])
			draw_polyline(bracket,INK,3)
			draw_polyline(bracket,GOLD,1)

func _draw_range(index: int) -> void:
	var center := model.positions[index]
	var radius := model.tower_range(index)
	var tint := _lane_color(index)
	coverage.update(model,center,radius)
	coverage.draw_on(self,WEST,EAST)
	draw_circle(center, radius, Color(tint, 0.09))
	for i in 84:
		var a := TAU * i / 84.0
		var point := (center + Vector2(cos(a), sin(a)) * radius).round()
		if Rect2(Vector2.ZERO, MAP_SIZE).has_point(point):
			draw_rect(Rect2(point, Vector2.ONE), Color(tint, 0.71))
	if _upgrade_preview == index and _can_preview_upgrade(index):
		_draw_upgrade_reach(index)

func set_upgrade_preview(index: int) -> void:
	var eligible := index if _can_preview_upgrade(index) else -1
	if _upgrade_preview != eligible:
		_upgrade_preview = eligible
		queue_redraw()

func _can_preview_upgrade(index: int) -> bool:
	return model != null and index >= 0 and index == selected_pad and model.can_manage() and model.upgrade_cost(index) > 0

func upgrade_gain_text(index: int) -> String:
	if model == null or model.upgrade_cost(index) <= 0:
		return ""
	_update_upgrade_edges(index)
	return _upgrade_gain

func _update_upgrade_edges(index: int) -> void:
	var center := model.positions[index]
	var reach := model.tower_range(index)
	if _upgrade_center == center and _upgrade_reach == reach and _upgrade_frontier == model.frontier:
		return
	_upgrade_center = center
	_upgrade_reach = reach
	_upgrade_frontier = model.frontier
	_upgrade_edges.clear()
	var next_reach := model.tower_range(index,1)
	var lane_gains := PackedStringArray()
	for lane in (1 if model.east_road.is_empty() else 2):
		var road := model.west_road if lane == 0 else model.east_road
		var first_edge := _upgrade_edges.size()
		var total := Siege.covered_segments(center,next_reach,road)
		for i in range(0,total.size(),2):
			var edge: Array[Vector2] = [total[i],total[i+1]]
			var already := Siege.covered_segments(center,reach,edge)
			if already.is_empty():
				_upgrade_edges.append_array(PackedVector2Array(edge))
				continue
			if not edge[0].is_equal_approx(already[0]):
				_upgrade_edges.append(edge[0])
				_upgrade_edges.append(already[0])
			if not already[1].is_equal_approx(edge[1]):
				_upgrade_edges.append(already[1])
				_upgrade_edges.append(edge[1])
		var distance := 0.0
		for i in range(first_edge,_upgrade_edges.size(),2):
			distance += _upgrade_edges[i].distance_to(_upgrade_edges[i+1])
		var lane_name := "West" if lane == 0 else "East"
		var gain := "<1 px" if distance > 0 and distance < 0.5 else "+%d px" % roundi(distance)
		lane_gains.append("%s %s" % [lane_name,gain])
	_upgrade_gain = "No additional road coverage" if _upgrade_edges.is_empty() else " · ".join(lane_gains)

func _draw_upgrade_reach(index: int) -> void:
	_update_upgrade_edges(index)
	var center := model.positions[index]
	var radius := model.tower_range(index,1)
	var dashes := maxi(12,roundi(TAU*radius/10.0))
	for i in dashes:
		var angle := TAU*i/dashes
		var end := angle+TAU*0.58/dashes
		draw_arc(center,radius,angle,end,3,Color(INK,0.88),3)
		draw_arc(center,radius,angle,end,3,UPGRADE_REACH,1.5)
	if not _upgrade_edges.is_empty():
		draw_multiline(_upgrade_edges,INK,7)
		draw_multiline(_upgrade_edges,UPGRADE_REACH,4)

func _lane_color(index: int) -> Color:
	var lane := model.lanes[index]
	return GOLD if lane==-1 else (WEST if lane==0 else EAST)

func _update_placement_tip() -> void:
	var kind := _shop_drag_kind if _shop_drag_kind >= 0 else preview_type
	if kind < 0 or not cursor_inside or _dragged or not model.can_manage():
		placement_tip.hide()
		return
	var issue := model.placement_issue(cursor,kind,reserved)
	_placement_valid = issue.is_empty()
	var message := issue
	var tint := Color("#ff9079")
	if _placement_valid:
		coverage.update(model,cursor,Arsenal.REACH[kind])
		tint = Color("#97edb1") if coverage.has_road else GOLD
		var price := model.build_price(kind)
		var cost := "%d gold" % price if price > 0 else "Free build"
		message = "Build %s   ·   %s\n%s" % [Arsenal.NAMES[kind],cost,coverage.description]
		if _shop_drag_kind >= 0:
			message += "\nRelease to build"
		elif cursor == _touch_site:
			message += "\nTap this site again to build"
	if placement_tip.text != message:
		placement_tip.text = message
		placement_tip.reset_size()
	if tint != _placement_tint:
		_placement_tint = tint
		placement_tip.add_theme_color_override("font_color",tint)
	_position_placement_tip(Arsenal.REACH[kind] if _placement_valid else 20.0)
	placement_tip.show()

func _position_placement_tip(clearance: float) -> void:
	var anchor := _to_screen(cursor)
	var map_scale := _map_scale()
	var gap := clearance * map_scale + 5
	var factor := minf(1.0,minf((size.x-8)/placement_tip.size.x,(size.y-8)/placement_tip.size.y))
	placement_tip.scale = Vector2.ONE*maxf(0.01,factor)
	var extent := placement_tip.size*placement_tip.scale
	var site := Rect2(anchor,Vector2.ZERO).grow(maxf(8.0,16.0*map_scale)+2.0)
	var map_rect := Rect2(overview.position,overview.size*overview.scale) if overview.visible else Rect2()
	var bounds := Rect2(Vector2(4,4),size-extent-Vector2(8,8))
	var centered_x := anchor.x-extent.x/2
	var below := Vector2(centered_x,anchor.y+gap)
	var above := Vector2(centered_x,anchor.y-gap-extent.y)
	var preferred := below if below.y <= bounds.end.y else above
	var first := Rect2(preferred.clamp(bounds.position,bounds.end).round(),extent)
	if not first.intersects(site) and not first.intersects(map_rect):
		placement_tip.position = first.position
		return
	var options := [preferred, above if preferred == below else below,
		Vector2(centered_x,site.end.y), Vector2(centered_x,site.position.y-extent.y),
		Vector2(site.end.x,anchor.y-extent.y/2), Vector2(site.position.x-extent.x,anchor.y-extent.y/2),
		bounds.position, Vector2(bounds.end.x,bounds.position.y), Vector2(bounds.position.x,bounds.end.y), bounds.end]
	if map_rect.has_area():
		for y in [bounds.position.y,bounds.end.y]:
			options.append(Vector2(map_rect.end.x+2,y))
			options.append(Vector2(map_rect.position.x-extent.x-2,y))
		for x in [bounds.position.x,bounds.end.x]:
			options.append(Vector2(x,map_rect.end.y+2))
			options.append(Vector2(x,map_rect.position.y-extent.y-2))
	var best := first
	# Vector order keeps the point of purchase visible first, the Map control second,
	# and as much of the planned tower's silhouette as remaining space allows.
	var best_score := Vector3(INF,INF,INF)
	for pos: Vector2 in options:
		var candidate := Rect2(pos.clamp(bounds.position,bounds.end).round(),extent)
		var score := Vector3(float(candidate.grow(2).has_point(anchor)),map_rect.intersection(candidate).get_area(),site.intersection(candidate).get_area())
		if score < best_score:
			best = candidate
			best_score = score
			if score == Vector3.ZERO:
				break
	placement_tip.position = best.position
	if _touch_site.is_finite() and best.intersects(map_rect):
		_fit_overview(site,best)

func _draw_preview(kind: int) -> void:
	var tint := _placement_tint
	var reach:float = model.Arsenal.REACH[kind]
	if _placement_valid:
		coverage.draw_on(self,WEST,EAST)
	draw_circle(cursor,reach,Color(tint,0.10))
	draw_arc(cursor,reach,0,TAU,80,tint,1)
	var footprint: float = model.Arsenal.FOOTPRINT[kind]
	draw_circle(cursor,footprint,Color(tint,0.12))
	draw_arc(cursor,footprint,0,TAU,64,tint,2)
	for i in model.positions.size():
		var other_radius: float = model.Arsenal.FOOTPRINT[model.towers[i]]
		var distance := cursor.distance_to(model.positions[i])
		if distance > footprint + other_radius + 48:
			continue
		var blocked := distance < footprint + other_radius
		var ring := Color("#ff9079") if blocked else Color("#c6cba6")
		draw_circle(model.positions[i],other_radius,Color(ring,0.13))
		draw_arc(model.positions[i],other_radius,0,TAU,64,ring,1)
	if kind == 3:
		_draw_mortar(cursor,1,0.0,-1,1.0,Color(tint,0.8))
	else:
		_animated(TOWER_SHEETS[kind],cursor,0,0,0,31,Color(tint,0.8))

func _draw_units() -> void:
	# Footings are ground decals: one instanced draw puts every one under the raiders and turrets.
	_update_footings()
	_next_chambers = model.mortar_next_chambers()
	_boost_live = model.phase == "combat" and not model.boosted_lanes.is_empty()
	_frenzy_live = model.frenzy_left > 0 and model.phase == "combat"
	if _footings.visible_instance_count > 0:
		draw_multimesh(_footings, null)
	# Native Vector2 sorting keeps large armies cheap: x is depth, y tells towers (negative) from raiders.
	var order: Array[Vector2] = []
	var view := Rect2(view_origin,_visible_size()).grow(48.0)
	for i in model.positions.size():
		if model.levels[i] > 0 and (_whole_map or view.has_point(model.positions[i])):
			order.append(Vector2(model.positions[i].y, -1 - i))
	var enemies := model.enemies
	var near := Rect2(view_origin,_visible_size()).grow(40.0)
	for i in enemies.size():
		var pos: Vector2 = enemies[i].pos
		if _whole_map or near.has_point(pos):
			order.append(Vector2(pos.y, i))
	order.sort()
	for unit in order:
		if unit.y < 0:
			_draw_ballista(-1 - int(unit.y))
		else:
			_draw_enemy(enemies[int(unit.y)])
	# Rank badges go on top of every unit as one atlas mesh, rebuilt only when a pad, rank or the map turn changes.
	# Badges of turrets outside the view fall off screen, so the mesh needs no view cull.
	if _badge_spots != model.positions or _badge_ranks != model.levels or _badge_turned != rotated:
		_badge_spots = model.positions.duplicate()
		_badge_ranks = model.levels.duplicate()
		_badge_turned = rotated
		_badges = _badge_mesh()
	if _badges != null:
		draw_mesh(_badges, _atlas)


var _footings: MultiMesh
var _badges: ArrayMesh
var _badge_spots: Array[Vector2] = []
var _badge_ranks: Array[int] = []
var _badge_turned := false
var _whole_map := false
var _next_chambers := {}
## False when no lane has bonus fire, so turrets skip the per-pad check.
var _boost_live := false
var _frenzy_live := false
var _footing_spots: Array[Vector2] = []

## One textured quad per built turret: its rank badge from the atlas, the cel draw_texture_rect_region would use.
func _badge_mesh() -> ArrayMesh:
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	var atlas_size := Vector2(_atlas.get_size())
	for index in _badge_spots.size():
		var rank := _badge_ranks[index]
		if rank <= 0:
			continue
		var at := _badge_spots[index] + Vector2(7, 9)
		var cel := ATLAS_BADGES + Vector2(9.0 * (rank - 1), 9.0 * int(_badge_turned))
		for corner in [Vector2(0, 0), Vector2(9, 0), Vector2(9, 9), Vector2(0, 0), Vector2(9, 9), Vector2(0, 9)]:
			points.append(at + corner)
			# draw_texture_rect_region clamps sampling inside its cel; a 0.01 texel inset does the same on the rotated map.
			uvs.append((cel + Vector2(0.01, 0.01) + corner * (8.98 / 9.0)) / atlas_size)
	if points.is_empty():
		return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var colors := PackedColorArray()
	colors.resize(points.size())
	colors.fill(Color.WHITE)
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func _update_footings() -> void:
	if _footings == null:
		var recorder := TurretFX.MeshRecorder.new()
		# The masonry footing gives towers a readable silhouette in the woods.
		recorder.draw_circle(Vector2(1,2), 12, Color("#344237"))
		recorder.draw_circle(Vector2.ZERO, 12, Color("#77735c"))
		recorder.draw_arc(Vector2.ZERO, 12, PI, PI*1.75, 10, Color("#beae80"), 1)
		_footings = MultiMesh.new()
		_footings.transform_format = MultiMesh.TRANSFORM_2D
		_footings.mesh = recorder.bake()
	if _footing_spots == model.positions:
		return
	_footing_spots = model.positions.duplicate()
	if _footings.instance_count < _footing_spots.size():
		_footings.instance_count = maxi(32, _footing_spots.size() * 2)
	for i in _footing_spots.size():
		_footings.set_instance_transform_2d(i, Transform2D(0.0, _footing_spots[i]))
	_footings.visible_instance_count = _footing_spots.size()

func _draw_ballista(index: int) -> void:
	var pad := model.positions[index]
	var angle := _facing[index]
	var shot_age := _clock - _last_fire_time[index]
	var kind := model.towers[index]
	var recoil := maxf(0.0, 1.0-shot_age/0.16)*4.0 if kind==1 else float(shot_age<0.1)
	var point := pad - Vector2.from_angle(angle)*recoil
	var firing := shot_age >= 0 and shot_age < 0.42
	var frame := mini(7,int(shot_age*8/0.42)) if firing else int(_clock*5+index*3)%8
	var rank := model.levels[index]
	var extent := 31 + 4*(rank-1)
	var row := (rank-1)*2 + int(firing)
	if kind == 3:
		point = pad
		_draw_mortar(pad,rank,_mortar_mount_angle(index,shot_age),_last_mortar_barrel[index],shot_age,Color.WHITE)
	else:
		_animated(TOWER_SHEETS[kind],point,angle,frame,row,extent)
	if index==selected_pad or index==_hovered_pad:
		TurretFX.ring(self,point,extent*0.48,32,IVORY,1)
	if _boost_live and model.boosted_for_pad(index):
		var pair := pad + Vector2(-8, -extent*0.40)
		TurretFX.draw_chip(self,pair+Vector2(-3,2))
		TurretFX.draw_chip(self,pair+Vector2(2,-1))

	var upgrade_age := _clock - _rank_effect_at[index]
	if rank == 1:
		if upgrade_age >= 0 and upgrade_age < 0.40:
			_draw_build_dust(pad, upgrade_age/0.40)
	elif upgrade_age >= 0 and upgrade_age < UPGRADE_DURATION:
		_draw_upgrade(pad,rank,upgrade_age/UPGRADE_DURATION)

func _mortar_mount_angle(index: int, shot_age: float) -> float:
	var start := _facing[index]
	if _last_mortar_barrel[index] < 0:
		return start
	var rank := model.levels[index]
	var pitch := TAU / rank
	var turn := pitch if rank > 1 else 0.0
	var elapsed := shot_age
	var next = _next_chambers.get(index)
	if next != null and not next.is_empty():
		var heading := model.positions[index].angle_to_point(next.target)
		var finish: float = heading + int(next.barrel)*pitch
		turn = fposmod(finish-start,TAU) if rank > 1 else angle_difference(start,finish)
		elapsed = Arsenal.MORTAR_SPACING - float(next.delay)
	# Hold the firing position for recoil, then index and lock before the next shell launches.
	return start + turn*smoothstep(0.10,Arsenal.MORTAR_SPACING-0.025,elapsed)

func _draw_mortar(pad: Vector2, rank: int, angle: float, barrel: int, age: float, tint: Color) -> void:
	# The foundation never turns or recoils. The revolving mount carries the individual tubes.
	_animated(TOWER_SHEETS[3],pad,0.0,int(_clock*5)%8,(rank-1)*2,31+4*(rank-1),tint)
	draw_set_transform_matrix(_xform*Transform2D(angle,pad))
	TurretFX.draw_mortar_drum(self,rank,barrel,age,_clock,tint)
	draw_set_transform_matrix(_xform)

func _draw_build_dust(pad: Vector2, t: float) -> void:
	for i in 7:
		var direction := Vector2.from_angle(TAU * i / 7.0 + 0.4)
		var point := pad + direction * Vector2(1,0.65) * lerpf(10,22,t)
		point.y -= 4*sin(PI*t)
		var extent := Vector2(4,3) if t < 0.55 else Vector2(2,2)
		draw_rect(Rect2(point.round(),extent), Color(Color("#c0ab7b"),0.88*(1.0-t)))



func flash_upgrade(index: int) -> void:
	_rank_effect_at[index] = _clock
	queue_redraw()


func _draw_upgrade(pad: Vector2, rank: int, t: float) -> void:
	var tint := Color("#ffd17f") if rank >= 3 else Color("#bce1dc")
	var fade := 1.0-smoothstep(0.54,1.0,t)
	var eased := 1.0-pow(1.0-t,2)
	# Four expanding corner brackets unveil the new silhouette.
	for i in 4:
		var a := i*PI/2 + PI/4
		draw_arc(pad,13+14*eased,a-.37,a+.37,6,Color(tint,1.0-t),2)
	for i in 8:
		var outward := Vector2.from_angle(i*TAU/8 + .25)
		var pos := (pad+outward*(11+14*eased)+Vector2.UP*7*t).round()
		draw_rect(Rect2(pos,Vector2(2,2)),Color(tint,fade))
	# Stacked chevrons read as an upgrade even with sound disabled.
	var tip := (pad+Vector2(0,-13-11*eased)).round()
	for row in range(rank-1):
		var apex := tip+Vector2.UP*row*5
		var mark := PackedVector2Array([apex+Vector2(-5,4),apex,apex+Vector2(5,4)])
		draw_polyline(mark,Color(INK,fade),4)
		draw_polyline(mark,Color(tint,fade),2)


func _animated(sheet:Texture2D, point:Vector2, angle:float, frame:int, row:int, extent:int, tint:=Color.WHITE) -> void:
	draw_set_transform_matrix(_xform*Transform2D(angle,point))
	draw_texture_rect_region(_atlas,Rect2(-extent*.5,-extent*.5,extent,extent),Rect2(_atlas_origin[sheet]+Vector2(frame*48,row*48),Vector2(48,48)),tint)
	draw_set_transform_matrix(_xform)


## Every turret and raider sheet, the rank badges, a shield ring and a white texel share one texture,
## so y-sorted sprites, health bars and rings batch instead of switching textures for every unit.
static var _atlas: ImageTexture
static var _atlas_origin: Dictionary[Texture2D, Vector2] = {}
const ATLAS_BADGES := Vector2(772, 0)
const ATLAS_WHITE := TurretFX.WHITE
## A 1 px shield ring of radius 11, drawn at four times map resolution so it stays round when zoomed.
const ATLAS_RING := Rect2(772, 28, 96, 96)
const ATLAS_SLOW := Rect2(772, 200, 96, 36)

static func _sprite_atlas() -> ImageTexture:
	if _atlas != null:
		return _atlas
	var image := Image.create_empty(1024, 2048, false, Image.FORMAT_RGBA8)
	var sheets: Array[Texture2D] = []
	sheets.assign(TOWER_SHEETS + UNITS.values())
	for i in sheets.size():
		# Turret sheets are 384 × 480 and raider sheets 384 × 48. A 2 px gap keeps frames from sampling a neighbour.
		var at := Vector2i(386 * (i % 2), 482 * (i / 2)) if i < 6 else Vector2i(386 * ((i - 6) % 2), 1446 + 50 * ((i - 6) / 2))
		var sheet := sheets[i].get_image()
		sheet.convert(Image.FORMAT_RGBA8)
		image.blit_rect(sheet, Rect2i(Vector2i.ZERO, sheet.get_size()), at)
		_atlas_origin[sheets[i]] = Vector2(at)
	# Rank badges: columns are ranks 1–5, row 1 turns the numerals for the rotated portrait map.
	for turned in 2:
		for rank in range(1, 6):
			var corner := Vector2i(ATLAS_BADGES) + Vector2i(9 * (rank - 1), 9 * turned)
			image.fill_rect(Rect2i(corner, Vector2i(9, 9)), INK)
			image.fill_rect(Rect2i(corner + Vector2i.ONE, Vector2i(7, 1)), GOLD if rank >= 3 else Color("#9ca998"))
			var rows: Array = GLYPHS[str(rank)]
			for y in rows.size():
				for x in 3:
					if (int(rows[y]) & (1 << (2 - x))) != 0:
						image.set_pixelv(corner + Vector2i(3, 3) + (Vector2i(y, 2 - x) if turned else Vector2i(x, y)), IVORY)
	image.fill_rect(Rect2i(Vector2i(ATLAS_WHITE.position) - Vector2i.ONE, Vector2i(4, 4)), Color.WHITE)
	var ring := Rect2i(ATLAS_RING)
	var center := Vector2(ring.size) * 0.5
	for y in ring.size.y:
		for x in ring.size.x:
			var reach := (Vector2(x, y) + Vector2(0.5, 0.5)).distance_to(center)
			if reach >= 42.0 and reach <= 46.0:
				image.set_pixelv(ring.position + Vector2i(x, y), Color.WHITE)
	TurretFX.bake_sprites(image)
	# The slow badge minus its live progress fill, with the snowflake from _draw_snowflake at (5, 4).
	TurretFX.rasterize(image, Rect2i(ATLAS_SLOW), Vector2.ZERO, [
		["rect", Rect2(0, 0, 24, 9), Color("#213940e6")],
		["line", Vector2(5, 1), Vector2(5, 7), Color("#c0ffff")],
		["line", Vector2(2, 2), Vector2(8, 6), Color("#c0ffff")],
		["line", Vector2(2, 6), Vector2(8, 2), Color("#c0ffff")],
		["rect", Rect2(4, 3, 2, 2), Color("#c0ffff")],
		["rect", Rect2(11, 3, 11, 3), Color("#426674")],
	])
	_atlas = ImageTexture.create_from_image(image)
	TurretFX.atlas = _atlas
	return _atlas


## draw_rect through the atlas's white texel, so it batches with the sprites around it.
func _fill(rect: Rect2, color: Color) -> void:
	draw_texture_rect_region(_atlas, rect, ATLAS_WHITE, color)

## Draws a raider inside the view. _draw_units culls the rest.
func _draw_enemy(enemy: Dictionary) -> void:
	var kind: String = enemy.kind
	var pos: Vector2 = enemy.pos
	var extent:int = UNIT_WIDTH[kind]
	if _frenzy_live and enemy.distance > 0:
		_draw_frenzy_trail(pos,enemy.angle,enemy.distance,enemy.id,extent)
	var tint := Color.WHITE
	if kind == "phasefox" and enemy.phase_time >= 1.9:
		tint = Color(0.78,0.78,1.0,0.50)
	_animated(UNITS[kind],pos,float(enemy.angle),int(enemy.distance*.36+enemy.id)%8,0,extent,tint)
	if kind == "bastion":
		for plate in int(enemy.plates):
			draw_arc(pos,extent*0.45,enemy.angle-1.25+plate*0.9,enemy.angle-0.64+plate*0.9,4,GOLD,1.5)
	elif kind == "cinderheart" and enemy.ember_seed:
		TurretFX.disc(self,pos+Vector2.UP*(extent*0.38),2.0,Color("#ffd574"))
	if enemy.get("horn_scout",false):
		_draw_horn_pennant(pos,extent)
	if enemy.shield > 0:
		draw_texture_rect_region(_atlas,Rect2(pos-Vector2(12,12),Vector2(24,24)),ATLAS_RING,Color("#7dd9db"))
	if enemy.slow > 0:
		var progress := clampf(enemy.slow/Siege.Arsenal.FROST_DURATION,0.0,1.0)
		var base := (pos+Vector2(-12,maxf(13,extent*.5+3))).round()
		draw_texture_rect_region(_atlas,Rect2(base,Vector2(24,9)),ATLAS_SLOW)
		_fill(Rect2(base+Vector2(11,3),Vector2(ceili(progress*11),3)),Color("#8be6ed"))
	if enemy.hp < enemy.max_hp or kind == "boss":
		var width := extent
		var bar := Rect2(pos-Vector2(width*.5,width*.5+4),Vector2(width,3))
		_fill(bar,INK)
		_fill(Rect2(bar.position+Vector2.ONE,Vector2(maxi(1,ceili((width-2)*float(enemy.hp)/enemy.max_hp)),1)),Color("#ec9279"))
	if _frost_resists.has(enemy.id):
		var age := _clock-float(_frost_resists[enemy.id])
		if age < FROST_RESIST_LIFE:
			_draw_frost_resist(pos,extent,int(enemy.id)==_resist_caption_id,age/FROST_RESIST_LIFE)

func mark_frost_resist(enemy: Dictionary) -> void:
	if enemy.kind != "glacier" or enemy.hp <= 0 or _frost_resists.has(enemy.id) or _frost_resists.size() >= 6:
		return
	_frost_resists[enemy.id] = _clock
	if _clock >= _resist_caption_until and Rect2(view_origin,_visible_size()).has_point(enemy.pos):
		_resist_caption_id = enemy.id
		_resist_caption_until = _clock+FROST_RESIST_LIFE
	queue_redraw()

func _draw_snowflake(at:Vector2, tint:Color) -> void:
	draw_line(at+Vector2(0,-3),at+Vector2(0,3),tint,1)
	draw_line(at+Vector2(-3,-2),at+Vector2(3,2),tint,1)
	draw_line(at+Vector2(-3,2),at+Vector2(3,-2),tint,1)
	draw_rect(Rect2(at-Vector2.ONE,Vector2(2,2)),tint)

func _draw_frost_resist(pos:Vector2, extent:int, caption:bool, t:float) -> void:
	var fade := 1.0-smoothstep(.53,1.0,t)
	var base := (pos+Vector2(-4,extent*.5+4+3*t)).round()
	draw_rect(Rect2(base,Vector2(9,9)),Color(INK,fade))
	_draw_snowflake(base+Vector2(4,4),Color("#c0f4ff",fade))
	draw_line(base+Vector2(1,8),base+Vector2(8,1),Color("#fb9985",fade),2)
	if caption:
		var at := (_to_screen(pos)-Vector2(0,(extent*.5+6)*_map_scale())).round()
		var area := Rect2(Vector2(clampf(at.x-48,2,size.x-98),clampf(at.y-21-5*t,2,size.y-22)).round(),Vector2(96,19))
		draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
		draw_rect(area,Color(INK,fade*.94))
		draw_string(ThemeDB.fallback_font,area.position+Vector2(1,14),"SLOW IMMUNE",HORIZONTAL_ALIGNMENT_CENTER,94,12,Color("#d8f5ff",fade))
		draw_set_transform_matrix(_world_xform())

func _draw_frenzy_trail(pos:Vector2, angle:float, distance:float, id:int, extent:int) -> void:
	var forward := Vector2.from_angle(angle)
	var side := forward.orthogonal()
	# Use distance traveled so the streaks follow each raider around bends.
	var stride := fposmod(distance*0.085+id*0.39,1.0)
	var tail := pos-forward*extent*0.34
	var upper := (tail+side*2.5-forward*stride*2).round()
	var lower := (tail-side*2.5).round()
	draw_line(upper,(upper-forward*(5+4*stride)).round(),Color("#ffd18cc9"),1)
	draw_line(lower,(lower-forward*(8-3*stride)).round(),Color("#b8583eae"),2)
	draw_rect(Rect2((lower-forward*(10-2*stride)).round(),Vector2.ONE),Color("#e98d60"))

func _draw_horn_pennant(pos:Vector2, extent:int) -> void:
	# The plum standard and its ivory horn stay upright as the scout turns.
	var top := (pos+Vector2(extent*0.26,-extent*0.42)).round()
	draw_rect(Rect2(top+Vector2(-1,0),Vector2(2,11)),Color("#422d31"))
	draw_rect(Rect2(top,Vector2(10,8)),INK)
	draw_rect(Rect2(top+Vector2.ONE,Vector2(8,6)),Color("#883e50"))
	draw_line(top+Vector2(2,3),top+Vector2(4,5),IVORY,1)
	draw_line(top+Vector2(4,5),top+Vector2(7,3),IVORY,1)
	draw_rect(Rect2(top+Vector2(7,1),Vector2(1,4)),GOLD)

func _draw_frame(texture: Texture2D, frame_size: Vector2i, columns: int, index: int, at: Vector2, pivot: Vector2) -> void:
	# Frame grid and pivots are those produced by PixelFX's Aseprite-style sheet exporter.
	var source_pos := Vector2((index % columns) * frame_size.x, floori(float(index) / columns) * frame_size.y)
	var bounds := Rect2((at - pivot).round(), Vector2(frame_size))
	var clipped := bounds.intersection(Rect2(Vector2.ZERO, MAP_SIZE))
	if clipped.has_area():
		var source := Rect2(source_pos + clipped.position - bounds.position, clipped.size)
		draw_texture_rect_region(texture, clipped, source)


func _glyph(letter: String, at: Vector2, color: Color, shadow: bool = false) -> void:
	var rows: Array = GLYPHS[letter]
	for y in rows.size():
		for x in 3:
			if (int(rows[y]) & (1 << (2 - x))) != 0:
				var position_on_map := at + (Vector2(y, 2-x) if rotated else Vector2(x, y))
				if shadow:
					draw_rect(Rect2(position_on_map + (Vector2(1,-1) if rotated else Vector2(1,1)),Vector2.ONE), Color("#4c3a34"))
				draw_rect(Rect2(position_on_map, Vector2.ONE), color)

func _bolt_contact(point: Vector2, axis: Vector2) -> void:
	_bolt_impacts.append({"point":point,"axis":axis,"at":_clock})

func _draw_bolt(bolt: Dictionary) -> void:
	var head: Vector2 = bolt.to
	var axis: Vector2 = bolt.axis
	var side := axis.orthogonal()
	var tip := head.round()
	var tail := (head-axis*17).round()
	draw_line(tail,tip,Color("#35292b"),4)
	draw_line(tail,tip,Color("#ddb47b"),2)
	for sign_y in [-1,1]:
		TurretFX.tri(self,head-axis*11,head-axis*17+side*4*sign_y,tail,Color("#d38b58"))
	TurretFX.tri(self,tip+axis*2,tip-axis*5+side*3.5,tip-axis*5-side*3.5,Color("#ccd7d3"))
	draw_line(tip+axis,tip-axis*4+side*2,Color("#fff4d6"),1)
	if bolt.bonus_shot:
		draw_line(head-axis*9-side*2,head-axis*9+side*2,Color("#ffce63"),2)
