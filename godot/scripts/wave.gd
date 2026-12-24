class_name Wave
extends RefCounted
## The wave surface, for riding on. shaders/wave.gdshaderinc has the same maths for drawing: change both together.
##
## x runs along the crest (the surfer travels +x), z = 0 is the crest line and +z points to shore, y is up.
## A slice through the wave is a row of 410 columns, numbered from far behind the crest, over the lip and out in front of it.
## "s" is the distance behind the breaking point: negative on the open shoulder, positive once the lip is coming over.
##
## The shape comes from a simulation of a real plunging breaker, baked into assets/data by tools/bake.mjs.
## Most questions are about many columns of one slice, so call cut() for the slice first, then point() for each column.

const COLUMNS := 410
const ROWS := 144
const CREST := 113   ## column of the crest
const TOE := 262     ## column of the bottom of the face
const TIP := 164     ## column of the tip of the lip
const INNER := 222   ## column deep inside the barrel
const LAND := 293    ## column where the lip lands
const EDGE := 26     ## columns at either end that are only there to reach the horizon
const TRAVEL := 5.756611966014977  ## speed of the simulated wave
const FLOW := 3.9978776583125613   ## how fast the marks on the water slide toward the wave

const S0 := -120.0
const S1 := 120.0
const STAGES := 1024
const LABEL_STEP := 0.5
const LABELS := 481
const DEEP := 30.0   ## the break fades out over this many metres past the end of the reef

var shape: PackedFloat32Array   # ROWS x COLUMNS x (z, y, water, foam)
var marks: PackedFloat32Array   # LABELS x COLUMNS: which piece of water is where
var stages: PackedFloat32Array  # STAGES x (row, time, height, bend)
var light: PackedByteArray      # ROWS x COLUMNS x 4 half floats; the first two are the arc of open sky

## Where the reef stops, in world x, and how far the swell has settled since (0 to 1).
var reef_end := 1e9
var reef_fade := 0.0

# what cut() found: the slice itself, and the calm swell it turns into past the end of the reef
var s := 0.0
var row := 0.0
var _x := INF
var _xb := INF
var _deep := 0.0
var _a := 0
var _f := 0.0
var _tall := 0.0
var _wide := 0.0
var _bend := 0.0
var _s := 0.0
var _a2 := 0
var _f2 := 0.0
var _tall2 := 0.0
var _wide2 := 0.0
var _bend2 := 0.0
var _s2 := 0.0
var _r := 0.0
var _h := 0.0
var _b := 0.0


func _init() -> void:
	shape = _floats("shape")
	marks = _floats("marks")
	stages = _floats("stages")
	light = FileAccess.get_file_as_bytes("res://assets/data/light.bin")


func _floats(file: String) -> PackedFloat32Array:
	return FileAccess.get_file_as_bytes("res://assets/data/%s.bin" % file).to_float32_array()


## The tables the shaders read.
func textures() -> Dictionary:
	return {
		"tA": _table("shape", COLUMNS, ROWS, Image.FORMAT_RGBAF),
		"tB": _table("light", COLUMNS, ROWS, Image.FORMAT_RGBAH),
		"tC": _table("arc", COLUMNS, ROWS, Image.FORMAT_RGF),
		"tL": _table("marks", COLUMNS, LABELS, Image.FORMAT_RF),
		"tS": _table("stages", STAGES, 1, Image.FORMAT_RGBAF),
	}


func _table(file: String, w: int, h: int, format: Image.Format) -> ImageTexture:
	var bytes := FileAccess.get_file_as_bytes("res://assets/data/%s.bin" % file)
	return ImageTexture.create_from_image(Image.create_from_data(w, h, false, format, bytes))


## The breaking line is never quite straight.
static func wobble(x: float) -> float:
	return 1.5 * sin(x * 0.11 + 1.3) + 0.9 * sin(x * 0.247 + 0.5) + 0.28 * sin(x * 0.9 + 2.0) + 0.12 * sin(x * 2.1) + 0.06 * sin(x * 4.7)


func deep_at(x: float) -> float:
	return smoothstep(reef_end, reef_end + DEEP, x)


func _stage(at: float) -> void:
	var f := clampf((at - S0) / (S1 - S0) * (STAGES - 1), 0.0, STAGES - 1.001)
	var i := int(f)
	f -= i
	i *= 4
	_r = lerpf(stages[i], stages[i + 4], f)
	_h = lerpf(stages[i + 2], stages[i + 6], f)
	_b = lerpf(stages[i + 3], stages[i + 7], f)


## Cut the wave across at world x, with the breaking point at xb.
func cut(x: float, xb: float) -> void:
	if x == _x and xb == _xb:
		return
	_x = x
	_xb = xb
	var here := xb - x + wobble(x)
	var along := 1.0 + 0.05 * sin(x * 0.07)
	_deep = deep_at(x)
	s = 0.0
	row = 0.0
	if _deep < 1.0:
		_s = here
		_stage(here)
		var j := int(_r)
		_a = j * COLUMNS * 4
		_f = _r - j
		_tall = _h * along
		_wide = 0.55 + 0.45 * _tall
		_bend = _b
		s = here * (1.0 - _deep)
		row = _r * (1.0 - _deep)
	if _deep > 0.0:
		_s2 = -9.0 - 3.0 * log(1.0 + exp(minf(60.0, -(here + 9.0) / 3.0)))
		_stage(_s2)
		var j := int(_r)
		_a2 = j * COLUMNS * 4
		_f2 = _r - j
		_tall2 = _h * along * (1.0 - 0.68 * smoothstep(-6.0, 44.0, here)) * (1.0 - 0.42 * reef_fade)
		_wide2 = 0.55 + 0.45 * _tall2
		_bend2 = _b
		s += _s2 * _deep
		row += _r * _deep


