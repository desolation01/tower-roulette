extends RefCounted
## World-space shot presentation. Combat damage is resolved by the siege simulation.
const ATLAS := preload("res://art/fx/turret_salvos.png")
const Arsenal := preload("res://game/arsenal.gd")
const FLIGHT := [0.14, 0.19, 0.23, Arsenal.MORTAR_FLIGHT, 0.14, 0.24]
const IMPACT := [0.22, 0.26, 0.40, Arsenal.MORTAR_IMPACT, 0.28, 0.43]
const FLASH := [0.12, 0.16, 0.18, 0.24, 0.14, 0.21]
const SIZE := [45, 57, 57, 134, 54, 62]

## Bit n is set when paint's layer n draws anything for this event at this age: the flash,
## then the path and projectile, then the impact. Callers sort shots into layers with it.
static func live_layers(event: Dictionary, age: float) -> int:
	if age < 0:
		return 0
	var kind := int(event.type)
	var bits := 0
	if age < FLASH[kind] and event.primary:
		bits |= 1
	# After flight only a frost pulse (to 0.32 s) or a bonus chip (to 0.23 s) still draws.
	if age <= FLIGHT[kind] or (kind == 2 and age < 0.32) or (age < 0.23 and event.get("bonus_shot", false)):
		bits |= 2
	var start := 0.0 if kind == 2 else 0.025 if kind >= 4 else float(FLIGHT[kind])
	if age >= start and age < start + IMPACT[kind]:
		bits |= 4
	return bits


## Layer 0 paints only the muzzle flash, 1 the path and projectile, 2 the impact, -1 all three.
## Painting every shot's flashes, then bodies, then impacts lets the atlas cels batch.
## Callers pass only layers that live_layers allows for this age.
static func paint(canvas: CanvasItem, event: Dictionary, age: float, layer := -1) -> void:
	if age < 0:
		return
	var kind := int(event.type)
	# Impacts need only the target, so they skip the muzzle work below.
	if layer == 2:
		var blast_age := age - (0.0 if kind == 2 else 0.025 if kind >= 4 else float(FLIGHT[kind]))
		if blast_age >= 0 and blast_age < IMPACT[kind]:
			_cel(canvas, event.to, 0, kind*2+1, mini(9, int(10 * blast_age/IMPACT[kind])), SIZE[kind])
		return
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
		if layer <= 0 and age < FLASH[kind]:
			_cel(canvas, muzzle, direction.angle(), kind*2, int(10 * age/FLASH[kind]), 25 if kind == 3 else 48)
	if layer == 0:
		return
	var flight: float = FLIGHT[kind]
	# Continuous beams spark on contact before their luminous path dies away.
	var arrival := 0.0 if kind == 2 else 0.025 if kind >= 4 else flight
	var impact_age := age - arrival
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
		box(canvas,Rect2(spark,Vector2(2,1)),Color("#fff1ac",alpha))
	if layer < 0 and impact_age >= 0 and impact_age < IMPACT[kind]:
		var frame := mini(9, int(10 * impact_age/IMPACT[kind]))
		_cel(canvas, target, 0, kind*2+1, frame, SIZE[kind])


# Drawn in drum-local coordinates so the metal, individual bores and index mark turn together.
static func draw_mortar_drum(canvas: CanvasItem, rank: int, barrel: int, shot_age: float, clock: float, tint: Color) -> void:
	var fired := barrel if barrel < rank and shot_age >= 0 and shot_age < 0.23 else -1
	if tint == Color.WHITE and fired < 0:
		# An idle drum is one atlas cel, so it batches with the turret sprites around it.
		canvas.draw_texture_rect_region(atlas, Rect2(-DRUM_HALF, -DRUM_HALF, DRUM_HALF*2, DRUM_HALF*2), drum_cel(rank))
	elif tint == Color.WHITE:
		# A recoiling drum is all baked meshes: the recoiling barrel and its fading heat move by transform.
		var baked := _baked_drum(rank, fired)
		if baked[0] != null:
			canvas.draw_mesh(baked[0], null)
		var offset := Arsenal.mortar_bore_offset(rank, fired)
		var bore := Transform2D(0.0, offset - offset.normalized()*1.8*sin(PI*shot_age/0.23))
		canvas.draw_mesh(baked[2], null, bore)
		canvas.draw_mesh(baked[3], null, bore, Color(1, 1, 1, 1.0-shot_age/0.23))
		if baked[1] != null:
			canvas.draw_mesh(baked[1], null)
	else:
		_drum_base(canvas, rank, tint)
		for i in rank:
			_drum_bore(canvas, rank, i, barrel, shot_age, tint)
		_drum_hub(canvas, rank, tint)
	if rank > 1:
		canvas.draw_texture_rect_region(atlas,Rect2(-1,-1,1,1),WHITE,Color(HUB_LIGHT,0.7+0.3*sin(clock*3.0))*tint)


