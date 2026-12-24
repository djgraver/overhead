extends Control
## The game itself: which screen is up, what each frame does, the judging, and the settings that are kept.

enum State { LOADING, TITLE, HOW, LINEUP, RIDE, SCORE }

const SAVED := "user://settings.cfg"

var gfx: Gfx
var sea: Sea
var wave: Wave
var swell := Swell.new()
var player: Player
var surfer: Surfer
var trail: Trail
var lineup: Lineup
var motion: Motion
var cameras: Cameras
var steering: Steering
var sound: Sound
var bot := Bot.new()
var driver: Callable            ## rides instead of the player, for tests
var hud: Hud

var state := State.LOADING
var paused := false
var clock := 0.0            ## seconds on the player's own clock, whatever the size of the waves

# what is kept between visits
var settings := ConfigFile.new()
var compete := true
var place := 0              ## which camera
var far := 1.0
var sky := "morning"
var stance := -1
var average := Swell.USUAL  ## in Just surf

# this heat, and this wave
var number := 0
var scores: Array[float] = []
var moves: Array[Dictionary] = []
var points := 0.0
var shown := 0.0
var length := 52.0          ## how long the reef lasts, on the wave's clock
var ridden := 0.0
var character := 0.0        ## every wave runs a little differently

# the line-up
var pick: Swell.Incoming = null
var dropping: Swell.Incoming = null
var drop_t := 0.0
var _pad_way := 0
var _pad_button := false

var _light := false         ## a phone, or a small window
var _last := 0
var _slow := 0.0
var _count := 0
var _lean := false


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	get_window().content_scale_factor = DisplayServer.screen_get_scale()
	get_window().min_size = Vector2i(320, 320)
	_load()
	hud = Hud.new()
	add_child(hud)
	hud.setup(_is_touch())
	_connect_hud()
	hud.show_only(State.LOADING)
	# let the first picture through before the heavy work
	await get_tree().process_frame
	await get_tree().process_frame

	var room := get_viewport_rect().size
	_light = _is_touch() or minf(room.x, room.y) < 560.0
	wave = Wave.new()
	gfx = Gfx.new()
	add_child(gfx)
	move_child(gfx, 0)
	gfx.setup(wave, _light)
	gfx.fade = 1.0
	sea = Sea.new(wave, gfx.spray)
	sea.density = 0.5 if _light else 1.0
	player = Player.new(sea)
	surfer = Surfer.new()
	gfx.view.add_child(surfer)
	surfer.setup(gfx)
	trail = Trail.new()
	gfx.view.add_child(trail)
	trail.setup(gfx)
	lineup = Lineup.new()
	gfx.view.add_child(lineup)
	lineup.setup(gfx, 0.75 if _light else 1.0)
	motion = Motion.new(player, surfer, gfx)
	cameras = Cameras.new(player, surfer, gfx)
	steering = Steering.new(player, gfx)
	sound = Sound.new()
	add_child(sound)
	_set_resolution(minf(_most(), 1.1 if _light else 1.25))
	get_viewport().size_changed.connect(func() -> void: cameras.cut = true)

	await gfx.set_sky(sky)
	set_stance(stance)
	set_camera(place)
	set_far(far)
	set_compete(compete)
	set_average(average, false)
	# draw both seas once behind the loading screen, so that no shader has to be built later on
	_begin_wave(true, _usual() * Swell.FACE / Swell.USUAL)
	_tick(1.0 / 60.0)
	_draw_frame()
	lineup.visible = true
	lineup.show_waves(swell, null)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	title()
	_last = Time.get_ticks_usec()


