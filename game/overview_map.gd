extends Control
## Local coordinates depict the entire unlocked frontier, including when the battlefield is panned.
signal center_requested(point: Vector2)
signal zoom_out_requested

const Siege := preload("res://game/siege.gd")
const U := preload("res://game/ui_kit.gd")
const Terrain := preload("res://art/battlefield.png")
const Cover := preload("res://art/frontier_meadows.png")
var _plot := Rect2(5,30,200,125)
var _compact := false
var _rotated := false
const WEST := Color("#e6a576")
const EAST := Color("#82bcb1")
const RAIDER := Color("#fa8a78")
const TOWER := Color("#abf2d0")

var model: Siege
## Raider dots are instances of one disc, so a large army is a single draw call.
var _raider_dots: MultiMesh
var camera := Rect2()
var gate_pulse := 0.0
var _fold: Button
var _dragging := false

func _ready() -> void:
	size = Vector2(210,160)
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_force_pass_scroll_events = false
	mouse_default_cursor_shape = Control.CURSOR_CROSS
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tooltip_text = "Click or drag to move the view. Arrow keys pan. Scroll down for the full map."
	_fold = U.button(self,Rect2(0,0,210,28),"Valley overview  ▾",_toggle_fold,false,14)
	_fold.toggle_mode = true
	hide()

func _toggle_fold() -> void:
	_dragging = false
	var header := 44 if _compact else 28
	var width := _plot.size.x+10
	_fold.size = Vector2(width,header)
	size = Vector2(width,header if _fold.button_pressed else _plot.end.y+5)
	var title := "Map" if _compact else "Valley overview"
	_fold.text = title+("  ▸" if _fold.button_pressed else "  ▾")
	queue_redraw()

## turned matches the battlefield's 90° portrait view.
func set_view(compact: bool, turned: bool) -> void:
	if compact == _compact and turned == _rotated:
		return
	if compact != _compact:
		_fold.set_pressed_no_signal(compact)
	_compact = compact
	_rotated = turned
	var plot := Vector2(128,80) if compact else Vector2(200,125)
	_plot = Rect2(Vector2(5,46 if compact else 30),Vector2(plot.y,plot.x) if turned else plot)
	_toggle_fold()

func _turn(fraction: Vector2) -> Vector2:
	return Vector2(1-fraction.y,fraction.x) if _rotated else fraction

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED or what == NOTIFICATION_FOCUS_EXIT:
		_dragging = false

func _project(world: Vector2) -> Vector2:
	var bounds := model.map_bounds()
	return (_plot.position + _turn((world-bounds.position)/bounds.size)*_plot.size).round()

func _navigate(point: Vector2) -> void:
	var fraction := ((point-_plot.position)/_plot.size).clamp(Vector2.ZERO,Vector2.ONE)
	if _rotated:
		fraction = Vector2(fraction.y,1-fraction.x)
	var bounds := model.map_bounds()
	center_requested.emit(bounds.position+fraction*bounds.size)

func _gui_input(event: InputEvent) -> void:
	if model == null or _fold.button_pressed:
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_dragging = event.pressed and _plot.has_point(event.position)
			if _dragging:
				grab_focus()
				_navigate(event.position)
			accept_event()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			zoom_out_requested.emit()
			accept_event()
	elif event is InputEventMouseMotion and _dragging:
		_navigate(event.position)
		accept_event()
	elif event is InputEventKey and event.pressed:
		var direction := Vector2.ZERO
		for pair in [["ui_left",Vector2.LEFT],["ui_right",Vector2.RIGHT],["ui_up",Vector2.UP],["ui_down",Vector2.DOWN]]:
			if event.is_action_pressed(pair[0],true):
				direction = pair[1]
				break
		if direction != Vector2.ZERO:
			center_requested.emit(camera.get_center() + direction*camera.size*0.2)
			accept_event()

func _draw() -> void:
	if model == null or _fold.button_pressed:
		return
	draw_rect(Rect2(Vector2.ZERO,size),U.BACK)
	draw_rect(Rect2(Vector2.ZERO,size),U.GOLD if has_focus() else U.EDGE,false,1)
	var bounds := model.map_bounds()
	var art := _plot
	if _rotated:
		draw_set_transform(_plot.position+Vector2(_plot.size.x,0),PI/2)
		art = Rect2(Vector2.ZERO,Vector2(_plot.size.y,_plot.size.x))
	draw_texture_rect_region(Terrain,art,bounds)
	if model.frontier < Siege.FRONTIERS.size()-1:
		var tile := Vector2(model.frontier%2,floori(model.frontier/2.0))
		draw_texture_rect_region(Cover,art,Rect2(tile*Siege.MAP_SIZE+bounds.position,bounds.size))
	draw_set_transform(Vector2.ZERO)
	draw_rect(_plot,Color(0.04,0.09,0.07,0.65))
	for lane in (1 if model.east_road.is_empty() else 2):
		var points := PackedVector2Array()
		var road := model.west_road if lane == 0 else model.east_road
		for waypoint in road:
			points.append(_project(waypoint.clamp(bounds.position,bounds.end)))
		draw_polyline(points,WEST if lane == 0 else EAST,1.5)
	for pos in model.positions:
		draw_rect(Rect2(_project(pos)-Vector2(2,2),Vector2(4,4)),TOWER)
	var gate := _project(model.west_road.back())
	draw_colored_polygon(PackedVector2Array([gate+Vector2(-5,-7),gate+Vector2(-2,-4),gate+Vector2(0,-8),gate+Vector2(2,-4),gate+Vector2(5,-7),gate+Vector2(4,0),gate+Vector2(-4,0)]),U.GOLD)
	if gate_pulse != 0.0:
		var strength := absf(gate_pulse)
		var tint := TOWER if gate_pulse > 0 else RAIDER
		draw_arc(gate,4+8*(1-strength),0,TAU,16,Color(tint,strength),2)
	var queen := Vector2.INF
	if _raider_dots == null:
		var dot := preload("res://game/turret_fx.gd").MeshRecorder.new()
		dot.draw_circle(Vector2.ZERO,2,RAIDER)
		_raider_dots = MultiMesh.new()
		_raider_dots.transform_format = MultiMesh.TRANSFORM_2D
		_raider_dots.mesh = dot.bake()
	if _raider_dots.instance_count < model.enemies.size():
		_raider_dots.instance_count = model.enemies.size() * 2
	for i in model.enemies.size():
		var enemy := model.enemies[i]
		var point := _project(enemy.pos).clamp(_plot.position+Vector2.ONE,_plot.end-Vector2.ONE)
		if enemy.kind == "boss": queen = point
		_raider_dots.set_instance_transform_2d(i, Transform2D(0.0, point))
	_raider_dots.visible_instance_count = model.enemies.size()
	if not model.enemies.is_empty():
		draw_multimesh(_raider_dots, null)
	if queen.is_finite():
		draw_arc(queen,4,0,TAU,8,U.GOLD,2)
	var clipped := camera.intersection(bounds)
	var visible_area := Rect2(_project(clipped.position),Vector2.ZERO).expand(_project(clipped.end))
	draw_rect(visible_area,Color(1,1,0.85,0.07))
	draw_rect(visible_area,U.INK,false,1)
