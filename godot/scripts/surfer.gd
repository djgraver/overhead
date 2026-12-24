class_name Surfer
extends Node3D
## The surfer: a human body posed by inverse kinematics on a shortboard. Nothing here affects the riding.
##
## Everything is worked out in metres around the deck of the board, then brought to the size it has beside the wave.

const RAD := PI / 180.0

# A pose is written the way a coach would say it. Lengths in metres over the board (f toward the nose, t toward the toe side,
# u up), angles in degrees. These are the places of its values:
enum {
	HF, HT, HU,  # where the hips are
	HY, HP, HR,  # hips turned to the nose, pitched, dropped to one side
	SP, ST, SL,  # spine rounded, twisted to the nose, bent sideways
	FA, FE, FB,  # front arm: 0 is straight ahead of the chest, 90 out to the side; -90 hanging, 0 level; elbow bend
	RA, RE, RB,  # rear arm, the same
	NF, TF,      # feet
	KT, HL,      # rear knee tucked in, rear heel lifted
	GR, GF,      # rear hand on the toe rail, front hand on the heel rail
	FI,          # fists
	PRONE,       # lying down
	VALUES,
}
const NAMES := ["hf", "ht", "hu", "hy", "hp", "hr", "sp", "st", "sl", "fa", "fe", "fb", "ra", "re", "rb", "nf", "tf", "kt", "hl", "gr", "gf", "fi", "prone"]

const TRIM := {hf = -0.02, ht = -0.05, hu = 0.72, hy = 42, hp = 9, hr = 0, sp = 27, st = 20, sl = 0, fa = 34, fe = -34, fb = 26, ra = 98, re = -22, rb = 60, nf = 0.30, tf = -0.43, kt = 0.5, hl = 0, gr = 0, gf = 0, fi = 0, prone = 0}
## Each pose says only how it differs from TRIM.
const POSES := {
	trim = {},
	crouch = {hf = -0.08, ht = -0.12, hu = 0.44, hp = 24, sp = 50, st = 20, fa = 24, fe = -36, fb = 34, ra = 84, re = -4, rb = 26, kt = 0.62, hl = 0.35},
	# folded up in the barrel, a hand on the outside rail and the back knee dropped in between the feet; the first is for a rider
	# facing the wave, who trails the back hand in the wall and holds on with the front one
	grab = {hf = -0.15, ht = -0.09, hu = 0.27, hy = 62, hp = 17, sp = 44, st = 40, sl = -14, fa = 30, fe = -70, fb = 16, ra = 92, re = 8, rb = 24, kt = 0.9, hl = 0.5, gf = 1},
	grab_back = {hf = -0.12, ht = -0.13, hu = 0.36, hy = 50, hp = 18, sp = 48, st = 26, sl = 6, fa = 78, fe = 4, fb = 24, ra = 30, re = -54, rb = 40, kt = 0.95, hl = 0.6, gr = 1},
	toe_low = {hf = 0.02, ht = 0.05, hu = 0.54, hy = 40, hp = 24, sp = 34, st = 30, sl = -12, fa = 46, fe = 30, fb = 24, ra = 74, re = -64, rb = 14, kt = 0.5, hl = 0.3},
	heel_low = {hf = -0.02, ht = -0.18, hu = 0.56, hy = 58, hp = 2, sp = 18, st = 38, sl = 8, fa = 70, fe = 22, fb = 24, ra = 34, re = -48, rb = 40, kt = 0.6},
	heel_top = {hf = -0.14, ht = -0.15, hu = 0.58, hy = 54, hp = 12, sp = 24, st = 50, sl = 12, fa = 84, fe = -18, fb = 20, ra = 50, re = 52, rb = 36, kt = 0.65},
	toe_top = {hf = -0.14, ht = 0.03, hu = 0.57, hy = 14, hp = 26, sp = 38, st = -20, sl = -12, fa = 2, fe = -40, fb = 28, ra = 94, re = 46, rb = 24, kt = 0.5, hl = 0.25},
	low = {hf = 0.03, ht = -0.08, hu = 0.52, hy = 36, hp = 18, sp = 38, st = 26, sl = 5, fa = 30, fe = -44, fb = 18, ra = 70, re = -58, rb = 20, kt = 0.62, hl = 0.3},  # dropped into the legs, back hand trailing in the water
	tall = {hf = -0.08, ht = -0.02, hu = 0.79, hy = 50, hp = 2, sp = 15, st = 6, sl = -4, fa = 62, fe = 4, fb = 36, ra = 96, re = 12, rb = 46, kt = 0.4},  # up on straighter legs, arms wide
	fast = {hf = 0.09, ht = -0.05, hu = 0.56, hy = 30, hp = 22, sp = 40, st = 16, fa = 14, fe = -24, fb = 14, ra = 104, re = -30, rb = 34, kt = 0.55, hl = 0.25},  # weight on the front foot, arms along the board
	stall = {hf = -0.27, ht = -0.09, hu = 0.62, hy = 46, hp = -4, sp = 16, st = 20, fa = 46, fe = 16, fb = 30, ra = 92, re = -46, rb = 18, kt = 0.5},  # sat back on the tail
	air = {hf = -0.04, ht = -0.10, hu = 0.44, hy = 32, hp = 32, sp = 54, st = 14, fa = 58, fe = 46, fb = 36, ra = 60, re = -50, rb = 30, tf = -0.36, kt = 0.7, gr = 1},
	loose = {hu = 0.74, hy = 20, hp = 20, sp = 28, st = 0, fa = 70, fe = 26, fb = 46, ra = 74, re = 18, rb = 52, kt = 0.4},
	sink = {hf = -0.18, ht = -0.06, hu = 0.60, hy = 34, hp = 16, sp = 20, st = 4, fa = 86, fe = 34, fb = 34, ra = 92, re = 40, rb = 32, kt = 0.4},  # arms out, trying to stay on a board that has stopped
	prone = {hf = -0.12, ht = 0, hu = 0.13, hy = 0, hp = 0, sp = -30, st = 0, prone = 1},
	push = {hf = -0.18, ht = 0, hu = 0.36, hy = 6, hp = 10, sp = 4, st = 0, nf = 0.02, tf = -0.62, prone = 0.72},
	claim = {hu = 0.86, hp = 4, sp = 2, st = 14, fa = 44, fe = 66, fb = 52, ra = 52, re = 70, rb = 56, fi = 1},
}


