class_name Hud
extends CanvasLayer
## Every screen and every word on it. It knows nothing about the game: it shows what it is told, and says what was pressed.

signal play
signal help
signal learned
signal mode_picked(compete: bool)
signal sky_picked(key: String)
signal stance_picked(which: int)
signal average_picked(metres: float, finished: bool)
signal wave_picked(wave: Swell.Incoming)
signal drop
signal back
signal camera
signal closer
signal further
signal sound
signal pause
signal resume
signal another
signal quit
signal next

const State := preload("res://scripts/main.gd").State
const SUN := Color("ff6a1f")
const ON_SUN := Color("1b0b02")
const SEA := Color("5d8f94")
const DEEP := Color(4.0 / 255.0, 34.0 / 255.0, 38.0 / 255.0)
const SHADOW := Color(0.0, 0.12, 0.14)

## How to ride: what it is, how with a mouse or keys, how with a finger.
const HELP := [
	["Pick a wave", "From above, click a wave or use the arrow keys, then Drop in. Waves come in sets, and bigger ones score higher.",
		"From above, tap a wave, then Drop in. Waves come in sets, and bigger ones score higher."],
	["Steer", "The nose of the board follows the mouse, all the way round. Hold the button down to turn harder. The arrow keys work too, with Space to turn harder.",
		"Drag anywhere. The nose of the board follows your finger, all the way round. Hold a second finger down to turn harder."],
	["Speed", "The further ahead of him you point, the faster he goes (green). Too far in front of the wave the board sinks.",
		"Drag further to the right to go faster (green). Too far in front of the wave the board sinks."],
	["Cut back", "Point behind him (red) and he turns back to the curl for as long as you hold it there. Point ahead again before the whitewater.",
		"Drag left (red) and he turns back to the curl for as long as you hold it. Drag right again before the whitewater."],
	["Get barrelled", "Close to the curl, point behind him to slow down and let the lip throw over you. Point ahead to come out.",
		"Close to the curl, drag left to slow down and let the lip throw over you. Drag right to come out."],
	["Fly", "Drop, then point well above the lip. Pull back in the air to spin, and point down to land.",
		"Drop, then drag straight up. Drag left in the air to spin, and let go to land."],
]

var _touch := false
var _root: Control
var _panes := {}
var _fonts := {}
var _sizes: Array[Callable] = []   # what to do when the window changes shape

var _title_words: Label
var _modes := {}
var _skies := {}
var _stances := {}
var _sliders: Array[Dictionary] = []
var _arrows: Array[Dictionary] = []
var _sounds: Array[Button] = []
var _mains := {}

var _score: Label
var _wave: Label
var _speed: Label
var _camera: Button
var _closer: Button
var _further: Button
var _call: Label
var _call_move: Tween
var _barrel: Label
var _nub: Nub

var _which: Label
var _last: Label
var _note: Label
var _drop: Button
var _tags: Array[Button] = []
var _tag_waves: Array = [null, null, null, null]

var _pause: Control
var _another: Button
var _quit: Button

var _why: Label
var _result: Label
var _moves: HFlowContainer
var _heat: HBoxContainer
var _total: Label
var _next: Button

var _cursors := {}
var _cursor := ""
var _swell := 9


## The ring under a finger, and the dot that shows which way it is held.
class Nub extends Control:
	var color := Color.WHITE:
		set(value):
			if value != color:
				color = value
				queue_redraw()
	var stick := Vector2.ZERO:
		set(value):
			if value != stick:
				stick = value
				queue_redraw()

	func _draw() -> void:
		draw_arc(Vector2.ZERO, 53.0, 0.0, TAU, 72, color, 2.5, true)
		draw_circle(stick, 25.0, Color(0.024, 0.15, 0.17, 0.45), true, -1.0, true)
		draw_circle(stick, 23.0, Color(color, 0.85), true, -1.0, true)


