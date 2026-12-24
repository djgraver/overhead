extends Node
## Rides the same waves with the same orders as the browser version, strikes the same poses, and prints how far apart they end up.
## Argument: the folder that tools/rides.mjs wrote the browser version's answers to.
func _ready() -> void:
	var dir := OS.get_cmdline_user_args()[0]
	var wave := Wave.new()
	var cases: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tests/rides.json"))
	var other: Array = JSON.parse_string(FileAccess.get_file_as_string(dir + "/rides.json"))
	var spray := Spray.new()
	spray.setup(16, null)
	var t0 := Time.get_ticks_usec()
	var steps := 0
	for n in cases.size():
		var c: Dictionary = cases[n]
		var ref: Dictionary = other[n]
		wave.reef_end = c.get("end", 1e9)
		wave.reef_fade = 0.0
		wave.forget()
		var sea := Sea.new(wave, spray)
		sea.set_size(c.get("size", 1.0))
		sea.t = 50.0
		var p := Player.new(sea)
		p.reset(c.get("late", false))
		var t := 0.0
		var ask := Player.Order.new()
		var worst := 0.0
		var ev := []
		var note := ""
		for i in int(c.n):
			var key: Array
			for k: Array in c.keys:
				if k[0] <= t: key = k
			ask.x = key[1]; ask.ahead = key[2]; ask.rise = key[3]; ask.hard = key[4] > 0; ask.stall = key[5] > 0; ask.go = true
			var speed := Player.PACE * (6.6 if p.mode == Player.Mode.PADDLE else 7.05 - 4.6 * p.back_a)
			var dt := 1 / 90.0
			t += dt
			sea.t += dt
			sea.moment = sea.t
			if wave.reef_end < 1e8: wave.reef_fade = minf(1.0, wave.reef_fade + dt / 7.0)
			sea.xb += speed * dt
			wave.forget()
			p.step(dt, ask)
			steps += 1
			for e in p.events: ev.append([snappedf(t, 0.001), e.name, snappedf(e.points, 0.001)])
			p.events.clear()
			if i % 30 == 29:
				var r: Array = ref.rows[i / 30]
				var mine := [p.x - sea.xb, p.u, p.th, p.v, p.s, p.pos.y, p.pos.z, p.barrel_t, p.sink]
				var mode: String = ["paddle", "ride", "air", "wipe", "exit"][p.mode]
				for q in mine.size():
					var d := absf(mine[q] - r[q + 1])
					if p.mode != Player.Mode.WIPE and d > worst:
						worst = d
						note = "%s at %.2f: %.3f, was %.3f" % [["x", "u", "th", "v", "s", "y", "z", "barrel", "sink"][q], t, mine[q], r[q + 1]]
				if mode != r[0]: note += " MODE %s/%s at %.2f" % [mode, r[0], t]
		print("%-8s worst %.4f %s | %s / %s" % [c.name, worst, note, p.why, ref.why])
		var same: bool = ev.size() == ref.ev.size()
		print("   events ", ev.map(func(e): return "%s %.2f" % [e[1], e[0]]), "" if same else " BUT " + str(ref.ev))
	print("us per step ", (Time.get_ticks_usec() - t0) / steps)
	var gfx := Gfx.new()
	for s: String in ["body", "board"]: gfx._materials[s] = ShaderMaterial.new()
	var surfer := Surfer.new()
	surfer.setup(gfx)
	var names := {grabBack = "grab_back", toeLow = "toe_low", heelTop = "heel_top"}
	var q := Player.turn_xyz(Vector3(0.3, 0.9, 0.2))
	for ref: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(dir + "/poses.json")):
		surfer.weights = {}
		for w: String in ref.w: surfer.weights[names.get(w, w)] = ref.w[w]
		surfer.stance = int(ref.stance); surfer.time = 1.0; surfer.fresh = true; surfer.flail = 1.0 if ref.sep else 0.0; surfer.paddle_on = ref.w.has("prone"); surfer.k = 0.7
		var f: Player.Fall = Player.Fall.new() if ref.sep else null
		surfer.pose(0.0); surfer.place(Vector3(3, 2, 1), q, f)
		t0 = Time.get_ticks_usec()
		for i in 20:
			surfer.time += 1 / 60.0; surfer.paddle += 0.02; surfer.turn = 0.5 * sin(i * 0.3); surfer.pump = 0.4; surfer.lead = 0.3
			surfer.pose(1 / 60.0); surfer.place(Vector3(3 + i * 0.02, 2, 1), q, f)
		var worst := 0.0; var where := ""; var bent := 0.0; var which := ""
		for b: String in surfer.bone:
			var i: int = surfer.bone[b]
			var d := surfer.spots[i].distance_to(Vector3(ref.X[i][0], ref.X[i][1], ref.X[i][2]))
			if d > worst: worst = d; where = b
			var a := rad_to_deg(surfer.turns[i].angle_to(Quaternion(ref.R[i][0], ref.R[i][1], ref.R[i][2], ref.R[i][3]).normalized()))
			if a > bent: bent = a; which = b
		print(ref.w, " joints off by at most %.5f (%s), turned %.3f deg (%s), %d us" % [worst, where, bent, which, (Time.get_ticks_usec() - t0) / 20])
	get_tree().quit()
