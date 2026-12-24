class_name Motion
extends RefCounted
## Makes the surfer move like a person, and throws the water he stirs up. All show: nothing here affects the riding.
##
## The player steers the board, but it should look as if the surfer does: he looks and opens his shoulders toward where he wants
## to go, rolls his weight onto that rail, and only then the board comes round.

var player: Player
var surfer: Surfer
var gfx: Gfx
var sea: Sea

var _wish := 0.0
var _last_v := NAN
var _beat := 0.0
var _beat_t := 0.0
var _shade := 0.0
var _tube := 0.0
var _hand_under := [null, null]
var _kick := 0.0
var _drip := 0.0
var _rail := 0.0
var _splash := 0.0
var _jets := []


func _init(p: Player, s: Surfer, g: Gfx) -> void:
	player = p
	surfer = s
	gfx = g
	sea = p.sea


static func _ease(dt: float, rate: float) -> float:
	return 1.0 - exp(-dt * rate)


static func _n() -> float:
	return randf() + randf() - 1.0


## A new wave: lying on the board, waiting.
func start() -> void:
	surfer.weights = {prone = 1.0}
	surfer.pose(0.0)
	surfer.flail = 0.0
	surfer.fresh = true
	player.head = null
	_hand_under = [null, null]
	_jets = []


func step(dt: float, clock: float, claim: bool) -> void:
	var p := player
	var st := surfer
	var side := 1.0 if st.stance < 0 else -1.0
	var riding := p.mode == Player.Mode.RIDE
	var tucked := maxf(p.stall * 0.55, p.barrel)
	st.time += dt
	st.flail = 0.0
	st.paddle_on = false
	st.upright = maxf(-0.4, p.room)
	st.k = sea.k * (1.0 - 0.24 * smoothstep(1.7, 3.6, sea.k) * p.barrel)  # a grown surfer hardly fits a barrel on a 1 m wave

	var wish := clampf(p.wish * side, -3.0, 3.0) if riding else 0.0
	_wish += (wish - _wish) * _ease(dt, 9.0)
	var turning := lerpf(p.om * side, _wish, 0.5)
	var a := 1.0 - exp(-absf(turning) / 0.95)
	st.turn += ((clampf(turning / 1.9, -1.0, 1.0) if riding else 0.0) - st.turn) * _ease(dt, 10.0)
	st.lead += (clampf(-_wish / 1.3, -1.0, 1.0) - st.lead) * _ease(dt, 12.0)
	st.load += ((1.0 + absf(p.om) * p.v / 9.81 * 0.85 if riding else 0.3 if p.mode == Player.Mode.AIR else 1.0) - st.load) * _ease(dt, 11.0)
	var faster := 0.0 if dt <= 0.0 or is_nan(_last_v) else clampf((p.v - _last_v) / dt / 5.0, -1.0, 1.0)
	_last_v = p.v
	st.drive += (faster - st.drive) * _ease(dt, 4.0)
	st.fore += ((clampf(p.go, -1.0, 1.0) * (1.0 - 0.8 * tucked) if riding else 0.0) - st.fore) * _ease(dt, 5.0)
	# between turns he never stands still: down and up through the legs, weight from rail to rail, quicker and harder when asked for speed
	var calm := (1.0 - 0.75 * a) * (1.0 - 0.85 * p.barrel) if riding and p.popped > 0.9 else 0.0
	var fast := smoothstep(0.2, 0.9, p.go) * smoothstep(12.5, 9.5, p.v)
	_beat += (calm * lerpf(0.78, 1.0, fast) * (1.0 - 0.3 * p.stall) - _beat) * _ease(dt, 3.0)
	_beat_t += dt * (lerpf(2.9, 5.2, fast) + 0.7 * sin(st.time * 0.73) + 0.4 * sin(st.time * 1.31))
	var swell := 0.78 + 0.22 * sin(st.time * 0.57 + 1.0)
	var mood := sin(st.time * 0.83 + 2.0) + 0.6 * sin(st.time * 1.37)
	st.pump = _beat * swell * (sin(_beat_t) - 0.22 * cos(2.0 * _beat_t))
	st.side = _beat * swell * sin(_beat_t - 1.1)
	# the chatter of the board over the water, stronger when it is close to catching a rail
	var d := p.pos.x
	var chop := clampf(p.v / 9.0, 0.3, 1.2) * (1.0 - 0.4 * tucked) if riding or p.mode == Player.Mode.EXIT else 0.0
	st.bump = chop * (0.004 * sin(d * 1.9) + 0.003 * sin(d * 3.3 + 1.0))
	var tip := chop * 0.006 * cos(d * 1.9) - (0.035 * st.fore + 0.02 * st.pump if riding else 0.0) - 0.20 * p.sink
	var rock := chop * p.strain * 0.10 * sin(d * 5.3) - side * 0.13 * st.side + (0.16 * p.sink * sin(st.time * 5.1) if riding else 0.0)
	var swing := side * 0.07 * _beat * cos(_beat_t - 0.3) if riding else 0.0
	# the eyes go first
	var look: Vector3
	if p.mode == Player.Mode.AIR:
		look = p.vel.normalized()
		look.y = -0.25
	else:
		var way := p.th + clampf(lerpf(p.om, p.wish, 0.6) * 0.55, -1.1, 1.1)
		look = p.along * cos(way) + p.uphill * sin(way)
	look.y = look.y * 0.6 + (0.06 if p.barrel > 0.3 else 0.0)
	st.look_to = look.normalized()

	var w := {}
	match p.mode:
		Player.Mode.PADDLE:
			var lift := smoothstep(0.70, 0.92, p.lift) * 0.75
			w.prone = 1.0 - lift
			w.push = lift
			st.paddle += dt * lerpf(0.95, 1.45, smoothstep(0.02, 0.4, p.lift))
			st.paddle_on = p.lift < 0.72
			if st.paddle_on:
				_paddle_splash(dt)
		Player.Mode.AIR:
			w.air = 1.0
		Player.Mode.WIPE:
			w.loose = 1.0
			st.flail = minf(1.0, p.fall_t * 3.0)
		_:
			w = _stance(p, dt, clampf(tucked, 0.0, 1.0), a, turning, side, calm, fast, mood)
			if p.mode == Player.Mode.EXIT and claim:
				w.claim = 1.6
	st.weights = w
	st.pose(minf(dt, 0.05))
	var at := p.pos
	if p.mode != Player.Mode.WIPE and p.mode != Player.Mode.AIR:
		at += p.normal * ((0.034 + st.bump - 0.40 * p.sink * p.sink) * sea.k)
	st.place(at, (p.q * Player.turn_xyz(Vector3(-tip, swing, rock))).normalized(), p.fall if p.mode == Player.Mode.WIPE else null)
	var on_water := riding or p.mode == Player.Mode.EXIT or p.mode == Player.Mode.PADDLE
	st.finish(smoothstep(2.4, 6.5, p.v) if on_water else 0.0, 1.4 * sea.k / st.k if p.mode == Player.Mode.WIPE else 0.0)
	p.head = st.spots[st.bone.head] + p.up * (0.1 * sea.k)
	_drag_hands(dt)
	_shadow(dt)


