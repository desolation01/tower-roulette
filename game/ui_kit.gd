extends RefCounted
## Shared colors, typography and control construction for the siege HUD.
## Casino-table look: felt panes, wood rails, gold plates and poker chips.

const BACK := Color("#2d170b")
const SURFACE := Color("#0f4a34")
const RAISED := Color("#5a311a")
const EDGE := Color("#8b5530")
const GOLD := Color("#e6bd62")
const INK := Color("#f3ede0")
const SOFT := Color("#cfe3d6")
const MUTED := Color("#9dbfae")
const GREEN := Color("#9ce0b8")
const RED := Color("#ef8a76")
const CREAM := Color("#f6f0e2")
const DARK := Color("#3a2508")
const SHADOW := Color("#1c0e05")
const CHIP_RED := Color("#c0392b")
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

# 6+ digits shorten: 356k, then 5M / 5.2M.
static func compact_amount(value: float) -> String:
	if value >= 1000000:
		return String.num(floorf(value/100000.0)/10.0, 1).trim_suffix(".0") + "M"
	if value >= 100000:
		return "%dk" % int(value/1000)
	return gold_amount(value)

static func digit_center(label: Label) -> Vector2:
	var first := label.get_character_bounds(0)
	var last := label.get_character_bounds(maxi(0,label.text.length()-1))
	var digits := first.merge(last)
	return label.get_global_transform() * (digits.get_center() if digits.has_area() else label.size*0.5)

static var _plates := {}

## A pixel-art plate as a nine-patch: dark outline, lit top edge, a darker lip and a drop shadow.
## Pressed plates sit lower with the lip on top, so the face looks pushed into the table.
static func plate(fill: Color, outline := SHADOW, pressed := false, radius := 6, lip := 4) -> StyleBoxTexture:
	var key := "%s %s %s %d %d" % [fill.to_html(), outline.to_html(), pressed, radius, lip]
	if not _plates.has(key):
		var drop := 3
		var sink := drop - 1 if pressed else 0
		var w := radius * 2 + 8
		var h := radius * 2 + 8 + lip + drop
		var body := h - drop
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		var shade := Color(SHADOW, 0.55 * fill.a)
		_rounded(img, Rect2i(0, drop, w, body), radius, shade)
		_rounded(img, Rect2i(0, sink, w, body), radius, outline)
		var inner := Rect2i(2, sink + 2, w - 4, body - 4)
		var dim := fill.darkened(0.32)
		var lit := fill.lightened(0.4)
		if pressed:
			_rounded(img, inner, radius - 2, dim)
			_rounded(img, Rect2i(inner.position + Vector2i(0, 3), inner.size - Vector2i(0, 3)), radius - 2, fill)
		else:
			_rounded(img, inner, radius - 2, dim)
			_rounded(img, Rect2i(inner.position, inner.size - Vector2i(0, lip)), radius - 2, lit)
			_rounded(img, Rect2i(inner.position + Vector2i(0, 2), inner.size - Vector2i(0, lip + 2)), radius - 2, fill)
		var box := StyleBoxTexture.new()
		box.texture = ImageTexture.create_from_image(img)
		box.texture_margin_left = radius + 2
		box.texture_margin_right = radius + 2
		box.texture_margin_top = radius + 2 + sink
		box.texture_margin_bottom = radius + 2 + drop + (lip if not pressed else 0)
		box.content_margin_left = 4
		box.content_margin_right = 4
		box.content_margin_top = 2 + (sink + 3 if pressed else 0)
		box.content_margin_bottom = drop + (lip if not pressed else 0)
		_plates[key] = box
	return _plates[key]

## Fills a rectangle whose corners step like a pixel-art circle.
static func _rounded(img: Image, rect: Rect2i, radius: int, color: Color) -> void:
	radius = maxi(0, radius)
	for y in rect.size.y:
		var dy := maxf(0.0, maxf(radius - y - 0.5, y + 0.5 - (rect.size.y - radius)))
		var inset := radius - int(floorf(sqrt(maxf(0.0, radius * radius - dy * dy)))) if dy > 0 else 0
		for x in range(inset, rect.size.x - inset):
			img.set_pixel(rect.position.x + x, rect.position.y + y, color)

