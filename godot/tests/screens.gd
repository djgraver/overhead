extends Node
## Walks through every screen by itself and keeps a picture of each. Arguments: folder, window size such as 390x844, and "short" to leave out the long ride.
var main: Node
var out := ""
var n := 0

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	if args.size() > 1:
		var wh := args[1].split("x")
		get_window().size = Vector2i(int(wh[0]), int(wh[1]))
	seed(4)
	main = load("res://main.tscn").instantiate()
	add_child(main)
	while main.state == 0:
		await get_tree().process_frame
	main.set_process(false)
	await run(1.5); await snap("title")
	main.set_compete(false); await snap("title-free"); main.set_compete(true)
	main.how(); await snap("how")
	main.play(); main.swell.skip(20); await run(1.5); await snap("lineup")
	main._step_pick(0); main._step_pick(1); await run(0.2); await snap("picked")
	main.drop_in(); await run(0.7); await snap("dropping")
	await run(1.0); await snap("dive")
	await run(1.6); await snap("paddle")
	await run(4.4, true); await snap("riding")
	for c in 5:
		main.set_camera(c); await run(1.2, true); await snap("cam%d" % c)
	main.set_camera(0)
	if args.size() > 2:
		main.hud.call_out("Barrel, not made", false); await snap("words")
		main.pause(true); await snap("pause"); main.pause(false)
		main.moves.append_array([{name = "Off the lip", points = 3.0, big = true}, {name = "Bottom turn", points = 1.0, big = false}, {name = "Air reverse", points = 4.0, big = true}, {name = "Roundhouse cutback", points = 3.5, big = true}])
		main.player.wipe("Caught a rail"); await run(2.4); await snap("score")
		main.set_compete(false); await run(0.1); main.play(); await run(1.0); await snap("free-lineup")
		get_tree().quit()
		return
	var t := 0.0
	while main.player.barrel < 0.8 and t < 14.0 and main.state == 4:
		await run(0.1, true); t += 0.1
	await run(0.4, true); await snap("barrel")
	main.set_camera(1); await run(0.6, true); await snap("barrel1")
	main.set_camera(0)
	main.pause(true); await snap("pause"); main.pause(false)
	main.player.wipe("Test fall"); await run(0.35); await snap("splash"); await run(2.4); await snap("score")
	main.set_compete(false); main.play(); await run(1.0); main._step_pick(0); main.drop_in(); await run(1.3); main.set_far(1.0)
	main.player.wipe("Lost the landing"); await run(3.0); await snap("free-lineup")
	get_tree().quit()

func run(sec: float, bot := false) -> void:
	main.driver = main.bot.order if bot else Callable()
	for i in ceili(sec * 30.0):
		main._tick(1.0 / 30.0)
	main._draw_frame()

func snap(what: String) -> void:
	main._draw_frame()
	for i in 2:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%02d-%s.jpg" % [out, n, what], 0.9)
	print(n, " ", what, " state ", main.state, " mode ", main.player.mode)
	n += 1