## Forget the last slice. Needed when the end of the reef moves.
func forget() -> void:
	_x = INF


## The water at a (fractional) column of the slice: x is z, the distance in front of the crest, and y is the height.
func point(u: float) -> Vector2:
	u = clampf(u, 0.0, COLUMNS - 1.001)
	var i := int(u)
	var fu := u - i
	i *= 4
	if _deep == 0.0:
		var a := _a + i
		var c := a + COLUMNS * 4
		var w3 := fu * _f
		var w1 := fu - w3
		var w2 := _f - w3
		var w0 := 1.0 - fu - w2
		return Vector2(
			(shape[a] * w0 + shape[a + 4] * w1 + shape[c] * w2 + shape[c + 4] * w3) * _wide + _bend,
			(shape[a + 1] * w0 + shape[a + 5] * w1 + shape[c + 1] * w2 + shape[c + 5] * w3) * _tall)
	var p := Vector2.ZERO
	if _deep < 1.0:
		p = _part(_a + i, fu, _f, _wide, _tall, _bend) * (1.0 - _deep)
	return p + _part(_a2 + i, fu, _f2, _wide2, _tall2, _bend2) * _deep


func _part(a: int, fu: float, fr: float, wide: float, tall: float, bend: float) -> Vector2:
	var c := a + COLUMNS * 4
	var z := lerpf(lerpf(shape[a], shape[a + 4], fu), lerpf(shape[c], shape[c + 4], fu), fr)
	var y := lerpf(lerpf(shape[a + 1], shape[a + 5], fu), lerpf(shape[c + 1], shape[c + 5], fu), fr)
	return Vector2(z * wide + bend, y * tall)


## Which piece of water is at this column of the slice.
func mark(u: float) -> float:
	var l := 0.0
	if _deep < 1.0:
		l = _mark(_s, u) * (1.0 - _deep)
	if _deep > 0.0:
		l += _mark(_s2, u) * _deep
	return l


func _mark(at: float, u: float) -> float:
	var f := clampf((at - S0) / LABEL_STEP, 0.0, LABELS - 1.001)
	var i := int(f)
	f -= i
	var j := mini(COLUMNS - 2, int(clampf(u, 0.0, COLUMNS - 1.001)))
	var k := u - j
	var a := i * COLUMNS + j
	var b := a + COLUMNS
	return lerpf(lerpf(marks[a], marks[a + 1], k), lerpf(marks[b], marks[b + 1], k), f)


## The arc of open sky seen from a column of the last slice, as two angles.
func sky_arc(u: float) -> Vector2:
	var k := (int(clampf(row, 0.0, ROWS - 1)) * COLUMNS + int(clampf(u, 0.0, COLUMNS - 1))) * 8
	return Vector2(light.decode_half(k), light.decode_half(k + 2))


## The mesh the water shader bends into the wave: columns across it, and lines along the crest that grow sparser with distance.
static func build_mesh(quality: float) -> ArrayMesh:
	var first := 0.16 / quality
	var right := PackedFloat32Array([0.0])
	var x := 0.0
	var d := first
	while x < 3200.0:
		x += d
		if x > 9.0:
			d *= 1.12 if x > 40.0 else 1.03
		right.append(x)
	var lines := PackedFloat32Array()
	x = 0.0
	d = first
	while x < 3200.0:
		x += d
		if x > 34.0:
			d *= 1.13 if x > 70.0 else 1.04
		lines.append(-x)
	lines.reverse()
	lines.append_array(right)
	var columns := PackedInt32Array()
	for u in COLUMNS:
		if quality >= 0.8 or u % 2 == 0 or absi(u - TIP) < 14 or u == COLUMNS - 1:
			columns.append(u)
	var nx := lines.size()
	var nu := columns.size()
	var points := PackedVector3Array()
	points.resize(nx * nu)
	var k := 0
	for i in nx:
		var at := lines[i]
		for j in nu:
			points[k] = Vector3(at, columns[j], 0.0)
			k += 1
	var index := PackedInt32Array()
	index.resize((nx - 1) * (nu - 1) * 6)
	k = 0
	for i in nx - 1:
		for j in nu - 1:
			var a := i * nu + j
			var c := a + nu
			index[k] = a
			index[k + 1] = a + 1
			index[k + 2] = c
			index[k + 3] = a + 1
			index[k + 4] = c + 1
			index[k + 5] = c
			k += 6
	return mesh_from(points, index)


static func mesh_from(points: PackedVector3Array, index: PackedInt32Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)  # the shader moves it, so it is always in view
	return mesh
