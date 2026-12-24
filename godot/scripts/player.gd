class_name Player
extends RefCounted
## Riding: a point on the moving wave face, steered by heading, driven by gravity and the push of the pocket.
##
## The place on the wave is x (down the line) and u (the column of the slice, see wave.gd).
## The heading th is 0 down the line, positive up the face, and beyond a quarter turn either way he is going back to the curl.

enum Mode { PADDLE, RIDE, AIR, WIPE, EXIT, LINEUP }

const G := 9.81
const PACE := 0.86  ## the rider and the peel of the wave run on this clock together. 1 was too quick to look real


class Order:
	## What the player asks for.
	var x := 0.0      # pace: 0 keeps up with the curl, 1 is flat out, negative slows
	var ahead := 0.0  # metres down the line from the surfer to where the nose should point
	var rise := 0.0   # and metres up the face
	var hard := false # turn harder
	var stall := false # weight on the tail
	var go := false   # stand up as soon as possible
	var auto := false # the game is riding by itself


class Fall:
	## The board on its own, once the surfer is off it.
	var board := Vector3.ZERO
	var board_q := Quaternion.IDENTITY
	var board_v := Vector3.ZERO
	var tumble := Vector3.ZERO
	var spin := 0.0


class Swing:
	## One continuous turn of the board, judged when it ends.
	var side := 0
	var from := 0.0
	var h := 0.0
	var v := 0.0
	var w := 0.0
	var top := false


var sea: Sea
var wave: Wave
var mode := Mode.PADDLE
var pos := Vector3.ZERO    ## where he is
var normal := Vector3.UP   ## straight out of the water under him
var dir := Vector3.RIGHT   ## where the board points
var along := Vector3.RIGHT ## down the line, on the water
var uphill := Vector3.UP   ## up the face, on the water
var vel := Vector3.ZERO
var up := Vector3.UP       ## out of the deck
var q := Quaternion.IDENTITY
var trail: Array[Array] = []  ## points of the white line: [x, water, width, time, strength]
var events: Array[Dictionary] = []
var head = null            ## where the surfer's head is, once he has been drawn
var stance := -1
var vel_x := 0.0           ## how far he moved in the last frame

var t := 0.0
var x := 0.0
var u := 0.0
var z0 := 0.0
var lift := 0.0
var th := 0.0
var om := 0.0
var v := 0.0
var roll := 0.0
var s := 0.0
var h := 1.0
var barrel := 0.0
var barrel_t := 0.0
var depth := 0.0
var out_t := 0.0
var lip_t := 0.0
var spin := 0.0
var yaw := 0.0
var room := 1.0
var gap := 9.0
var air_t := 0.0
var fall_t := 0.0
var foam_t := 0.0
var stall := 0.0
var sink := 0.0
var popped := 0.0
var back_a := 0.0
var out := false
var aft := false
var why := ""
var run_t := 0.0
var armed := true
var high := 0.0
var strain := 0.0
var edge := 0.0
var bog := 0.0
var wish := 0.0
var go := 0.0
var room_up := 1.0
var room_down := 1.0
var landed := 0.0
var fall := Fall.new()
var sky_lo := 0.0
var sky_hi := 0.0

var _set := 0.0
var _swing := Swing.new()
var _wrap_t := 0.0
var _trail_t := 0.0
var _mu := 1.0
var _toe_y := 0.0
var _toe_z := 0.0
var _crest_y := 0.0
var _tip_y := 0.0
var _tip_z := 0.0
var _gap_out := Vector2(1.0, 0.0)


func _init(the_sea: Sea) -> void:
	sea = the_sea
	wave = sea.wave
	reset(false)