## A small arrow: the swell is building, or dropping.
class Arrow extends Control:
	var way := 0:
		set(value):
			way = value
			visible = value != 0
			queue_redraw()

	func _init() -> void:
		custom_minimum_size = Vector2(12, 14)
		size_flags_vertical = SIZE_SHRINK_CENTER
		visible = false

	func _draw() -> void:
		var tip := 1.0 if way > 0 else 13.0
		draw_line(Vector2(6, 1), Vector2(6, 13), Color.WHITE, 2.4, true)
		draw_polyline(PackedVector2Array([Vector2(1.5, tip + 4.5 * way), Vector2(6, tip), Vector2(10.5, tip + 4.5 * way)]), Color.WHITE, 2.4, true)


func setup(touch: bool) -> void:
	_touch = touch
	layer = 5
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = _theme()
	add_child(_root)
	_build_loading()
	_build_title()
	_build_ride()
	_build_lineup()
	_build_how()
	_build_score()
	_build_pause()
	_root.resized.connect(_fit)
	_fit()


# ---------- the look ----------------------------------------------------------------------------

## The one typeface, at any weight and width.
func _font(weight: int, wide := 100, spacing := 0) -> FontVariation:
	var key := "%d %d %d" % [weight, wide, spacing]
	if not _fonts.has(key):
		var f := FontVariation.new()
		f.base_font = load("res://assets/fonts/archivo.woff2")
		var tags := TextServerManager.get_primary_interface()
		f.variation_opentype = {tags.name_to_tag("wght"): weight, tags.name_to_tag("wdth"): wide}
		f.spacing_glyph = spacing
		_fonts[key] = f
	return _fonts[key]


func _box(color: Color, x := 0.0, y := 0.0, round := 0, line := 0, line_color := Color.WHITE) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = color
	b.content_margin_left = x
	b.content_margin_right = x
	b.content_margin_top = y
	b.content_margin_bottom = y
	b.set_corner_radius_all(round)
	b.border_width_bottom = line
	b.border_color = line_color
	return b


func _theme() -> Theme:
	var t := Theme.new()
	t.default_font = _font(500)
	t.default_font_size = 16
	t.set_color("font_color", "Label", Color.WHITE)
	var ring := StyleBoxFlat.new()
	ring.draw_center = false
	ring.set_border_width_all(3)
	ring.set_corner_radius_all(6)
	ring.set_expand_margin_all(4)
	t.set_stylebox("focus", "Button", ring)
	for n: String in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		t.set_stylebox(n, "Button", _box(Color.TRANSPARENT, 18))
	for n: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(n, "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color(1, 1, 1, 0.4))
	return t


func _label(text: String, size: int, weight := 500, wide := 100, shade := 0.35) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", _font(weight, wide))
	l.add_theme_font_size_override("font_size", size)
	_shade(l, shade)
	return l


## A soft dark halo, so that white words can be read on foam.
func _shade(c: Control, amount: float) -> void:
	if amount <= 0.0:
		return
	c.add_theme_color_override("font_outline_color", Color(SHADOW, amount * 0.36))
	c.add_theme_constant_override("outline_size", 5)
	c.add_theme_color_override("font_shadow_color", Color(SHADOW, amount * 0.24))
	c.add_theme_constant_override("shadow_offset_x", 0)
	c.add_theme_constant_override("shadow_offset_y", 1)
	c.add_theme_constant_override("shadow_outline_size", 11)


func _button(text: String, pressed: Callable, focus := true) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 46
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.focus_mode = Control.FOCUS_ALL if focus else Control.FOCUS_NONE
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(pressed)
	return b


## The one orange button of a screen.
func _main_button(text: String, pressed: Callable, focus := true) -> Button:
	var b := _button(text, pressed, focus)
	b.custom_minimum_size.y = 58
	b.add_theme_font_override("font", _font(750, 108))
	b.add_theme_font_size_override("font_size", 20)
	b.add_theme_stylebox_override("normal", _box(SUN, 34, 0, 4))
	for n: String in ["hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(n, _box(Color("ff7f3d"), 34, 0, 4))
	for n: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(n, ON_SUN)
	return b


## A pane covering the window, with room around the edge. Returns the box to fill.
func _pane(states: Array, back: Control = null) -> MarginContainer:
	var pane := Control.new()
	pane.set_anchors_preset(Control.PRESET_FULL_RECT)
	pane.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(pane)
	if back:
		back.set_anchors_preset(Control.PRESET_FULL_RECT)
		back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pane.add_child(back)
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "right"]:
		m.add_theme_constant_override("margin_" + side, 28)
	m.add_theme_constant_override("margin_top", 24)
	m.add_theme_constant_override("margin_bottom", 26)
	pane.add_child(m)
	_panes[pane] = states
	return m


func _dim(alpha: float) -> ColorRect:
	var c := ColorRect.new()
	c.color = Color(DEEP, alpha)
	return c


func _column(gap: int, align := BoxContainer.ALIGNMENT_BEGIN) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.alignment = align
	v.add_theme_constant_override("separation", gap)
	return v


func _row(gap: int, lines := 12) -> HFlowContainer:
	var h := HFlowContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("h_separation", gap)
	h.add_theme_constant_override("v_separation", lines)
	return h


## A few choices side by side, one of them underlined.
func _choices(into: Dictionary, options: Array, picked: Callable) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 0)
	for i in options.size():
		var o: Array = options[i]
		var b := _button(o[1], picked.bind(o[0]))
		b.custom_minimum_size.y = 46
		_shade(b, 0.3)
		h.add_child(b)
		into[o[0]] = b
	return h


