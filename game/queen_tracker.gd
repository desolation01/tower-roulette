extends Panel

signal locate_requested
const U := preload("res://game/ui_kit.gd")
const PORTRAIT := preload("res://art/boss_anim.png")

var health: Label
var route: Label
var health_bar: Panel
var locate: Button
var _last_hp := -1
var _last_max := -1
var _last_percent := -1
var _last_lane := -1

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", U.style(Color("#302822"),U.GOLD))
	var icon := TextureRect.new()
	var art := AtlasTexture.new()
	art.atlas = PORTRAIT
	art.region = Rect2(0,0,48,48)
	icon.texture = art
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	U.place(icon,self,Rect2(4,5,48,48))
	U.text(self,Rect2(56,2,151,26),"Siege queen",20,U.GOLD,true)
	health = U.text(self,Rect2(193,3,120,24),"",14,U.INK)
	health.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	U.box(self,Rect2(57,30,256,5),Color("#52453b"))
	health_bar = U.box(self,Rect2(57,30,256,5),U.RED)
	route = U.text(self,Rect2(56,37,263,21),"",13,U.SOFT)
	locate = U.button(self,Rect2(326,12,82,36),"Locate",func(): locate_requested.emit(),false,15)
	locate.tooltip_text = "Zoom to the queen’s current position."
	hide()

func track(queen: Dictionary) -> void:
	if queen.is_empty():
		hide()
		return
	var hp := int(queen.hp)
	var maximum := int(queen.max_hp)
	if hp != _last_hp or maximum != _last_max:
		health.text = "%d / %d HP" % [hp,maximum]
		health_bar.size.x = 256 * clampf(float(hp)/maxi(1,maximum),0,1)
		_last_hp = hp
		_last_max = maximum
	var percent := clampi(floori(float(queen.progress)*100),0,100)
	var lane := int(queen.lane)
	if percent != _last_percent or lane != _last_lane:
		route.text = "%s road  ·  %d%% traveled  ·  %d gate damage" % ["West" if lane == 0 else "East", percent, queen.leak]
		_last_percent = percent
		_last_lane = lane
	show()
