extends Node
## Plays the game through its real controls: mouse, then keys, then fingers. The sea is not drawn, so it is quick. Says what went wrong.
var main: Node
var bad := 0

func check(what: String, ok: bool, more: Variant = "") -> void:
	if not ok: bad += 1
	print("ok   " if ok else "BAD  ", what, " ", more)

func _ready() -> void:
	seed(9)
	get_window().size = Vector2i(1280, 720)
	main = load("res://main.tscn").instantiate()
	add_child(main)
	while main.state == 0: await get_tree().process_frame
	main.set_process(false)
	main.gfx.hold(true)
	main.settings.set_value("surf", "learned", false)
	main.settings.set_value("surf", "best", 0.0)
	main.set_compete(true); main.set_camera(0); main.set_far(1.0); main.title()
	await get_tree().process_frame
	await mouse(); await keys(); await fingers()
	print("bad: ", bad)
	get_tree().quit(bad)

func send(e: InputEvent) -> void:
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func move(at: Vector2) -> void:
	var e := InputEventMouseMotion.new(); e.position = at; e.global_position = at; send(e)

func press(at: Vector2, down := true, button := MOUSE_BUTTON_LEFT) -> void:
	var e := InputEventMouseButton.new(); e.position = at; e.global_position = at; e.button_index = button; e.pressed = down; e.factor = 1.0; send(e)

func click(at: Vector2) -> void:
	move(at); press(at); press(at, false)
	await get_tree().process_frame

func key(k: Key, down := true) -> void:
	var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = down; send(e)

func tap_key(k: Key) -> void:
	key(k); key(k, false)
	await get_tree().process_frame

func touch(i: int, at: Vector2, down := true) -> void:
	var e := InputEventScreenTouch.new(); e.index = i; e.position = at; e.pressed = down; send(e)

func drag(i: int, at: Vector2) -> void:
	var e := InputEventScreenDrag.new(); e.index = i; e.position = at; send(e)

func button(words: String) -> Vector2:
	for b: Button in main.hud._root.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and b.text == words: return b.get_global_rect().get_center()
	check("button " + words + " is there", false)
	return Vector2.ZERO

func run(sec: float) -> void:
	for i in ceili(sec * 60.0): main._tick(1.0 / 60.0)
	main._draw_frame()

func to_ride(tap: Callable) -> void:
	main.swell.skip(20.0); run(1.0); await get_tree().process_frame
	var tag: Button = main.hud._tags[0]
	check("a wave has its height beside it", tag.visible, tag.text)
	await tap.call(tag.get_global_rect().get_center()); check("wave picked", main.pick != null)
	await tap.call(button("Drop in")); check("dropping in", main.dropping != null)
	run(1.4); check("riding", main.state == 4)

func surfer_on_screen() -> Vector2:
	return main.gfx.camera.unproject_position(main.player.pos + main.player.up * 0.55 * main.sea.k) / Vector2(main.gfx.view.size) * main.size

func mouse() -> void:
	print("-- mouse")
	await click(button("How to ride")); check("help is up", main.state == 2)
	main.title(); await get_tree().process_frame
	await click(button("Golden hour")); check("sky", main.sky == "evening"); await click(button("Clean morning"))
	await click(button("Regular")); check("stance", main.stance == 1); await click(button("Goofy"))
	await click(button("Just surf")); check("just surf", not main.compete)
	var s: Control = main.hud._sliders[0].slider; var r := s.get_global_rect()
	await click(Vector2(r.end.x - 12.0, r.get_center().y)); check("slider to 40 m", main.average == 40.0, main.average)
	await click(Vector2(r.position.x + 11.0 + (r.size.x - 22.0) * 5.0 / 17.0, r.get_center().y)); check("slider to 3.5 m", main.average == 3.5, main.average)
	await click(button("Compete")); check("compete", main.compete)
	await click(button("Paddle out")); check("help comes first", main.state == 2)
	await click(button("Paddle out")); check("line-up", main.state == 3)
	check("sound started", main.sound._started)
	var o: Array = main.lineup.open(main.swell)
	if o.is_empty(): main.swell.skip(12.0); o = main.lineup.open(main.swell)
	run(1.0); var w: Swell.Incoming = main.lineup.open(main.swell)[0]
	var sea_spot: Vector2 = main.gfx.camera.unproject_position(Vector3(0.0, 1.0, Lineup.crest_z(w, main.swell.t, 0.0))) / Vector2(main.gfx.view.size) * main.size
	await click(sea_spot); check("a click on the sea picks that wave", main.pick == w, sea_spot)
	main._choose(null)
	for n in 3:
		await to_ride(click)
		var t := 0.0
		while main.player.mode == 0 and t < 12.0: run(0.1); t += 0.1
		check("stands up by himself", main.player.mode == 1, t)
		if n == 0:
			run(1.0); await get_tree().process_frame; await get_tree().process_frame
			move(surfer_on_screen() + Vector2(260, 0)); run(0.05)
			check("ahead is green and fast", main.steering.order.x > 0.5 and main.steering.order.ahead > 1.0 and main.steering.color.is_equal_approx(Steering.GREEN), [main.steering.order.x, main.steering.color])
			move(surfer_on_screen() + Vector2(20, -160)); run(0.05)
			check("up is blue", main.steering.order.rise > 1.0 and main.steering.color.is_equal_approx(Steering.BLUE), main.steering.order.rise)
			move(surfer_on_screen() + Vector2(-260, 0)); run(0.05)
			check("behind is red", main.steering.order.ahead < -1.0 and main.steering.color.is_equal_approx(Steering.RED), main.steering.angle)
			var th: float = main.player.th
			press(surfer_on_screen() + Vector2(200, 0)); run(0.02); check("a held button turns harder", main.steering.order.hard)
			press(surfer_on_screen(), false); run(0.02); check("and lets go", not main.steering.order.hard)
			var far: float = main.far
			press(Vector2(640, 500), true, MOUSE_BUTTON_WHEEL_DOWN); check("wheel moves the camera back", main.far > far, main.far)
			await click(button("Closer")); check("closer", main.far < far * 1.2, main.far)
			await click(button("Shoreline")); check("camera button", main.place == 1); main.set_camera(0)
			await click(button("Sound on")); check("sound off", not main.sound.on); await click(button("Sound off"))
			await click(button("Pause")); check("paused", main.paused)
			await click(button("Keep surfing")); check("on again", not main.paused); main.gfx.hold(true)
			main.set_far(1.0)
		t = 0.0
		while main.state == 4 and t < 90.0:
			var p: Player = main.player
			var up := 0.0 if p.mode != 1 else (90.0 if p.h < 0.3 else -70.0 if p.h > 0.7 else signf(p.th) * 60.0)
			move(surfer_on_screen() + Vector2(150.0 if p.s > -8.0 else -60.0, -up)); run(1.0 / 30.0); t += 1.0 / 30.0
		check("wave %d comes to an end" % (n + 1), main.state == 5, [snappedf(t, 0.1), main.player.why, main.scores])
		await get_tree().process_frame
		await click(button("Next wave" if n < 2 else "Surf another heat")); check("back to the line-up", main.state == 3)
	check("three waves later the best is kept", main._kept("best", 0.0) > 0.0, main._kept("best", 0.0))
	await click(button("Back")); check("title", main.state == 1)