## A wave starts in the water in front of it: prone, well down the line from where it is breaking.
## With late set the wave is already lifting him.
func reset(late: bool) -> void:
	var from := sea.xb + (15.0 if late else 41.0)
	mode = Mode.PADDLE
	t = 0.0
	x = from + Wave.wobble(from)
	u = Wave.TOE + 90
	z0 = 4.6 if late else 11.4
	lift = 0.0
	th = -1.5
	om = 0.0
	v = 1.5
	roll = 0.0
	s = 0.0
	h = 1.0
	barrel = 0.0
	barrel_t = 0.0
	depth = 0.0
	lip_t = 0.0
	spin = 0.0
	yaw = 0.0
	_set = 0.0
	room = 1.0
	gap = 9.0
	air_t = 0.0
	fall_t = 0.0
	foam_t = 0.0
	stall = 0.0
	sink = 0.0
	popped = 0.0
	_swing = Swing.new()
	back_a = 0.0
	out = false
	aft = false
	why = ""
	run_t = 0.0
	armed = true
	high = 0.0
	strain = 0.0
	edge = 0.0
	bog = 0.0
	wish = 0.0
	go = 0.0
	room_up = 1.0
	room_down = 1.0
	trail.clear()
	u = _front_at(z0)
	_solve()
	_orient(1.0)


## A point of the water at column c of the slice at world x.
func _water(at_x: float, c: float) -> Vector3:
	wave.cut(at_x, sea.xb)
	var p := wave.point(c)
	return Vector3(at_x, p.y, p.x)


## Where he is on the wave, and which way the water slopes there.
func _solve() -> void:
	# the slope under the whole length of a board, not of a single ripple
	var r := 0.62 * sea.k
	along = (_water(x + r, u) - _water(x - r, u)).normalized()
	wave.cut(x, sea.xb)
	s = wave.s
	var here := wave.point(u)
	pos = Vector3(x, here.y, here.x)
	var rise := wave.point(u - 2.0) - wave.point(u + 2.0)
	uphill = Vector3(0.0, rise.y, rise.x)
	_mu = maxf(uphill.length() / 4.0, 1e-3)
	uphill = uphill.normalized()
	uphill = (uphill - along * uphill.dot(along)).normalized()
	normal = along.cross(uphill).normalized()
	var toe := wave.point(Wave.TOE)
	_toe_y = toe.y
	_toe_z = toe.x
	_crest_y = wave.point(Wave.CREST).y
	h = clampf((pos.y - _toe_y) / (_crest_y - _toe_y), 0.0, 1.2)
	var tip := wave.point(Wave.TIP)
	_tip_y = tip.y
	_tip_z = tip.x
	var arc := wave.sky_arc(u)
	sky_lo = arc.x
	sky_hi = arc.y


## The column of the unbroken face, or the flat in front of it, that lies z ahead of the crest line.
func _front_at(z: float) -> float:
	wave.cut(x, sea.xb)
	var lo := Wave.TIP - 34.0
	var hi := Wave.COLUMNS - 4.0
	for i in 18:
		var m := (lo + hi) / 2.0
		if wave.point(m).x < z:
			lo = m
		else:
			hi = m
	return (lo + hi) / 2.0


func _say(event: String, points := 0.0, big := false) -> void:
	events.append({name = event, points = points, big = big})


func step(dt: float, ask: Order) -> void:
	dt *= PACE
	t += dt
	match mode:
		Mode.PADDLE: _paddle(dt, ask)
		Mode.RIDE: _ride(dt, ask)
		Mode.AIR: _air(dt, ask)
		Mode.WIPE: _tumble(dt)
		Mode.EXIT:
			fall_t += dt
			x += v * dt
			v *= 1.0 - 0.25 * dt
			u = maxf(Wave.CREST - 26, u - dt * 26.0)
			th *= 1.0 - dt * 2.0
			om *= 1.0 - dt * 3.0
			_solve()
			_orient(dt)


## Stroking for shore while the wave comes in from behind, lifts the board and starts to carry it.
func _paddle(dt: float, ask: Order) -> void:
	var raised := h if pos.z < _toe_z else 0.0
	lift = maxf(lift, smoothstep(0.10, 0.58, raised))
	var kick := 1.9 + 0.7 * smoothstep(6.0, 3.0, z0)
	v = lerpf(kick, 6.2, lift * lift)
	# the water itself slides toward the wave, and he has to gain on it
	z0 -= (lerpf(Wave.FLOW, Wave.TRAVEL, smoothstep(6.0, 3.4, z0)) - kick) * (1.0 - 0.96 * lift) * dt
	x += lerpf(0.25, 5.0, lift * lift) * dt
	th = lerpf(-1.5, -0.72, lift)
	om = 0.0
	u = _front_at(z0)
	_solve()
	_orient(dt)
	vel = dir * v
	if (ask.go and raised > 0.40) or raised > 0.46 or s > -6.0:
		mode = Mode.RIDE
		popped = 0.0
		t = 0.0
		v = 5.6
		_say("up")


