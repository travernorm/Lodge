extends "res://tools/demo_upper_fall.gd"
## A mockup you listen to (REQ-0022): one catch and a storm on the Upper Fall,
## with stand-in sounds laid over the game from out here. None of it is in the
## game. The sounds are made from noise and sine waves in this file, to judge
## what plays, when and how loud; the real ones would be recordings.
## Same interface as tools/capture_screenshot.gd, so the nightly records it,
## sound and all (docs/NIGHTLY.md):
##   godot --path . --script res://tools/demo_sound_mockup.gd -- out_prefix
## Writes <out_prefix>-riffle.png, -pool.png and -storm.png at 3x.

const RATE := 22050
## Feet (m) beside the section's fastest riffle, to hear against the pool.
const RIFFLE_BANK := Vector2(100.0, 110.0)
const HEAR_M := 14.0  # how far round him the river is heard
const LISTEN_SPEED := Vector2(2.0, 6.5)  # m/s round him that sounds like slack and like white water

var _rng := RandomNumberGenerator.new()
var _wash: AudioStreamPlayer
var _riffle: AudioStreamPlayer
var _rain: AudioStreamPlayer
var _reel: AudioStreamPlayer
var _label := Label.new()
var _bubbles: Array[AudioStreamWAV] = []
var _swish: AudioStreamWAV
var _tick: AudioStreamWAV
var _splash: AudioStreamWAV
var _thunder: AudioStreamWAV

## What was going on last frame, to hear what changed.
var _was_state := CastModel.State.IDLE
var _was_fish := {}
var _was_distance := 0.0
var _tug_for := -1.0


func _run() -> void:
	_rng.seed = 5
	_make_sounds()
	await process_frame
	_stream = _world.section
	_cast = _stream.get_node(^"Cast")
	_fishing = _stream.fishing()
	_fishing.stock(_day(Calendar.Slot.MORNING, Calendar.Weather.SUNNY), 7)
	_stream.angler_pos = WorldScale.vec_to_px(RIFFLE_BANK)
	_caption("SOUND MOCKUP: by a riffle")
	_cast.model.landed.connect(_on_landed)
	_stream.get_node(^"Weather/WeatherView").lightning.struck.connect(_on_struck)
	process_frame.connect(_listen)

	await _wait(3.4)
	await _save("riffle")
	_stream.angler_pos = WorldScale.vec_to_px(FAR_BANK)
	_label.text = "SOUND MOCKUP: by the pool"
	await _wait(2.0)
	await _false_cast()
	var trout: Fish = _fishing.fish[0]
	trout.lie = _fishing.drift.fly + _stream.river.flow_at(_fishing.drift.fly).normalized() * 1.5
	trout.pos = trout.lie
	trout._dimple_timer = 0.1  # it shows itself once before it takes
	await _wait(0.5)
	trout.lie = _fishing.drift.fly
	trout.roll(1.0, Vector2(0.3, 0.4))
	while trout.state != Fish.State.TAKEN:
		await process_frame
	await _wait(trout.species.set_min + 0.05)
	_press(&"interact")
	await _wait(0.05)
	var t0: float = _cast._time
	while _fishing.phase == _fishing.Phase.FIGHT and _cast._time - t0 < 14.0:
		var fm: FightModel = _fishing.fight
		var want := Vector2(-fm.run_dir * 0.6, -0.1) if fm.running else Vector2(0, -0.9)
		_stick(want.rotated(_stream.facing_angle()))
		await process_frame
	_stick(Vector2.ZERO)
	await _wait(1.0)
	await _save("pool")
	await _wait(0.5)
	_label.text = "SOUND MOCKUP: a storm"
	_fishing.set_conditions(_day(Calendar.Slot.AFTERNOON, Calendar.Weather.STORM))
	await _wait(3.0)
	_stream.get_node(^"Weather/WeatherView").lightning.strike(true)
	await _wait(0.1)
	await _save("storm")
	await _wait(3.5)
	quit(0)


func _day(slot: Calendar.Slot, weather: Calendar.Weather) -> Conditions:
	var day := Conditions.new()
	day.season = Calendar.Season.SPRING
	day.slot = slot
	day.weather = weather
	return day


## One false cast, then the delivery.
func _false_cast() -> void:
	Input.action_press(&"cast_back")
	for turn in 2:
		await _wait(_cast.model.ideal_stroke_time())
		Input.action_press(&"cast_forward")
		await _wait(0.08)
		Input.action_release(&"cast_back")
		await _wait(_cast.model.ideal_stroke_time())
		if turn == 0:
			Input.action_press(&"cast_back")
			await _wait(0.08)
		Input.action_release(&"cast_forward")
	await _wait(_cast.model.tuning.flight_time + 0.3)


# --- What plays when --------------------------------------------------------