class Arm:
	var side := 1.0            # 1 left, -1 right
	var clavicle := 0
	var delt := 0
	var upper := 0
	var fore := 0
	var twist := 0
	var hand := 0
	var finger := 0
	var finger2 := 0
	var thumb := 0
	var leg := 0
	var shin := 0
	var foot := 0
	var toes := 0
	var elbow := Vector3.ZERO  # which way the elbow points at rest
	var palm := Vector3.ZERO   # which way the palm faces at rest
	var curl := Vector3.ZERO   # the axis the fingers curl around
	var length1 := 0.0
	var length2 := 0.0
	var wet := Vector3.ZERO    # pushed out by the wall of the wave
	var off := Vector3.ZERO    # the hand lagging behind the body
	var off_v := Vector3.ZERO
	var acc := Vector3.ZERO
	var last := Vector3.ZERO
	var last_v := Vector3.ZERO
	var place := Vector3.ZERO  # where the hand is, seen from the chest
	var knee := Vector3.BACK
	var on := false
	var turned := 0.0


var gfx: Gfx
var body: MeshInstance3D
var board: MeshInstance3D
var k := 1.0  ## size of the body in wave units, small on a big wave

# how he is standing, set from outside each frame
var stance := -1
var weights := {trim = 1.0}
var time := 0.0
var paddle := 0.0
var paddle_on := false
var flail := 0.0
var upright := 1.0
var turn := 0.0
var lead := 0.0
var load := 1.0
var pump := 0.0
var side := 0.0
var fore := 0.0
var bump := 0.0
var drive := 0.0
var look_to = null
var fresh := true

var spots: Array[Vector3] = []     # where each joint is
var turns: Array[Quaternion] = []  # and how it is turned
var bone := {}
var arms: Array[Arm] = []

var _rest: Array[Vector3] = []
var _parent: Array[int] = []
var _poses := {}
var _now := PackedFloat64Array()
var _speed := PackedFloat64Array()
var _spring := PackedFloat64Array()
var _damp := PackedFloat64Array()
var _look := Vector3.RIGHT
var _dt := 0.0
var _rows := PackedVector4Array()
var _cap_a := PackedVector4Array()
var _cap_b := PackedVector4Array()

# the axes of this frame: along the board, to the toes, out of the deck, and the rider's own more upright balance
var _o := Vector3.ZERO
var _f := Vector3.ZERO
var _t := Vector3.ZERO
var _up := Vector3.ZERO
var _tall := Vector3.ZERO
var _toe := Vector3.ZERO