func _tumble(dt: float) -> void:
	fall_t += dt
	vel.y -= G * dt * 0.9 / PACE
	vel *= 1.0 - 0.5 * dt
	pos += vel * dt
	var y := top_at(pos.x, pos.z).x
	if pos.y < y - 0.25:
		pos.y += (y - 0.25 - pos.y) * minf(1.0, dt * 7.0)
		vel.y *= 1.0 - 4.0 * dt
		vel.x *= 1.0 - 1.5 * dt
	q = (q * turn_xyz(fall.tumble * dt)).normalized()
	fall.board_v.y -= G * dt
	fall.board += fall.board_v * dt
	var yb := top_at(fall.board.x, fall.board.z).x
	if fall.board.y < yb + 0.02:
		fall.board.y = yb + 0.02
		fall.board_v *= 1.0 - 3.0 * dt
		fall.spin *= 1.0 - 2.0 * dt
	fall.board_q = (fall.board_q * turn_xyz(Vector3(fall.spin, 0.0, fall.spin * 1.4) * dt)).normalized()


static func turn_xyz(a: Vector3) -> Quaternion:
	return Quaternion(Vector3.RIGHT, a.x) * Quaternion(Vector3.UP, a.y) * Quaternion(Vector3.BACK, a.z)


## How far up the face a line can be held here, and how far down it is to the bottom, measured along the water.
func _holds() -> void:
	wave.cut(x, sea.xb)
	var here := Vector2(pos.z, pos.y)
	var limit := lerpf(lerpf(0.20, 0.28, smoothstep(-5.0, -1.0, s)), 0.12, smoothstep(0.5, 3.0, s))
	var top := _toe_y + 0.87 * (_crest_y - _toe_y)
	var lo := Wave.TIP + 11.0
	var hi := float(Wave.TOE)
	for i in 9:
		var m := (lo + hi) / 2.0
		var slope := wave.point(m - 1.0) - wave.point(m + 1.0)
		if -slope.x > limit * maxf(slope.length(), 1e-9) and wave.point(m).y < top:
			hi = m
		else:
			lo = m
	room_up = wave.point(hi).distance_to(here) * (1.0 if u > hi else -1.0)
	var bottom := Wave.TOE + 5.0
	room_down = wave.point(bottom).distance_to(here) * (1.0 if u < bottom else -1.0)


