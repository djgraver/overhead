class_name Sea
extends RefCounted
## Moves the wave along and throws its spray.

var wave: Wave
var spray: Spray
var t := 40.0        ## the wave's own clock
var moment := 40.0   ## the same, within a frame, while the rider takes several small steps
var xb := 0.0        ## where the wave is breaking, in world x
var speed := 7.6     ## how fast that point runs down the line
var size := 1.0      ## 1 is a 3.9 m face
var k := 1.0         ## metres of surfer to units of wave
var q := 1.0         ## how fast the wave's clock runs
var density := 1.0

var _due := 0.0
var _fine := 1.0
var _soft := 1.0
var _hang := 1.0
var _p := Vector3.ZERO


func _init(the_wave: Wave, the_spray: Spray) -> void:
	wave = the_wave
	spray = the_spray


## A bigger wave is the same wave seen by a smaller surfer, in slower time.
func set_size(z: float) -> void:
	size = z
	k = 1.0 / z
	q = pow(z, -0.25) if z < 1.0 else pow(z, -0.42)
	# drops and puffs keep closer to their own size than the wave does: finer beside a big one, fewer and coarser beside a small one
	_fine = pow(z, -0.42) if z > 1.0 else pow(z, -0.22)
	_soft = pow(z, -0.14) if z > 1.0 else pow(z, -0.12)
	_hang = pow(z, 0.12) if z > 1.0 else pow(z, 0.3)


func step(dt: float) -> void:
	t += dt
	xb += speed * dt
	spray.clock = t
	if wave.reef_end < 1e8:
		wave.reef_fade = minf(1.0, wave.reef_fade + dt / 7.0)
	wave.forget()
	_due += dt
	while _due > 1.0 / 60.0:
		_due -= 1.0 / 60.0
		_throw_all()


## A place on the wave to throw from. False where the break has died in deep water, so nothing is thrown there.
func _at(s: float, u: float) -> bool:
	var x := xb - s
	x += Wave.wobble(x)
	if wave.reef_end < 1e8 and wave.deep_at(x) > randf():
		return false
	wave.cut(x, xb)
	var p := wave.point(u)
	_p = Vector3(x, p.y, p.x)
	return true


## Roughly bell shaped, between -1.7 and 1.7.
func _n() -> float:
	return (randf() + randf() + randf() - 1.5) * 1.15


func _throw(x: float, y: float, z: float, vx: float, vy: float, vz: float, life: float, size0: float, size1: float,
		alpha: float, drag: float, gravity: float, stretch: float, crisp := false) -> void:
	var f := _fine if crisp else _soft
	spray.emit(x, y, z, vx, vy, vz, life * _hang, size0 * f, size1 * f, alpha, drag, gravity, stretch, crisp)