const HUB_LIGHT := Color("#fff1bb")
static var _drum_meshes := {}

## Meshes drawn before and after the recoiling barrel (its shadow stays put in the first), then the barrel
## and its heat glow around the origin. Barrel -1 bakes the whole idle drum.
static func _baked_drum(rank: int, fired: int) -> Array:
	var key := Vector2i(rank, fired)
	if not _drum_meshes.has(key):
		var before := MeshRecorder.new()
		var after := before
		var body := MeshRecorder.new()
		var heat := MeshRecorder.new()
		_drum_base(before, rank, Color.WHITE)
		for i in rank:
			if i == fired:
				_bore_shadow(before, rank, Arsenal.mortar_bore_offset(rank, i), Color.WHITE)
				_bore_body(body, rank, Vector2.ZERO, Color.WHITE)
				_bore_heat(heat, rank, Vector2.ZERO, Color.WHITE)
				after = MeshRecorder.new()
			else:
				_drum_bore(after, rank, i, -1, 0.0, Color.WHITE)
		_drum_hub(after, rank, Color.WHITE)
		_drum_meshes[key] = [before.bake(), after.bake() if after != before else null, body.bake(), heat.bake()]
	return _drum_meshes[key]


static func _drum_rim(rank: int) -> Color:
	return [Color("#988b6b"),Color("#c9ae75"),Color("#e3b877"),Color("#8dc8b9"),Color("#efc675")][rank-1]


static func _drum_base(canvas: Object, rank: int, tint: Color) -> void:
	var rim := _drum_rim(rank)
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


static func _drum_bore(canvas: Object, rank: int, i: int, barrel: int, shot_age: float, tint: Color) -> void:
	var offset := Arsenal.mortar_bore_offset(rank,i)
	var bore := offset
	var fired := i == barrel and shot_age >= 0 and shot_age < 0.23
	if fired:
		bore -= offset.normalized()*1.8*sin(PI*shot_age/0.23)
	_bore_shadow(canvas, rank, offset, tint)
	_bore_body(canvas, rank, bore, tint)
	if fired:
		_bore_heat(canvas, rank, bore, Color(1,1,1,1.0-shot_age/0.23)*tint)


static func _chamber_size(rank: int) -> float:
	return 4.0 if rank > 1 else 5.4

static func _bore_shadow(canvas: Object, rank: int, offset: Vector2, tint: Color) -> void:
	canvas.draw_circle(offset+Vector2(0,1),_chamber_size(rank)+1.1,Color("#20282a")*tint)

static func _bore_body(canvas: Object, rank: int, bore: Vector2, tint: Color) -> void:
	var rim := _drum_rim(rank)
	var chamber_size := _chamber_size(rank)
	canvas.draw_circle(bore,chamber_size,rim.darkened(0.22)*tint)
	canvas.draw_arc(bore,chamber_size-0.5,PI*0.97,PI*1.7,6,rim.lightened(0.25)*tint,1.2)
	canvas.draw_circle(bore,chamber_size-1.3,Color("#413b38")*tint)
	canvas.draw_circle(bore+Vector2(0.2,0.25),chamber_size-2.1,Color("#151c22")*tint)