func _mark(choices: Dictionary, chosen: Variant) -> void:
	var small := _root.size.x <= 600.0
	var first := true
	for key: Variant in choices:
		var b: Button = choices[key]
		var on: bool = key == chosen
		b.set_meta("on", on)
		b.accessibility_description = "Chosen" if on else ""
		b.add_theme_font_override("font", _font(700 if on else 500))
		b.add_theme_font_size_override("font_size", 15 if small else 16)
		var style := _box(Color.TRANSPARENT, 10 if small else 14, 0, 0, 3 if on else 2, SUN if on else Color(1, 1, 1, 0.35))
		if first:
			style.content_margin_left = 0
			first = false
		for n: String in ["normal", "hover", "pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(n, style)
		for n: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(n, Color(1, 1, 1, 1.0 if on or n == "font_hover_color" else 0.72))


## beside: how much of the width something next to it needs.
func _slider(beside := 0.0) -> Control:
	var v := _column(0)
	_sizes.append(func(w: Vector2) -> void: v.custom_minimum_size.x = minf(280.0, w.x - 56.0 - beside))
	v.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 5)
	line.add_child(_label("Average wave", 15))
	var value := _label("", 15, 750)
	line.add_child(value)
	v.add_child(line)
	var s := SizeSlider.new()
	v.add_child(s)
	var held := [false]
	s.drag_started.connect(func() -> void: held[0] = true)
	s.value_changed.connect(func(i: float) -> void: average_picked.emit(Swell.SIZES[int(i)], not held[0]))
	s.drag_ended.connect(func(_changed: bool) -> void:
		held[0] = false
		average_picked.emit(Swell.SIZES[int(s.value)], true)
		s.release_focus())
	_sliders.append({box = v, value = value, slider = s})
	return v


func _swell_sign(size: int) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 7)
	var a := Arrow.new()
	var l := _label("", size, 650, 100, 0.4)
	h.add_child(a)
	h.add_child(l)
	_arrows.append({arrow = a, words = l})
	return h


func _small_button(text: String, pressed: Callable, hint := "") -> Button:
	var b := _button(text, pressed, false)
	var room := _box(Color.TRANSPARENT, 12)
	for n: String in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		b.add_theme_stylebox_override(n, room)
	b.tooltip_text = hint
	b.size_flags_horizontal = Control.SIZE_SHRINK_END
	_shade(b, 0.4)
	_sizes.append(func(w: Vector2) -> void:
		var small := w.x <= 600.0
		b.add_theme_font_size_override("font_size", 14 if small else 15)
		room.content_margin_left = 8 if small else 12
		room.content_margin_right = 8 if small else 12)
	return b


func _sound_button() -> Button:
	var b := _small_button("Sound on", sound.emit, "Sound (M)")
	_sounds.append(b)
	return b


