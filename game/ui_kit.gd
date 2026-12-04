extends RefCounted
## Shared colors, typography and control construction for the siege HUD.

const BACK := Color("#101917")
const SURFACE := Color("#1b2622")
const RAISED := Color("#26332c")
const EDGE := Color("#435045")
const GOLD := Color("#eeb765")
const INK := Color("#f2ebd9")
const SOFT := Color("#bec7b9")
const MUTED := Color("#a2ad9f")
const GREEN := Color("#9ccfb6")
const RED := Color("#e88776")
const PIXEL := preload("res://art/vault.ttf")

static func place(control: Control, parent: Control, bounds: Rect2) -> void:
	parent.add_child(control)
	control.position = bounds.position
	control.size = bounds.size

static func style(fill: Color, edge: Color, border: int = 1) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(border)
	box.set_content_margin_all(0)
	return box

static func box(parent: Control, bounds: Rect2, fill: Color, edge := Color.TRANSPARENT, border := 1) -> Panel:
	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", style(fill, edge, border))
	place(panel, parent, bounds)
	return panel

static func text(parent: Control, bounds: Rect2, value: String, size_px: int, color := INK, pixel := false, wrap := false) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", size_px)
	label.add_theme_color_override("font_color", color)
	if pixel:
		label.add_theme_font_override("font", PIXEL)
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	place(label, parent, bounds)
	label.text = value
	return label

static func gold_amount(value: float) -> String:
	return str(int(value)) if value == floorf(value) else String.num(value,1)

static func digit_center(label: Label) -> Vector2:
	var first := label.get_character_bounds(0)
	var last := label.get_character_bounds(maxi(0,label.text.length()-1))
	var digits := first.merge(last)
	return label.get_global_transform() * (digits.get_center() if digits.has_area() else label.size*0.5)

static func paint_button(control: Button, fill: Color, edge: Color, ink: Color) -> void:
	control.add_theme_stylebox_override("normal", style(fill, edge))
	control.add_theme_stylebox_override("hover", style(fill.lightened(0.12), edge.lightened(0.2)))
	control.add_theme_stylebox_override("pressed", style(fill.darkened(0.12), GOLD))
	control.add_theme_stylebox_override("disabled", style(Color("#232c26"), Color("#364136")))
	var focus_style := style(Color.TRANSPARENT, Color("#f5ce88"), 2)
	focus_style.draw_center = false
	control.add_theme_stylebox_override("focus", focus_style)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		control.add_theme_color_override(key, ink)
	control.add_theme_color_override("font_disabled_color", Color("#8b9689"))

static func button(parent: Control, bounds: Rect2, value: String, callback: Callable, primary := false, size_px := 16) -> Button:
	var b := Button.new()
	b.text = value
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", size_px)
	if primary:
		paint_button(b, GOLD, Color("#ffcf85"), Color("#211f15"))
	else:
		paint_button(b, RAISED, EDGE, INK)
	b.pressed.connect(callback)
	place(b, parent, bounds)
	return b
