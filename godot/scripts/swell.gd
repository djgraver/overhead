class_name Swell
extends RefCounted
## The swell: it builds, holds or drops for three to five minutes at a time, and sends waves in sets.

const FACE := 3.9    ## metres from trough to crest of a size 1 wave
const LOW := 2.3     ## the smallest face that comes through at the usual size
const HIGH := 6.0    ## and the biggest
const USUAL := 3.5   ## the average face, unless the surfer asks for another
const SIZES: Array[float] = [1.0, 1.5, 2.0, 2.5, 3.0, 3.5, 4.0, 5.0, 6.0, 8.0, 10.0, 12.0, 15.0, 20.0, 25.0, 30.0, 35.0, 40.0]


class Incoming:
	var id := 0
	var at := 0.0      # when it arrives
	var usual := 0.0   # its face at the usual size
	var face := 0.0    # its face at the chosen size
	var in_set := false
	var seed := 0.0


var average := USUAL
var t := 0.0
var waves: Array[Incoming] = []
var direction := 0   ## 1 building, -1 dropping, 0 steady

var _id := 0
var _left := 0
var _count := 0
var _in_set := false
var _scale := 1.0
var _next := 4.0
var _from := 0.0
var _to := 0.0
var _since := 0.0
var _length := 0.0


func _init() -> void:
	_turn(3.1 + randf() * 0.7)
	_fill()


## A new spell of building, holding or dropping.
func _turn(from: float) -> void:
	var dir := 0
	if direction != 0:
		dir = 0 if randf() < 0.45 else -direction
	else:
		dir = 1 if randf() < 0.5 else -1
	if from > 4.3 and dir > 0:
		dir = -1
	if from < 2.9 and dir < 0:
		dir = 1
	direction = dir
	_from = from
	_to = clampf(from + dir * (0.8 + 0.8 * randf()), 2.6, 4.7)
	_since = t
	_length = 180.0 + 120.0 * randf()


## Another average: every wave on its way grows or shrinks with it, and the sets keep their pattern.
func set_average(metres: float) -> void:
	average = metres
	for w in waves:
		w.face = _face(w.usual)


func _face(usual: float) -> float:
	# giants differ less from one another
	var power := 1.0 - 0.5 * minf(1.0, log(average / 6.0) / log(2.0) / 2.6) if average > 6.0 else 1.0
	return average * pow(usual / USUAL, power)


## Height of an ordinary set wave at a moment of this spell.
func _height(at: float) -> float:
	var f := clampf((at - _since) / _length, 0.0, 1.0)
	return lerpf(_from, _to, lerpf(f, f * f * (3.0 - 2.0 * f), 0.5))


func _fill() -> void:
	while _next < t + 75.0:
		if _left <= 0:
			_in_set = not _in_set
			_count = 3 + randi() % 3 if _in_set else 2 + randi() % 2
			_left = _count
			_scale = 0.94 + 0.46 * randf() * (0.5 + randf() * 0.5) if _in_set else 0.70 + 0.14 * randf()  # every set has its own size
		var i := _count - _left
		_left -= 1
		var place: float = [0.90, 1.0, 1.08, 1.02, 0.93][i] if _in_set else 1.0
		var w := Incoming.new()
		_id += 1
		w.id = _id
		w.at = _next
		w.usual = clampf(_height(_next) * _scale * place * (0.97 + 0.06 * randf()), LOW, HIGH)
		w.face = _face(w.usual)
		w.in_set = _in_set
		w.seed = randf() * 100.0
		waves.append(w)
		_next += (12.2 if _in_set else 13.5) + 1.6 * (randf() - 0.5)


func step(dt: float) -> void:
	t += dt
	if t > _since + _length:
		_turn(_to)
	_fill()
	while not waves.is_empty() and waves[0].at < t - 42.0:
		waves.pop_front()


## Let time run on without anyone watching.
func skip(seconds: float) -> void:
	while seconds > 0.0:
		step(minf(0.5, seconds))
		seconds -= 0.5