## The mix of poses for someone on his feet.
func _stance(p: Player, dt: float, tuck: float, a: float, turning: float, side: float, calm: float, fast: float, mood: float) -> Dictionary:
	var w := {}
	var hurry := smoothstep(0.1, 0.9, p.go)
	w.trim = maxf(0.05, (1.0 - a) * (1.0 - tuck) * (1.0 - 0.8 * hurry))
	w.low = 1.3 * calm * smoothstep(0.15, 0.9, mood) * (1.0 - tuck)
	w.tall = 1.1 * calm * smoothstep(-0.15, -0.9, mood) * (1.0 - tuck) * (1.0 - fast)
	w.fast = (1.0 - a) * (1.0 - tuck) * 0.8 * hurry
	w["grab" if surfer.stance < 0 else "grab_back"] = 1.6 * smoothstep(0.15, 0.6, p.barrel)
	w.stall = p.stall * (1.0 - p.barrel) * 0.9
	w[("toe" if turning > 0.0 else "heel") + ("_low" if turning * side > 0.0 else "_top")] = a * (1.0 - tuck * 0.8) * 1.15
	if p.popped < 0.26:  # hands still on the deck
		for k: String in w:
			w[k] *= 0.1
		w.push = 1.0
	elif p.popped < 1.1:
		var f := smoothstep(1.1, 0.4, p.popped)
		for k: String in w:
			w[k] *= 1.0 - 0.8 * f
		w.crouch = f * 0.9
	if p.landed > 0.0:
		p.landed = maxf(0.0, p.landed - dt * 1.6)
		w.crouch = w.get("crouch", 0.0) + p.landed * 2.0
	if p.sink > 0.05 and p.mode == Player.Mode.RIDE:
		var f := minf(1.0, p.sink * 1.4)
		for k: String in w:
			w[k] *= 1.0 - 0.85 * f
		w.sink = f
	return w


