class_name Steering
extends RefCounted
## What the player wants, from mouse, touch, keys or gamepad.
##
## The nose of the board follows the pointer: ahead and rise say where it is from the surfer, in metres down the line and up the
## face, and the board swings that way at one steady rate for as long as it takes. A held click swings it harder. How far ahead of
## him the pointer is sets the pace. Seen from behind, ahead is up the screen and the face is to the left; through his eyes and
## from the nose the view turns with the board, so there the pointer steers from wherever the board is heading.

const REACH := 4.5       ## metres a stick held right over points away
const STICK := 54.0      ## how far a finger drags for that, in pixels
const WHITE := Color8(255, 255, 255)
const GREEN := Color8(52, 226, 112)
const RED := Color8(255, 66, 52)
const BLUE := Color8(52, 160, 255)

var player: Player
var gfx: Gfx
var order := Player.Order.new()

# the mouse
var pointing := false
var held := false
var pointer := Vector2.ZERO
# a finger, and a second one
var finger := -1
var second := -1
var origin := Vector2.ZERO
var stick := Vector2.ZERO

var color := WHITE       ## what the control says: green faster, red back or slower, blue up or down the face, white nothing
var angle := NAN         ## which way it points, in degrees clockwise from right; NAN for nowhere

var _way := 0.0


func _init(p: Player, g: Gfx) -> void:
	player = p
	gfx = g


## How far n is past a dead middle d, as -1 to 1.
static func _past(n: float, d: float) -> float:
	return signf(n) * clampf((absf(n) - d) / (1.0 - d), 0.0, 1.0)


func let_go() -> void:
	finger = -1
	second = -1
	stick = Vector2.ZERO
	held = false


## A finger comes down: the first one steers from there, the second turns harder.
func touch(index: int, at: Vector2) -> void:
	if finger < 0:
		finger = index
		origin = at
		stick = Vector2.ZERO
	elif second < 0:
		second = index


func drag(index: int, at: Vector2) -> void:
	if index != finger:
		return
	stick = at - origin
	if stick.length() > STICK:  # the middle follows a finger that wanders off
		origin = at - stick.limit_length(STICK)
		stick = at - origin


func lift(index: int) -> void:
	if index == second:
		second = -1
	if index == finger:
		finger = -1
		stick = Vector2.ZERO


func read(camera_place: int, screen: Vector2) -> Player.Order:
	var push := Vector2(
		float(_down(KEY_RIGHT, KEY_D)) - float(_down(KEY_LEFT, KEY_A)),
		float(_down(KEY_UP, KEY_W)) - float(_down(KEY_DOWN, KEY_S)))
	var pushing := push != Vector2.ZERO or finger >= 0
	if finger >= 0:
		push = Vector2(stick.x, -stick.y) / STICK
	var button := false
	for pad in Input.get_connected_joypads():
		var axes := Vector2(Input.get_joy_axis(pad, JOY_AXIS_LEFT_X), -Input.get_joy_axis(pad, JOY_AXIS_LEFT_Y))
		if not pushing and axes.length() > 0.2:
			push = axes
			pushing = true
		button = button or Input.is_joy_button_pressed(pad, JOY_BUTTON_A) or Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_RIGHT) > 0.5
	if pushing:
		pointing = false
	if pointing:
		_follow(camera_place, screen)
	else:
		var l := push.length()
		var r := REACH / l if l > 0.22 else 0.0
		order.x = _past(clampf(push.x, -1.0, 1.0), 0.16)
		order.ahead = push.x * r
		order.rise = push.y * r
	order.stall = Input.is_physical_key_pressed(KEY_SHIFT)
	order.hard = held or second >= 0 or button or Input.is_physical_key_pressed(KEY_SPACE)
	order.go = order.stall or order.hard or pushing
	_sign()
	return order


static func _down(a: Key, b: Key) -> bool:
	return Input.is_physical_key_pressed(a) or Input.is_physical_key_pressed(b)


## Where something is on the screen, in pixels.
func _seen(at: Vector3, screen: Vector2) -> Vector2:
	return gfx.camera.unproject_position(at) / Vector2(gfx.view.size) * screen


func _follow(place: int, screen: Vector2) -> void:
	var p := player
	var short := minf(screen.x, screen.y)
	var body := p.pos + p.up * (0.55 * p.sea.k)
	if place == Cameras.EYES or place == Cameras.NOSE:
		var from_nose := place == Cameras.NOSE
		var across := pointer.x - screen.x / 2.0 if from_nose else screen.x / 2.0 - pointer.x
		var side := _past(across / (short * 0.42), 0.08)
		var on := (pointer.y - screen.y * 0.5 if from_nose else screen.y * 0.56 - pointer.y) / (screen.y * 0.3)
		var back := cos(p.th) < -0.1
		var to := p.th + signf(side) * minf(1.0, absf(side) * 2.2) * 1.9
		if not back:
			to = minf(to, 1.4)
		order.x = _past(on, 0.14)
		order.ahead = REACH * (cos(to) if side != 0.0 else -1.0 if back else 1.0)
		order.rise = REACH * sin(to) if side != 0.0 else 0.0
		_way = atan2(pointer.y - screen.y * 0.56, pointer.x - screen.x / 2.0)
		return
	var at := _seen(body, screen)
	var d := pointer - at
	_way = atan2(d.y, d.x)
	var far := 0.0
	if place == Cameras.SHORELINE or place == Cameras.CHANNEL:
		var away := maxf(0.5 * p.sea.k, gfx.camera.global_position.distance_to(body))
		var metre := screen.y / (2.0 * tan(deg_to_rad(gfx.camera.fov) / 2.0) * away)
		var face := metre
		if p.mode != Player.Mode.AIR:
			face = clampf(at.y - _seen(body + p.uphill, screen).y, metre * 0.5, metre)
		order.rise = -d.y / face
		order.ahead = d.x / metre
		far = d.x / clampf(screen.x * 0.19, 100.0, 290.0)
	else:
		far = -d.y / (screen.y * 0.2)
		order.ahead = far * REACH
		order.rise = -d.x / (screen.y * 0.2) * REACH
	order.x = _past(far, 0.10)
	if d.length() < clampf(short * 0.035, 18.0, 30.0):  # right on him: hold this line
		order.x = 0.0
		order.ahead = 0.0
		order.rise = 0.0


func _sign() -> void:
	var o := order
	var go := minf(1.0, o.x * 1.3) if o.x > 0.0 else maxf(minf(1.0, -o.ahead / 2.0) if o.ahead < 0.0 else 0.0, -o.x)
	var up := minf(1.0, absf(o.rise) / 2.0)
	var on := snappedf(smoothstep(0.02, 0.22, maxf(go, up)), 0.25)
	var steep := snappedf(smoothstep(0.38, 0.62, up / (go + up + 1e-6)), 0.25)
	color = WHITE.lerp((GREEN if o.x > 0.0 and o.ahead >= 0.0 else RED).lerp(BLUE, steep), on)
	angle = fposmod(roundf(rad_to_deg(_way) / 15.0) * 15.0, 360.0) if on > 0.0 else NAN