## The nose follows the pointer. The board swings toward it at one steady rate, faster when asked to turn hard, all the way round
## and for as long as it is asked to.
func _ride(dt: float, ask: Order) -> void:
	popped += dt
	run_t += dt
	if th > 2.4:
		_wind(-TAU)
	elif th < -3.95:
		_wind(TAU)
	var early := popped < 0.38
	var onward := cos(th) > -0.1
	var want_go := clampf(ask.x, -1.0, 1.0)
	var ahead := ask.ahead
	var rise := clampf(ask.rise, -8.0, 8.0)
	if early:
		want_go = maxf(want_go, 0.2)
		ahead = 2.0
		rise = -1.4
	# Pointing behind him turns him round. Only close to the curl is there no room for that: there his weight goes back and he
	# waits for the lip.
	var lean := 0.3 + 0.15 * absf(rise)
	aft = (ahead != 0.0 or rise != 0.0) and ahead < (lean if aft else -lean) and not early
	var behind := aft
	var slow := 1.0 if ask.stall else 0.0
	if behind and onward and s > -2.5:
		slow = maxf(slow, clampf(-ahead / 2.5, 0.0, 1.0))
		behind = false
		ahead = 2.0
	elif behind:
		slow = 0.0
	else:
		slow = maxf(slow, -want_go)
	if slow > 0.0:
		want_go = -slow
	elif behind:
		want_go = 0.0
	_holds()
	var top := room_up
	var bottom := room_down
	# the lip is there to be hit once for every time the rider comes down for speed; otherwise pointing high holds a high line
	if h < 0.5 or rise < 0.15:
		armed = true
	var attack := armed and not early and rise > top + (1.3 if s > 2.2 else 0.55)
	var dive := rise < -bottom - 2.4 and want_go > -0.4 and h > 0.07
	high = 0.9 if h > 0.74 else maxf(0.0, high - dt)

	var climb := v * sin(th)
	var hard := 1.45 if ask.hard else 1.0
	var to := rise if attack else clampf(rise, -9.0 if dive else -bottom, top)
	to -= climb * 0.15 / hard
	if not dive:
		to = maxf(to, -bottom - minf(0.0, climb) * 0.24 / hard)  # starts the bottom turn before the bottom
	var own := to > -bottom and to < top
	var aim := atan2(to, minf(ahead, -1.2) if behind else maxf(ahead, 1.2))
	if not behind:
		aim *= 1.0 - 0.3 * slow
	# not out onto the flat, and not over the top: level off there, facing the way he is going
	var flat := maxf(0.0, pos.z - _toe_z - 1.2)
	if flat > 0.0:
		var level := minf(0.9, 0.12 * flat)
		if sin(aim) < sin(level):
			aim = PI - level if cos(aim) < 0.0 else level
			own = false
	var at_lip := normal.y < lerpf(0.15, 0.24, smoothstep(-5.0, -1.0, s)) * smoothstep(4.0, 1.5, s) + 0.10 * smoothstep(1.5, 4.0, s) or u < Wave.TIP + 10
	if at_lip and sin(th) > -0.1:
		if s < -6.5 and climb > 5.8 and attack and rise > top + (1.2 if ask.auto else 3.8) and th > 1.04 and th < 1.9:
			_launch(climb)
			return
		if s > 3.3 and s < 9.0 and attack and climb > 2.8:
			wipe("Pulled over with the lip")
			return
		lip_t = 0.35
		armed = false
		aim = _under(aim, 0.55)
	lip_t = maxf(0.0, lip_t - dt)
	var lip := lip_t > 0.0
	if lip and s > 0.0:
		aim = _under(aim, 0.35)
	# the short way round; but turning back he swings down the face, not up over the lip, unless the pointer is clearly up there
	var over := 2.6 if lip else lerpf(0.3, 1.2, smoothstep(0.4, 2.0, bottom))
	var d := fposmod(aim - th + PI, TAU) - PI
	var other := d - TAU if d > 0.0 else d + TAU
	if _cost(other, over) < _cost(d, over):
		d = other
	var rate := 2.4 * hard * (1.35 if lip else 1.0)
	var want := clampf(d * 6.0, -rate, rate)
	var change := absf(want - om)
	wish = clampf(d * 2.6, -rate, rate)  # where he means to go, for the body to lead with

	# thrown from one rail to the other again and again at speed, the board catches an edge
	strain = maxf(0.0, strain - dt * 0.5)
	if change > 2.2 and want * om < 0.0 and signf(want) != edge:
		edge = signf(want)
		if not lip and own and v > 6.0:
			strain += 0.46 * minf(1.0, (change - 1.2) / 2.6) * (0.7 + 0.3 * smoothstep(7.0, 12.0, v))
	om += (want - om) * (1.0 - exp(-dt * 15.0))
	th += om * dt
	var forward := (1.0 + cos(th)) / 2.0  # 1 down the line, 0 back at the curl
	# the curl waits for a surfer who turns back to it, until he has come round and has his speed again
	if forward < 0.3:
		out = true
	elif forward > 0.9 and (v > 6.8 or s < 1.0) or slow > 0.2:
		out = false
	var waits := maxf(maxf(1.0 if behind else 0.0, smoothstep(0.75, 0.35, forward)), 0.85 if out else 0.0)
	back_a += (waits - back_a) * minf(1.0, dt * (6.0 if waits > back_a else 2.2))

	# speed: the slope and the pocket push; the rider's weight forward lets it run, weight on the tail stops it
	var fall_line := cos(th) * along.y + sin(th) * uphill.y
	var steep := smoothstep(0.15, 0.75, 1.0 - maxf(0.0, normal.y))
	var power := smoothstep(-24.0, -7.0, s) * (0.3 + 0.7 * maxf(steep, 0.35 * smoothstep(3.2, 0.0, flat))) * maxf(0.0, cos(th * 0.8))
	# too far out in front, or too far out on the flat, nothing pushes any more: the board slows, settles into the water, and in
	# the end goes under
	var dead := maxf(smoothstep(-16.5, -26.0, s), smoothstep(1.2, 4.2, flat) * smoothstep(-2.0, -7.0, s)) * (1.0 - wave.deep_at(x)) * (1.0 - 0.65 * back_a)
	sink = clampf(sink + dt * (dead * (0.16 + 0.62 * smoothstep(6.4, 3.6, v)) if dead > 0.12 else -0.9 * smoothstep(3.0, 5.5, v)), 0.0, 1.05)
	var pace := 7.15 - 0.45 * smoothstep(-7.0, -16.0, s)
	pace += (4.3 * smoothstep(-28.0, -13.0, s) if want_go > 0.0 else 3.4 + 0.6 * smoothstep(-5.0, -12.0, s)) * want_go
	pace = (pace - 4.4 * dead) * (1.0 - 0.45 * sink)
	pace = lerpf(4.4, pace, smoothstep(0.1, 0.7, forward))  # back toward the curl nothing pushes him
	if s > 3.0 and want_go > -0.35:
		pace += clampf((s - 5.0) * 0.4, -0.4, 2.4)
	var push := (1.4 + 3.4 * power) * (1.0 + 0.35 * maxf(0.0, want_go))
	var brake := 1.0 + 6.4 * slow + 6.0 * smoothstep(0.7, 0.2, forward) + 3.2 * dead + 2.0 * sink
	var acc := -G * fall_line * 0.62 + clampf((pace - v) * 1.9, -brake, push) - absf(om) * v * 0.030 - flat * 0.8
	if om > 0.5 and h < 0.45:
		acc += 3.2 * minf(1.3, om) * (1.0 - slow)
	if v > 11.0:
		acc -= (v - 11.0) * 0.9
	if absf(th) > 1.7:
		acc -= 1.2
	stall += (slow - stall) * minf(1.0, dt * 9.0)
	go += (want_go - go) * minf(1.0, dt * 7.0)
	v = clampf(v + acc * dt, 2.5, 14.5)
	bog = bog + dt if v < 2.6 and s < 3.0 and popped > 1.5 and sink < 0.1 and back_a < 0.1 else 0.0

	# move
	var tubed := smoothstep(0.5, 2.5, s)
	var rising := v * sin(th)
	if rising > 0.0:
		rising *= lerpf(1.0, smoothstep(0.0, 0.30, normal.y), tubed)
	var ceiling := lerpf(-0.02, 0.14, tubed)
	if normal.y < ceiling:
		rising -= (ceiling - normal.y) * 9.0  # nobody rides the ceiling
	if rising < 0.0:
		rising *= 1.0 - 0.6 * back_a * smoothstep(-1.5, 1.5, pos.z - _toe_z)  # the wave keeps drawing him in while he comes round
	x += v * cos(th) * along.x * dt
	var du := -rising / _mu * dt - Wave.TRAVEL * 0.16 * smoothstep(1.5, 6.0, flat + 1.2) / _mu * dt
	u = clampf(u + du, Wave.CREST + 6, Wave.COLUMNS - 60)
	_solve()
	if normal.y < 0.06 and u < Wave.INNER + 12:
		u += (6.0 + 40.0 * (0.06 - normal.y)) * dt / maxf(_mu, 0.02) * 0.05
		u = minf(u, Wave.INNER + 14)
		_solve()
		lip_t = maxf(lip_t, 0.12)
	vel = along * (v * cos(th)) + uphill * (v * sin(th))
	_orient(dt)
	_judge(dt)
	_dangers(dt, dive)
	_trail_t += dt
	if _trail_t > 0.0225:
		_trail_t = 0.0
		var wide := 1.0 + 1.1 * smoothstep(0.5, 0.12, sea.k)
		var back := 0.74 * sea.k
		var tail := x - back * cos(th) * along.x
		wave.cut(tail, sea.xb)
		var water := wave.mark(u + back * sin(th) / _mu) + Wave.FLOW * sea.moment
		trail.append([tail, water, (0.11 + 0.08 * minf(2.0, absf(om))) * sea.k * wide, sea.moment,
			(0.55 + 0.3 * minf(1.0, absf(om))) * smoothstep(0.05, 0.7, popped)])
		if trail.size() > 130:
			trail.pop_front()