## Every frame: the river by how fast the water near him runs, then whatever
## changed since the last frame.
func _listen() -> void:
	var delta := root.get_process_delta_time()
	var white := _white_water()
	_ease(_wash, lerpf(-17.0, -10.0, white), delta)
	_ease(_riffle, lerpf(-26.0, -6.0, white), delta)
	_ease(_rain, -12.0 if _fishing.conditions.weather == Calendar.Weather.STORM else -80.0, delta)

	var model: CastModel = _cast.model
	if model.state != _was_state:
		if model.state in [CastModel.State.BACK, CastModel.State.FORWARD]:
			_play(_swish, -13.0, _rng.randf_range(0.92, 1.0) if model.state == CastModel.State.BACK else _rng.randf_range(1.05, 1.15))
		elif model.state == CastModel.State.FLIGHT:
			_play(_swish, -9.0, 1.3)
		_was_state = model.state
	# The beat: where the pad gives its tug, which a browser can't.
	if model.state in [CastModel.State.BACK, CastModel.State.FORWARD] and _tug_for != model.phase_start \
			and model.stroke_progress() >= 1.0 - model.perfect_window() / model.phase_ideal:
		_tug_for = model.phase_start
		_play(_tick, -9.0)

	for f: Fish in _fishing.fish:
		var was: Array = _was_fish.get(f, [f.state, f._dimple_timer])
		if f.state == Fish.State.HOLDING and f._dimple_timer > was[1]:
			_play_at(_bubbles.pick_random(), f.lie, -8.0, 0.8)  # a natural rise
		if f.state != was[0]:
			match f.state:
				Fish.State.TAKEN:
					_play_at(_bubbles.pick_random(), f.pos, -2.0, 0.6)
				Fish.State.HOOKED:
					_play_at(_splash, f.pos, -7.0, 0.9)
				Fish.State.CAUGHT:
					_play(_splash, -12.0, 1.3)
		_was_fish[f] = [f.state, f._dimple_timer]
	_reel_clicks(delta)


## The reel clicks as line goes out on a run, faster the faster it goes.
func _reel_clicks(delta: float) -> void:
	var speed := 0.0
	if _fishing.phase == _fishing.Phase.FIGHT:
		speed = maxf(0.0, (_fishing.fight.distance - _was_distance) / maxf(delta, 0.001))
		_was_distance = _fishing.fight.distance
	_ease(_reel, -11.0 if speed > 0.2 else -80.0, delta * 6.0)
	_reel.pitch_scale = clampf(0.6 + speed * 0.4, 0.6, 1.8)


func _on_landed(_presentation: String, quality: float) -> void:
	var at := WorldScale.vec_to_m(_cast.fly_pos)
	_play_at(_bubbles.pick_random(), at, -9.0, 1.5)
	if quality < 0.75:
		_play_at(_splash, at, lerpf(-6.0, -18.0, quality / 0.75), 1.5)


func _on_struck(near: bool) -> void:
	await _wait(0.6 if near else 2.5)
	_play(_thunder, -6.0 if near else -14.0, 1.0 if near else 0.8)


## 0 beside slack water to 1 beside white water: the water round him, the
## nearest counting most.
func _white_water() -> float:
	var me := WorldScale.vec_to_m(_stream.angler_pos)
	var sum := 0.0
	var weight := 0.0
	for ring in [3.0, 6.0, 10.0, HEAR_M]:
		for a in 12:
			var p: Vector2 = me + Vector2.from_angle(a * TAU / 12.0) * ring
			if _stream.river.is_water(p):
				sum += _stream.river.flow_at(p).length() / ring
				weight += 1.0 / ring
	return clampf(inverse_lerp(LISTEN_SPEED.x, LISTEN_SPEED.y, sum / maxf(weight, 0.01)), 0.0, 1.0)


# --- Players ------------------------------------------------------------------

func _play(sound: AudioStream, db: float, pitch := 1.0) -> void:
	var p := AudioStreamPlayer.new()
	_start(p, sound, db, pitch)


## Heard from where it happens (m), left or right of the middle of the screen.
func _play_at(sound: AudioStream, at: Vector2, db: float, pitch := 1.0) -> void:
	var p := AudioStreamPlayer2D.new()
	p.max_distance = 400.0
	p.position = WorldScale.vec_to_px(at)
	_start(p, sound, db, pitch * _rng.randf_range(0.94, 1.06))


func _start(p: Node, sound: AudioStream, db: float, pitch: float) -> void:
	p.stream = sound
	p.volume_db = db
	p.pitch_scale = pitch
	p.finished.connect(p.queue_free)
	_stream.add_child(p)
	p.play()


func _loop(sound: AudioStreamWAV) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	sound.loop_mode = AudioStreamWAV.LOOP_FORWARD
	sound.loop_end = sound.data.size() / 2
	p.stream = sound
	p.volume_db = -80.0
	root.add_child(p)
	p.play()
	return p