## Do something with the size of the window, now and whenever it changes.
func _fit() -> void:
	for f in _sizes:
		f.call(_root.size)
	for group: Dictionary in [_modes, _skies, _stances]:
		for key: Variant in group:
			if group[key].get_meta("on", false):
				_mark(group, key)
				break


## A headline that grows with the window. ems: how much closer together the letters stand.
func _headline(l: Label, low: float, share: float, high: float, weight: int, wide: int, ems: float, short := 0.0) -> void:
	_sizes.append(func(w: Vector2) -> void:
		var px := clampf(w.x * share, low, high)
		if short > 0.0 and w.y <= 480.0:
			px = short
		l.add_theme_font_size_override("font_size", int(px))
		l.add_theme_font_override("font", _font(weight, wide, roundi(px * ems))))


# ---------- the screens ----------------------------------------------------------------------------

func _build_loading() -> void:
	var cover := ColorRect.new()
	cover.color = SEA
	var m := _pane([State.LOADING], cover)
	var l := _label("Waiting for a set…", 20, 700)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size_flags_vertical = Control.SIZE_FILL
	m.add_child(l)


func _build_title() -> void:
	var fall := GradientTexture2D.new()
	fall.gradient = Gradient.new()
	fall.gradient.set_color(0, Color(0.012, 0.11, 0.125, 0.0))
	fall.gradient.set_color(1, Color(0.012, 0.11, 0.125, 0.72))
	fall.gradient.set_offset(0, 0.42)
	fall.fill_from = Vector2(0, 0)
	fall.fill_to = Vector2(0, 1)
	var shade := TextureRect.new()
	shade.texture = fall
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var m := _pane([State.TITLE], shade)
	m.grow_vertical = Control.GROW_DIRECTION_BEGIN  # in a tiny window the headline goes first, never the buttons
	var v := _column(18, BoxContainer.ALIGNMENT_END)
	m.add_child(v)
	_sizes.append(func(w: Vector2) -> void: v.add_theme_constant_override("separation", 10 if w.y <= 480.0 else 16 if w.x <= 600.0 else 18))
	var name := _label("Overhead", 100, 800, 125, 0.0)
	_headline(name, 58, 0.105, 138, 800, 125, -0.045, 64)
	v.add_child(_tight(name, 0.86))
	_title_words = _label("", 18)
	_title_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sizes.append(func(w: Vector2) -> void:
		_title_words.custom_minimum_size.x = minf(w.x - 56.0, 700.0 if w.y <= 480.0 else 320.0)
		_title_words.add_theme_font_size_override("font_size", 15 if w.y <= 480.0 else 18))
	_title_words.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(_title_words)
	var first := _row(26)
	first.add_child(_choices(_modes, [[true, "Compete"], [false, "Just surf"]], func(yes: bool) -> void: mode_picked.emit(yes)))
	first.add_child(_slider())
	v.add_child(first)
	var second := _row(26)
	second.add_child(_choices(_skies, [["morning", "Clean morning"], ["overcast", "Grey offshore"], ["evening", "Golden hour"]], func(key: String) -> void: sky_picked.emit(key)))
	second.add_child(_choices(_stances, [[-1, "Goofy"], [1, "Regular"]], func(which: int) -> void: stance_picked.emit(which)))
	v.add_child(second)
	var third := _row(26)
	_mains[State.TITLE] = _main_button("Paddle out", play.emit)
	third.add_child(_mains[State.TITLE])
	third.add_child(_button("How to ride", help.emit))
	v.add_child(third)


## A line of big letters without the empty space a typeface leaves above and below them.
func _tight(l: Label, height: float) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(l)
	l.custom_minimum_size = Vector2.ZERO
	var place := func(_w := Vector2.ZERO) -> void:
		var px := l.get_theme_font_size("font_size")
		var font := l.get_theme_font("font")
		var size := l.get_minimum_size()
		c.custom_minimum_size = Vector2(size.x, px * height)
		# capitals stand on the bottom of the box, give or take their overshoot
		l.size = Vector2(maxf(c.size.x, size.x), size.y)
		l.position = Vector2(0.0, px * height * 0.5 + px * 0.345 - font.get_ascent(px))
	_sizes.append(place)
	c.resized.connect(place)
	l.minimum_size_changed.connect(place)
	return c


