extends RefCounted
## World-space shot presentation. Combat damage is resolved by the siege simulation.
const ATLAS := preload("res://art/fx/turret_salvos.png")
const Arsenal := preload("res://game/arsenal.gd")
const FLIGHT := [0.14, 0.19, 0.23, Arsenal.MORTAR_FLIGHT, 0.14, 0.24]
const IMPACT := [0.22, 0.26, 0.40, Arsenal.MORTAR_IMPACT, 0.28, 0.43]
const FLASH := [0.12, 0.16, 0.18, 0.24, 0.14, 0.21]
const SIZE := [45, 57, 57, 134, 54, 62]

static func paint(canvas: CanvasItem, event: Dictionary, age: float) -> void:
	if age < 0:
		return
	var kind := int(event.type)
	var origin: Vector2 = event.from
	var target: Vector2 = event.to
	var direction := origin.direction_to(target)
	if direction == Vector2.ZERO:
		direction = Vector2.RIGHT
	var muzzle := origin
	if event.primary:
		# A mortar's launch event already starts at its individual bore.
		if kind != 3:
			muzzle += direction * minf(11, origin.distance_to(target) * 0.65)
		if age < FLASH[kind]:
			_cel(canvas, muzzle, direction.angle(), kind*2, int(10 * age/FLASH[kind]), 25 if kind == 3 else 48)
	# Frost takes effect on discharge. Its first flash traces the full path,
	# then the existing shard and drifting crystals carry the afterimage.
	if kind == 2 and age < 0.075 and not muzzle.is_equal_approx(target):
		var fade := 1.0-age/0.075
		canvas.draw_dashed_line(muzzle,target,Color("#dcfff7",0.82*fade),1.5,4)
	var pulse_radius := float(event.get("pulse_radius",0.0))
	if kind == 2 and pulse_radius > 0 and age < 0.32:
		var t := age/0.32
		var rim := pulse_radius*(1.0-pow(1.0-t,3.0))
		canvas.draw_arc(target,rim,0,TAU,24,Color("#a6f9ff",1.0-t),1.5)
		for i in 6:
			var ray := Vector2.from_angle(i*TAU/6.0+event.id*0.3)
			canvas.draw_line(target+ray*rim*0.78,target+ray*rim,Color("#e1fff1",1.0-t),1.5)
	var flight: float = FLIGHT[kind]
	if age <= flight:
		_projectile(canvas, kind, muzzle, target, direction, clampf(age/flight, 0.0, 1.0), event.id, int(event.get("round_index",0)))
		if event.get("tracer",false):
			var t := clampf(age/flight,0.0,1.0)
			var head := muzzle.lerp(target,t)
			var trail := muzzle.lerp(target,maxf(0.0,t-0.55))
			canvas.draw_line(trail,head,Color("#e16e33b3"),4)
			canvas.draw_line(trail,head,Color("#ffe6a1"),1.5)
	if event.primary and event.get("bonus_shot",false) and age < 0.23:
		# The second discharge flips a gold chip out beside the ordinary muzzle flash.
		var t := age/0.23
		var chip := muzzle+direction*(3+8*t)+direction.orthogonal()*(4+6*sin(PI*t))
		var alpha := 1.0-smoothstep(.58,1.0,t)
		draw_chip(canvas,chip,alpha)
		var spark := (chip-direction*6).round()
		canvas.draw_rect(Rect2(spark,Vector2(2,1)),Color("#fff1ac",alpha))
	# Continuous beams spark on contact before their luminous path dies away.
	var arrival := 0.0 if kind == 2 else 0.025 if kind >= 4 else flight
	var impact_age := age - arrival
	if impact_age >= 0 and impact_age < IMPACT[kind]:
		var frame := mini(9, int(10 * impact_age/IMPACT[kind]))
		_cel(canvas, target, 0, kind*2+1, frame, SIZE[kind])