func setup(the_gfx: Gfx) -> void:
	gfx = the_gfx
	var rig: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/rig.json"))
	for b: Array in rig.bones:
		bone[b[0]] = _rest.size()
		_parent.append(int(b[1]))
		_rest.append(Vector3(b[2][0], b[2][1], b[2][2]))
	spots.assign(_rest)
	turns.resize(_rest.size())
	turns.fill(Quaternion.IDENTITY)
	_rows.resize(96)
	_cap_a.resize(11)
	_cap_b.resize(11)
	for s: String in ["L", "R"]:
		var a := Arm.new()
		a.side = 1.0 if s == "L" else -1.0
		a.clavicle = bone["clav" + s]
		a.delt = bone["delt" + s]
		a.upper = bone["arm" + s]
		a.fore = bone["fore" + s]
		a.twist = bone["twst" + s]
		a.hand = bone["hand" + s]
		a.finger = bone["fing" + s]
		a.finger2 = bone["fin2" + s]
		a.thumb = bone["thum" + s]
		a.leg = bone["leg" + s]
		a.shin = bone["shin" + s]
		a.foot = bone["foot" + s]
		a.toes = bone["toes" + s]
		var d := (_rest[a.hand] - _rest[a.upper]).normalized()
		a.elbow = _rest[a.fore] - _rest[a.upper]
		a.elbow = (a.elbow - d * a.elbow.dot(d)).normalized()
		var fingers := (_rest[a.finger] - _rest[a.hand]).normalized()
		var p: Array = rig.palm[s]
		var across := (Vector3(p[1][0], p[1][1], p[1][2]) - Vector3(p[0][0], p[0][1], p[0][2])).normalized()
		across = (across - fingers * across.dot(fingers)).normalized()
		a.palm = fingers.cross(across).normalized()
		if a.palm.y > 0.0:
			a.palm = -a.palm
		a.curl = fingers.cross(a.palm).normalized()
		a.length1 = _rest[a.upper].distance_to(_rest[a.fore])
		a.length2 = _rest[a.fore].distance_to(_rest[a.hand])
		arms.append(a)
	for pose: String in POSES:
		var values := PackedFloat64Array()
		for n: String in NAMES:
			values.append(POSES[pose].get(n, TRIM[n]))
		_poses[pose] = values
	_now = _poses.trim.duplicate()
	_speed.resize(VALUES)
	# how quickly each part of the body answers, and how much it swings past: hips lead, the back follows, arms trail
	for i in VALUES:
		var spring := [13.0, 1.0]
		if i <= HR: spring = [13.0, 0.9]
		elif i <= SL: spring = [10.0, 0.72]
		elif i <= RB: spring = [7.5, 0.58]
		if i == HU: spring = [13.0, 0.74]
		if i == HF or i == HT: spring = [11.0, 0.85]
		if i == GR or i == GF: spring = [12.0, 1.0]
		_spring.append(spring[0])
		_damp.append(spring[1])
	body = MeshInstance3D.new()
	body.mesh = BodyMesh.build_body()
	body.material_override = gfx.material("body")
	add_child(body)
	board = MeshInstance3D.new()
	board.mesh = BodyMesh.build_board()
	board.material_override = gfx.material("board")
	add_child(board)


## Two slow waves that never quite repeat, for the small movements of someone keeping their balance.
func _sway(a: float, b: float, c: float) -> float:
	return sin(time * a + c) * 0.6 + sin(time * b + c * 2.3 + 1.0) * 0.4


## Move the pose toward the mix of poses in weights, with the living part on top.
## pump: down (-1) and up (1) through the legs, over and over; side: weight rolled to the toes (1) or the heels (-1);
## fore: weight to the nose (1) or the tail (-1); lead: the shoulders opening ahead of a turn.
func pose(dt: float) -> void:
	_dt = dt
	var sum := 0.0
	for w: String in weights:
		sum += weights[w]
	var live := 1.0 - clampf(_now[PRONE] * 1.4, 0.0, 1.0)
	var n1 := 0.75 * _sway(0.9, 1.7, 0.0)
	var n2 := 0.75 * _sway(1.1, 1.9, 2.0)
	var n3 := 0.75 * _sway(0.8, 1.8, 4.0)
	var n4 := 0.75 * _sway(1.2, 1.9, 5.0)
	var l := clampf(load - 1.0, -0.9, 2.2)
	var add := PackedFloat64Array()
	add.resize(VALUES)
	add[HU] = -0.040 * l + 0.115 * pump + 0.014 * n1
	add[HF] = 0.030 * n2 + 0.05 * drive + 0.05 * fore - 0.035 * pump
	add[HT] = 0.022 * n3 + 0.050 * side
	add[HP] = 3.0 * l - 11.0 * pump + 2.5 * n1 + 4.0 * fore + 5.0 * side
	add[SP] = 4.0 * l - 12.0 * pump + 4.0 * n2 + 3.0 * side
	add[ST] = 6.0 * n3 + 24.0 * lead + 9.0 * pump
	add[HY] = 4.0 * n4 + 12.0 * lead
	add[SL] = 3.0 * n2 - 9.0 * turn - 7.0 * side
	add[HR] = 3.0 * n1 + 5.0 * pump
	add[FA] = 10.0 * n2 + 9.0 * pump + 12.0 * lead
	add[FE] = 9.0 * n3 + 30.0 * pump + 10.0 * l - 14.0 * turn - 16.0 * side - 80.0 * bump
	add[FB] = 12.0 * n4 - 20.0 * pump + 6.0 * l
	add[RA] = 7.0 * n4 - 14.0 * pump
	add[RE] = 11.0 * n1 + 24.0 * pump + 9.0 * l + 16.0 * turn + 18.0 * side - 80.0 * bump
	add[RB] = 12.0 * n3 - 24.0 * pump + 6.0 * l
	add[HL] = 0.2 * l
	var goal := PackedFloat64Array()
	goal.resize(VALUES)
	for w: String in weights:
		var amount: float = weights[w] / (sum if sum != 0.0 else 1.0)
		if amount == 0.0:
			continue
		var values: PackedFloat64Array = _poses[w]
		for i in VALUES:
			goal[i] += values[i] * amount
	var steps := maxi(1, ceili(dt / 0.017))
	var part := dt / steps
	for i in VALUES:
		var to := goal[i] + add[i] * live
		if dt <= 0.0:
			_now[i] = to
			_speed[i] = 0.0
			continue
		var w := _spring[i]
		var z := _damp[i]
		var at := _now[i]
		var sp := _speed[i]
		for n in steps:
			sp += ((to - at) * w * w - sp * 2.0 * z * w) * part
			at += sp * part
		_now[i] = at
		_speed[i] = sp