static func _is_touch() -> bool:
	return DisplayServer.is_touchscreen_available() and (OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios"))


# ---------- settings ----------------------------------------------------------------------------

func _load() -> void:
	settings.load(SAVED)
	compete = bool(_kept("compete", true))
	place = clampi(int(_kept("camera", 0)), 0, Cameras.NAMES.size() - 1)
	far = clampf(float(_kept("far", 1.0)), 0.5, 2.1)
	sky = str(_kept("sky", "morning"))
	if not Gfx.SKIES.has(sky):
		sky = "morning"
	stance = 1 if int(_kept("stance", -1)) == 1 else -1
	average = float(_kept("average", Swell.USUAL))
	if not average in Swell.SIZES:
		average = Swell.USUAL


func _kept(key: String, otherwise: Variant) -> Variant:
	return settings.get_value("surf", key, otherwise)


func _keep(key: String, value: Variant) -> void:
	settings.set_value("surf", key, value)
	settings.save(SAVED)


func set_compete(yes: bool) -> void:
	compete = yes
	_keep("compete", yes)
	hud.set_compete(yes, float(_kept("best", 0.0)))


func set_sky(key: String) -> void:
	sky = key
	_keep("sky", key)
	hud.set_sky(key)
	gfx.set_sky(key)


func set_stance(which: int) -> void:
	stance = which
	_keep("stance", which)
	player.stance = which
	surfer.stance = which
	hud.set_stance(which)
	hud.set_sky(sky)


func set_camera(which: int) -> void:
	place = posmod(which, Cameras.NAMES.size())
	_keep("camera", place)
	cameras.cut = true
	hud.set_camera(place, far)


func set_far(value: float) -> void:
	far = clampf(value, 0.5, 2.1)
	_keep("far", far)
	hud.set_camera(place, far)


## finished: the slider has been let go, so show the new sea.
func set_average(metres: float, finished: bool) -> void:
	average = metres
	_keep("average", metres)
	hud.set_average(metres)
	if not finished:
		return
	if state == State.TITLE:
		_begin_wave(true, _usual() * Swell.FACE / Swell.USUAL)
	elif state == State.LINEUP and dropping == null:
		_size_up()
		if pick:
			_choose(pick)


func set_sound(yes: bool) -> void:
	sound.mute(not yes)
	hud.set_sound(yes)


func _usual() -> float:
	return Swell.USUAL if compete else average


static func metres(h: float) -> String:
	return ("%.1f m" if h < 9.95 else "%.0f m") % h


# ---------- from screen to screen ---------------------------------------------------------------

func _connect_hud() -> void:
	hud.play.connect(func() -> void:
		if _kept("learned", false): play()
		else: how())
	hud.help.connect(how)
	hud.learned.connect(func() -> void:
		_keep("learned", true)
		play())
	hud.mode_picked.connect(func(yes: bool) -> void:
		if yes != compete:
			set_compete(yes)
			set_average(average, true))
	hud.sky_picked.connect(set_sky)
	hud.stance_picked.connect(set_stance)
	hud.average_picked.connect(set_average)
	hud.wave_picked.connect(_touch_wave)
	hud.drop.connect(drop_in)
	hud.back.connect(title)
	hud.camera.connect(func() -> void: set_camera(place + 1))
	hud.closer.connect(func() -> void: set_far(far / 1.18))
	hud.further.connect(func() -> void: set_far(far * 1.18))
	hud.sound.connect(func() -> void: set_sound(not sound.on))
	hud.pause.connect(func() -> void: pause(true))
	hud.resume.connect(func() -> void: pause(false))
	hud.another.connect(func() -> void:
		pause(false)
		go_lineup(""))
	hud.quit.connect(func() -> void:
		pause(false)
		title())
	hud.next.connect(func() -> void:
		if number >= 3: play()
		else: go_lineup(""))


func _show(s: State) -> void:
	state = s
	steering.let_go()
	Input.set_default_cursor_shape(Input.CURSOR_CROSS if s == State.RIDE else Input.CURSOR_ARROW)
	hud.show_only(s)


func title() -> void:
	number = 0
	scores.clear()
	_begin_wave(true, _usual() * Swell.FACE / Swell.USUAL)
	hud.set_compete(compete, float(_kept("best", 0.0)))
	_show(State.TITLE)


func how() -> void:
	_show(State.HOW)


func play() -> void:
	sound.start()
	number = 0
	scores.clear()
	go_lineup("")


func pause(yes: bool) -> void:
	if state != State.RIDE or yes == paused:
		return
	paused = yes
	steering.let_go()
	Input.set_default_cursor_shape(Input.CURSOR_ARROW if yes else Input.CURSOR_CROSS)
	hud.set_paused(yes)
	sound.hold(yes)
	gfx.hold(yes)


# ---------- the line-up from above: look out to sea, pick a wave ----------------------------------

func _show_sea_from_above(yes: bool) -> void:
	for n: Node3D in [gfx.water, gfx.spray, gfx.dome, trail]:
		n.visible = not yes
	lineup.visible = yes


## The sea takes on the chosen average: the waves on their way, the scale of the view from above, the colour of the water.
func _size_up() -> void:
	swell.set_average(_usual())
	var m := _usual() / Swell.USUAL
	lineup.metre = pow(m, 0.55)
	lineup.reach = clampf(pow(m, 0.3), 0.72, 2.1)
	surfer.k = clampf(2.0 / sqrt(lineup.metre), 1.05, 2.6)
	gfx.set_tone(m)


func go_lineup(note: String) -> void:
	pick = null
	dropping = null
	_show_sea_from_above(true)
	_size_up()
	motion.start()
	motion.in_the_open()
	surfer.look_to = null
	surfer.paddle_on = false
	gfx.put("uEyes", 0.0)
	gfx.fade = 0.95
	gfx.wet = 0.0
	gfx.camera.near = 0.12
	hud.set_lineup("Wave %d of 3" % (number + 1) if compete else "Just surfing", note)
	hud.set_pick("", false)
	_show(State.LINEUP)


func _choose(w: Swell.Incoming) -> void:
	pick = w
	if w:
		hud.set_pick("%s %s" % [metres(w.face), "set wave" if w.in_set else "wave between sets"], true)
	else:
		hud.set_pick("That one went by. Pick another", false)


func _touch_wave(w: Swell.Incoming) -> void:
	if w == pick:
		drop_in()
	else:
		_choose(w)


## Pick the next wave further out, or nearer in.
func _step_pick(by: int) -> void:
	var o := lineup.open(swell)
	if o.is_empty() or dropping:
		return
	var i := o.find(pick)
	_choose(o[0 if i < 0 else clampi(i + by, 0, o.size() - 1)])


func drop_in() -> void:
	if pick == null or dropping or state != State.LINEUP:
		return
	dropping = pick
	drop_t = 0.0
	hud.set_dropping()
	sound.start()


func _tick_lineup(dt: float) -> void:
	clock += dt
	swell.step(dt)
	var portrait := size.y > size.x
	var camera := gfx.camera
	gfx.put("uTime", 40.0 + clock)
	if pick and not dropping and Lineup.reaches(pick, swell.t) <= 0.0:
		_choose(null)
	lineup.show_waves(swell, pick)
	# the surfer, sitting out past the break
	var at := Lineup.SPOT + Vector3(0.5 * sin(clock * 0.23), 0.0, 0.7 * sin(clock * 0.31))
	at.y = lineup.height(swell, at.x, at.z) + 0.1
	surfer.time += dt
	surfer.paddle += dt * 1.2
	surfer.paddle_on = dropping != null
	var turned := PI * (1.0 - smoothstep(0.0, 0.7, drop_t)) if dropping else PI + 0.25 * sin(clock * 0.17)
	surfer.pose(minf(dt, 0.05))
	surfer.place(at, Player.turn_xyz(Vector3(0.05 * sin(clock * 1.1), turned, 0.04 * sin(clock * 0.9))), null)
	surfer.finish(0.0)
	# a drone, holding still in the wind
	var from := Vector3(6.0 + 0.8 * sin(clock * 0.21), (104.0 if portrait else 88.0) + 0.6 * sin(clock * 0.33), (50.0 if portrait else 60.0) + 0.8 * cos(clock * 0.27))
	var to := Vector3(6.0, 0.0, -52.0 if portrait else -40.0)
	camera.fov = 58.0 if portrait else 46.0
	if dropping:
		drop_t += dt
		var e := pow(clampf(drop_t / 1.05, 0.0, 1.0), 2.2)
		from = from.lerp(Vector3(at.x - 3.0, 14.0, at.z + 22.0), e * 0.82)
		to = to.lerp(Vector3(at.x, 0.0, at.z - 8.0), e)
		gfx.fade = smoothstep(0.72, 1.05, drop_t) * 0.95
		if drop_t > 1.08:
			_ride(dropping)
			return
	else:
		gfx.fade = maxf(0.0, gfx.fade - dt * 1.4)
	camera.look_at_from_position(from, to)
	_place_tags(portrait)
	sound.step(null, false, _usual() / Swell.USUAL, dt)
	_read_pad()


## A height beside every wave that can be taken.
func _place_tags(portrait: bool) -> void:
	var tags: Array[Dictionary] = []
	if dropping == null:
		var camera := gfx.camera
		var scale_down := size / Vector2(gfx.view.size)
		for w in lineup.open(swell).slice(0, 4):
			var y := lineup.tall(w) * 0.8
			var z := Lineup.crest_z(w, swell.t, 20.0)
			var a := camera.unproject_position(Vector3(0.0, y, z)).x * scale_down.x
			var b := camera.unproject_position(Vector3(30.0, y, z)).x * scale_down.x
			var x := (size.x * (0.76 if portrait else 0.68) - a) / (b - a) * 30.0
			var spot := camera.unproject_position(Vector3(x, y, Lineup.crest_z(w, swell.t, x))) * scale_down
			tags.append({wave = w, text = metres(w.face), at = Vector2(spot.x, maxf(62.0, spot.y)), picked = w == pick})
	hud.set_tags(tags)


func _read_pad() -> void:
	var way := 0
	var button := false
	for pad in Input.get_connected_joypads():
		var y := Input.get_joy_axis(pad, JOY_AXIS_LEFT_Y)
		if y < -0.5 or Input.is_joy_button_pressed(pad, JOY_BUTTON_DPAD_UP):
			way = 1
		elif y > 0.5 or Input.is_joy_button_pressed(pad, JOY_BUTTON_DPAD_DOWN):
			way = -1
		button = button or Input.is_joy_button_pressed(pad, JOY_BUTTON_A)
	if way != 0 and _pad_way == 0:
		_step_pick(way)
	if button and not _pad_button:
		_take_or_pick()
	_pad_way = way
	_pad_button = button


func _take_or_pick() -> void:
	if pick:
		drop_in()
	else:
		_step_pick(0)


# ---------- a wave ------------------------------------------------------------------------------

func _begin_wave(for_title: bool, face: float) -> void:
	_show_sea_from_above(false)
	character = 3.0 if for_title else float(randi() % 1000)
	sea.set_size(face / Swell.FACE)
	gfx.set_tone(sea.size)
	surfer.k = sea.k
	gfx.put("uVest", smoothstep(7.0, 9.0, face))
	gfx.spray.clear()
	sea.t = 40.0 + character
	sea.xb = 0.0
	wave.reef_end = 1e9
	wave.reef_fade = 0.0
	# a giant runs in slow time, so it needs less of it
	length = 40.0 if for_title else (28.0 + 12.0 * randf() + 1.6 * clampf(face - Swell.LOW, 0.0, 3.7)) * pow(maxf(1.0, face / Swell.HIGH), -0.25)
	ridden = 0.0
	sea.speed = 7.0 * Player.PACE
	for i in 40:
		sea.step(1.0 / 40.0)
	player.stance = stance
	surfer.stance = stance
	player.reset(for_title)
	player.events.clear()
	moves.clear()
	points = 0.0
	shown = 0.0
	bot = Bot.new()
	cameras.cut = true
	cameras.dive = 0.0
	gfx.wet = 0.0
	motion.start()


func _ride(w: Swell.Incoming) -> void:
	swell.skip(Lineup.reaches(w, swell.t) - 5.0)
	number += 1
	dropping = null
	pick = null
	_begin_wave(false, w.face)
	cameras.dive = 1.0
	gfx.fade = 0.95
	hud.set_wave("Wave %d of 3, %s" % [number, metres(w.face)] if compete else "%s wave" % metres(w.face), compete)
	_show(State.RIDE)


## How fast the wave breaks along the reef. The curl waits a little for a surfer who turns back to it.
func _peel() -> float:
	if player.mode == Player.Mode.PADDLE:
		return Player.PACE * 6.6
	var pace := 7.05 + 0.7 * sin(ridden * 0.23 + character) + 0.4 * sin(ridden * 0.61 + character * 2.1) + maxf(0.0, player.barrel_t - 4.0) * 0.6
	return Player.PACE * (pace - 4.6 * player.back_a)


func _tick(dt: float) -> void:
	if state == State.LINEUP:
		_tick_lineup(dt)
		return
	var p := player
	var riding := state == State.RIDE
	var wt := dt * sea.q  # the clock of the wave: slower on a big one
	clock += dt
	swell.step(dt)
	if p.mode == Player.Mode.RIDE or p.mode == Player.Mode.AIR:
		ridden += wt
	sea.speed = _peel()
	var from := p.pos.x
	var order: Player.Order = bot.order(p, wt) if not riding else driver.call(p, wt) if driver.is_valid() else steering.read(place, size)
	var n := maxi(1, ceili(wt * 90.0))
	sea.step(wt)
	sea.xb -= sea.speed * wt
	for i in n:
		sea.xb += sea.speed * wt / n
		sea.moment = sea.t - wt * (n - 1 - i) / n
		wave.forget()
		p.step(wt / n, order)
	p.vel_x = p.pos.x - from
	if absf(p.vel_x) > 1.0:
		p.vel_x = 0.0
	motion.step(dt, clock, points > 6.0)
	motion.board_spray(wt)
	trail.show_points(p.trail, sea.t)
	for e in p.events:
		if e.name == "wipe":
			cameras.shake = 0.22
			sound.crash(sea.size)
		elif e.points > 0.0:
			moves.append(e)
			if riding:
				hud.call_out(e.name, e.big)
	p.events.clear()
	_judge()

	if p.barrel > 0.6:
		cameras.shake = maxf(cameras.shake, 0.008 + 0.02 * smoothstep(9.0, 13.0, p.s))
	var falling := p.mode == Player.Mode.WIPE
	gfx.wet = lerpf(gfx.wet, float(falling), 1.0 - exp(-dt * (2.2 if falling else 0.55))) if riding else 0.0
	gfx.fade = smoothstep(0.9, 1.6, p.fall_t) * 0.96 if falling else 0.0 if p.mode == Player.Mode.EXIT else maxf(0.0, gfx.fade - dt * 1.4)
	if ridden > length and wave.reef_end > 1e8:
		wave.reef_end = maxf(sea.xb + 12.0, p.x + 14.0)  # the reef runs out just ahead: past here the sea is deep and the wave stops breaking
	if p.mode == Player.Mode.RIDE and wave.deep_at(p.x) > 0.985:
		p.finish("Rode it to the end")
	var over := p.mode == Player.Mode.EXIT
	if riding and (falling and p.fall_t > 2.0 or over and p.fall_t > 3.0):
		_end_wave()
		return
	if not riding and (falling and p.fall_t > 0.4 or over and p.fall_t > 2.4) and state != State.SCORE:
		_begin_wave(true, _usual() * Swell.FACE / Swell.USUAL)
	cameras.step(dt, place if riding or state == State.SCORE else Cameras.TITLE, far, clock, size.y > size.x)
	var hit := sound.step(p, riding, sea.size, dt)
	if riding and hit > 0.0:
		cameras.shake = maxf(cameras.shake, 0.035 * hit)  # the ground trembles when a big lip lands


## The judges: big, varied, critical surfing adds up toward ten.
func _judge() -> void:
	var sum := 0.0
	var seen := {}
	for e in moves:
		var kind: String = e.name.get_slice(" ", 0)
		seen[kind] = seen.get(kind, 0) + 1
		sum += e.points / (1.0 + 0.45 * (seen[kind] - 1))
	var vary := 1.0 + 0.07 * minf(5.0, seen.size() - 1)
	var live := 1.4 + 2.0 * player.barrel_t if player.barrel_t > 0.8 else 0.0
	var big := 0.86 + 0.32 * smoothstep(Swell.LOW, Swell.HIGH, sea.size * Swell.FACE)
	points = 10.0 * (1.0 - exp(-(sum * vary + live) * big / 6.0))
	if player.mode == Player.Mode.WIPE:
		points *= 0.93


## Everything he did, the best first.
func _tally(most: int) -> PackedStringArray:
	var by := {}
	for e in moves:
		var m: Dictionary = by.get_or_add(e.name, {name = e.name, n = 0, points = 0.0})
		m.n += 1
		m.points += e.points
	var list := by.values()
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.points > b.points)
	var names := PackedStringArray()
	for m: Dictionary in list.slice(0, most):
		names.append("%s × %d" % [m.name, m.n] if m.n > 1 else m.name)
	return names


