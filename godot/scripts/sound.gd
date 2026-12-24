class_name Sound
extends Node
## The sound of the sea: rumble of the break, hiss of the board, the hollow inside of a barrel. A bigger wave is louder, deeper
## and slower. Every layer is a loop of filtered noise; its loudness and pitch follow the ride. Only those two are changed while
## playing, because browsers play loops through their own mixer, where nothing else can be.

## Every loop was brought to the same average loudness. This is what each was turned up or down by, to be undone here.
const LAYERS := {roar = 0.935, wash = 0.461, hiss = 0.434, tube = 0.394, deep = 0.858, growl = 0.501, howl = 0.137}
const AVERAGE := 0.2
const LOUDEST := 0.26

var on := true
## How loud everything is together, as an average over time. 1 would be as loud as can be.
var level := 0.0

var _players := {}
var _now := {}      # loudness of each layer, on its way to where it should be
var _pitch := {}
var _booms: Array[AudioStreamPlayer] = []
var _next := 2.0
var _t := 0.0
var _all := 1.0
var _duck := 0.0
var _started := false


func _ready() -> void:
	for n: String in LAYERS:
		var p := AudioStreamPlayer.new()
		var loop: AudioStreamOggVorbis = load("res://assets/audio/%s.ogg" % n)
		loop.loop = true
		p.stream = loop
		p.volume_linear = 0.0
		add_child(p)
		_players[n] = p
		_now[n] = 0.0
		_pitch[n] = 1.0
	for i in 3:
		var p := AudioStreamPlayer.new()
		p.stream = load("res://assets/audio/boom.ogg")
		add_child(p)
		_booms.append(p)
	if not OS.has_feature("web"):
		var limit := AudioEffectHardLimiter.new()
		limit.ceiling_db = -1.0
		AudioServer.add_bus_effect(0, limit)


## Browsers allow sound only after a click, so nothing plays until then.
func start() -> void:
	if _started:
		return
	_started = true
	for p: AudioStreamPlayer in _players.values():
		p.play()


func hold(paused: bool) -> void:
	for p: AudioStreamPlayer in _players.values() + _booms:
		p.stream_paused = paused


func mute(quiet: bool) -> void:
	on = not quiet
	AudioServer.set_bus_mute(0, quiet)


func _to(layer: String, loud: float, dt: float, time := 0.12) -> void:
	_now[layer] += (loud - _now[layer]) * (1.0 - exp(-dt / time))


func _tone(layer: String, pitch: float, dt: float, time := 0.3) -> void:
	_pitch[layer] += (clampf(pitch, 0.35, 2.0) - _pitch[layer]) * (1.0 - exp(-dt / time))


## size: 1 is a 3.9 m face. Returns how hard the lip has just landed, so the picture can shake with it.
## p is null when nobody is riding and the sea is far off.
func step(p: Player, playing: bool, size: float, dt: float) -> float:
	var l := log(size) / log(2.0)
	var big := clampf(l / 3.3, 0.0, 1.0)
	var small := clampf(-l / 1.9, 0.0, 1.0)
	var s := p.s if p else -34.0
	var near := exp(-absf(minf(0.0, s - 9.0)) / (14.0 + 14.0 * big))
	var b := p.barrel if p else 0.0
	var under := p != null and p.mode == Player.Mode.WIPE and p.fall_t > 0.5
	var hit := 0.0
	_t += dt
	if big > 0.12 and _t > _next:
		_next = _t + (1.5 + 2.6 * randf()) * (1.0 + 0.5 * big)
		hit = sqrt(big) * (0.45 + 0.55 * randf()) * (0.35 + 0.65 * near)
	if not _started:
		return hit
	var heave := 1.0 + 0.28 * sin(_t * 0.9) + 0.2 * sin(_t * 2.3 + 1.0)
	_all += (1.0 + 0.9 * big - 0.5 * small - _all) * (1.0 - exp(-dt / 0.3))
	_tone("roar", (160.0 if under else 320.0 + 500.0 * near) * (1.0 - 0.38 * big + 0.5 * small) / 500.0, dt, 0.15)
	_to("roar", (0.55 + 0.9 * near + b * 0.3) * (1.0 + 0.5 * big - 0.45 * small), dt)
	_tone("wash", 1.0 - 0.35 * big + 0.35 * small, dt)
	_to("wash", 0.03 if under else (0.05 + 0.22 * near) * (1.0 - b * 0.45) * (1.0 + 0.5 * big), dt)
	var riding := playing and p != null and p.mode == Player.Mode.RIDE
	_to("hiss", minf(0.26, 0.012 * p.v + 0.055 * absf(p.om)) / (1.0 + 0.9 * big) if riding else 0.0, dt, 0.05)
	_to("tube", b * 1.7, dt)
	_to("deep", big * (1.1 + 2.6 * near) * heave, dt, 0.3)
	_to("growl", big * (0.5 + 1.5 * near) * heave, dt, 0.3)
	_to("howl", 0.0 if under else big * big * (0.35 + 0.3 * sin(_t * 0.7)), dt, 0.5)
	_tone("howl", (560.0 + 130.0 * sin(_t * 0.43) + 60.0 * sin(_t * 1.7)) / 620.0, dt)
	if hit > 0.0:
		_boom(hit)
	# Together the layers must never be louder than the speakers can take: the louder it gets, the less each one adds.
	var power := 0.0
	for n: String in LAYERS:
		power += pow(_now[n] * LAYERS[n] * AVERAGE, 2.0)
	var loud := 0.8 * _all * sqrt(power)
	_duck *= exp(-dt / 0.5)
	var hold_back := pow(1.0 + pow(loud / LOUDEST, 1.5), -1.0 / 1.5) * (1.0 - 0.45 * _duck)
	level = loud * hold_back
	for n: String in LAYERS:
		var player: AudioStreamPlayer = _players[n]
		player.volume_linear = _now[n] * LAYERS[n] * 0.8 * _all * hold_back
		player.pitch_scale = _pitch[n]
	return hit


## Tonnes of water landing: a crack, then a thud that rolls away.
func _boom(hard: float) -> void:
	for p in _booms:
		if not p.playing:
			p.volume_linear = minf(0.8, 0.15 + 0.6 * hard)
			p.pitch_scale = 0.85 + 0.3 * randf()
			p.play()
			_duck = minf(1.0, hard)
			return


## He falls in.
func crash(size: float) -> void:
	if not _started:
		return
	var big := clampf(log(size) / log(2.0) / 3.3, 0.0, 1.0)
	_now.wash = 1.1
	_now.roar = 2.4
	if big > 0.1:
		_boom(0.6 + 0.8 * big)