func keys() -> void:
	print("-- keys")
	main.set_compete(false); await get_tree().process_frame
	main.hud.show_only(1); await get_tree().process_frame; await get_tree().process_frame
	await tap_key(KEY_ENTER); check("Enter paddles out", main.state == 3)
	main.swell.skip(20.0); run(0.5)
	await tap_key(KEY_UP); check("arrow picks", main.pick != null)
	await tap_key(KEY_SPACE); check("Space drops in", main.dropping != null)
	run(1.4); check("riding", main.state == 4)
	key(KEY_RIGHT); run(0.1); check("right goes", main.steering.order.x > 0.9 and main.steering.order.go, main.steering.order.ahead); run(6.0)
	key(KEY_RIGHT, false); key(KEY_LEFT); key(KEY_SPACE); run(0.1); check("left and Space cut back hard", main.steering.order.ahead < -4.0 and main.steering.order.hard)
	key(KEY_LEFT, false); key(KEY_SPACE, false); run(0.1); check("hands off", main.steering.order.ahead == 0.0 and not main.steering.order.hard)
	await tap_key(KEY_C); check("C changes camera", main.place == 1); main.set_camera(0)
	var far: float = main.far
	await tap_key(KEY_MINUS); check("minus moves back", main.far > far); await tap_key(KEY_EQUAL)
	await tap_key(KEY_M); check("M mutes", not main.sound.on); await tap_key(KEY_M)
	await tap_key(KEY_P); check("P pauses", main.paused); await get_tree().process_frame
	await tap_key(KEY_ESCAPE); check("Esc goes on", not main.paused); main.gfx.hold(true)
	await tap_key(KEY_ESCAPE); check("Esc pauses", main.paused)
	await click(button("Pick another wave")); check("another wave", main.state == 3 and not main.paused); main.gfx.hold(true)
	await tap_key(KEY_ESCAPE); check("Esc leaves", main.state == 1)

func fingers() -> void:
	print("-- fingers")
	var tap := func(at: Vector2) -> void:
		touch(0, at); await get_tree().process_frame; touch(0, at, false); await get_tree().process_frame
	await tap.call(button("Paddle out")); check("tap paddles out", main.state == 3)
	await to_ride(tap)
	run(6.0)
	touch(0, Vector2(300, 500)); drag(0, Vector2(340, 500)); run(0.05)
	check("drag right goes", main.steering.order.x > 0.6 and main.steering.finger == 0 and not main.steering.pointing, main.steering.order.x)
	drag(0, Vector2(150, 500)); run(0.05); check("drag left turns back, and the middle follows", main.steering.order.ahead < -4.0 and is_equal_approx(main.steering.origin.x, 204.0), main.steering.origin)
	touch(1, Vector2(900, 400)); run(0.05); check("second finger turns harder", main.steering.order.hard and main.steering.finger == 0)
	touch(1, Vector2(900, 400), false); run(0.05); check("and lets go", not main.steering.order.hard)
	touch(0, Vector2(150, 500), false); run(0.05); check("nothing held", main.steering.finger == -1 and main.steering.order.ahead == 0.0)
	await tap.call(button("Pause")); check("tap pauses", main.paused and main.steering.finger == -1)
	await tap.call(button("Keep surfing")); check("tap goes on", not main.paused)