func _under(aim: float, a: float) -> float:
	if sin(aim) > -sin(a):
		return a - PI if cos(aim) < 0.0 else -a
	return aim


## How little he likes to turn by b: long turns, turns that go over the top, and turns against the one he is making cost more.
func _cost(b: float, over: float) -> float:
	var lo := minf(th, th + b)
	var top := PI / 2.0 + TAU * ceilf((lo - PI / 2.0) / TAU)
	return absf(b) + (over if top < maxf(th, th + b) else 0.0) - (0.5 if b * om > 0.3 else 0.0)


## The same heading, counted a whole turn on or back.
func _wind(a: float) -> void:
	th += a
	_swing.from += a


func _dangers(dt: float, dive: bool) -> void:
	var dz := _tip_z - pos.z
	var under := dz > 0.15 and u > Wave.INNER - 30 and s > 2.2 and _tip_y > _toe_y + 0.15 or dz > 0.15 and s > 9.0 and s < 13.6
	barrel += ((1.0 if under and s > 3.0 else 0.0) - barrel) * minf(1.0, dt * 7.0)
	var inside := under and s > 3.4
	if inside:
		barrel_t += dt
		depth = maxf(depth, s - 3.0)
		out_t = 0.0
	elif barrel_t > 0.0:
		out_t += dt
		if out_t > 0.35:
			var b := barrel_t
			if b > 0.65:
				_say("Deep barrel" if b > 3.0 else "Barrel" if b > 1.3 else "Head dip", 1.4 + 2.0 * b + depth * 0.12 * b if b > 0.8 else 0.45, b > 1.3)
			barrel_t = 0.0
			depth = 0.0
			out_t = 0.0
	if popped < 1.2:
		return
	if strain > 1.0:
		return wipe("Caught a rail")
	if sink >= 1.0:
		return wipe("Sank on the flat", true)
	if bog > 0.8:
		return wipe("Ran out of speed", true)
	if dive and high > 0.0 and h < 0.09 and th < -0.85 and th > -1.8 and v > 8.0:
		return wipe("Buried the nose")
	var head_y := pos.y + (0.95 if stall > 0.4 or barrel > 0.5 else 1.35) * minf(sea.k, 1.2)
	if s > 4.0 and s < 13.0 and dz < 0.20 and dz > -0.60 and _tip_y < head_y and _tip_y > pos.y - 0.3:
		return wipe("The lip landed on you")
	foam_t = foam_t + dt if s > 11.4 else maxf(0.0, foam_t - dt * 2.0)
	if foam_t > 0.24 or s > 14.5:
		return wipe("The foam ball got you" if barrel_t > 0.4 else "Caught by the whitewater")
	if s < -46.0:
		finish("Outran the wave")