func _build_ride() -> void:
	var m := _pane([State.RIDE])
	m.add_theme_constant_override("margin_top", 16)
	m.add_theme_constant_override("margin_right", 16)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	m.add_child(top)
	var left := _column(3)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(left)
	_score = _label("0.0", 74, 800, 112, 0.25)
	_headline(_score, 46, 0.08, 74, 800, 112, -0.03)
	var score := _tight(_score, 0.9)
	left.add_child(score)
	_score.visibility_changed.connect(func() -> void: score.visible = _score.visible)
	_wave = _label("", 15)
	left.add_child(_wave)
	left.add_child(_swell_sign(15))
	_speed = _label("0 km/h", 15)
	left.add_child(_speed)
	var right := _column(8)
	top.add_child(right)
	var one := HBoxContainer.new()
	var two := HBoxContainer.new()
	for h: HBoxContainer in [one, two]:
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.alignment = BoxContainer.ALIGNMENT_END
		h.add_theme_constant_override("separation", 4)
		right.add_child(h)
	_camera = _small_button("Shoreline", camera.emit, "Change camera (C)")
	_closer = _small_button("Closer", closer.emit, "Bring the camera closer (+)")
	_further = _small_button("Further", further.emit, "Move the camera back (-)")
	one.add_child(_camera)
	one.add_child(_sound_button())
	one.add_child(_small_button("Pause", pause.emit, "Pause (P)"))
	two.add_child(_closer)
	two.add_child(_further)

	var pane: Control = m.get_parent()
	_call = _label("", 44, 800, 118, 0.3)
	_call.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_call.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_call.modulate.a = 0.0
	pane.add_child(_call)
	_barrel = _label("", 20, 700, 100, 0.4)
	_barrel.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_barrel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_barrel.offset_top = -52
	_barrel.offset_bottom = -24
	_barrel.modulate.a = 0.0
	pane.add_child(_barrel)
	_nub = Nub.new()
	_nub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_nub.modulate.a = 0.0
	pane.add_child(_nub)


func _build_lineup() -> void:
	var m := _pane([State.LINEUP])
	m.add_theme_constant_override("margin_top", 16)
	m.add_theme_constant_override("margin_right", 16)
	var pane: Control = m.get_parent()
	for i in 4:
		var b := _button("", func() -> void: wave_picked.emit(_tag_waves[i]), false)
		b.visible = false
		b.custom_minimum_size.y = 44
		b.add_theme_font_override("font", _font(750))
		b.add_theme_font_size_override("font_size", 18)
		pane.add_child(b)
		pane.move_child(b, 0)
		_tags.append(b)
	var v := _column(0)
	m.add_child(v)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(top)
	var left := _column(4)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(left)
	_which = _label("", 40, 800, 115, 0.3)
	_headline(_which, 26, 0.044, 40, 800, 115, -0.02)
	left.add_child(_which)
	left.add_child(_swell_sign(17))
	_last = _label("", 15)
	_last.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_last.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_sizes.append(func(w: Vector2) -> void: _last.custom_minimum_size.x = minf(260.0, w.x - 196.0))
	left.add_child(_last)
	left.add_child(_slider(140.0))
	var right := HBoxContainer.new()
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	right.add_theme_constant_override("separation", 4)
	right.add_child(_sound_button())
	right.add_child(_small_button("Back", back.emit))
	top.add_child(right)
	var room := Control.new()
	room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	room.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(room)
	var foot := _column(14, BoxContainer.ALIGNMENT_END)
	foot.custom_minimum_size.y = 104
	v.add_child(foot)
	_note = _label("", 22, 700, 100, 0.5)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sizes.append(func(w: Vector2) -> void: _note.add_theme_font_size_override("font_size", int(clampf(w.x * 0.022, 18.0, 22.0))))
	foot.add_child(_note)
	_drop = _main_button("Drop in", drop.emit, false)
	_drop.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	foot.add_child(_drop)


