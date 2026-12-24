class_name Cameras
extends RefCounted
## Where the picture is taken from: five places while riding, and a slow tour of the wave behind the title.

enum { SHORELINE, BEHIND, EYES, NOSE, CHANNEL }
const NAMES := ["Shoreline", "Behind you", "Your eyes", "Board nose", "Channel"]
const TITLE := -1

var player: Player
var surfer: Surfer
var gfx: Gfx
var sea: Sea

var cut := true     ## jump to the next view instead of gliding there
var dive := 0.0     ## 1 to 0 as the view comes down out of the sky at the start of a wave
var shake := 0.0

var _at := Vector3.ZERO
var _to := Vector3.ZERO
var _fov := 40.0
var _up := Vector3.UP
var _shot := -1


func _init(p: Player, s: Surfer, g: Gfx) -> void:
	player = p
	surfer = s
	gfx = g
	sea = p.sea


## which: one of the places above, or TITLE. far: how far back the player likes it.
func step(dt: float, which: int, far: float, clock: float, portrait: bool) -> void:
	var p := player
	var here := p.pos
	var f := 1.32 if portrait else 1.0
	var quick := 4.2
	var fov := 42.0
	var up := Vector3.UP
	var at: Vector3
	var to: Vector3
	var tube := smoothstep(0.05, 0.95, p.barrel)
	var k := sea.k
	var falling := p.mode == Player.Mode.WIPE
	# on a big wave the camera stands a little further off, but the wave still towers
	var d := (1.0 if which == TITLE else far) * (sqrt(k) if k > 0.65 else 0.806 * pow(k / 0.65, 0.42))
	var close := which == BEHIND or which == EYES or which == NOSE
	match which:
		TITLE:
			var e := lerpf(1.0, d, 0.65) if k > 1.0 else maxf(d, 0.45)
			var shot := int(clock / 9.0) % 3
			match shot:
				0:
					at = Vector3(here.x + 11.0 * e, here.y * 0.5 + 1.0, here.z + 11.5 * e)
					to = Vector3(here.x - 1.2 * e, lerpf(here.y + 0.3, 2.0, minf(1.0, e)), here.z - 0.4)
					fov = 40.0
				1:
					at = Vector3(here.x + 2.0 + sin(clock * 0.1) * 2.0, 2.0, here.z + 17.0 * e)
					to = Vector3(here.x - 1.5 * e, 2.1, 0.0)
					fov = 36.0
				2:
					at = Vector3(here.x - 8.0 * e, here.y + 2.1 * e, here.z + 3.9 * e)
					to = Vector3(here.x + 5.0 * e, here.y + 0.5 * e, here.z + 0.4)
					fov = 58.0
			if shot != _shot:
				cut = true
				_shot = shot
			quick = 3.0
		SHORELINE:  # broad on to the wave, sliding ahead to look into the barrel
			at = Vector3(here.x + lerpf(7.5, 14.5, tube) * d,
				lerpf(here.y * 0.1 + 1.7 + 1.65 * d + (f - 1.0) * 3.2 * d, here.y + 0.4 + 0.8 * d + (f - 1.0), tube),
				here.z + lerpf(25.0, 13.6, tube) * f * d)
			to = Vector3(here.x + lerpf(0.6, -1.4, tube), lerpf(here.y * 0.14 + 1.45, here.y + 0.5, tube), here.z * 0.6 - lerpf(0.3, -0.2, tube))
			fov = lerpf(47.0, 50.0, tube)
			quick = 3.4
		BEHIND:  # above and outside the wave, and down into the air pocket when the lip comes over
			var back := minf(lerpf(15.5, 6.2, tube) * d * minf(1.0, pow(d / far / 0.8, 0.45)), clampf(12.4 - p.s, 2.6, 20.0))
			var lift := smoothstep(5.0, 13.0, back) * (1.0 - tube)
			if falling or p.mode == Player.Mode.AIR:
				at = Vector3(here.x - 13.0 * d, here.y + 3.0 * d, here.z + 5.5 * d)
			else:
				var u := minf(p.u + lerpf(10.0, 5.0, tube), Wave.TOE + 6)
				sea.wave.cut(here.x - back, sea.xb)
				var a := sea.wave.point(u)
				var slope := sea.wave.point(u + 1.0) - sea.wave.point(u - 1.0)
				var l := slope.length()
				if l == 0.0:
					l = 1.0
				var off := lerpf(2.5, 1.1, smoothstep(0.0, 5.0, p.s))
				at = Vector3(here.x - back, a.y + slope.x / l * off + 0.15 + 1.6 * lift * d, a.x - slope.y / l * off + 3.6 * lift * d)
			to = Vector3(here.x + 6.0, here.y + 0.55 * k, here.z + lerpf(0.2, 0.6, tube))
			fov = 60.0 + p.v * 0.7
			quick = 7.0
			up += p.up * (0.22 * (1.0 - 0.7 * lift))
		CHANNEL:
			at = Vector3(here.x + 32.0 * d, 1.1 + 1.1 * d, here.z + 21.0 * f * d)
			to = Vector3(here.x - 1.5, 1.7, here.z * 0.5)
			fov = 34.0
			quick = 4.0
		NOSE:
			var n := lerpf(1.0, minf(1.5, far), 0.7) * k
			at = here + p.dir * (3.5 * n) + p.up * (1.25 * n)
			to = here - p.dir * (0.6 * k) + p.up * (0.62 * k)
			fov = 80.0
			quick = 24.0
			up = up.lerp(p.up, 0.5)
		EYES:
			var head := surfer.spots[surfer.bone.head]
			at = head + (p.dir + p.up) * (0.10 * k) + p.normal * (maxf(0.0, 0.42 - p.gap) * 0.8 * k)
			to = head + p.dir * 5.0 + Vector3(0.0, -1.7, 0.0)
			fov = 88.0
			quick = 26.0
			up = up.lerp(p.up, 0.4)
	if close and not falling:  # never put the lens under water
		var gap := p.gap_to(at, 30)
		var need := (0.28 if which == EYES else 0.42) * minf(1.0, k)
		if gap < need:
			at += p.way_out() * (need - gap)
	if p.mode == Player.Mode.AIR:
		to.y = lerpf(to.y, here.y + 0.5, 0.5)
	if falling:
		at.x += 1.0
		quick = 1.6
	if portrait:
		fov = minf(84.0, fov * (1.22 if close else 1.38))
	# the drop in: the view comes down out of the sky while the surfer strokes for the wave
	if dive > 0.0:
		dive = maxf(0.0, dive - dt / 3.1)
		var e := smoothstep(0.0, 1.0, dive)
		at = at.lerp(Vector3(here.x - 4.0, 24.0 + 10.0 * f, here.z + 30.0), e)
		to = to.lerp(Vector3(here.x - 5.0 * e, 0.0, here.z - 5.0 * e), e)
		fov = lerpf(fov, 62.0 if portrait else 46.0, e)
		up = up.lerp(Vector3.UP, e).normalized()
		quick = maxf(quick, 9.0 * e)
	if cut:
		_at = at
		_to = to
		_fov = fov
		_up = up
		cut = false
	else:
		var e := 1.0 - exp(-quick * dt)
		var lead := sea.speed * dt
		_at.x += lead * 0.5 if falling else p.vel_x
		_to.x += lead * 0.4 if falling else p.vel_x
		_at = _at.lerp(at, e)
		_to = _to.lerp(to, 1.0 - exp(-(quick + 2.5) * dt))
		_fov += (fov - _fov) * e
		_up = _up.lerp(up, e).normalized()
	var camera := gfx.camera
	camera.near = clampf(0.12 * k, 0.009, 0.12) if close else 0.12
	gfx.put("uEyes", 1.0 if which == EYES and not falling and dive <= 0.12 else 0.0)
	var water := p.top_at(_at.x, _at.z).x
	if _at.y < water + 0.32 and (not close or falling):
		_at.y += (water + 0.32 - _at.y) * minf(1.0, dt * 14.0)
	# held by hand
	shake *= exp(-3.0 * dt)
	var hand := 0.003 + shake
	var from := _at + Vector3(sin(clock * 1.9) * hand, sin(clock * 2.3 + 1.0) * hand + sin(clock * 31.0) * shake * 0.5, 0.0)
	camera.fov = _fov
	camera.look_at_from_position(from, _to + Vector3(sin(clock * 1.3) * hand, cos(clock * 1.7) * hand + sin(clock * 27.0) * shake, 0.0), _up)
