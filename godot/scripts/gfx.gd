class_name Gfx
extends Node
## The picture: the 3D view in floating point light, the glow made from it, the three skies, and the film finish on top.
## Every shader shares the same uniforms, so put() hands a value to all of them at once.

const SHADERS := ["water", "dome", "spray", "trail", "body", "board", "lineup"]

const SKIES := {
	morning = {name = "Clean morning", sun = Vector3(0.62, 0.60, 0.52), sun_col = Vector3(1.0, 0.93, 0.82), sun_i = 3.3,
		zen = Vector3(0.10, 0.27, 0.56), hor = Vector3(0.60, 0.75, 0.86), haze = Vector3(0.66, 0.78, 0.86), cloud = 0.50, cloud_col = Vector3(1.0, 0.98, 0.95),
		deep = Vector3(0.003, 0.029, 0.040), scat = Vector3(0.014, 0.112, 0.108), absorb = Vector3(0.70, 0.15, 0.20), land = Vector3(0.20, 0.26, 0.22), expo = 1.0},
	overcast = {name = "Grey offshore", sun = Vector3(0.35, 0.75, 0.55), sun_col = Vector3(1.0, 0.97, 0.93), sun_i = 1.25,
		zen = Vector3(0.42, 0.49, 0.58), hor = Vector3(0.70, 0.75, 0.81), haze = Vector3(0.70, 0.75, 0.81), cloud = 0.85, cloud_col = Vector3(0.80, 0.83, 0.88),
		deep = Vector3(0.003, 0.040, 0.036), scat = Vector3(0.013, 0.122, 0.092), absorb = Vector3(0.70, 0.15, 0.23), land = Vector3(0.25, 0.30, 0.33), expo = 1.12},
	evening = {name = "Golden hour", sun = Vector3(0.75, 0.20, -0.62), sun_col = Vector3(1.0, 0.62, 0.30), sun_i = 3.6,
		zen = Vector3(0.16, 0.24, 0.44), hor = Vector3(0.95, 0.66, 0.42), haze = Vector3(0.90, 0.66, 0.47), cloud = 0.55, cloud_col = Vector3(1.0, 0.76, 0.56),
		deep = Vector3(0.012, 0.046, 0.056), scat = Vector3(0.058, 0.160, 0.130), absorb = Vector3(0.56, 0.22, 0.30), land = Vector3(0.15, 0.13, 0.15), expo = 1.0},
}

var view: SubViewport
var camera: Camera3D
var water: MeshInstance3D
var dome: MeshInstance3D
var spray: Spray
var sky_name := ""
var sun := Vector3.UP
var tone := 1.0
## Pixels drawn for each pixel of the window. The game lowers it by itself when frames are slow.
var resolution := 1.0

var fade := 0.0
var wet := 0.0

var _materials := {}
var _glow: Array[SubViewport] = []
var _grade: ShaderMaterial
var _panorama: SubViewport
var _small_sky: SubViewport
var _exposure := 1.0
var _light := false


## light: fewer triangles, drops and pixels, for phones.
func setup(wave: Wave, light: bool) -> void:
	_light = light
	for n: String in SHADERS:
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/%s.gdshader" % n)
		_materials[n] = m
	var tables := wave.textures()
	for n: String in tables:
		put(n, tables[n])
	put("tWater", load("res://assets/water.webp"))
	put("tFoam", load("res://assets/foam.webp"))
	put("tSpray", load("res://assets/spray.webp"))
	put("tSkin", load("res://assets/skin.webp"))
	put("tHair", load("res://assets/hair.webp"))
	put("tEye", load("res://assets/eyes.webp"))
	put("uTurq", 1.0)
	put("uDet", 1.0)
	put("uAccent", Vector3(0.85, 0.20, 0.05))
	put("uFlow", Wave.FLOW)
	put("uXe", 1e9)

	view = _viewport(Vector2i(16, 16))
	view.disable_3d = false
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	camera = Camera3D.new()
	camera.far = 7000.0
	camera.near = 0.12
	view.add_child(camera)
	dome = _shape(BoxMesh.new(), "dome")
	(dome.mesh as BoxMesh).size = Vector3.ONE * 7600.0
	water = _shape(Wave.build_mesh(0.72 if light else 1.0), "water")
	spray = Spray.new()
	spray.setup(2700 if light else 5400, material("spray"))
	view.add_child(spray)

	var from := view
	for i in 3:
		var g := _viewport(Vector2i(4, 4))
		_paint(g, "shrink", {source = from.get_texture(), threshold = 1.05 if i == 0 else 0.0})
		_glow.append(g)
		from = g

	_grade = ShaderMaterial.new()
	_grade.shader = load("res://shaders/grade.gdshader")
	_grade.set_shader_parameter("scene", view.get_texture())
	for i in 3:
		_grade.set_shader_parameter("glow%d" % i, _glow[i].get_texture())
	var film := ColorRect.new()
	film.material = _grade
	film.set_anchors_preset(Control.PRESET_FULL_RECT)
	film.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(film)

	var wide := 2048 if light else 4096
	_panorama = _viewport(Vector2i(wide, wide / 2))
	_paint(_panorama, "sky", {})
	_small_sky = _viewport(Vector2i(1024, 512))
	_paint(_small_sky, "shrink", {source = _panorama.get_texture(), reach = Vector2(1.0, 2.0) / wide})
	_panorama.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_small_sky.render_target_update_mode = SubViewport.UPDATE_DISABLED
	put("tSkyFull", _panorama.get_texture())
	fit()
	get_viewport().size_changed.connect(fit)