## The fading glow of a bore that just fired. Its strength is glow's alpha.
static func _bore_heat(canvas: Object, rank: int, bore: Vector2, glow: Color) -> void:
	canvas.draw_circle(bore,_chamber_size(rank)-1.6,Color(1,0.49,0.18)*glow)
	canvas.draw_circle(bore,1.25,Color(1,0.91,0.6)*glow)


static func _drum_hub(canvas: Object, rank: int, tint: Color) -> void:
	if rank > 1:
		canvas.draw_circle(Vector2.ZERO,2.25,Color("#202629")*tint)
		canvas.draw_rect(Rect2(-1.5,-1.5,2.5,2.5),_drum_rim(rank)*tint)


## Stands in for a CanvasItem while static art is drawn once, then bakes those calls into one colored mesh.
class MeshRecorder:
	var points := PackedVector2Array()
	var colors := PackedColorArray()

	## The same calls as analytic shapes, for rasterize.
	var shapes := []

	func draw_circle(center: Vector2, radius: float, color: Color, _filled := true, _width := -1.0, _antialiased := false) -> void:
		shapes.append(["circle", center, radius, color])
		# The canvas server tessellates circles with 64 segments.
		var previous := center + Vector2(radius, 0)
		for i in range(1, 65):
			var next := center + Vector2.from_angle(TAU * i / 64.0) * radius
			_triangle(center, previous, next, color)
			previous = next

	func draw_arc(center: Vector2, radius: float, start: float, finish: float, count: int, color: Color, width := -1.0, _antialiased := false) -> void:
		var half := maxf(width, 1.0) * 0.5
		shapes.append(["arc", center, radius, start, finish, half, color])
		for i in count - 1:
			var a := Vector2.from_angle(lerpf(start, finish, float(i) / (count - 1)))
			var b := Vector2.from_angle(lerpf(start, finish, float(i + 1) / (count - 1)))
			_quad(center + a*(radius-half), center + a*(radius+half), center + b*(radius+half), center + b*(radius-half), color)

	func draw_rect(rect: Rect2, color: Color) -> void:
		shapes.append(["rect", rect, color])
		_quad(rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y), color)

	func _quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, color: Color) -> void:
		_triangle(a, b, c, color)
		_triangle(a, c, d, color)

	func _triangle(a: Vector2, b: Vector2, c: Vector2, color: Color) -> void:
		points.append(a)
		points.append(b)
		points.append(c)
		for i in 3:
			colors.append(color)

	func bake() -> ArrayMesh:
		if points.is_empty():
			return null
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_COLOR] = colors
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return mesh


## The battlefield's sprite atlas, set before painting. Small round art drawn from it batches with the units.
static var atlas: Texture2D
const SPRITE_SCALE := 4
const WHITE := Rect2(773, 21, 2, 2)
const DISC := Rect2(772, 130, 64, 64)
const SHELL := Rect2(840, 130, 32, 32)
const CHIP := Rect2(876, 130, 32, 32)
## Idle mortar drums of ranks 1-5, one 38 px cell each, stacked below the slow badge.
const DRUM_HALF := 19.0

static func drum_cel(rank: int) -> Rect2:
	return Rect2(772, 240 + (rank-1)*DRUM_HALF*2*SPRITE_SCALE, DRUM_HALF*2*SPRITE_SCALE, DRUM_HALF*2*SPRITE_SCALE)
const CHIP_ART := [
	["circle", Vector2.ZERO, 4.0, Color("#443125")], ["circle", Vector2.ZERO, 3.0, Color("#db9f43")],
	["rect", Rect2(-2, -2, 2, 1), Color("#fff0a5")], ["rect", Rect2(1, 2, 2, 1), Color("#fff0a5")],
	["rect", Rect2(-1, -1, 2, 2), Color("#97612d")],
]
const SHELL_ART := [
	["circle", Vector2.ZERO, 4.0, Color("#302e32")], ["circle", -Vector2.ONE, 2.5, Color("#8a7770")],
	["rect", Rect2(-2, -4, 2, 2), Color("#ffd698")],
]

