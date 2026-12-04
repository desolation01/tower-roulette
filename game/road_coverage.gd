extends RefCounted

const Siege := preload("res://game/siege.gd")

var segments: Array[PackedVector2Array] = []
var description := ""
var has_road := false
var _center := Vector2.INF
var _radius := -1.0
var _frontier := -1

func update(model: Siege, center: Vector2, radius: float) -> void:
	if center == _center and radius == _radius and model.frontier == _frontier:
		return
	_center = center
	_radius = radius
	_frontier = model.frontier
	segments.assign([Siege.covered_segments(center,radius,model.west_road), Siege.covered_segments(center,radius,model.east_road)])
	var lengths := PackedStringArray()
	for lane in segments.size():
		var edges := segments[lane]
		if edges.is_empty():
			continue
		var distance := 0.0
		for i in range(0,edges.size(),2):
			distance += edges[i].distance_to(edges[i+1])
		var road := "West" if lane == 0 else "East"
		lengths.append("%s %d px" % [road, maxi(1,roundi(distance))])
	has_road = not lengths.is_empty()
	description = "In range   ·   " + "   ·   ".join(lengths) if has_road else "No open road in range"

func draw_on(canvas: CanvasItem, west: Color, east: Color) -> void:
	for edges in segments:
		if not edges.is_empty():
			canvas.draw_multiline(edges,Color("#333833cc"),6)
	for lane in segments.size():
		if not segments[lane].is_empty():
			# The east and west roads share their final approach. Both colors stay visible.
			canvas.draw_multiline(segments[lane],west if lane == 0 else east,4 if lane == 0 else 2)