func _end_wave() -> void:
	if not compete:
		var did := _tally(3)
		go_lineup("%s, %d s%s" % [player.why, roundi(ridden / sea.q), ". " + ", ".join(did) if did.size() > 0 else ""])
		return
	scores.append(roundf(points * 100.0) / 100.0)
	var best := scores.duplicate()
	best.sort()
	best.reverse()
	best = best.slice(0, 2)
	var total := 0.0
	for s: float in best:
		total += s
	var last := number >= 3
	var record := last and total > float(_kept("best", 0.0))
	if record:
		_keep("best", total)
	hud.set_score(player.why, _tally(5), scores, total, last, record)
	_show(State.SCORE)


# ---------- every frame ----------------------------------------------------------------------------

func _process(_delta: float) -> void:
	if state == State.LOADING or paused:
		_last = Time.get_ticks_usec()
		return
	var now := Time.get_ticks_usec()
	var took := (now - _last) / 1e6
	_last = now
	_tick(minf(took, 0.05))
	_draw_frame()
	_keep_pace(took)


func _draw_frame() -> void:
	if state != State.LINEUP:
		gfx.put("uTime", sea.t)
		gfx.put("uXb", sea.xb)
		gfx.put("uSnap", snappedf(sea.xb, 0.16))
		gfx.put("uCt", Wave.FLOW * sea.t)
		gfx.put("uXe", wave.reef_end)
		gfx.put("uFade", wave.reef_fade)
	gfx.finish(clock)
	hud.set_swell(swell.direction)
	if state == State.RIDE:
		shown += (points - shown) * 0.12
		var barrel := player.barrel_t / Player.PACE / sea.q if player.barrel_t > 0.4 else 0.0
		hud.set_ride(shown, player.v * Player.PACE * sea.q * sea.size * 3.6, barrel)
		hud.show_control(steering)


