class_name Bot
extends RefCounted
## A rider that plays itself, for the title screen.

var _y := 0.0
var _count := 1
var _t := 0.0
var _plan := "down"
var _order := Player.Order.new()


func order(p: Player, dt: float) -> Player.Order:
	var i := _order
	i.x = 0.75
	i.go = true
	i.stall = false
	i.hard = false
	i.auto = true
	var y := _choose(p, dt, i)
	_y += (y - _y) * (1.0 - exp(-dt * 7.0))
	i.ahead = i.x * 4.5
	i.rise = _y * 4.5
	return i


## Sets the pace and returns how high to point, from -1 to 1.
func _choose(p: Player, dt: float, i: Player.Order) -> float:
	_t += dt
	if p.mode == Player.Mode.AIR:
		i.x = -1.0 if _count % 8 == 7 and p.air_t < 0.85 else 0.0
		return 0.0
	if p.mode != Player.Mode.RIDE:
		return 0.0
	var clock := fmod(p.run_t, 24.0)
	if clock > 9.0 and clock < 17.5:
		# sit in the barrel: hold back until the lip comes over, keep pace inside, then run for the light
		i.x = 1.0 if clock > 15.5 else 0.1 if p.s < 7.5 else 0.6
		i.stall = clock < 15.5 and p.s < 4.5
		return clampf((0.36 - p.h) * 1.6, -0.6, 0.6)
	if p.s > 3.0:
		i.x = 1.0
		return clampf((0.45 - p.h) * 1.4, -0.6, 0.6)
	if _plan == "down":
		i.x = 0.3
		if p.h < 0.28:
			_plan = "up"
			_count += 1
		return -0.7
	if _plan == "up":
		i.x = 0.1
		if p.lip_t > 0.0 or _count % 3 != 0 and p.h > 0.82:
			_plan = "cut" if p.s < -9.0 else "down"
			_t = 0.0
		return 1.0
	i.x = -1.0
	if p.th < -2.7 or _t > 1.7 or p.s > -2.5:
		_plan = "down"
	return 0.0