## A turn is one continuous swing of the board; judge it when the swing ends.
func _judge(dt: float) -> void:
	var k := _swing
	var side := 0 if absf(om) < 0.32 else int(signf(om))
	if k.side != 0 and side != k.side:
		_score(k)
		k.side = 0
	if side != 0 and k.side == 0:
		k.side = side
		k.from = th
		k.h = h
		k.v = v
		k.w = 0.0
		k.top = false
	if k.side != 0:
		k.top = k.top or lip_t > 0.0
		k.h = maxf(k.h, h) if k.side < 0 else minf(k.h, h)
		k.v = maxf(k.v, v)
		k.w = maxf(k.w, absf(om))
	_wrap_t = maxf(0.0, _wrap_t - dt)


func _score(k: Swing) -> void:
	var swing := absf(th - k.from)
	if popped < 1.0 or swing < 0.85:
		return
	var power := clampf((k.v - 4.0) / 5.5, 0.25, 1.4) * clampf(swing / 1.7, 0.5, 1.5) * clampf(k.w / 1.8, 0.6, 1.25)
	if absf(th) > 1.4 and swing > 1.3:
		_say("Cutback", 1.35 * power + 0.3)
		_wrap_t = 5.0
	elif absf(k.from) > 1.4 and swing > 1.3 and _wrap_t > 0.0 and s > -2.0:
		_say("Roundhouse", power + 0.3, true)
		_wrap_t = 0.0
	elif absf(k.from) > 1.4:
		return
	elif k.side < 0 and (k.h > 0.58 or k.top):
		_say("Off the lip" if swing > 1.45 else "Top turn", (1.45 if swing > 1.45 else 0.75) * power, swing > 1.45 and power > 0.8)
	elif k.side > 0 and k.h < 0.45 and swing > 1.25:
		_say("Bottom turn", 0.3 * power)


