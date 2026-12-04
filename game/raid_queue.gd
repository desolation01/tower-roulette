extends Control
## Four upcoming arrivals, in the exact order supplied by the siege.
signal entrance_requested(lane: int)

const U := preload("res://game/ui_kit.gd")
const Battlefield := preload("res://game/battlefield.gd")
const SLOT_ART := preload("res://art/slot_symbols.png")
const Slots := preload("res://game/slots.gd")
const QUEUE_SIZE := Vector2(682,94)
var entry_buttons: Array[Button] = []


func show_order(entries: Array[Dictionary], can_locate: bool) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	entry_buttons.clear()
	custom_minimum_size = QUEUE_SIZE
	size = QUEUE_SIZE
	mouse_filter = Control.MOUSE_FILTER_PASS
	var heading := "Next arrivals" if can_locate else "Opening arrivals"
	U.text(self,Rect2(0,0,290,23),heading,17,U.INK,true)
	if entries.is_empty():
		U.text(self,Rect2(0,28,682,55),"All scheduled raiders have entered the valley.",16,U.SOFT)
		return
	if can_locate:
		var hint := U.text(self,Rect2(308,0,374,23),"Select a raider to view its entrance.",14,U.SOFT)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for i in mini(entries.size(),4):
		_add_entry(entries[i],i,can_locate)


func _add_entry(entry: Dictionary, index: int, can_locate: bool) -> void:
	var lane: int = entry.lane
	var road := "West road" if lane == 0 else "East road"
	var tint: Color = Battlefield.WEST if lane == 0 else Battlefield.EAST
	var bounds := Rect2(index*172,27,166,63)
	var caption: String = entry.name
	var detail := road + (" · Horn" if entry.horn else "")
	var description := "%d. %s, %s" % [index+1,caption,detail]
	var card: Control
	if can_locate:
		var button := U.button(self,bounds,"",func(): entrance_requested.emit(lane))
		button.focus_mode = FOCUS_ALL
		button.accessibility_name = description + ". View entrance."
		button.tooltip_text = "View the entrance on the " + road.to_lower() + "."
		entry_buttons.append(button)
		card = button
	else:
		card = U.box(self,bounds,U.RAISED,U.EDGE)
		card.accessibility_name = description
	U.text(card,Rect2(5,1,37,18),str(index+1),14,U.GOLD,true)
	var portrait := AtlasTexture.new()
	portrait.atlas = Battlefield.UNITS[entry.kind]
	portrait.region = Rect2(0,0,48,48)
	_icon(card,portrait,Rect2(2,19,42,42))
	if entry.horn:
		var horn := AtlasTexture.new()
		horn.atlas = SLOT_ART
		horn.region = Rect2(Slots.Symbol.HORN*32,0,32,32)
		_icon(card,horn,Rect2(25,1,17,17))
	U.text(card,Rect2(47,6,116,25),caption,15,U.INK)
	U.text(card,Rect2(47,32,116,22),detail,14,tint)


func _icon(parent: Control, art: AtlasTexture, bounds: Rect2) -> void:
	var icon := TextureRect.new()
	icon.texture = art
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.texture_filter = TEXTURE_FILTER_NEAREST
	icon.mouse_filter = MOUSE_FILTER_IGNORE
	U.place(icon,parent,bounds)
