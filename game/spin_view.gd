extends Control
## Enlarged wheel view while a ticket is in play.
const Roulette := preload("res://game/roulette.gd")
const Siege := preload("res://game/siege.gd")
const WheelFX := preload("res://game/wheel_fx.gd")
const U := preload("res://game/ui_kit.gd")
var thumbnail := false
var model: Siege
var payouts := PackedInt64Array()
var ticket_stake := 0
var covered := PackedByteArray()

func mark_ticket(ticket: Array) -> void:
	payouts = Roulette.ticket_returns(ticket)
	ticket_stake = Roulette.total(ticket)
	covered.resize(payouts.size())
	for pocket in payouts.size():
		covered[pocket] = int(payouts[pocket] > 0)
	queue_redraw()

func _draw() -> void:
	if model == null:
		return
	var center := size * 0.5
	var radius := minf(size.x, size.y) * 0.48
	draw_circle(center, radius + 3, Color("#e1b978"))
	draw_circle(center, radius, Color("#443a34"))
	var rim := model.rim_angle()
	for i in Roulette.ORDER.size():
		var a := -PI/2 + i*TAU/37 + rim
		WheelFX.draw_pocket(self,center,a,radius*0.66,radius*0.96,i)
		if not covered.is_empty() and covered[Roulette.ORDER[i]]:
			var net := payouts[Roulette.ORDER[i]] - ticket_stake
			var orbit := radius*0.65
			if net > 0:
				draw_arc(center,orbit,a-PI/44,a+PI/44,3,U.GREEN,3)
			elif net == 0:
				for angle_offset in [-0.032,0.032]:
					draw_circle(center+Vector2.from_angle(a+angle_offset)*orbit,2,U.GOLD)
			else:
				draw_circle(center+Vector2.from_angle(a)*orbit,2,U.RED)
	draw_circle(center, radius*0.64, Color("#2c4136"))
	draw_arc(center,radius*0.63,0,TAU,100,Color("#8c7956"),2)
	var p := model.spin_progress() if model.spin_active else 0.0
	var travel := model.spin_angle(p) - model.spin_origin if model.spin_active else 0.0
	var energy := smoothstep(0.065,0.22,p) * (1.0-smoothstep(0.46,0.9,p))
	for ring in [0.37, 0.62]:
		draw_arc(center,radius*ring,0,TAU,96,Color("#786f50"),1)
	for i in 24:
		var bearing := Vector2.from_angle(i*TAU/24 - travel*0.15)
		draw_line(center+bearing*(radius*.63),center+bearing*(radius*.70),Color("#9e895f"),2)
		if i % 3 == 0:
			draw_circle(center+bearing*(radius*.51),maxf(1, radius*.02),Color("#c5a267"))
	WheelFX.draw_rotor(self,center,radius*0.56,travel,energy)
	var arm := radius * (0.16 + energy*0.1)
	for i in 4:
		var axis := Vector2.from_angle(i*PI/2 - travel*0.43)
		draw_line(center+axis*radius*.06,center+axis*arm,Color("#bf9a62"),maxf(1,radius*.028))
		draw_circle(center+axis*arm,maxf(1,radius*.03),Color("#e5bf83"))
	draw_circle(center,radius*.067,Color("#c49156"))
	draw_circle(center-Vector2.ONE*radius*.015,radius*.026,Color("#f1d392"))
	if not thumbnail:
		WheelFX.draw_numbers(self,center,radius,rim)
	WheelFX.draw_ball(self,model,center,radius,0.97,maxf(2,radius*.033))