## A place on the board.
func _on_board(f: float, t: float, u: float) -> Vector3:
	return _o + _f * f + _t * t + _up * u


## Put joint i where its parent carries it.
func _follow(i: int) -> Vector3:
	var p := _parent[i]
	var at := turns[p] * (_rest[i] - _rest[p]) + spots[p]
	spots[i] = at
	return at


static func _aligned(d: Vector3, side_way: Vector3) -> Quaternion:
	var y := d.normalized()
	var z := side_way - y * side_way.dot(y)
	if z.length_squared() < 1e-8:
		z = Vector3(0.3, 0.1, 0.9)
		z -= y * z.dot(y)
	z = z.normalized()
	return Quaternion(Basis(y.cross(z), y, z))


static func _facing(d: Vector3, up_way: Vector3) -> Quaternion:
	var z := d.normalized()
	var x := up_way.cross(z).normalized()
	return Quaternion(Basis(x, z.cross(x), z))


## Two-bone reach from joint a over b to c; never quite straight, never folded shut.
func _limb(a: int, b: int, c: int, target: Vector3, pole: Vector3, rest_pole: Vector3, most: float) -> void:
	var l1 := _rest[a].distance_to(_rest[b])
	var l2 := _rest[c].distance_to(_rest[b])
	var from := spots[a]
	var d := target - from
	var l := d.length()
	d /= maxf(l, 1e-5)
	l = clampf(l, sqrt(l1 * l1 + l2 * l2 - 2.0 * l1 * l2 * 0.82), (l1 + l2) * most)
	var p := (pole - d * pole.dot(d)).normalized()
	var ca := (l1 * l1 + l * l - l2 * l2) / (2.0 * l1 * l)
	var knee := from + d * (l1 * ca) + p * (l1 * sqrt(maxf(0.0, 1.0 - ca * ca)))
	var end := from + d * l
	turns[a] = (_aligned(knee - from, p) * _aligned(_rest[b] - _rest[a], rest_pole).inverse()).normalized()
	turns[b] = (_aligned(end - knee, p) * _aligned(_rest[c] - _rest[b], rest_pole).inverse()).normalized()
	spots[b] = knee
	spots[c] = end


## Keep a hand out of the body: outside a capsule from a to b.
static func _push_out(p: Vector3, a: Vector3, b: Vector3, r: float) -> Vector3:
	var ab := b - a
	var d := p - a - ab * clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	var l := d.length()
	return p + d * ((r - l) / maxf(l, 0.02)) if l < r else p


static func _short(v: Vector3, most: float) -> Vector3:
	return v.limit_length(most)


static func _degrees(x: float, y: float, z: float) -> Quaternion:
	return Quaternion.from_euler(Vector3(x, y, z) * RAD)