## Bakes the round art this script draws into the battlefield's atlas.
static func bake_sprites(image: Image) -> void:
	rasterize(image, Rect2i(DISC), Vector2(-8, -8), [["circle", Vector2.ZERO, 8.0, Color.WHITE]])
	rasterize(image, Rect2i(SHELL), Vector2(-4, -4), SHELL_ART)
	rasterize(image, Rect2i(CHIP), Vector2(-4, -4), CHIP_ART)
	for rank in range(1, 6):
		var drum := MeshRecorder.new()
		_drum_base(drum, rank, Color.WHITE)
		for i in rank:
			_drum_bore(drum, rank, i, -1, 0.0, Color.WHITE)
		_drum_hub(drum, rank, Color.WHITE)
		rasterize(image, Rect2i(drum_cel(rank)), -Vector2.ONE*DRUM_HALF, drum.shapes)

## Paints circle, arc, rect and width-1 line shapes into an atlas region at SPRITE_SCALE texels per map pixel.
## Each texel tests its centre, as the GPU tests pixel centres, and later shapes blend over earlier ones.
## Each shape visits only the texels of its bounding box, so detailed art bakes quickly.
static func rasterize(image: Image, region: Rect2i, origin: Vector2, shapes: Array) -> void:
	image.fill_rect(region, Color(0, 0, 0, 0))
	for shape: Array in shapes:
		var bounds: Rect2
		match shape[0]:
			"circle":
				bounds = Rect2(shape[1], Vector2.ZERO).grow(shape[2])
			"arc":
				bounds = Rect2(shape[1], Vector2.ZERO).grow(shape[2] + shape[5])
			"rect":
				bounds = shape[1]
			"line":
				bounds = Rect2(shape[1], Vector2.ZERO).expand(shape[2]).grow(0.5)
		var first := Vector2i(((bounds.position - origin) * SPRITE_SCALE).floor()).max(Vector2i.ZERO)
		var last := Vector2i(((bounds.end - origin) * SPRITE_SCALE).ceil()).min(region.size)
		for y in range(first.y, last.y):
			for x in range(first.x, last.x):
				var p := origin + (Vector2(x, y) + Vector2(0.5, 0.5)) / SPRITE_SCALE
				var inside := false
				match shape[0]:
					"circle":
						inside = p.distance_to(shape[1]) <= shape[2]
					"arc":
						var offset: Vector2 = p - shape[1]
						inside = absf(offset.length() - shape[2]) <= shape[5] and fposmod(offset.angle() - shape[3], TAU) <= shape[4] - shape[3]
					"rect":
						inside = Rect2(shape[1]).has_point(p)
					"line":
						var a: Vector2 = shape[1]
						var axis: Vector2 = (Vector2(shape[2]) - a).normalized()
						var along := (p - a).dot(axis)
						inside = along >= 0.0 and along <= a.distance_to(shape[2]) and absf((p - a).cross(axis)) <= 0.5
				if inside:
					var texel := region.position + Vector2i(x, y)
					image.set_pixelv(texel, image.get_pixelv(texel).blend(shape[-1]))


static func draw_chip(canvas:CanvasItem, center:Vector2, alpha := 1.0) -> void:
	var at := Rect2(center.round() - Vector2(4, 4), Vector2(8, 8))
	if alpha >= 1.0:
		canvas.draw_texture_rect_region(atlas, at, CHIP)
		return
	# Fading layers blend one by one, so a fading chip keeps its separate shapes.
	canvas.draw_mesh(_baked("chip", func(c: MeshRecorder) -> void:
		for shape: Array in CHIP_ART:
			if shape[0] == "circle":
				c.draw_circle(shape[1], shape[2], shape[3])
			else:
				c.draw_rect(shape[1], shape[2])
	), null, Transform2D(0.0, center.round()), Color(1,1,1,alpha))


static var _meshes := {}

