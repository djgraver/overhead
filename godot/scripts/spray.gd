class_name Spray
extends MultiMeshInstance3D
## Spray, mist and splash. A drop is written down once, when it is thrown; shaders/spray.gdshader works out the rest of its flight.

const FLOATS := 16

var clock := 0.0   ## the wave's clock: the birth time of whatever is thrown now
var _max := 0
var _head := 0
var _data := PackedFloat32Array()
var _dirty := false


func setup(count: int, material: Material) -> void:
	_max = count
	_data.resize(count * FLOATS)
	var quad := Wave.mesh_from(
		PackedVector3Array([Vector3(-1, -1, 0), Vector3(1, -1, 0), Vector3(1, 1, 0), Vector3(-1, 1, 0)]),
		PackedInt32Array([0, 1, 2, 0, 2, 3]))
	quad.surface_set_material(0, material)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = quad
	multimesh.instance_count = count
	custom_aabb = quad.custom_aabb
	sorting_offset = 100.0
	clear()


func clear() -> void:
	_data.fill(0.0)
	_dirty = true


## Throw one soft cloud of drops. crisp ones are separate drops, the others mist.
func emit(x: float, y: float, z: float, vx: float, vy: float, vz: float, life: float, size0: float, size1: float,
		alpha: float, drag := 0.6, gravity := 9.8, stretch := 1.0, crisp := false) -> void:
	var k := _head * FLOATS
	_head = (_head + 1) % _max
	_data[k] = x
	_data[k + 1] = y
	_data[k + 2] = z
	_data[k + 3] = clock
	_data[k + 4] = vx
	_data[k + 5] = vy
	_data[k + 6] = vz
	_data[k + 7] = life
	_data[k + 8] = size0
	_data[k + 9] = size1
	_data[k + 10] = randf() * TAU
	_data[k + 11] = drag
	_data[k + 12] = alpha
	_data[k + 13] = gravity
	_data[k + 14] = stretch
	_data[k + 15] = (randi() & 1) + (2 if crisp else 0)
	_dirty = true


func upload() -> void:
	if _dirty:
		multimesh.buffer = _data
		_dirty = false