# Drawn in drum-local coordinates so the metal, individual bores and index mark turn together.
static func draw_mortar_drum(canvas: CanvasItem, rank: int, barrel: int, shot_age: float, clock: float, tint: Color) -> void:
	var rim: Color = [Color("#988b6b"),Color("#c9ae75"),Color("#e3b877"),Color("#8dc8b9"),Color("#efc675")][rank-1]
	var radius := 10.0 + rank * 1.6
	canvas.draw_circle(Vector2.ZERO, radius, Color("#222a2b")*tint, true, -1, false)
	canvas.draw_arc(Vector2.ZERO,radius-1.2,0,TAU,24,rim.darkened(0.38)*tint,1.6)
	canvas.draw_circle(Vector2.ZERO, radius-2.4, Color("#4d5550")*tint)
	canvas.draw_circle(Vector2.ZERO, radius-3.6, Color("#384340")*tint)
	# A long copper witness mark and short counterweights make indexing legible even with two symmetrical bores.
	canvas.draw_rect(Rect2(radius-4,-1.5,4.5,3),Color("#c87944")*tint)
	canvas.draw_rect(Rect2(radius-3.5,-1.5,3,1),Color("#ffe1a0")*tint)
	for spoke in 8:
		var direction := Vector2.from_angle((spoke+0.5)*TAU/8)
		var stud := (direction*(radius-2.7)).round()
		canvas.draw_rect(Rect2(stud-Vector2.ONE,Vector2(2,2)),Color("#22292b")*tint)
		canvas.draw_rect(Rect2(stud-Vector2.ONE,Vector2.ONE),rim*tint)
	for i in rank:
		var offset := Arsenal.mortar_bore_offset(rank,i)
		var bore := offset
		var chamber_size := 4.0 if rank > 1 else 5.4
		var fired := i == barrel and shot_age >= 0 and shot_age < 0.23
		if fired:
			bore -= offset.normalized()*1.8*sin(PI*shot_age/0.23)
		canvas.draw_circle(offset+Vector2(0,1),chamber_size+1.1,Color("#20282a")*tint)
		canvas.draw_circle(bore,chamber_size,rim.darkened(0.22)*tint)
		canvas.draw_arc(bore,chamber_size-0.5,PI*0.97,PI*1.7,6,rim.lightened(0.25)*tint,1.2)
		canvas.draw_circle(bore,chamber_size-1.3,Color("#413b38")*tint)
		canvas.draw_circle(bore+Vector2(0.2,0.25),chamber_size-2.1,Color("#151c22")*tint)
		if fired:
			var heat := 1.0-shot_age/0.23
			canvas.draw_circle(bore,chamber_size-1.6,Color(1,0.49,0.18,heat)*tint)
			canvas.draw_circle(bore,1.25,Color(1,0.91,0.6,heat)*tint)
	if rank > 1:
		canvas.draw_circle(Vector2.ZERO,2.25,Color("#202629")*tint)
		canvas.draw_rect(Rect2(-1.5,-1.5,2.5,2.5),rim*tint)
		canvas.draw_rect(Rect2(-1,-1,1,1),Color("#fff1bb",0.7+0.3*sin(clock*3.0))*tint)


static func draw_chip(canvas:CanvasItem, center:Vector2, alpha := 1.0) -> void:
	var p := center.round()
	canvas.draw_circle(p,4,Color("#443125",alpha))
	canvas.draw_circle(p,3,Color("#db9f43",alpha))
	canvas.draw_rect(Rect2(p+Vector2(-2,-2),Vector2(2,1)),Color("#fff0a5",alpha))
	canvas.draw_rect(Rect2(p+Vector2(1,2),Vector2(2,1)),Color("#fff0a5",alpha))
	canvas.draw_rect(Rect2(p-Vector2.ONE,Vector2(2,2)),Color("#97612d",alpha))