## Shared static art. Each draw_circle or polyline would otherwise build a new polygon buffer every frame.
static func _baked(key: Variant, paint: Callable) -> ArrayMesh:
	if not _meshes.has(key):
		var recorder := MeshRecorder.new()
		paint.call(recorder)
		_meshes[key] = recorder.bake()
	return _meshes[key]


## Same as draw_circle, from one shared 64-segment disc.
## Untextured rects and triangles as 4-point primitives, the command draw_line uses for its quads,
## so lines, rects and triangles of consecutive shots share one batch. A triangle repeats its last point.
static func box(canvas: CanvasItem, rect: Rect2, color: Color) -> void:
	canvas.draw_primitive(PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]), [color], [])

static func tri(canvas: CanvasItem, a: Vector2, b: Vector2, c: Vector2, color: Color) -> void:
	canvas.draw_primitive(PackedVector2Array([a, b, c, c]), [color], [])


## draw_polyline's open, non-antialiased strip, emitted as one 4-point primitive per segment so it
## batches with lines instead of building a polygon. Joint offsets follow the canvas server's polyline code.
## Each stroke (colors[k] at widths[k]) is painted in turn over joints computed once.
static func polyline(canvas: CanvasItem, points: PackedVector2Array, colors: Array, widths: Array) -> void:
	var count := points.size()
	if count < 2:
		return
	var first := Vector2.ZERO
	for i in range(1, count):
		first = (points[i] - points[i - 1]).normalized()
		if not first.is_zero_approx():
			break
	var last := Vector2.ZERO
	for i in range(count - 1, 0, -1):
		last = (points[i] - points[i - 1]).normalized()
		if not last.is_zero_approx():
			break
	var offsets := PackedVector2Array([first.orthogonal()])
	var previous := (points[1] - points[0]).normalized()
	for i in range(1, count):
		var direction := previous if i == count - 1 else (points[i + 1] - points[i]).normalized()
		if i < count - 1 and direction.is_zero_approx():
			direction = previous
		offsets.append(last.orthogonal() if i == count - 1 else _joint_offset(direction, previous))
		previous = direction
	for stroke in colors.size():
		var half: float = widths[stroke] * 0.5
		var color := [colors[stroke]]
		for i in range(1, count):
			var a := offsets[i - 1] * half
			var b := offsets[i] * half
			canvas.draw_primitive(PackedVector2Array([points[i - 1] + a, points[i] + b, points[i] - b, points[i - 1] - a]), color, [])


static func _joint_offset(direction: Vector2, previous: Vector2) -> Vector2:
	var bisector := (previous * direction.length() - direction * previous.length()).normalized()
	# Both are unit length or zero here, so this is sin(atan2(cross, dot)).
	var sine := bisector.cross(previous)
	var length := 1.0
	if not is_zero_approx(sine) and not direction.is_equal_approx(previous):
		length = clampf(1.0 / sine, -3.0, 3.0)
	else:
		bisector = direction.orthogonal()
	if bisector.is_zero_approx():
		bisector = direction.orthogonal()
	return bisector * length


static func disc(canvas: CanvasItem, center: Vector2, radius: float, color: Color) -> void:
	canvas.draw_texture_rect_region(atlas, Rect2(center - Vector2(radius, radius), Vector2(radius, radius) * 2.0), DISC, color)


## Same as a full-turn draw_arc outline. Rings are cached per size so the stroke width never scales.
static func ring(canvas: CanvasItem, center: Vector2, radius: float, points: int, color: Color, width: float) -> void:
	var mesh := _baked(Vector3(radius, points, width), func(c: MeshRecorder) -> void: c.draw_arc(Vector2.ZERO, radius, 0, TAU, points, Color.WHITE, width))
	canvas.draw_mesh(mesh, null, Transform2D(0.0, center), color)