func _ease(p: AudioStreamPlayer, db: float, delta: float) -> void:
	p.volume_db = linear_to_db(lerpf(db_to_linear(p.volume_db), db_to_linear(db), minf(1.0, delta * 2.0)))


func _caption(text: String) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 50
	root.add_child(layer)
	_label.text = text
	_label.add_theme_font_size_override(&"font_size", 8)
	_label.position = Vector2(4, 14)
	layer.add_child(_label)


# --- Making the stand-ins -----------------------------------------------------

func _make_sounds() -> void:
	_wash = _loop(_wav(_seamless(_noise(6.5, 90.0, 520.0), 0.5), 0.8))
	_riffle = _loop(_wav(_seamless(_babble(6.5), 0.5), 0.8))
	_rain = _loop(_wav(_seamless(_noise(4.5, 1500.0, 7000.0), 0.5), 0.6))
	_reel = _loop(_wav(_clicks(1.0, 28), 0.7))
	for hz in [520.0, 640.0, 760.0]:
		_bubbles.append(_wav(_bubble(hz, 0.11), 0.8))
	_swish = _wav(_shape(_noise(0.3, 700.0, 3200.0), 0.45), 0.7)
	_tick = _wav(_bubble(210.0, 0.05), 0.8)
	var splash := _shape(_noise(0.45, 500.0, 4500.0), 0.08)
	for n in 14:
		_add(splash, _bubble(_rng.randf_range(400.0, 1600.0), 0.06), _rng.randf_range(0.0, 0.3), 0.4)
	_splash = _wav(splash, 0.8)
	var thunder := PackedFloat32Array()
	thunder.resize(int(4.0 * RATE))
	for n in 7:  # a crack, then rolls further off
		_add(thunder, _shape(_noise(1.6, 30.0, 420.0 / (1.0 + n * 0.7)), 0.06), n * 0.33 * _rng.randf_range(0.8, 1.2), 1.0 / (1.0 + n * 0.45))
	_thunder = _wav(thunder, 0.95)


## Noise between two pitches (Hz), softly.
func _noise(seconds: float, low: float, high: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(seconds * RATE))
	var a := 1.0 - exp(-TAU * high / RATE)
	var b := 1.0 - exp(-TAU * low / RATE)
	var one := 0.0
	var two := 0.0
	var under := 0.0
	for i in out.size():
		one += a * (_rng.randf_range(-1.0, 1.0) - one)
		two += a * (one - two)
		under += b * (two - under)
		out[i] = two - under
	return out


## Running water up close: hundreds of small bubbles over a thin hiss.
func _babble(seconds: float) -> PackedFloat32Array:
	var out := _noise(seconds, 600.0, 4200.0)
	for n in int(seconds * 90.0):
		_add(out, _bubble(_rng.randf_range(350.0, 1900.0), _rng.randf_range(0.02, 0.06)),
			_rng.randf_range(0.0, seconds - 0.1), _rng.randf_range(0.03, 0.22))
	return out


## One bubble: a short note that rises as it closes.
func _bubble(hz: float, seconds: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(seconds * RATE))
	var phase := 0.0
	for i in out.size():
		var t := float(i) / out.size()
		phase += TAU * hz * (1.0 + 0.5 * t) / RATE
		out[i] = sin(phase) * exp(-4.0 * t) * minf(1.0, t * 20.0) * (1.0 - t)
	return out


func _clicks(seconds: float, count: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(seconds * RATE))
	for n in count:
		_add(out, _bubble(2600.0, 0.008), n * seconds / count, 1.0 if n % 2 == 0 else 0.75)
	return out


## Swells to `peak` (0 to 1 of the way through) and dies away.
func _shape(s: PackedFloat32Array, peak: float) -> PackedFloat32Array:
	for i in s.size():
		var t := float(i) / s.size()
		s[i] *= smoothstep(0.0, peak, t) * pow(1.0 - smoothstep(peak, 1.0, t), 1.6)
	return s


## Folds the last `overlap` seconds into the start, so it loops without a click.
func _seamless(s: PackedFloat32Array, overlap: float) -> PackedFloat32Array:
	var n := int(overlap * RATE)
	var keep := s.size() - n
	for i in n:
		var t := float(i) / n
		s[i] = s[i] * sqrt(t) + s[keep + i] * sqrt(1.0 - t)
	return s.slice(0, keep)


func _add(to: PackedFloat32Array, s: PackedFloat32Array, at: float, gain: float) -> void:
	var from := int(at * RATE)
	for i in mini(s.size(), to.size() - from):
		to[from + i] += s[i] * gain


## 16-bit sound with its loudest moment at `peak`.
func _wav(s: PackedFloat32Array, peak: float) -> AudioStreamWAV:
	var top := 0.0001
	for x in s:
		top = maxf(top, absf(x))
	var bytes := PackedByteArray()
	bytes.resize(s.size() * 2)
	for i in s.size():
		bytes.encode_s16(i * 2, int(s[i] / top * peak * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = bytes
	return wav
