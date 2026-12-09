extends RefCounted
## Both wheel views sample the same ball path. Radius and bead size are in the caller's local pixels.
const Siege := preload("res://game/siege.gd")
const LABEL_ORBIT := 0.885
const GOLD := Color("#f5bd64")
const CREAM := Color("#fff4d4")
const JADE := Color("#91dfcb")

static func pocket_color(index: int) -> Color:
	return Color("#2f7559") if index == 0 else Color("#9e4d40") if index%2 == 1 else Color("#242d29")

static func draw_pocket(canvas: CanvasItem, center: Vector2, angle: float, inner: float, outer: float, index: int) -> void:
	var left := Vector2.from_angle(angle - PI/37)
	var right := Vector2.from_angle(angle + PI/37)
	var corners := PackedVector2Array([center+left*outer, center+right*outer, center+right*inner, center+left*inner])
	# A convex quad as a primitive batches with the 4-point line quads, so the whole rim is one draw call.
	canvas.draw_primitive(corners,[pocket_color(index)],[])
	canvas.draw_line(corners[0],corners[3],Color("#aa9169"),1)


## Draw the labels in screen-facing coordinates after painting the complete rim.
static func draw_numbers(canvas: CanvasItem, center: Vector2, radius: float, rim: float) -> void:
	var font := ThemeDB.fallback_font
	var px := clampi(floori(radius*0.095),5,16)
	var baseline := (font.get_ascent(px)-font.get_descent(px))*0.5
	# Outline glyphs sit in their own font texture: all outlines, then all fills, keeps each pass one batch.
	for pass_index in 2:
		for i in Siege.Roulette.ORDER.size():
			var angle := -PI/2 + TAU*i/37 + rim
			var point := (center+Vector2.from_angle(angle)*radius*LABEL_ORBIT).round()
			var origin := point+Vector2(-16,roundf(baseline))
			var number := str(Siege.Roulette.ORDER[i])
			if pass_index == 0:
				canvas.draw_string_outline(font,origin,number,HORIZONTAL_ALIGNMENT_CENTER,32,px,2,Color("#181410"))
			else:
				canvas.draw_string(font,origin,number,HORIZONTAL_ALIGNMENT_CENTER,32,px,Color.WHITE)

static func _lift(progress: float) -> float:
	# Two progressively smaller hops as the ball leaves the outer rail.
	var drop := clampf((progress - 0.68) / 0.24, 0.0, 1.0)
	return absf(sin(drop * TAU)) * (1.0 - drop)

static func _position(model: Siege, center: Vector2, wheel_radius: float, seat: float, progress: float) -> Vector2:
	var rail := smoothstep(0.07, 0.18, progress) * (1.0 - smoothstep(0.60, 0.84, progress))
	var orbit := lerpf(seat, 0.98, rail) + 0.05 * _lift(progress)
	return center + Vector2.from_angle(model.spin_angle(progress)) * wheel_radius * orbit

static func draw_ball(canvas: CanvasItem, model: Siege, center: Vector2, wheel_radius: float, seat: float, bead: float) -> void:
	var angle := -PI / 2.0
	if model.pocket >= 0:
		angle += model.Roulette.ORDER.find(model.pocket) * TAU / 37.0
	var ball := center + Vector2.from_angle(angle) * wheel_radius * seat
	if model.spin_active:
		var p := model.spin_progress()
		ball = _position(model, center, wheel_radius, seat, p)
		var last := _position(model, center, wheel_radius, seat, maxf(0, p - 0.021))
		for i in range(1, 8):
			var strength := i / 7.0
			var at := _position(model, center, wheel_radius, seat, maxf(0, p - (7-i)*0.003))
			if last.distance_squared_to(at) > 0.5:
				var width := maxf(1.0,bead*(0.4 + 1.05*strength))
				canvas.draw_line(last,at,Color(Color("#203c37"),strength),width+2)
				canvas.draw_line(last,at,Color(JADE.lerp(CREAM,strength*strength),0.22+0.76*strength),width)
			last = at
		# Gold brackets close around the ball only after it has reached the final pocket.
		if p > 0.95:
			var lock_in := smoothstep(0.95, 0.985, p)
			var facing := (ball-center).angle()
			var gap := lerpf(0.19, PI/37.0, lock_in)
			for side in [-1,1]:
				var ray := Vector2.from_angle(facing+side*gap)
				canvas.draw_line(center+ray*wheel_radius*0.8, center+ray*wheel_radius*0.98, Color(CREAM,lock_in),maxf(1,bead*0.55))
		bead *= 1.0 + 0.38 * _lift(p)
	ball = ball.round()
	canvas.draw_circle(ball + Vector2(1, 2), bead + 1, Color("#503d31"))
	canvas.draw_circle(ball, bead, CREAM)
	canvas.draw_circle(ball - Vector2.ONE * bead * 0.28, maxf(1, bead * 0.45), Color.WHITE)

static func draw_rotor(canvas: CanvasItem, center: Vector2, radius: float, travel: float, energy: float) -> void:
	# Engraved crescents travel in the opposite direction to the ball.
	for i in 6:
		var a := i * TAU / 6.0 - travel * 0.43
		var tip := a + 0.12 + 0.39*energy
		canvas.draw_arc(center, radius, a, tip, 10, Color(GOLD, 0.35 + 0.5*energy), maxf(1, radius*0.032))
		canvas.draw_circle(center + Vector2.from_angle(a)*radius, maxf(1, radius*0.025), CREAM)
