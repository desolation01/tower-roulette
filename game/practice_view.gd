extends Control
## Plays one wave from an already-started private siege, with no player input.
signal finished

const Siege := preload("res://game/siege.gd")
const Battlefield := preload("res://game/battlefield.gd")
const U := preload("res://game/ui_kit.gd")
const STEP := 1.0 / 60.0
const SPEED := 2.0

var _sim: Siege
var _field: Battlefield
var _panel: Panel
var _heading: Label
var _status: Label
var _remaining: Label
var _stops: Label
var _leaks: Label
var _gate: Label
var _bar: ColorRect
var _start_wave := 0
var _initial_kills := 0
var _accumulator := 0.0
var _running := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	set_process(false)
	_panel = U.box(self,Rect2(0,0,240,350),U.SURFACE,U.EDGE)
	_heading = U.text(_panel,Rect2(16,12,207,40),"",21,U.INK,true)
	_status = U.text(_panel,Rect2(16,48,207,26),"",16,U.SOFT)
	U.box(_panel,Rect2(16,88,196,1),U.EDGE)
	_stops = _stat_row(110,"Stopped",U.GREEN)
	_leaks = _stat_row(149,"Breached",U.RED)
	_gate = _stat_row(188,"Gate",U.INK)
	_remaining = U.text(_panel,Rect2(16,250,204,26),"",15,U.SOFT)
	U.box(_panel,Rect2(16,287,196,6),U.RAISED)
	_bar = ColorRect.new()
	_bar.color = U.GOLD
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	U.place(_bar,_panel,Rect2(16,287,196,6))
	resized.connect(_layout)
	_layout()
	if _sim != null:
		_begin()


func _stat_row(y: int, caption: String, tint: Color) -> Label:
	U.text(_panel,Rect2(16,y,93,32),caption,18,U.SOFT)
	var value := U.text(_panel,Rect2(108,y,104,32),"",21,tint,true)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return value


func _layout() -> void:
	var side_width := 232.0
	var room := Vector2(maxf(1,size.x-side_width-12),maxf(1,size.y))
	var map_size := Battlefield.MAP_SIZE * minf(room.x/Battlefield.MAP_SIZE.x,room.y/Battlefield.MAP_SIZE.y)
	if is_instance_valid(_field):
		_field.size = map_size
		_field.position = ((room-map_size)*0.5).round()
	_panel.position = Vector2(room.x+12,0)
	_panel.size = Vector2(side_width,size.y)


func start(sim: Siege) -> void:
	_sim = sim
	if is_node_ready():
		_begin()


func _begin() -> void:
	if is_instance_valid(_field):
		remove_child(_field)
		_field.queue_free()
	_field = Battlefield.new()
	add_child(_field)
	_layout()
	_field.configure(_sim)
	_field.set_process(false)
	_field.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_field.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	# A practice view never inspects the tower underneath the stationary mouse.
	_field._on_mouse_exited()
	_sim.gate_health_changed.connect(_field.flash_gate)
	_sim.shield_broken.connect(_field.mark_shield_break)
	_sim.raiders_mended.connect(_field.mark_mend)
	_sim.frost_resisted.connect(_field.mark_frost_resist)
	_start_wave = _sim.wave
	_initial_kills = _sim.kills
	_accumulator = 0.0
	_running = true
	_heading.text = "Defending"
	_heading.add_theme_color_override("font_color",U.INK)
	_status.text = "2× speed"
	_status.add_theme_color_override("font_color",U.GOLD)
	_refresh_stats()
	set_process(true)


func _process(delta: float) -> void:
	if not _running:
		return
	_accumulator += delta*SPEED
	while _accumulator+0.00000001 >= STEP:
		_accumulator -= STEP
		_sim.tick(STEP)
		_field._process(STEP)
		if _sim.wave != _start_wave or _sim.phase == "lost":
			_running = false
			set_process(false)
			_refresh_stats()
			finished.emit()
			return
	_refresh_stats()


func _refresh_stats() -> void:
	var cleared := _sim.wave != _start_wave
	var leaked: int = _sim.last_wave_result.escaped if cleared else _sim.wave_escaped
	var left := 0 if cleared else _sim.remaining
	_stops.text = str(_sim.kills-_initial_kills)
	_leaks.text = str(leaked)
	_gate.text = "%d / %d" % [_sim.hp,Siege.MAX_HP]
	_remaining.text = "%d raiders left" % left
	_bar.size.x = 196.0*left/maxi(1,_sim.wave_total)
	if not _running:
		_heading.text = "Clean hold" if cleared and leaked == 0 else "Gate held" if cleared else "Gate fell"
		_heading.add_theme_color_override("font_color",U.GREEN if cleared else U.RED)
		_status.text = "Practice complete"
		_status.add_theme_color_override("font_color",U.SOFT)
