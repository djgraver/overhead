class_name Trail
extends MeshInstance3D
## The white line a board leaves. This only passes the points on: shaders/trail.gdshader finds where the water has carried them.

const POINTS := 130

var _image: Image
var _texture: ImageTexture
var _material: ShaderMaterial


func setup(gfx: Gfx) -> void:
	_material = gfx.material("trail")
	var points := PackedVector3Array()
	var index := PackedInt32Array()
	for i in POINTS:
		points.append(Vector3(i, -1.0, 0.0))
		points.append(Vector3(i, 1.0, 0.0))
		if i > 0:
			var a := i * 2 - 2
			index.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
	mesh = Wave.mesh_from(points, index)
	material_override = _material
	sorting_offset = 50.0
	_image = Image.create_empty(POINTS, 2, false, Image.FORMAT_RGBAF)
	_texture = ImageTexture.create_from_image(_image)
	_material.set_shader_parameter("tTrail", _texture)


func show_points(points: Array[Array], clock: float) -> void:
	var n := points.size()
	_material.set_shader_parameter("uCount", n)
	_material.set_shader_parameter("uClock", clock)
	visible = n > 2
	if n < 3:
		return
	for i in n:
		var p := points[i]
		_image.set_pixel(i, 0, Color(p[0], p[1], p[2], p[3]))
		_image.set_pixel(i, 1, Color(p[4], 0.0, 0.0))
	_texture.update(_image)