## Table felt with a fine dot weave, tiled.
static func felt() -> StyleBoxTexture:
	if not _plates.has("felt"):
		var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
		img.fill(SURFACE)
		img.set_pixel(1, 1, SURFACE.darkened(0.18))
		var box := StyleBoxTexture.new()
		box.texture = ImageTexture.create_from_image(img)
		box.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		box.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		_plates["felt"] = box
	return _plates["felt"]

static func paint_button(control: Button, fill: Color, edge: Color, ink: Color) -> void:
	# A highlight edge (gold, green) becomes the outline; the plain trim keeps the dark outline.
	var outline := SHADOW if edge in [EDGE, fill, Color.TRANSPARENT] else edge
	control.add_theme_stylebox_override("normal", plate(fill, outline))
	control.add_theme_stylebox_override("hover", plate(fill.lightened(0.1), outline))
	control.add_theme_stylebox_override("pressed", plate(fill, GOLD if outline == SHADOW else outline, true))
	control.add_theme_stylebox_override("hover_pressed", plate(fill.lightened(0.1), GOLD if outline == SHADOW else outline, true))
	control.add_theme_stylebox_override("disabled", plate(Color("#4f4330", fill.a), SHADOW))
	var focus_style := style(Color.TRANSPARENT, Color("#f6dc96"), 2)
	focus_style.draw_center = false
	focus_style.set_corner_radius_all(6)
	control.add_theme_stylebox_override("focus", focus_style)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		control.add_theme_color_override(key, ink)
	control.add_theme_color_override("font_disabled_color", Color("#9a8a6a"))
	control.add_theme_font_override("font", PIXEL)

## Turns a button into a poker chip drawn behind its own label; the button keeps its states and focus.
static func chip(control: Button, tint: Color, ink := INK) -> void:
	for key in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var empty := StyleBoxEmpty.new()
		if key.contains("pressed"):
			empty.content_margin_top = 4
		control.add_theme_stylebox_override(key, empty)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		control.add_theme_color_override(key, ink)
	control.add_theme_color_override("font_disabled_color", Color(ink, 0.5))
	control.add_theme_color_override("font_outline_color", Color(SHADOW, 0.8))
	control.add_theme_constant_override("outline_size", 4 if ink == INK else 0)
	control.add_theme_font_override("font", PIXEL)
	var span := minf(maxf(control.size.x, control.custom_minimum_size.x), maxf(control.size.y, control.custom_minimum_size.y))
	control.add_theme_font_size_override("font_size", clampi(roundi(span * 0.38), 11, 18))
	var face := Control.new()
	face.show_behind_parent = true
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	control.add_child(face)
	face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	face.draw.connect(func():
		var down := control.get_draw_mode() in [BaseButton.DRAW_PRESSED, BaseButton.DRAW_HOVER_PRESSED]
		var color := tint.lerp(Color("#55504a"), 0.6) if control.disabled else tint
		draw_chip(face, face.size * 0.5 + Vector2(0, 3 if down else 0), minf(face.size.x, face.size.y) * 0.5 - 3, color, not down))
	control.draw.connect(face.queue_redraw)

## Poker chip: dark rim, eight cream edge spots, a cream inlay ring and a raised drop shadow.
static func draw_chip(canvas: CanvasItem, center: Vector2, radius: float, tint: Color, raised := true) -> void:
	if raised:
		canvas.draw_circle(center + Vector2(0, 3), radius + 2, Color(SHADOW, 0.7))
	canvas.draw_circle(center, radius + 2, SHADOW)
	canvas.draw_circle(center, radius, tint)
	for k in 8:
		var a := TAU * k / 8.0
		var arc := PackedVector2Array([center + Vector2.from_angle(a - 0.2) * radius * 0.72, center + Vector2.from_angle(a - 0.2) * radius, center + Vector2.from_angle(a + 0.2) * radius, center + Vector2.from_angle(a + 0.2) * radius * 0.72])
		canvas.draw_colored_polygon(arc, CREAM if tint.get_luminance() < 0.6 else Color("#2b5fa8"))
	canvas.draw_arc(center, radius * 0.62, 0, TAU, 24, CREAM, maxf(1.0, radius * 0.08))

static func button(parent: Control, bounds: Rect2, value: String, callback: Callable, primary := false, size_px := 16) -> Button:
	var b := Button.new()
	b.text = value
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", size_px)
	if primary:
		paint_button(b, GOLD, EDGE, DARK)
	else:
		paint_button(b, RAISED, EDGE, INK)
	b.pressed.connect(callback)
	place(b, parent, bounds)
	return b