static func _projectile(c:CanvasItem, kind:int, start:Vector2, finish:Vector2, forward:Vector2, t:float, id:int, round_index:int = 0) -> void:
	var side := forward.orthogonal()
	var head := start.lerp(finish,t).round()
	var tail := start.lerp(finish,maxf(0,t-0.22)).round()
	match kind:
		0: # Copper needle and two short tracer segments.
			c.draw_line(tail,head,Color("#fca85b88"),3)
			c.draw_line((head-forward*4).round(),head,Color("#fff6cf"),2)
			c.draw_rect(Rect2(head, Vector2(2,2)),Color("#fffdf1"))
		1: # A steel-headed quarrel with a wooden shaft and feather fletching.
			c.draw_line(head-forward*13,head,Color("#3b3034"),4)
			c.draw_line(head-forward*12,head,Color("#eabd81"),2)
			c.draw_colored_polygon(PackedVector2Array([head+forward*2,head-forward*4+side*3,head-forward*4-side*3]),Color("#dae8d7"))
			for wing in [-1,1]:
				c.draw_line(head-forward*8,head-forward*13+side*wing*3,Color("#d68861"),2)
		2: # Tumbling cyan shards in the wake of a faceted ice lance.
			for i in 3:
				var u := maxf(0,t-0.06*(i+1))
				var dust := start.lerp(finish,u)+side*sin(id+i+8*t)*(i+1)
				c.draw_rect(Rect2(dust.round(),Vector2(2,2)),Color("#aaf6ea"))
			var spine := head-forward*4
			c.draw_colored_polygon(PackedVector2Array([head+forward*4,spine+side*3,spine-forward*6,spine-side*3]),Color("#4db9cf"))
			c.draw_colored_polygon(PackedVector2Array([head+forward*4,spine+side*3,spine-forward*6]),Color("#daffff"))
		3: # Shell and fuse follow a high arc over a moving ground shadow.
			var side_arc := [0.0,-12.0,12.0,-20.0,20.0]
			var arc := Vector2.UP*(19+round_index*2) + side*float(side_arc[round_index])
			var shell := head + arc*(4*t*(1-t))
			c.draw_circle(head,2+t,Color("#30332c88"))
			for i in 3:
				var u := maxf(0,t-0.04*(i+1))
				var smoke := start.lerp(finish,u)+arc*(4*u*(1-u))
				c.draw_circle(smoke.round(),2.5-i*.5,Color("#b9a59799"))
			c.draw_circle(shell,4,Color("#302e32"))
			c.draw_circle(shell-Vector2(1,1),2.5,Color("#8a7770"))
			c.draw_rect(Rect2(shell-Vector2(2,4),Vector2(2,2)),Color("#ffd698"))
		4: # A jagged main arc, a thinner core, and a short fork.
			var points := PackedVector2Array([start])
			for i in range(1,6):
				var u := i/6.0
				var offset := sin(id*0.73+i*17.1+floor(t*4))*sin(u*PI)*minf(7,start.distance_to(finish)*0.12)
				points.append((start.lerp(finish,u)+side*offset).round())
			points.append(finish)
			c.draw_polyline(points,Color("#9a56e48a"),5)
			c.draw_polyline(points,Color("#f5dcff"),1.6)
			c.draw_line(points[3],points[3]+forward*3+side*7,Color("#d4a9fa"),1)
		5: # A bright axial beam with gold shoulders, contracting to a thread.
			var strength := 1.0-t
			c.draw_line(start,finish,Color(1,.63,.2,.26*strength),3+6*strength)
			c.draw_line(start,finish,Color("#f4b64c"),1+3*strength)
			c.draw_line(start,finish,Color("#fff5c5"),1.5)
			var flare := start.lerp(finish,t)
			c.draw_line(flare-side*4*strength,flare+side*4*strength,Color("#fff2b2"),2)


static func _cel(canvas:CanvasItem, center:Vector2, angle:float, row:int, frame:int, width:float) -> void:
	var right := Vector2.from_angle(angle)*width*0.5
	var down := right.rotated(PI/2)
	var corners := PackedVector2Array([center-right-down,center+right-down,center+right+down,center-right+down])
	var cell := Vector2(0.1,1.0/12.0)
	var uv := Vector2(frame,row)*cell
	var coords := PackedVector2Array([uv, uv+Vector2(cell.x,0), uv+cell, uv+Vector2(0,cell.y)])
	canvas.draw_colored_polygon(corners, Color.WHITE, coords, ATLAS)