## The most pixels worth drawing for one point of the screen.
func _most() -> float:
	return minf(get_window().content_scale_factor, 1.6 if _light else 1.75)


func _set_resolution(per_point: float) -> void:
	gfx.resolution = per_point / get_window().content_scale_factor
	gfx.fit()


## Draws fewer pixels when frames come too slowly, and more again when there is time to spare.
func _keep_pace(took: float) -> void:
	if took >= 0.2:
		return
	_slow = lerpf(_slow, took, 0.05)
	_count += 1
	if _count <= 50:
		return
	_count = 0
	var now := gfx.resolution * get_window().content_scale_factor
	if _slow > 0.0215 and now > 0.55:
		_set_resolution(maxf(0.55, now * 0.87))
		_count = -20
	elif _slow > 0.027 and not _lean:
		_lean = true
		gfx.go_lean()
		sea.density *= 0.6
		_count = -40
	elif _slow < 0.0135 and now < _most():
		_set_resolution(minf(_most(), now * 1.08))
		_count = -240


# ---------- mouse, touch and keys --------------------------------------------------------------------

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		if state == State.RIDE:
			pause(true)


func _input(event: InputEvent) -> void:
	if state == State.LOADING:
		return
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return  # a finger, passed off as a mouse for the buttons
	if event is InputEventMouseMotion:
		if not steering.pointing and event.position.distance_to(steering.pointer) > 3.0:
			steering.pointing = true
		steering.pointer = event.position
	elif event is InputEventMouseButton and not event.pressed:
		steering.held = false
	elif event is InputEventScreenDrag:
		steering.drag(event.index, event.position)
	elif event is InputEventScreenTouch and not event.pressed:
		steering.lift(event.index)


