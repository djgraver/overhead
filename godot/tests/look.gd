extends Node
## Draws the wave from fixed cameras, to compare with the browser version.
var gfx: Gfx
var wave: Wave
func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	wave = Wave.new()
	gfx = Gfx.new()
	add_child(gfx)
	gfx.setup(wave, false)
	print("setup ", Time.get_ticks_msec() - t0)
	var args := OS.get_cmdline_user_args()
	for shot in JSON.parse_string(FileAccess.get_file_as_string(args[0])):
		await gfx.set_sky(shot.sky)
		gfx.set_tone(shot.get("size", 1.0))
		var sea := Sea.new(wave, gfx.spray)
		sea.set_size(shot.get("size", 1.0))
		gfx.spray.clear()
		seed(5)
		sea.speed = 6.0
		for i in 80: sea.step(1 / 40.0)
		sea.xb = 20.0; 
		gfx.put("uTime", sea.t); gfx.put("uXb", sea.xb); gfx.put("uSnap", snappedf(sea.xb, 0.16)); gfx.put("uCt", Wave.FLOW * sea.t)
		gfx.spray.visible = shot.get("spray", true)
		var c: Array = shot.cam
		gfx.camera.fov = c[6]
		gfx.camera.look_at_from_position(Vector3(c[0], c[1], c[2]), Vector3(c[3], c[4], c[5]))
		gfx.finish(3.0)
		t0 = Time.get_ticks_msec()
		for i in 3: await RenderingServer.frame_post_draw
		print(shot.out, " ", Time.get_ticks_msec() - t0)
		get_viewport().get_texture().get_image().save_png(shot.out)
	get_tree().quit()