func _throw_all() -> void:
	const TIP := Wave.TIP
	const CREST := Wave.CREST
	const LAND := Wave.LAND
	var many := density * (minf(1.2, pow(size, 0.1)) if size > 1.0 else pow(size, 0.55))
	# droplets tearing off the throwing edge
	for i in ceili(11 * many):
		var s := 0.5 + randf() * 11.5
		if not _at(s, TIP - 3 + _n() * 5.0): continue
		var f := (s - 0.5) / 11.5
		_throw(_p.x + _n() * 0.15, _p.y + _n() * 0.06, _p.z + 0.10 + randf() * 0.12, _n() * 0.4, -0.4 - 3.4 * f + _n() * 0.4, 1.5 + _n() * 0.8,
			0.3 + randf() * 0.4, 0.05, 0.11 + randf() * randf() * 0.30, 0.7, 0.5, 9.8, 2.2, true)
	for i in ceili(9 * many):
		var s := -1.5 + randf() * 13.0
		if not _at(s, TIP - 6 + _n() * 7.0): continue
		var f := maxf(0.0, (s + 1.5) / 13.0)
		_throw(_p.x + _n() * 0.2, _p.y + 0.03, _p.z + _n() * 0.12, _n() * 0.4, 0.5 - 2.6 * f + _n() * 0.5, 0.8 * f + _n() * 0.5,
			0.35 + randf() * 0.45, 0.14, 0.4 + randf() * 0.6, 0.33, 0.9, 7.5, 1.0, randf() < 0.35)
	# feathering crest, blown back over the top by the offshore wind
	for i in ceili(18 * many):
		var s := -9.0 + randf() * 28.0
		if not _at(s, CREST + 8 + randf() * 22.0): continue
		_throw(_p.x, _p.y + 0.02, _p.z, _n() * 0.4, 1.6 + randf() * 1.9, -0.6 - randf() * 1.8,
			0.7 + randf(), 0.14, 0.8 + randf() * 1.3, 0.33 * minf(1.0, (s + 10.0) / 7.0), 1.6, 3.0, 0.5, randf() < 0.3)
	# the explosion where the lip lands
	for i in ceili(11 * many):
		var s := 11.0 + randf() * randf() * 12.0
		if not _at(s, LAND + 2 + randf() * 18.0): continue
		_throw(_p.x + _n() * 0.3, _p.y + randf() * 0.3, _p.z + _n() * 0.4, _n() * 1.5 + 0.8, 1.4 + 5.6 * randf() * (1.0 - (s - 11.0) / 15.0), _n() * 1.3 + 0.8,
			0.6 + randf() * 0.8, 0.35, 0.9 + randf() * 0.9, 0.85, 0.75, 9.0, 0.8, i % 2 == 1)
	# the lip itself bursting as it meets the flat water: a fan of splash, thrown up and forward
	for i in ceili(15 * many):
		var s := 9.6 + randf() * 5.2
		if not _at(s, TIP + _n() * 3.0): continue
		var low := wave.point(LAND + 6).y
		if _p.y - low > 0.75: continue
		var power := randf()
		var crisp := randf() < 0.55
		_throw(_p.x + _n() * 0.3, low + randf() * 0.25, _p.z + _n() * 0.35 + 0.1, _n() * 1.4 + 0.6, 0.7 + 4.4 * power * power + randf(), 0.4 + randf() * 2.6,
			0.4 + randf() * 0.6, 0.22, (0.45 if crisp else 0.85) + randf() * 0.7, 0.9, 0.8, 9.2, 1.0, crisp)
	# churning whitewater: rolls of mist over the front and the top
	for i in ceili(8 * many):
		var s := 13.0 + randf() * randf() * 60.0
		if not _at(s, CREST + randf() * (TIP - CREST + 4)): continue
		var e := exp(-(s - 13.0) / 45.0)
		_throw(_p.x, _p.y + 0.1, _p.z + 0.2, _n() * 0.8, 0.9 + 3.2 * randf() * randf() * e, _n() * 0.9 + 0.5,
			0.6 + randf() * 0.9, 0.4, 1.1 + randf(), 0.66 * e, 0.9, 7.5, 0.5, i % 3 == 0)
	for i in ceili(6 * many):
		var s := 14.0 + randf() * randf() * 46.0
		if not _at(s, CREST + 20 + randf() * (LAND - CREST - 10)): continue
		var e := exp(-(s - 14.0) / 40.0)
		_throw(_p.x + _n() * 0.5, _p.y + 0.2, _p.z + 0.45, _n() * 0.5 + 0.3, 0.5 + randf() * 1.6 * e, 0.5 + randf() * 0.8,
			0.7 + randf() * 0.8, 0.8, 1.7 + randf() * 1.3, 0.62 * (0.4 + 0.6 * e), 1.2, 4.5, 0.3)
	# ragged plumes and mist in front of the broken wave, which is never a clean surface
	for i in ceili(9 * many):
		var s := 12.0 + randf() * 34.0
		if not _at(s, LAND + randf() * randf() * 26.0): continue
		var crisp := randf() < 0.5
		_throw(_p.x + _n() * 0.3, _p.y + randf() * 0.5, _p.z + 0.15 + randf() * 0.5, _n() * 1.1 + 0.5, 0.8 + (4.4 if crisp else 2.4) * randf() * exp(-(s - 12.0) / 26.0), 0.5 + randf() * 1.4,
			0.5 + randf() * 0.7, 0.3, (0.7 if crisp else 1.1) + randf() * 0.8, 0.75, 0.8, 8.8, 1.0, crisp)
	# breath of the barrel
	if randf() < 0.7 and _at(9.5 + randf() * 5.0, Wave.INNER + _n() * 14.0):
		_throw(_p.x, _p.y, _p.z + 0.7 + randf() * 1.4, 3.0 + randf() * 3.0, _n() * 0.4, _n() * 0.4,
			0.5 + randf() * 0.5, 0.25, 0.8, 0.22, 1.2, 1.5, 0.4)