## pos: deck centre. quat maps the board (x right, y up, z nose) to the world. In a fall the board and the surfer part.
func place(pos: Vector3, quat: Quaternion, fall: Player.Fall) -> void:
	var c := _now
	var dt := _dt
	var falling := fall != null
	var board_pos := fall.board if falling else pos
	var board_q := fall.board_q if falling else quat
	board.transform = Transform3D(Basis(board_q).scaled(Vector3.ONE * k), board_pos)
	var ns := 1.0 if stance > 0 else -1.0  # the nose is on the left of a regular rider, the right of a goofy one
	_o = pos
	_f = quat * Vector3.BACK
	_up = quat * Vector3.UP
	_t = (quat * Vector3.RIGHT) * -stance
	var lying := clampf(c[PRONE], 0.0, 1.0)
	var stand := 1.0 - lying
	var upr := maxf(0.0, upright)
	_tall = _up
	if not falling:
		_tall.y += 0.30 * stand * upright + maxf(0.0, 0.2 - _up.y) * 0.9 * upr
		_tall = _tall.normalized() + _t * ((0.27 * turn + 0.13 * side) * stand)
		if _tall.y < 0.62:
			_tall.y += (0.62 - _tall.y) * 0.8 * stand * upr
	_tall = (_tall - _f * _tall.dot(_f)).normalized()
	if not falling:
		_tall = (_tall + _f * ((0.13 * fore + 0.07 * drive) * stand)).normalized()
	_toe = (_t - _tall * _t.dot(_tall)).normalized()

	# ---- hips
	var hip := c[HU]
	if hip < 0.44 and lying < 0.1:
		hip = 0.44 - 0.16 * (1.0 - exp((hip - 0.44) / 0.16))
	hip = maxf(hip, lerpf(0.29, 0.1, lying))
	# the legs take the chop, the head stays level
	spots[0] = _o + _f * c[HF] + _toe * c[HT] + _tall * hip - _up * (bump * 0.8 * stand)
	var lean := 0.0 if falling else clampf(_toe.y, -0.9, 0.5) * stand
	var hips := _basis(_tall.cross(_toe), _tall, _toe) * Quaternion.from_euler(Vector3(c[HP] * RAD + lean * 0.55, c[HY] * RAD * ns, -c[HR] * RAD * ns))
	if lying > 0.0:
		hips = hips.normalized().slerp(_basis(_f.cross(-_up), _f, -_up), lying * lying * (3.0 - 2.0 * lying))
	turns[0] = hips.normalized()
	# however far the weight is thrown, both feet stay on the deck: the hips give way first
	if lying < 0.3 and flail == 0.0:
		for i in 3:
			for a in arms:
				var most := 0.97 * (_rest[a.leg].distance_to(_rest[a.shin]) + _rest[a.shin].distance_to(_rest[a.foot]))
				var d := _on_board(c[NF] if a.side == ns else c[TF], -0.045, 0.080) - _follow(a.leg)
				var l := d.length()
				if l > most:
					spots[0] += d * ((l - most) / l)

	# ---- back: rounded and twisted a little at every level
	var fold := lean * 14.0
	_bend(bone.spine, c[SP] * 0.42 + fold, c[ST] * 0.25 * ns, c[SL] * 0.35 * ns)
	_bend(bone.mid, c[SP] * 0.38 + fold * 0.6, c[ST] * 0.40 * ns, c[SL] * 0.40 * ns)
	_bend(bone.chest, c[SP] * 0.20, c[ST] * 0.35 * ns, c[SL] * 0.25 * ns)
	var chest: int = bone.chest
	var neck: int = bone.neck
	var head: int = bone.head
	var rc := turns[chest]
	var ahead := rc * Vector3.BACK
	var tall := rc * Vector3.UP

	# ---- head: the eyes go first, toward where the rider is heading, as far as a neck can turn
	var want: Vector3 = look_to if look_to != null else _f
	if lying > 0.3:
		want += _up * 0.15
	want = want.normalized()
	_look = want if dt <= 0.0 or fresh else _look.lerp(want, 1.0 - exp(-dt * 7.0)).normalized()
	var gaze := rc.inverse() * _facing(_look, _tall.lerp(Vector3.UP, 0.45) + tall * 0.5)
	var angle := 2.0 * acos(minf(1.0, absf(gaze.w)))
	gaze = Quaternion.IDENTITY.slerp(gaze.normalized(), 1.25 / angle if angle > 1.25 else 1.0)
	_follow(neck)
	turns[neck] = (rc * Quaternion.IDENTITY.slerp(gaze, 0.42)).normalized()
	_follow(head)
	turns[head] = (rc * gaze).normalized()

	# ---- arms and legs
	var level := ahead - tall * ahead.dot(_tall)
	level = (level - _tall * level.dot(_tall)).normalized()  # straight ahead of the chest, level with the horizon the rider feels
	for a in arms:
		_arm(a, a.side == ns, rc, ahead, tall, level, lying)
		a.on = not fresh
		_leg(a, a.side == ns, quat, lying)
	fresh = false
	_send(pos, board_pos, board_q)


func _basis(x: Vector3, y: Vector3, z: Vector3) -> Quaternion:
	return Quaternion(Basis(x, y, z).orthonormalized())


func _bend(i: int, x: float, y: float, z: float) -> void:
	_follow(i)
	turns[i] = (turns[_parent[i]] * _degrees(x, y, z)).normalized()


func _curl(i: int, angle: float, axis: Vector3) -> void:
	_follow(i)
	turns[i] = (turns[_parent[i]] * Quaternion(axis, angle)).normalized()


