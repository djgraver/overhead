class_name SizeSlider
extends HSlider
## The slider for the average wave in Just surf: a thin line, filled up to the knob, with a tick at the usual size.

const KNOB := 11.0
const SUN := Color("ff6a1f")


func _init() -> void:
	max_value = Swell.SIZES.size() - 1
	step = 1
	custom_minimum_size = Vector2(0, 36)
	focus_mode = FOCUS_ALL
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	var none := StyleBoxEmpty.new()
	for part: String in ["slider", "grabber_area", "grabber_area_highlight", "focus"]:
		add_theme_stylebox_override(part, none)
	# the slider works out where the knob is from the size of its picture, so give it an empty one of the right size
	var empty := ImageTexture.create_from_image(Image.create_empty(int(KNOB * 2.0), int(KNOB * 2.0), false, Image.FORMAT_RGBA8))
	for part: String in ["grabber", "grabber_highlight", "grabber_disabled"]:
		add_theme_icon_override(part, empty)
	accessibility_name = "Average wave"


func _x_of(index: float) -> float:
	return KNOB + (size.x - KNOB * 2.0) * index / max_value


func _draw() -> void:
	var y := size.y / 2.0
	var at := _x_of(value)
	draw_rect(Rect2(0.0, y - 1.5, size.x, 3.0), Color(1, 1, 1, 0.55))
	draw_rect(Rect2(0.0, y - 1.5, at, 3.0), SUN)
	draw_rect(Rect2(_x_of(Swell.SIZES.find(Swell.USUAL)) - 1.0, y - 7.0, 2.0, 14.0), Color.WHITE)
	draw_circle(Vector2(at, y + 1.0), KNOB + 1.5, Color(0.0, 0.12, 0.14, 0.25), true, -1.0, true)
	draw_circle(Vector2(at, y), KNOB, Color.WHITE, true, -1.0, true)
	if has_focus(true):
		draw_rect(Rect2(Vector2(-4, 0), size + Vector2(8, 0)), Color.WHITE, false, 3.0)