func _unhandled_input(event: InputEvent) -> void:
	if state == State.LOADING:
		return
	if event is InputEventKey:
		if event.pressed and not event.echo:
			_key(event.physical_keycode)
	elif event is InputEventJoypadButton:
		if event.pressed and event.button_index == JOY_BUTTON_START:
			pause(not paused)
		elif event.pressed and event.button_index == JOY_BUTTON_Y:
			set_camera(place + 1)
	elif paused:
		return
	elif event is InputEventScreenTouch:
		if event.pressed and state == State.RIDE:
			steering.touch(event.index, event.position)
	elif event is InputEventMouseButton and event.pressed:
		_press(event)


func _press(event: InputEventMouseButton) -> void:
	if state == State.LINEUP and event.button_index == MOUSE_BUTTON_LEFT and dropping == null:
		var w := lineup.at(swell, gfx.camera, event.position / size * Vector2(gfx.view.size))
		if w:
			_touch_wave(w)
	elif state == State.RIDE:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				set_far(far * exp(-0.12 * maxf(event.factor, 0.2)))
			MOUSE_BUTTON_WHEEL_DOWN:
				set_far(far * exp(0.12 * maxf(event.factor, 0.2)))
			MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT:
				if event.device != InputEvent.DEVICE_ID_EMULATION:
					steering.pointing = true
					steering.held = true
					steering.pointer = event.position


func _key(key: Key) -> void:
	if state == State.LINEUP:
		match key:
			KEY_UP, KEY_RIGHT, KEY_W: _step_pick(1)
			KEY_DOWN, KEY_LEFT, KEY_S: _step_pick(-1)
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: _take_or_pick()
			KEY_ESCAPE: title()
			KEY_M: set_sound(not sound.on)
		return
	match key:
		KEY_C: set_camera(place + 1)
		KEY_MINUS, KEY_KP_SUBTRACT: set_far(far * 1.18)
		KEY_EQUAL, KEY_KP_ADD: set_far(far / 1.18)
		KEY_M: set_sound(not sound.on)
		KEY_ESCAPE, KEY_P: pause(not paused)
		KEY_ENTER, KEY_KP_ENTER: hud.press_main(state)