func _arm(a: Arm, front: bool, rc: Quaternion, ahead: Vector3, tall: Vector3, level: Vector3, lying: float) -> void:
	var c := _now
	var dt := _dt
	var sd := a.side
	var stand := 1.0 - lying
	var chest: int = bone.chest
	var outward := rc * Vector3(sd, 0.0, 0.0)
	var wide := (outward - _tall * outward.dot(_tall))
	wide = (wide - level * outward.dot(level)).normalized()
	var az := c[FA] if front else c[RA]
	var el := c[FE] if front else c[RE]
	var bend := c[FB] if front else c[RB]
	if flail != 0.0:
		var ph := sd * 1.7
		az += flail * 34.0 * sin(time * 7.1 + ph)
		el += flail * 46.0 * sin(time * 8.3 + ph * 2.0)
		bend += flail * 30.0 * sin(time * 9.7 + ph)
	bend = clampf(bend, 12.0, 128.0) * RAD
	az *= RAD
	el = clampf(el, -86.0, 84.0) * RAD
	var d := level * (cos(el) * cos(az)) + wide * (cos(el) * sin(az)) + _tall * sin(el)
	# what a shoulder allows, measured against the chest: only a little behind the body, not far across it
	var x := d.dot(outward)
	var y := d.dot(tall)
	var z := d.dot(ahead)
	var back := lerpf(-0.10, -0.34, smoothstep(-0.35, -0.95, y))
	if z < back + 0.15:
		z = back + 0.15 * exp((z - back - 0.15) / 0.15)
	x = maxf(x, -0.42)
	z = maxf(z, -0.12 + maxf(0.0, 0.28 - x) * 0.95)
	y = minf(y, 0.93)
	var size := sqrt(x * x + y * y + z * z)
	x /= size
	y /= size
	z /= size
	# the shoulder blade rises and slides forward with the arm
	_follow(a.clavicle)
	turns[a.clavicle] = (rc * Quaternion(Vector3.UP, sd * -lerpf(-7.0, 15.0, smoothstep(-0.2, 0.9, z)) * RAD)
		* Quaternion(Vector3.BACK, sd * lerpf(-3.0, 24.0, smoothstep(-0.7, 0.8, y)) * RAD)).normalized()
	_follow(a.upper)
	var shoulder := spots[a.upper]
	var reach := sqrt(a.length1 * a.length1 + a.length2 * a.length2 + 2.0 * a.length1 * a.length2 * cos(bend))
	var h := shoulder + outward * (x * reach) + tall * (y * reach) + ahead * (z * reach)
	# loose hands: they lag when the body is thrown about, swing through and settle
	if dt > 0.0:
		if fresh or h.distance_squared_to(a.last) > 4.0:
			a.off = Vector3.ZERO
			a.off_v = Vector3.ZERO
			a.acc = Vector3.ZERO
			a.last_v = Vector3.ZERO if h.distance_squared_to(a.last) > 4.0 else (h - a.last) / dt
		else:
			var moving := (h - a.last) / dt
			a.acc = a.acc.lerp(_short((moving - a.last_v) / dt, 45.0), 1.0 - exp(-dt * 16.0))
			a.last_v = moving
			var n := maxi(1, ceili(dt / 0.012))
			var part := dt / n
			for i in n:
				a.off_v += a.off * (-17.0 * 17.0 * part)
				a.off_v += a.off_v * (-2.0 * 0.7 * 17.0 * part)
				a.off_v += a.acc * (-0.5 * part)
				a.off += a.off_v * part
			a.off = _short(a.off, 0.13)
		a.last = h
	h += a.off * stand
	if a.wet.length_squared() > 1e-5:  # the wall of the wave can move a hand, but not behind the back
		var w := a.wet
		var g := h - shoulder
		var d0 := g.length()
		var c0 := w.dot(ahead)
		if c0 < 0.0:
			w += ahead * clampf(0.02 - g.dot(ahead) - c0, 0.0, -c0)
		g += w
		if g.length() < d0 * 0.85:
			g = g.normalized() * (d0 * 0.85)
		h = shoulder + g
	var grip := (c[GF] if front else c[GR]) * stand
	if grip > 0.02:  # a hand on the rail
		h = h.lerp(_on_board(0.17, -0.240, 0.005) if front else _on_board(-0.04, 0.245, 0.005), grip)
	h = _push_out(h, spots[0], spots[chest], 0.20)
	h = _push_out(h, spots[bone.neck], spots[bone.head], 0.17)
	var right := _f.cross(_up) * -sd
	if lying > 0.02:  # paddling
		var ph := paddle * TAU + (0.0 if sd > 0.0 else PI)
		var pw := 1.0 if paddle_on else 0.0
		var flat := smoothstep(0.72, 1.0, lying)
		h = h.lerp(_on_board(c[HF] + lerpf(0.34, 0.62, flat) + pw * cos(ph) * 0.42, 0.0, c[HU] + lerpf(-0.22, -0.05, flat) + pw * (0.02 - sin(ph) * 0.26))
			+ right * (0.25 + pw * 0.06), smoothstep(0.0, 0.6, lying))
	# no arm moves faster than muscle can take it
	var seen := rc.inverse() * (h - spots[chest])
	if dt > 0.0 and a.on:
		a.place += _short((seen - a.place) * (1.0 - exp(-dt * 38.0)), 8.5 * dt)
	else:
		a.place = seen
	h = rc * a.place + spots[chest]
	# elbows hang down and behind the arm; overhead they open to the side
	var over := smoothstep(0.15, 0.85, y)
	var pole := outward * lerpf(0.45, 1.0, over) + tall * lerpf(-0.62, -0.12, over) + ahead * lerpf(-0.48, -0.12, over)
	if lying > 0.3:
		pole = pole.lerp(right * 0.75 + _up * 0.8, smoothstep(0.3, 0.8, lying))
	_limb(a.upper, a.fore, a.hand, h, pole, a.elbow, 0.985)
	# half the roll of the upper arm is taken up by the shoulder, so the sleeve doesn't wring
	spots[a.delt] = spots[a.upper]
	var was := (turns[a.clavicle] * (_rest[a.fore] - _rest[a.upper]).normalized()).normalized()
	var now := (spots[a.fore] - spots[a.upper]).normalized()
	turns[a.delt] = (Quaternion(was, now) * turns[a.clavicle]).normalized().slerp(turns[a.upper], 0.45).normalized()
	# palms turn to the water, the forearm sharing the twist
	var ax := (spots[a.hand] - spots[a.fore]).normalized()
	var palm := turns[a.fore] * a.palm
	palm = (palm - ax * palm.dot(ax)).normalized()
	var to := -_tall + level * 0.25 + wide * (-0.8 * smoothstep(-0.5, -0.95, y))
	if c[FI] > 0.3:
		to = -level
	if grip > 0.3:
		to = _t * (1.0 if front else -1.0) - _up * 0.4
	to -= ax * to.dot(ax)
	var twist := 0.0 if to.length_squared() < 0.04 else atan2(palm.cross(to).dot(ax), palm.dot(to))
	twist = clampf(twist, -1.25, 1.25) * (1.0 - 0.8 * lying)
	a.turned = a.turned + (twist - a.turned) * (1.0 - exp(-dt * 9.0)) if dt > 0.0 else twist
	_follow(a.twist)
	turns[a.twist] = (Quaternion(ax, a.turned * 0.5) * turns[a.fore]).normalized()
	# wrist and fingers give a little
	var wrist := clampf(a.off_v.dot(_tall) * -0.10, -0.4, 0.4) + 0.12 + 0.10 * _sway(1.4, 2.6, sd * 3.0)
	turns[a.hand] = (Quaternion(ax, a.turned) * turns[a.fore] * Quaternion(a.curl, -wrist * (1.0 - lying))).normalized()
	var ease_curl := 0.24 + 0.10 * _sway(0.9, 1.7, sd * 2.0)
	_curl(a.finger, lerpf(ease_curl * 0.7, 1.35, maxf(c[FI], grip * 0.8)), a.curl)
	_curl(a.finger2, lerpf(ease_curl * 1.2, 1.5, maxf(c[FI], grip * 0.6)), a.curl)
	_curl(a.thumb, lerpf(0.10, 0.5, c[FI]), a.curl)


