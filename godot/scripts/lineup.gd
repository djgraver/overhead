class_name Lineup
extends MeshInstance3D
## The line-up from above: swell marching in, breaking along the reef, and which wave to take. One unit is one metre here.
## +z is the beach, -z the open sea. A crest breaks where it reaches the line of the reef, which runs at an angle, so every wave
## peels to the right. shaders/lineup.gdshader has the same maths for drawing: change both together.

const SPEED := 6.4  ## how fast crests come in
const SHOWN := 9    ## how many are drawn
const SPOT := Vector3(7.0, 0.0, -25.0)  ## where the surfer waits
const REEF := -40.0
const SLOPE := 0.92
const KNEE := 11.0

## The sea is drawn to a scale that follows the size of the waves part of the way: a 40 m day looks big, but still fits on the reef.
var metre := 1.0  ## metres to a drawn metre of height
var reach := 1.0  ## how far everything about a wave reaches fore and aft

var _material: ShaderMaterial


func setup(gfx: Gfx, fine: float) -> void:
	_material = gfx.material("lineup")
	var xs := PackedFloat32Array()
	var x := -240.0
	while x <= 240.0:
		xs.append(x)
		x += 2.6 / fine if absf(x) < 110.0 else 9.0
	var zs := PackedFloat32Array()
	var z := -520.0
	while z <= 95.0:
		zs.append(z)
		z += 0.95 / fine if z > -150.0 else 2.0 if z > -260.0 else 6.0
	var nx := xs.size()
	var nz := zs.size()
	var points := PackedVector3Array()
	points.resize(nx * nz)
	for j in nz:
		for i in nx:
			points[j * nx + i] = Vector3(xs[i], 0.0, zs[j])
	var index := PackedInt32Array()
	index.resize((nx - 1) * (nz - 1) * 6)
	var k := 0
	for j in nz - 1:
		for i in nx - 1:
			var a := j * nx + i
			var b := a + nx
			index[k] = a
			index[k + 1] = b
			index[k + 2] = a + 1
			index[k + 3] = a + 1
			index[k + 4] = b
			index[k + 5] = b + 1
			k += 6
	mesh = Wave.mesh_from(points, index)
	material_override = _material


static func _reef(x: float) -> float:
	return REEF + SLOPE * KNEE * log(1.0 + exp(minf(30.0, (x + 24.0) / KNEE)))


static func _bend(x: float) -> float:
	var a := maxf(x - 6.0, 0.0)
	var b := maxf(-x - 26.0, 0.0)
	return -0.0016 * a * a / (1.0 + a * 0.006) - 0.0011 * b * b / (1.0 + b * 0.006)


## Height of a wave as it is drawn.
func tall(w: Swell.Incoming) -> float:
	return w.face / metre


static func crest_z(w: Swell.Incoming, t: float, x: float) -> float:
	return REEF + SPEED * (t - w.at) + _bend(x) + 0.9 * sin(x * 0.043 + w.seed) + 0.45 * sin(x * 0.117 + w.seed * 1.7)


## How long until a wave reaches the surfer, in seconds. It can be taken until it gets there.
static func reaches(w: Swell.Incoming, t: float) -> float:
	return (SPOT.z - crest_z(w, t, SPOT.x)) / SPEED


## Waves that can still be caught and are close enough to see, nearest first.
func open(swell: Swell) -> Array[Swell.Incoming]:
	return swell.waves.filter(func(w: Swell.Incoming) -> bool:
		var s := reaches(w, swell.t)
		return s > 0.0 and s < 23.0)


func show_waves(swell: Swell, pick: Swell.Incoming) -> void:
	_material.set_shader_parameter("uS", reach)
	var near := swell.waves.filter(func(w: Swell.Incoming) -> bool:
		var z := crest_z(w, swell.t, 0.0)
		return z > -480.0 and z < 150.0)
	near = near.slice(maxi(0, near.size() - SHOWN))
	var rows := PackedVector4Array()
	rows.resize(SHOWN)
	for i in near.size():
		var w: Swell.Incoming = near[i]
		rows[i] = Vector4(REEF + SPEED * (swell.t - w.at), tall(w), w.seed, 1.0 if w == pick else 0.0)
	_material.set_shader_parameter("uW", rows)


func height(swell: Swell, x: float, z: float) -> float:
	var h := 0.0
	for w in swell.waves:
		var zc := crest_z(w, swell.t, x)
		var d := z - zc
		var y := tall(w)
		var b := zc - _reef(x) + (minf(y, 6.0) - 3.9) * 4.0 + 1.6 * sin(x * 0.21 + w.seed * 3.0) + 0.9 * sin(x * 0.53 + w.seed)
		var n := smoothstep(-95.0, -2.0, b)
		var broken := smoothstep(1.0, 9.0, b)
		var k := (lerpf(lerpf(12.5, 3.7, n * n * (1.6 - 0.6 * n)), 2.6, broken) if d > 0.0 else lerpf(lerpf(19.0, 12.5, n), 8.0, broken)) * reach
		var c := cosh(minf(20.0, absf(d) / k))
		h += y * lerpf(0.55, 1.0, smoothstep(-150.0, -3.0, b)) * lerpf(1.0, 0.46, smoothstep(3.0, 26.0, b)) / (c * c)
	return h


## The wave under a finger: the crest nearest to that spot on the sea.
func at(swell: Swell, camera: Camera3D, spot: Vector2) -> Swell.Incoming:
	var o := camera.project_ray_origin(spot)
	var d := camera.project_ray_normal(spot)
	if d.y > -0.02:
		return null
	var p := o + d * ((1.0 - o.y) / d.y)
	var best: Swell.Incoming = null
	var near := 34.0
	for w in open(swell):
		var q := p.z - crest_z(w, swell.t, p.x)
		var a := q if q > 0.0 else -q * 0.8
		if a < near:
			near = a
			best = w
	return best