static func _projectile(c:CanvasItem, kind:int, start:Vector2, finish:Vector2, forward:Vector2, t:float, id:int, round_index:int = 0) -> void:
	var side := forward.orthogonal()
	var head := start.lerp(finish,t).round()
	var tail := start.lerp(finish,maxf(0,t-0.22)).round()
	match kind:
		0: # Copper needle and two short tracer segments.
			c.draw_line(tail,head,Color("#fca85b88"),3)
			c.draw_line((head-forward*4).round(),head,Color("#fff6cf"),2)
			box(c,Rect2(head, Vector2(2,2)),Color("#fffdf1"))
		1: # A steel-headed quarrel with a wooden shaft and feather fletching.
			c.draw_line(head-forward*13,head,Color("#3b3034"),4)
			c.draw_line(head-forward*12,head,Color("#eabd81"),2)
			tri(c,head+forward*2,head-forward*4+side*3,head-forward*4-side*3,Color("#dae8d7"))
			for wing in [-1,1]:
				c.draw_line(head-forward*8,head-forward*13+side*wing*3,Color("#d68861"),2)
		2: # Tumbling cyan shards in the wake of a faceted ice lance.
			for i in 3:
				var u := maxf(0,t-0.06*(i+1))
				var dust := start.lerp(finish,u)+side*sin(id+i+8*t)*(i+1)
				box(c,Rect2(dust.round(),Vector2(2,2)),Color("#aaf6ea"))
			var spine := head-forward*4
			c.draw_primitive(PackedVector2Array([head+forward*4,spine+side*3,spine-forward*6,spine-side*3]),[Color("#4db9cf")],[])
			tri(c,head+forward*4,spine+side*3,spine-forward*6,Color("#daffff"))
		3: # Shell and fuse follow a high arc over a moving ground shadow.
			var side_arc := [0.0,-12.0,12.0,-20.0,20.0]
			var arc := Vector2.UP*(19+round_index*2) + side*float(side_arc[round_index])
			var shell := head + arc*(4*t*(1-t))
			disc(c,head,2+t,Color("#30332c88"))
			for i in 3:
				var u := maxf(0,t-0.04*(i+1))
				var smoke := start.lerp(finish,u)+arc*(4*u*(1-u))
				disc(c,smoke.round(),2.5-i*.5,Color("#b9a59799"))
			c.draw_texture_rect_region(atlas, Rect2(shell - Vector2(4, 4), Vector2(8, 8)), SHELL)
		4: # A jagged main arc, a thinner core, and a short fork.
			var points := PackedVector2Array([start])
			for i in range(1,6):
				var u := i/6.0
				var offset := sin(id*0.73+i*17.1+floor(t*4))*sin(u*PI)*minf(7,start.distance_to(finish)*0.12)
				points.append((start.lerp(finish,u)+side*offset).round())
			points.append(finish)
			polyline(c,points,[Color("#9a56e48a"),Color("#f5dcff")],[5.0,1.6])
			c.draw_line(points[3],points[3]+forward*3+side*7,Color("#d4a9fa"),1)
		5: # A bright axial beam with gold shoulders, contracting to a thread.
			var strength := 1.0-t
			c.draw_line(start,finish,Color(1,.63,.2,.26*strength),3+6*strength)
			c.draw_line(start,finish,Color("#f4b64c"),1+3*strength)
			c.draw_line(start,finish,Color("#fff5c5"),1.5)
			var flare := start.lerp(finish,t)
			c.draw_line(flare-side*4*strength,flare+side*4*strength,Color("#fff2b2"),2)



## The battlefield's world transform, set before painting, so rotated cels stay batched texture rects.
static var world := Transform2D.IDENTITY

static var _cell_size := ATLAS.get_size() / Vector2(10, 12)

static func _cel(canvas:CanvasItem, center:Vector2, angle:float, row:int, frame:int, width:float) -> void:
	var source := Rect2(Vector2(frame, row) * _cell_size, _cell_size)
	if angle == 0.0:
		canvas.draw_texture_rect_region(ATLAS, Rect2(center - Vector2.ONE*width*0.5, Vector2.ONE*width), source)
		return
	canvas.draw_set_transform_matrix(world * Transform2D(angle, center))
	canvas.draw_texture_rect_region(ATLAS, Rect2(Vector2.ONE*-width*0.5, Vector2.ONE*width), source)
	canvas.draw_set_transform_matrix(world)