func material(n: String) -> ShaderMaterial:
	return _materials[n]


## Give a value to every shader that has a use for it.
func put(n: String, value: Variant) -> void:
	for m: ShaderMaterial in _materials.values():
		m.set_shader_parameter(n, value)


func _viewport(size: Vector2i) -> SubViewport:
	var v := SubViewport.new()
	v.size = size
	v.disable_3d = true
	v.use_hdr_2d = true  # floating point, so bright things stay brighter than white until the film finish
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(v)
	return v


func _paint(on: SubViewport, shader: String, values: Dictionary) -> void:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % shader)
	for n: String in values:
		m.set_shader_parameter(n, values[n])
	var r := ColorRect.new()
	r.name = "Paint"
	r.material = m
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	on.add_child(r)


func _painter(on: SubViewport) -> ShaderMaterial:
	return (on.get_node("Paint") as ColorRect).material


func _shape(mesh: Mesh, shader: String) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = material(shader)
	m.extra_cull_margin = 16384.0
	view.add_child(m)
	return m


## Match the pictures to the window.
func fit() -> void:
	var window := Vector2(get_window().size)
	var size := Vector2i((window * resolution).round()).max(Vector2i(16, 16))
	view.size = size
	_grade.set_shader_parameter("aspect", window.x / window.y)
	var from := size
	for i in 3:
		var small := (size / [4, 12, 36][i]).max(Vector2i(2, 2)) as Vector2i
		_glow[i].size = small
		_painter(_glow[i]).set_shader_parameter("reach", Vector2(0.8, 0.8) / Vector2(from))
		from = small


## Paint one of the skies. It takes a moment, so wait for it.
func set_sky(key: String) -> void:
	var p: Dictionary = SKIES[key]
	sky_name = key
	sun = (p.sun as Vector3).normalized()
	var m := _painter(_panorama)
	for pair: Array in [["sun", sun], ["sunCol", p.sun_col], ["zen", p.zen], ["hor", p.hor], ["haze", p.haze], ["cloudCol", p.cloud_col], ["land", p.land], ["sunI", p.sun_i], ["cloud", p.cloud]]:
		m.set_shader_parameter(pair[0], pair[1])
	put("uSun", sun)
	put("uSunCol", p.sun_col)
	put("uSunI", p.sun_i)
	put("uHaze", p.haze)
	put("uAmb", ((p.zen as Vector3) * 0.45 + p.hor * 0.45 + p.cloud_col * p.cloud * 0.18) * 0.98)
	set_tone(tone)
	_panorama.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	_small_sky.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	# the water, the board and the wetsuit mirror a soft sky, so they need the small copy at every size below it
	var image := _small_sky.get_texture().get_image()
	image.generate_mipmaps()
	put("tSky", ImageTexture.create_from_image(image))


## The size of the waves sets the mood of the sea: deeper and darker as they grow, paler and clearer as they shrink.
func set_tone(size: float) -> void:
	tone = size
	if sky_name == "":
		return
	var p: Dictionary = SKIES[sky_name]
	var l := log(size) / log(2.0)
	var dark := smoothstep(0.0, 3.3, l)
	var pale := smoothstep(0.0, 1.95, -l)
	var mixed := func(c: Vector3, d: Vector3, light: Vector3) -> Vector3:
		return c * (Vector3.ONE + (d - Vector3.ONE) * dark) * (Vector3.ONE + (light - Vector3.ONE) * pale)
	put("uDeep", mixed.call(p.deep, Vector3(0.50, 0.55, 0.74), Vector3(1.3, 1.5, 1.4)))
	put("uScat", mixed.call(p.scat, Vector3(0.47, 0.55, 0.70), Vector3(1.25, 1.42, 1.30)))
	put("uAbs", mixed.call(p.absorb, Vector3(1.25, 1.35, 1.2), Vector3(0.75, 0.7, 0.75)))
	put("uDet", pow(size, 0.55) if size > 1.0 else pow(size, 0.6))
	_grade.set_shader_parameter("exposure", p.expo * (1.0 - 0.13 * dark + 0.05 * pale))
	_grade.set_shader_parameter("vignette", 0.42 + 0.22 * dark)


## The last things to know before a frame is drawn. clock is the time in the game, for grain and drops running down the lens.
func finish(clock: float) -> void:
	put("uCam", camera.global_position)
	spray.upload()
	_grade.set_shader_parameter("clock", fmod(clock, 100.0))
	_grade.set_shader_parameter("flow", clock)
	_grade.set_shader_parameter("fade", fade)
	_grade.set_shader_parameter("wet", wet)


## Stop drawing and keep the last picture up, while the game is paused.
func hold(yes: bool) -> void:
	for v: SubViewport in [view] + _glow:
		v.render_target_update_mode = SubViewport.UPDATE_DISABLED if yes else SubViewport.UPDATE_ALWAYS


## Fewer samples along the edges, when the machine cannot keep up.
func go_lean() -> void:
	view.msaa_3d = Viewport.MSAA_2X