func _build_how() -> void:
	var m := _pane([State.HOW], _dim(0.66))
	var scroll := ScrollContainer.new()  # only a very small window needs it
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	m.add_child(scroll)
	var v := _column(26, BoxContainer.ALIGNMENT_CENTER)
	v.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(v)
	var head := _label("How to ride", 60, 800, 118, 0.0)
	_headline(head, 34, 0.06, 60, 800, 118, -0.03, 28)
	v.add_child(head)
	var g := GridContainer.new()
	g.add_theme_constant_override("h_separation", 18)
	g.add_theme_constant_override("v_separation", 8)
	v.add_child(g)
	var names: Array[Label] = []
	var words: Array[Label] = []
	for line: Array in HELP:
		var n := _label(line[0], 16, 750, 100, 0.0)
		n.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		n.size_flags_vertical = Control.SIZE_FILL
		g.add_child(n)
		names.append(n)
		var w := _label(line[2] if _touch else line[1], 16, 500, 100, 0.0)
		w.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		w.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		w.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		w.add_theme_constant_override("line_spacing", 2)
		g.add_child(w)
		words.append(w)
	_sizes.append(func(w: Vector2) -> void:
		var low := w.y <= 480.0
		g.columns = 4 if low and w.x > 640.0 else 2
		var narrow := w.x <= 600.0 and w.y < 760.0
		v.add_theme_constant_override("separation", 10 if low else 16 if narrow else 26)
		_mains[State.HOW].custom_minimum_size.y = 50 if low else 58
		v.custom_minimum_size.x = minf(w.x - 56.0, 780.0 if low else 560.0)
		for l: Label in names + words:
			l.add_theme_font_size_override("font_size", 14 if low else 15 if narrow else 16))
	var row := _row(26)
	_mains[State.HOW] = _main_button("Paddle out", learned.emit)
	row.add_child(_mains[State.HOW])
	v.add_child(row)


func _build_score() -> void:
	var m := _pane([State.SCORE], _dim(0.62))
	m.grow_vertical = Control.GROW_DIRECTION_BOTH
	var v := _column(18, BoxContainer.ALIGNMENT_CENTER)
	_sizes.append(func(w: Vector2) -> void: v.add_theme_constant_override("separation", 9 if w.y <= 480.0 else 18))
	m.add_child(v)
	_why = _label("", 20, 500, 100, 0.0)
	_why.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_why)
	_result = _label("0.00", 230, 800, 120, 0.0)
	_result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_headline(_result, 96, 0.24, 230, 800, 120, -0.05, 96)
	v.add_child(_tight(_result, 0.84))
	_moves = _row(20, 4)
	_moves.alignment = FlowContainer.ALIGNMENT_CENTER
	v.add_child(_moves)
	_heat = HBoxContainer.new()
	_heat.alignment = BoxContainer.ALIGNMENT_CENTER
	_heat.add_theme_constant_override("separation", 10)
	v.add_child(_heat)
	_total = _label("", 16, 500, 100, 0.0)
	_total.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_total)
	var row := _row(26)
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	_next = _main_button("Next wave", next.emit)
	_mains[State.SCORE] = _next
	row.add_child(_next)
	row.add_child(_button("Back to the beach", quit.emit))
	v.add_child(row)


func _build_pause() -> void:
	var m := _pane([], _dim(0.62))
	_pause = m.get_parent()
	_pause.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause.visible = false
	var v := _column(18, BoxContainer.ALIGNMENT_CENTER)
	m.add_child(v)
	var head := _label("Paused", 44, 800, 115, 0.0)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(head)
	var row := _row(26)
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	_mains.pause = _main_button("Keep surfing", resume.emit)
	row.add_child(_mains.pause)
	_another = _button("Pick another wave", another.emit)
	row.add_child(_another)
	_quit = _button("End heat", quit.emit)
	row.add_child(_quit)
	v.add_child(row)


# ---------- what the game tells it ------------------------------------------------------------------

func show_only(state: int) -> void:
	for pane: Control in _panes:
		pane.visible = state in _panes[pane]
	_call.modulate.a = 0.0
	_nub.modulate.a = 0.0
	if _mains.has(state):
		(_mains[state] as Button).grab_focus.call_deferred(true)  # Enter goes on, and arrows or a gamepad move from here
	elif get_viewport().gui_get_focus_owner():
		get_viewport().gui_release_focus()


