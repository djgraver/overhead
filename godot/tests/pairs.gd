extends Node
## Draws the same moments as the browser version, to lay side by side.
func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var main: Node = load("res://main.tscn").instantiate()
	add_child(main)
	while main.state == 0:
		await get_tree().process_frame
	main.set_process(false)
	for c: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(args[0])):
		if args.size() > 2 and not args[2].contains(c.n):
			continue
		main.sky = c.sky
		main.hud.set_sky(c.sky)
		await main.gfx.set_sky(c.sky)
		main.set_far(1.0)
		if c.has("lineup"):
			main.compete = false
			main.average = c.avg
			main.set_average(c.avg, false)
			main.hud.set_compete(false, 0.0)
			main.swell = Swell.new()
			main.swell.waves.clear()
			main.swell.t = 100.0
			main.swell.direction = 1
			main.swell._since = 100.0
			main.swell._length = 200.0
			var at := 86.0
			for i in 7:
				var w := Swell.Incoming.new()
				w.id = i; w.at = at; at += 12.5; w.usual = [3.0, 4.2, 5.0, 3.4, 2.6, 4.0, 4.6][i]; w.in_set = i % 2 == 1; w.seed = i * 13.7
				main.swell.waves.append(w)
			main.swell._next = at
			main.clock = 10.0
			main.go_lineup("")
			for i in 45: main._tick(1.0 / 30.0)
			main._step_pick(0); main._step_pick(1)
			for i in 6: main._tick(1.0 / 30.0)
		else:
			main.compete = true
			main.stance = int(c.get("st", -1))
			main.clock = 0.0
			main._begin_wave(true, c.get("h", 3.9))
			if c.has("title"):
				main._show(1)
			else:
				main.place = int(c.cam)
				main.hud.set_camera(int(c.cam), 1.0)
				main._show(4)
			main.driver = main.bot.order
			main.gfx.fade = 0.0
			for i in roundi(c.t * 30.0): main._tick(1.0 / 30.0)
		main._draw_frame()
		for i in 2: await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/%s-g.jpg" % [args[1], c.n], 0.92)
		var p: Player = main.player
		print(c.n, " ", p.mode, " ", p.pos, " s ", snappedf(p.s, .001), " barrel ", snappedf(p.barrel, .001), " pts ", snappedf(main.points, .01), " cam ", main.gfx.camera.position, " fov ", main.gfx.camera.fov)
	get_tree().quit()