## Feet planted, knees over the toes, the back knee tucked in.
func _leg(a: Arm, front: bool, quat: Quaternion, lying: float) -> void:
	var c := _now
	var dt := _dt
	var sd := a.side
	var stand := 1.0 - lying
	var yaw := 0.62 if front else 0.10 + 0.12 * c[KT]
	var lift := 0.0 if front else clampf(c[HL], 0.0, 1.2) * 0.42 * stand
	var along := c[NF] if front else c[TF]
	var points := _t * cos(yaw) + _f * sin(yaw)
	var flat := _basis(_up.cross(points), _up, points)
	var foot := (flat * Quaternion(Vector3.RIGHT, lift)).normalized()
	var at := _on_board(along, -0.045, 0.080)
	if lift > 0.0:
		var ball := _rest[a.toes] - _rest[a.foot]
		at += flat * ball - foot * ball
	if lying > 0.02:
		var lie := smoothstep(0.75, 1.0, lying)
		at = at.lerp(_on_board(lerpf(along, -0.95, lie), lerpf(-0.03, 0.0, lie), 0.12) + _f.cross(_up) * (-sd * (0.10 * lie + 0.05)), smoothstep(0.3, 1.0, lying))
	if flail != 0.0:
		at += _up * ((0.10 + sin(time * 6.0 + sd) * 0.16) * flail) + _t * ((0.05 + cos(time * 6.7 + sd * 1.4) * 0.14) * flail) + _f * (sin(time * 5.3 + sd * 2.0) * 0.10 * flail)
	var sway := _sway(1.1, 1.7, 1.0 if front else 3.0) * 0.04 + turn * 0.10
	var pole := _t * (1.0 if front else 1.0 - 0.30 * c[KT]) + _f * ((0.52 if front else 0.12 + 0.62 * c[KT]) + sway) + _up * 0.15
	if lying > 0.5:
		var lie := smoothstep(0.8, 1.0, lying)
		pole = pole.lerp(_up + _t * 0.9 + _f * 0.4, smoothstep(0.5, 0.7, lying)).lerp(-_up + _f * 0.2, lie)
	_follow(a.leg)
	# knees swing across, they don't jump
	var way := (at - spots[a.leg]).normalized()
	var knee := quat.inverse() * (pole - way * pole.dot(way)).normalized()
	if dt > 0.0 and a.on:
		a.knee = (a.knee.lerp(knee, 1.0 - exp(-dt * 13.0)) + Vector3(0.001, 0.0, 0.0)).normalized()
	else:
		a.knee = knee
	_limb(a.leg, a.shin, a.foot, at, quat * a.knee, Vector3.BACK, 0.985)
	if lying > 0.3:
		foot = foot.slerp((turns[a.shin] * Quaternion(Vector3.RIGHT, 1.1)).normalized(), smoothstep(0.7, 1.0, lying))
	if flail != 0.0:
		foot = foot.slerp((turns[a.shin] * Quaternion(Vector3.RIGHT, 0.5)).normalized(), clampf(flail, 0.0, 1.0))
	turns[a.foot] = foot.normalized()
	_follow(a.toes)
	turns[a.toes] = (turns[a.foot] * Quaternion(Vector3.RIGHT, -lift)).normalized()