## Hands digging for the wave, and the kick of the feet as it picks the board up.
func _paddle_splash(dt: float) -> void:
	var p := player
	var k := sea.k
	for i in 2:
		var hand := surfer.spots[surfer.arms[i].finger]
		var d := (hand - p.pos).dot(p.normal)
		var under := d < 0.02 * k
		var was = _hand_under[i]
		_hand_under[i] = under
		if not under:
			continue
		var n := 9 if was == false else 1 if randf() < dt * 40.0 else 0
		for j in n:
			gfx.spray.emit(hand.x + _n() * 0.08 * k, hand.y - d + 0.02 * k, hand.z + _n() * 0.08 * k,
				_n() * 0.5, 0.3 + 1.1 * randf() * sqrt(k), -0.6 - Wave.TRAVEL * 0.5 + _n() * 0.5,
				0.2 + randf() * 0.3, 0.03 * k, (0.07 + randf() * 0.14) * k, 0.6, 0.8, 9.6, 1.6, true)
	if p.lift > 0.05:
		_kick += dt * 60.0 * p.lift
		while _kick > 1.0:
			_kick -= 1.0
			var at := p.pos - p.dir * (0.9 * k)
			gfx.spray.emit(at.x + _n() * 0.2 * k, at.y + 0.04, at.z + _n() * 0.2 * k,
				_n() * 0.4 + p.vel.x * 0.2, 0.5 + randf() * 0.9, _n() * 0.4 - 0.8,
				0.25 + randf() * 0.3, 0.05 * k, (0.14 + randf() * 0.2) * k, 0.5, 0.8, 9.0, 1.0, true)


## A hand that reaches the wall of the wave skims it and throws a little water, instead of vanishing inside.
func _drag_hands(dt: float) -> void:
	var p := player
	var k := sea.k
	var vel := p.vel * Player.PACE
	var on := p.mode == Player.Mode.RIDE and p.s > -4.0 and p.popped > 0.9
	for arm in surfer.arms:
		var hand := surfer.spots[arm.finger]
		var r := p.gap_to(hand, 26) / k if on else 9.0
		var away := p.way_out()
		var push := clampf(arm.wet.length() - r - 0.03, 0.0, 0.32)
		if push > 0.0:
			arm.wet = arm.wet.lerp(away * push, _ease(dt, 14.0))
		else:
			arm.wet *= exp(-dt * 7.0)
		if r < 0.05 and p.v > 4.0:
			_drip += dt * 70.0
			while _drip > 1.0:
				_drip -= 1.0
				var q := randf()
				var at := hand - vel * (randf() * dt)
				gfx.spray.emit(at.x + _n() * 0.05 * k, at.y + (away.y * (0.02 - r) + _n() * 0.04) * k, at.z + (away.z * (0.02 - r) + _n() * 0.04) * k,
					vel.x * (0.25 + 0.4 * q), vel.y * 0.4 + away.y * (0.4 + 1.5 * q) + 0.5 * randf(), vel.z * 0.3 + away.z * (0.4 + 1.5 * q),
					0.2 + randf() * 0.35, 0.03 * k, (0.07 + randf() * 0.16) * k, 0.6, 0.8, 9.6, 1.8, true)


## How much sun and sky reach him where he is.
func _shadow(dt: float) -> void:
	var p := player
	var lit := 1.0
	if p.mode == Player.Mode.RIDE or p.mode == Player.Mode.PADDLE:
		var high := atan2(gfx.sun.y, gfx.sun.z)
		lit = smoothstep(p.sky_lo - 0.1, p.sky_lo + 0.15, high) * (1.0 - smoothstep(p.sky_hi - 0.15, p.sky_hi + 0.1, high))
	_shade += (1.0 - lit - _shade) * minf(1.0, dt * 8.0)
	_tube += (maxf(p.barrel, 0.0) * 0.9 - _tube) * minf(1.0, dt * 6.0)
	gfx.put("uShade", _shade)
	gfx.put("uTube", _tube)


## Out in the open, with nothing over him.
func in_the_open() -> void:
	_shade = 0.0
	_tube = 0.0
	gfx.put("uShade", 0.0)
	gfx.put("uTube", 0.0)