func press_main(state: int) -> void:
	if _mains.has(state):
		(_mains[state] as Button).pressed.emit()


func set_paused(yes: bool) -> void:
	_pause.visible = yes
	if yes:
		(_mains.pause as Button).grab_focus.call_deferred(true)
	else:
		get_viewport().gui_release_focus()


func set_compete(yes: bool, best: float) -> void:
	_mark(_modes, yes)
	for s in _sliders:
		s.box.visible = not yes
	if not yes:
		_title_words.text = "No scores and no clock. Stay out as long as you like."
	elif best > 0.0:
		_title_words.text = "Three waves, best two count. Your best heat is %.2f." % best
	else:
		_title_words.text = "Three waves. Your best two count."


func set_sky(key: String) -> void:
	_mark(_skies, key)


func set_stance(which: int) -> void:
	_mark(_stances, which)


func set_average(metres: float) -> void:
	for s in _sliders:
		(s.slider as SizeSlider).set_value_no_signal(Swell.SIZES.find(metres))
		(s.slider as SizeSlider).queue_redraw()
		s.value.text = "%s m%s" % [String.num(metres, 1).trim_suffix(".0"), ", the usual" if metres == Swell.USUAL else ""]


func set_camera(which: int, far: float) -> void:
	_camera.text = Cameras.NAMES[which]
	_closer.disabled = which == Cameras.EYES or far <= 0.51
	_further.disabled = which == Cameras.EYES or far >= 2.09


func set_sound(yes: bool) -> void:
	for b in _sounds:
		b.text = "Sound on" if yes else "Sound off"


func set_swell(direction: int) -> void:
	if direction == _swell:
		return
	_swell = direction
	for a in _arrows:
		a.arrow.way = direction
		a.words.text = "Swell " + ("increasing" if direction > 0 else "reducing" if direction < 0 else "steady")


func set_lineup(which: String, note: String) -> void:
	_which.text = which
	_last.text = note
	_last.visible = note != ""


## words: what is known of the wave that is picked; none asks for one.
func set_pick(words: String, can_drop: bool) -> void:
	_note.text = words if words else ("Tap" if _touch else "Click") + " a wave to pick it"
	_drop.visible = can_drop


func set_dropping() -> void:
	_note.text = ""
	_drop.visible = false
	set_tags([])