## Hand the joints to the shaders, at the size he has beside this wave.
func _send(pos: Vector3, board_pos: Vector3, board_q: Quaternion) -> void:
	# capsules the water uses for his reflection and shadow
	var chest: int = bone.chest
	var neck: int = bone.neck
	var head: int = bone.head
	_cap(0, spots[0], spots[chest], 0.15)
	_cap(1, spots[chest], spots[neck], 0.16)
	_cap(2, spots[head], turns[head] * Vector3(0.0, 0.13, 0.02) + spots[head], 0.095)
	var i := 3
	for a in arms:
		_cap(i, spots[a.leg], spots[a.shin], 0.085)
		_cap(i + 1, spots[a.shin], spots[a.foot], 0.055)
		_cap(i + 2, spots[a.upper], spots[a.fore], 0.048)
		i += 3
	_cap(10, spots[arms[0].fore], spots[arms[0].hand], 0.04)
	for n in spots.size():
		var b := Basis(turns[n])
		var r := _rest[n]
		var p := (spots[n] - b * r - pos) * k + pos
		_rows[n * 3] = Vector4(b.x.x * k, b.y.x * k, b.z.x * k, p.x)
		_rows[n * 3 + 1] = Vector4(b.x.y * k, b.y.y * k, b.z.y * k, p.y)
		_rows[n * 3 + 2] = Vector4(b.x.z * k, b.y.z * k, b.z.z * k, p.z)
	for n in 11:
		if n != 9:
			_cap_a[n] = _scaled(_cap_a[n], pos)
			_cap_b[n] = _scaled(_cap_b[n], pos)
	var rail := board_q * Vector3(0.0, 0.0, 0.80 * k)
	var nose := board_pos + rail
	var tail := board_pos - rail
	_cap_a[9] = Vector4(nose.x, nose.y, nose.z, 0.13 * k)
	_cap_b[9] = Vector4(tail.x, tail.y, tail.z, _cap_b[9].w)
	for n in spots.size():
		spots[n] = (spots[n] - pos) * k + pos
	gfx.put("uBones", _rows)
	gfx.put("uBody", Vector4(spots[0].x, spots[0].y, spots[0].z, 1.25 * k))


## How hard the board throws water, and how far its shadow reaches. Call after place().
func finish(wake: float, spread := 0.0) -> void:
	_cap_b[9].w = wake
	gfx.put("uCap", _cap_a)
	gfx.put("uCapB", _cap_b)
	if spread > 0.0:
		gfx.put("uBody", Vector4(spots[0].x, spots[0].y, spots[0].z, spread * k))


func _cap(i: int, a: Vector3, b: Vector3, r: float) -> void:
	_cap_a[i] = Vector4(a.x, a.y, a.z, r)
	_cap_b[i] = Vector4(b.x, b.y, b.z, 0.0)


func _scaled(c: Vector4, about: Vector3) -> Vector4:
	return Vector4((c.x - about.x) * k + about.x, (c.y - about.y) * k + about.y, (c.z - about.z) * k + about.z, c.w * k)