func _wide() -> float:
	return (randf() + randf() - 1.0) * 1.2


## Water off the rail in a turn, a little off the tail always, and a splash when he falls in.
func board_spray(dt: float) -> void:
	var p := player
	var sp := gfx.spray
	var z := sea.k
	var zs := sqrt(z)
	var vel := p.vel * Player.PACE
	if p.mode == Player.Mode.RIDE and p.popped > 0.15:
		var turn := absf(p.om) * p.v * 1.4
		var n := minf(16.0, (turn - 6.0) * 0.7) if turn > 9.0 else 0.0
		var out := p.uphill * -signf(p.om)
		var tail := p.pos - p.dir * (0.62 * z)
		_rail += (n + 1.2) * dt * 60.0
		while _rail > 1.0:
			_rail -= 1.0
			var at := tail - vel * (randf() * dt)
			if randf() < n / (n + 1.2):
				var k := 0.12 + 0.95 * randf() * (0.4 + 0.6 * randf())
				var up := turn * 0.15 * k
				at += p.dir * (randf() * 0.6 * z)
				sp.emit(at.x + _wide() * 0.08 * z, at.y + 0.04 * z, at.z,
					vel.x * (0.12 + 0.4 * k) + out.x * up + _wide() * 0.7,
					vel.y * 0.35 + out.y * up * 1.15 + p.normal.y * up * 0.8 + 1.1 * k + _wide() * 0.5,
					vel.z * 0.4 + out.z * up + p.normal.z * up * 0.8 + _wide() * 0.6,
					0.35 + randf() * 0.6, 0.05 * z, (0.16 + randf() * 0.26 if randf() < 0.8 else 0.4 + randf() * 0.5) * zs,
					0.62, 0.6, 9.6, 2.2, randf() < 0.85)
			else:
				var rise := p.uphill * (Wave.TRAVEL * 0.5)
				sp.emit(at.x + _wide() * 0.06 * z, at.y + 0.03 * z, at.z + _wide() * 0.06 * z,
					vel.x * 0.3 + rise.x + _wide() * 0.3, 0.4 + randf() * 0.5 + vel.y * 0.2 + rise.y, vel.z * 0.2 + rise.z + _wide() * 0.3,
					0.18 + randf() * 0.2, 0.04 * z, (0.12 + randf() * 0.12) * z, 0.5, 1.0, 8.0, 1.0, true)
	# falling in: sheets and jets thrown up in a few uneven directions, breaking into drops, over low churned water
	if p.mode == Player.Mode.WIPE and p.fall_t < 0.75:
		if _jets.is_empty():
			for i in 11:
				var a := (i + randf()) * 0.571
				var k := randf()
				_jets.append([Vector3(cos(a) * (1.2 + 3.2 * randf()), 2.2 + 5.2 * k * k, sin(a) * (1.2 + 3.2 * randf())) * zs, 0.25 * randf()])
		_splash += dt * (620.0 if p.fall_t < 0.3 else 190.0)
		while _splash > 1.0:
			_splash -= 1.0
			var jet: Array = _jets.pick_random()
			if randf() < 0.72 and p.fall_t > jet[1] and p.fall_t < jet[1] + 0.4:
				var k := 0.3 + 0.8 * randf()
				var loose := 0.25 + 0.5 * (1.0 - k)
				var fine := randf() < 0.8
				var j: Vector3 = jet[0]
				sp.emit(p.pos.x + j.x * 0.12 + _wide() * 0.2 * z, p.pos.y + 0.05, p.pos.z + j.z * 0.12 + _wide() * 0.2 * z,
					j.x * k + _wide() * loose + vel.x * 0.35, j.y * k + _wide() * loose, j.z * k + _wide() * loose + vel.z * 0.2,
					0.4 + randf() * 0.6, 0.05 * z, (0.14 + randf() * 0.3 if fine else 0.45 + randf() * 0.5) * zs, 0.75 if fine else 0.4, 0.5, 9.6, 2.2, fine)
			else:
				sp.emit(p.pos.x + _wide() * 0.8 * z, p.pos.y + randf() * 0.12, p.pos.z + _wide() * 0.7 * z,
					_wide() * 1.8 + vel.x * 0.4, 0.4 + randf() * 1.5, _wide() * 1.6,
					0.35 + randf() * 0.5, 0.12 * z, (0.3 + randf() * 0.5) * zs, 0.42, 0.8, 7.0, 1.0, randf() < 0.5)
	else:
		_jets = []