func _launch(climb: float) -> void:
	mode = Mode.AIR
	air_t = 0.0
	spin = 0.0
	vel = along * (v * cos(th) * 0.9 + 1.6) + uphill * climb
	vel.y = minf(5.3, maxf(vel.y, climb * 0.72) + 0.5)
	vel.z = 1.35
	yaw = atan2(-vel.z, vel.x) + 0.9
	_say("air")


func _air(dt: float, ask: Order) -> void:
	air_t += dt
	run_t += dt
	vel.y -= G * dt * 0.92 / PACE
	pos += vel * dt
	x = pos.x
	var twist := 6.8 * smoothstep(0.3, 0.7, -ask.x) if ask.x < -0.3 else 0.0
	om += (twist - om) * minf(1.0, dt * 6.0)
	spin += om * dt
	var aim := atan2(-vel.z, vel.x)
	if twist == 0.0:
		yaw += wrapf(aim - yaw, -PI, PI) * minf(1.0, dt * 6.5)
	yaw += om * dt
	wave.cut(x, sea.xb)
	s = wave.s
	var tip := wave.point(Wave.TIP)
	_tip_z = tip.x
	_tip_y = tip.y
	var top := top_at(x, pos.z)
	dir = Vector3(cos(yaw), clampf(vel.y * 0.06, -0.4, 0.4), -sin(yaw)).normalized()
	var left := Vector3(0.0, 1.0, 0.25).cross(dir).normalized()
	q = q.slerp(Quaternion(Basis(left, dir.cross(left), dir)), minf(1.0, dt * 9.0)).normalized()
	if air_t > 0.12 and pos.y <= top.x + 0.03 and vel.y < 0.0:
		var off := absf(wrapf(aim - yaw, -PI, PI))
		var turned := roundi(absf(spin) / PI) * 180
		u = maxf(top.y, Wave.TIP + 8)
		if s > 8.0:
			return wipe("Landed in the whitewater")
		if off > 1.05 and off < 2.2 or not ask.auto and ask.rise > 2.1:  # or still looking up at the sky
			return wipe("Lost the landing")
		mode = Mode.RIDE
		_solve()
		th = -0.75
		om = 0.0
		_swing = Swing.new()
		v = clampf(Vector2(vel.x, vel.y * 0.45).length() * (0.8 if off > 0.8 else 1.0), 5.0, 12.0)
		lip_t = 0.3
		_say("%d air" % turned if turned >= 540 else "360 air" if turned >= 360 else "Air reverse" if turned >= 180 else "Air",
			1.4 + air_t * 1.6 + turned / 360.0 * 2.4, true)
		landed = 1.0
	if pos.y < -4.0:
		wipe("Lost the landing")


## Gap between the rider's head and the face or the lip, so the body leans away before it touches the water.
func _headroom() -> float:
	return gap_to(head, 22) if head != null and s > -4.0 else 9.0


## The nearest water to a point beside the wave: how far (negative is under water). way_out() then says which way is out.
func gap_to(at: Vector3, n: int) -> float:
	var best := 9.0
	_gap_out = Vector2(1.0, 0.0)
	var from := maxf(u + 6.0, Wave.TOE + 30.0 if n > 22 else 0.0)
	var du := (from - (Wave.TIP + 2)) / n
	if du <= 0.0:
		return best
	wave.cut(at.x + (0.1 if n < 30 else 0.0), sea.xb)
	var here := Vector2(at.z, at.y)
	var a := wave.point(from)
	for i in range(1, n + 1):
		var b := wave.point(from - i * du)
		var line := b - a
		var l := line.length_squared() + 1e-6
		var away := here - a - line * clampf((here - a).dot(line) / l, 0.0, 1.0)
		var r := away.length()
		if away.x * line.y - away.y * line.x < 0.0:
			r = -r
		if absf(r) < absf(best):
			best = r
			_gap_out = Vector2(-line.x, line.y) / sqrt(l)
		a = b
	return best