func set_tags(tags: Array[Dictionary]) -> void:
	for i in 4:
		var b := _tags[i]
		b.visible = i < tags.size()
		if not b.visible:
			_tag_waves[i] = null
			continue
		var t := tags[i]
		_tag_waves[i] = t.wave
		b.position = (t.at as Vector2) - Vector2(0, 46)
		if b.text != t.text:
			b.text = t.text
			b.accessibility_name = "Pick the %s wave" % t.text
			b.reset_size()
		if b.has_meta("on") and b.get_meta("on") == t.picked:
			continue
		b.set_meta("on", t.picked)
		var style := _box(SUN if t.picked else Color.TRANSPARENT, 13)
		style.content_margin_bottom = 3
		style.border_width_left = 2
		style.border_color = SUN if t.picked else Color.WHITE
		for n: String in ["normal", "hover", "pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(n, style)
		for n: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(n, ON_SUN if t.picked else Color.WHITE)
		if t.picked:
			b.remove_theme_color_override("font_outline_color")
			b.remove_theme_constant_override("outline_size")
		else:
			_shade(b, 0.5)


func set_wave(words: String, compete: bool) -> void:
	_wave.text = words
	_score.visible = compete
	_score.text = "0.0"
	_another.visible = not compete
	_quit.text = "End heat" if compete else "Back to the beach"
	_barrel.modulate.a = 0.0


func set_ride(score: float, speed: float, barrel: float) -> void:
	_score.text = "%.1f" % score
	_speed.text = "%d km/h" % roundi(speed)
	_barrel.modulate.a = move_toward(_barrel.modulate.a, 1.0 if barrel > 0.0 else 0.0, get_process_delta_time() * 4.0)
	if barrel > 0.0:
		_barrel.text = "In the barrel %.1f s" % barrel


func call_out(words: String, big: bool) -> void:
	var w := _root.size.x
	var px := clampf(w * 0.074, 34.0, 80.0) if big else clampf(w * 0.046, 24.0, 44.0)
	_call.text = words
	_call.add_theme_font_size_override("font_size", int(px))
	_call.add_theme_font_override("font", _font(800, 118, roundi(px * -0.02)))
	var y := _root.size.y * 0.19
	if _call_move:
		_call_move.kill()
	_call.modulate.a = 0.0
	_call.position.y = y + 14.0
	_call_move = create_tween()
	_call_move.tween_property(_call, "modulate:a", 1.0, 0.18)
	_call_move.parallel().tween_property(_call, "position:y", y, 0.18).set_ease(Tween.EASE_OUT)
	_call_move.tween_interval(0.87)
	_call_move.tween_property(_call, "modulate:a", 0.0, 0.45)


func set_score(why: String, moves: PackedStringArray, scores: Array[float], total: float, last: bool, record: bool) -> void:
	_why.text = why
	_result.text = "%.2f" % scores[-1]
	for box: Container in [_moves, _heat]:
		for c in box.get_children():
			box.remove_child(c)
			c.queue_free()
	if moves.is_empty():
		moves = ["No scoring moves"]
	for n in moves:
		_moves.add_child(_label(n, 16, 500, 100, 0.0))
	var best := scores.duplicate()
	best.sort()
	best.reverse()
	best = best.slice(0, 2)
	for i in 3:
		var done := i < scores.size()
		var hit: bool = done and scores[i] in best
		var l := _label("%.2f" % scores[i] if done else "–", 20, 750, 100, 0.0)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.custom_minimum_size.x = 84
		l.add_theme_stylebox_override("normal", _box(Color.TRANSPARENT, 12, 9, 0, 3, SUN if hit else Color(1, 1, 1, 0.35)))
		l.modulate.a = 1.0 if done else 0.5
		_heat.add_child(l)
	_total.text = "Heat total %.2f of 20%s" % [total, ", your best yet" if record else ""]
	_next.text = "Surf another heat" if last else "Next wave"


## The control under the hand: the ring where the finger is, or the mouse pointer in the colour of what it asks for.
func show_control(s: Steering) -> void:
	var on := s.finger >= 0
	_nub.modulate.a = move_toward(_nub.modulate.a, 1.0 if on else 0.0, get_process_delta_time() * 6.0)
	if on:
		_nub.position = s.origin
		_nub.stick = s.stick
		_nub.color = s.color
		return
	var key := "" if not s.pointing else "%s %s %s" % ["" if is_nan(s.angle) else str(int(s.angle)), s.color.to_html(false), s.order.hard]
	if key == _cursor:
		return
	_cursor = key
	if key == "":
		Input.set_custom_mouse_cursor(null, Input.CURSOR_CROSS)
		return
	if not _cursors.has(key):
		_cursors[key] = _draw_cursor(s.angle, s.color, 5.0 if s.order.hard else 3.4)
	Input.set_custom_mouse_cursor(_cursors[key], Input.CURSOR_CROSS, Vector2(24, 24))


static func _draw_cursor(angle: float, color: Color, line: float) -> ImageTexture:
	var shape := "<circle cx='24' cy='24' r='10'/>"
	if not is_nan(angle):
		shape += "<path transform='rotate(%d 24 24)' d='M40 18l6 6-6 6'/>" % int(angle)
	var ink := "#" + color.to_html(false)
	var svg := "<svg xmlns='http://www.w3.org/2000/svg' width='48' height='48' fill='none' stroke-linecap='round' stroke-linejoin='round'><g stroke='#06262b' stroke-opacity='.6' stroke-width='%.1f'>%s</g><g stroke='%s' stroke-width='%.1f'>%s</g><circle cx='24' cy='24' r='2.6' fill='%s'/></svg>" % [line + 3.0, shape, ink, line, shape, ink]
	var image := Image.new()
	image.load_svg_from_string(svg)
	return ImageTexture.create_from_image(image)
