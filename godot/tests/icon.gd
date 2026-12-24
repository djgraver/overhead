extends Node
## Takes the picture for the icon: inside a barrel, without any words over it. Arguments: where to save it, and when.
func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var main: Node = load("res://main.tscn").instantiate()
	add_child(main)
	while main.state == 0:
		await get_tree().process_frame
	main.set_process(false)
	main.hud.visible = false
	main.place = 1
	main.clock = 0.0
	main._begin_wave(true, 3.9)
	main._show(4)
	main.driver = main.bot.order
	var t := 0.0
	for when in args.slice(1):
		while t < float(when):
			main._tick(1.0 / 30.0)
			t += 1.0 / 30.0
		main.gfx.fade = 0.0
		main._draw_frame()
		for i in 2: await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s-%s.png" % [args[0], when])
	get_tree().quit()