## After gap_to(): the way out of the water, with nothing along the line.
func way_out() -> Vector3:
	return Vector3(0.0, _gap_out.x, _gap_out.y)


## The highest water at a spot: its height, and its column.
func top_at(at_x: float, z: float) -> Vector2:
	var best := -9.0
	var column := float(Wave.TOE)
	wave.cut(at_x, sea.xb)
	var a := wave.point(Wave.EDGE)
	var c := Wave.EDGE + 3
	while c < Wave.COLUMNS - Wave.EDGE:
		var b := wave.point(c)
		if (a.x - z) * (b.x - z) <= 0.0:
			var f := 0.0 if absf(b.x - a.x) < 1e-5 else (z - a.x) / (b.x - a.x)
			var y := a.y + (b.y - a.y) * f
			if y > best:
				best = y
				column = c - 3 + 3.0 * f
		a = b
		c += 3
	return Vector2(best, column)


## The board follows the surface and leans into its turns.
func _orient(dt: float) -> void:
	dir = along * cos(th) + uphill * sin(th)
	var want := 0.0 if mode == Mode.PADDLE else clampf(atan(v * om * PACE * PACE / G) * 0.74, -0.95, 0.95)
	roll += (want - roll) * minf(1.0, dt * 12.0)
	up = normal
	if mode == Mode.RIDE or mode == Mode.EXIT:
		_set += (0.62 * room * smoothstep(0.12, 0.75, 1.0 - normal.y) * (1.0 - 0.75 * smoothstep(0.35, 1.6, absf(om))) * absf(cos(th)) - _set) * minf(1.0, dt * 9.0)
		gap = _headroom() / sea.k if mode == Mode.RIDE else 9.0
		room = clampf(room + clampf(gap - 0.36, -0.3, 0.12) * 22.0 * dt, -0.7, 1.0)
		up.y += _set
		up = up.normalized()
	var left := up.cross(dir).normalized()
	up = (up + left * tan(roll * 0.85)).normalized()
	if up.y < 0.12:  # laid right over at the lip, but never upside down
		var y := 0.12 - 0.28 * (1.0 - exp((up.y - 0.12) / 0.28))
		var side := Vector2(up.x, up.z).length()
		var k := sqrt(1.0 - y * y) / (side if side > 0.0 else 1.0)
		up = Vector3(up.x * k, y, up.z * k)
	var f := (dir + normal * 0.05).normalized()
	left = up.cross(f).normalized()
	up = f.cross(left)
	q = q.slerp(Quaternion(Basis(left, up, f)), 1.0 if dt >= 1.0 else minf(1.0, dt * 20.0)).normalized()


## Off he comes. soft: he topples off a board that has stopped under him, instead of being thrown.
func wipe(reason: String, soft := false) -> void:
	if mode == Mode.WIPE or mode == Mode.EXIT:
		return
	why = reason
	mode = Mode.WIPE
	fall_t = 0.0
	var m := 0.3 if soft else 1.0
	vel *= 0.7
	vel.y = maxf(vel.y * 0.3, 0.0) + 1.6 * m
	vel.z += 0.8
	fall.board = pos + normal * (0.06 * sea.k)
	fall.board_q = q
	fall.board_v = Vector3(vel.x * 0.6, 3.6 * m, (1.6 + randf() - 0.5) * m)
	fall.tumble = Vector3((3.2 + (randf() - 0.5) * 2.0) * (0.5 if soft else 1.0), (randf() - 0.5) * 3.0 * m, (2.5 + (randf() - 0.5) * 3.0) * m)
	fall.spin = (5.0 + (randf() - 0.5) * 3.0) * m
	if barrel_t > 0.8:
		_say("Barrel, not made", 0.4 + barrel_t * 0.35)
	barrel_t = 0.0
	_say("wipe")


func finish(reason: String) -> void:
	if mode == Mode.WIPE or mode == Mode.EXIT:
		return
	if barrel_t > 0.45:
		_say("Barrel", 1.4 + 2.0 * barrel_t, true)
	why = reason
	mode = Mode.EXIT
	fall_t = 0.0
	barrel_t = 0.0
	barrel = 0.0
